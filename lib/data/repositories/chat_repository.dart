import 'dart:async';
import 'dart:io';

import 'package:drift/drift.dart';

import '../../domain/models/ai_exception.dart';
import '../../domain/models/ai_request.dart';
import '../../domain/models/ai_usage.dart';
import '../../domain/models/chat_history_entry.dart';
import '../../domain/models/chat_message.dart';
import '../../domain/models/conversation.dart';
import '../../domain/text/uuid.dart';
import '../services/database/app_database.dart';
import '../services/files/generation_files.dart';

/// Thrown when a question is added to a conversation that no longer exists.
class ConversationGoneException implements Exception {
  const ConversationGoneException();
}

/// The ids made by [ChatRepository.addQuestion].
typedef NewQuestion = ({
  String conversationId,
  String questionId,
  String answerId,
});

/// The only way for the rest of the app to read and change the conversations
/// with the AI. It only saves: it never calls the AI.
///
/// The text of an answer arrives in hundreds of small pieces. [appendText]
/// keeps them in memory, and saves the whole text at most once per
/// `saveInterval`: a few writes per second, whatever the speed of the AI. The
/// screens follow with [watchMessages], and an app that is killed only loses
/// the last pieces.
class ChatRepository {
  ChatRepository({
    required this._db,
    required this._files,
    this._now = DateTime.now,
    this._saveInterval = const Duration(milliseconds: 300),
  });

  final AppDatabase _db;

  /// The photos of the chat, in their own folder.
  final GenerationFiles _files;
  final DateTime Function() _now;
  final Duration _saveInterval;

  /// The answers in progress, by id.
  final _arriving = <String, _ArrivingText>{};

  /// The titles written by the AI since the app was opened, by conversation,
  /// with the answer each one was written from. The database does not say who
  /// chose a title: without an element here, it may be the user.
  final _generatedTitles = <String, ({String title, String answerId})>{};

  /// The conversations, the one with the most recent question first. Does not
  /// emit while an answer arrives.
  Stream<List<Conversation>> watchConversations() =>
      (_db.select(_db.conversations)..orderBy([
            (c) => OrderingTerm.desc(c.lastMessageAt),
            (c) => OrderingTerm.desc(c.createdAt),
            (c) => OrderingTerm.asc(c.id),
          ]))
          .watch()
          .map((rows) => rows.map(_toConversation).toList());

  /// null if the conversation does not exist (any more).
  Stream<Conversation?> watchConversation(String id) =>
      (_db.select(_db.conversations)..where((c) => c.id.equals(id)))
          .watchSingleOrNull()
          .map((row) => row == null ? null : _toConversation(row));

  /// The messages of a conversation, in order. Emits again when a message
  /// changes, so a few times per second while an answer arrives.
  Stream<List<ChatMessage>> watchMessages(String conversationId) =>
      _messagesOf(conversationId).watch().map(_toMessages);

  Future<List<ChatMessage>> getMessages(String conversationId) =>
      _messagesOf(conversationId).get().then(_toMessages);

  /// Saves a question and its answer, empty and in progress, both or neither.
  /// Then come [appendText] and [saveCall], and finally [endAnswer].
  ///
  /// Without [conversationId], a new conversation is created for them, with
  /// [card] at its start. Throws a [ConversationGoneException].
  ///
  /// [replacing]: a question of this conversation, deleted with all that
  /// follows it. What they used is kept: it was paid for. So is the title,
  /// unless the AI wrote it from what is deleted. Throws a StateError if it is
  /// missing.
  Future<NewQuestion> addQuestion(
    String text, {
    String? conversationId,
    AttachedCard? card,
    List<AiFile> photos = const [],
    String? replacing,
  }) async {
    if (conversationId == null && replacing != null) {
      throw ArgumentError('Only for an existing conversation.');
    }
    if (conversationId != null && card != null) {
      throw ArgumentError('A card is only attached to a new conversation.');
    }
    final paths = photos.isEmpty ? const <String>[] : await _files.save(photos);
    final ids = (
      conversationId: conversationId ?? newUuid(),
      questionId: newUuid(),
      answerId: newUuid(),
    );
    var removed = const <MessageRow>[];
    try {
      await _db.transaction(() async {
        final now = _now().toUtc();
        if (conversationId == null) {
          await _addConversation(ids.conversationId, card, now);
        } else {
          final changed =
              await (_db.update(_db.conversations)
                    ..where((c) => c.id.equals(conversationId)))
                  .write(ConversationsCompanion(lastMessageAt: Value(now)));
          if (changed == 0) throw const ConversationGoneException();
          if (replacing != null) {
            removed = await _removeFrom(conversationId, replacing);
          }
        }
        final position = await _nextPosition(ids.conversationId);
        await _db
            .into(_db.messages)
            .insert(
              MessagesCompanion.insert(
                id: ids.questionId,
                conversationId: ids.conversationId,
                position: position,
                role: ChatRole.user,
                content: text,
                photos: Value(paths),
                photoCount: Value(paths.length),
                createdAt: now,
                state: AnswerState.complete,
              ),
            );
        await _db
            .into(_db.messages)
            .insert(
              MessagesCompanion.insert(
                id: ids.answerId,
                conversationId: ids.conversationId,
                position: position + 1,
                role: ChatRole.assistant,
                content: '',
                createdAt: now,
                state: AnswerState.inProgress,
              ),
            );
      });
    } catch (_) {
      await _deleteFiles(paths);
      rethrow;
    }
    _arriving[ids.answerId] = _ArrivingText(ids.conversationId);
    for (final message in removed) {
      // The end of an answer could not be saved (phone full).
      _arriving.remove(message.id)?.timer?.cancel();
    }
    await _deleteFiles([for (final message in removed) ...message.photos]);
    return ids;
  }

  /// Deletes a question and all that follows it, without their photos.
  Future<List<MessageRow>> _removeFrom(
    String conversationId,
    String questionId,
  ) async {
    final rows =
        await (_db.select(_db.messages)
              ..where((m) => m.conversationId.equals(conversationId))
              ..orderBy([(m) => OrderingTerm.asc(m.position)]))
            .get();
    final start = rows.indexWhere((row) => row.id == questionId);
    if (start < 0) throw StateError('No such question.');
    final removed = rows.sublist(start);
    final removedIds = {for (final row in removed) row.id};
    // The history starts with the summary, if there is one, and it belongs to
    // the question that came after it. Without this question, what is left
    // would miss the start of the conversation: a new history is needed.
    final history = await getHistory(conversationId);
    if (removedIds.contains(history.firstOrNull?.messageId)) {
      await clearHistory(conversationId);
    }
    final usage = [for (final row in removed) ...row.usage];
    if (usage.isNotEmpty) {
      final conversation = await (_db.select(
        _db.conversations,
      )..where((c) => c.id.equals(conversationId))).getSingle();
      await _conversationUpdate(conversationId).write(
        ConversationsCompanion(usage: Value([...conversation.usage, ...usage])),
      );
    }
    final generated = _generatedTitles[conversationId];
    if (generated != null && removedIds.contains(generated.answerId)) {
      // About a question that no longer exists. The new answer gives another.
      await (_conversationUpdate(conversationId)
            ..where((c) => c.title.equals(generated.title)))
          .write(const ConversationsCompanion(title: Value(null)));
    }
    await (_db.delete(_db.messages)..where((m) => m.id.isIn(removedIds))).go();
    return removed;
  }

  Future<void> _addConversation(
    String id,
    AttachedCard? card,
    DateTime now,
  ) async {
    await _db
        .into(_db.conversations)
        .insert(
          ConversationsCompanion.insert(
            id: id,
            createdAt: now,
            lastMessageAt: now,
            cardId: Value(await _cardIfExists(card?.cardId)),
            cardContext: Value(card?.context),
            cardFront: Value(card?.front),
            cardBack: Value(card?.back),
            courseId: Value(await _courseIfExists(card?.courseId)),
            courseTitle: Value(card?.courseTitle),
          ),
        );
  }

  Future<int> _nextPosition(String conversationId) async {
    final last = _db.messages.position.max();
    final row =
        await (_db.selectOnly(_db.messages)
              ..addColumns([last])
              ..where(_db.messages.conversationId.equals(conversationId)))
            .getSingle();
    return (row.read(last) ?? -1) + 1;
  }

  /// Adds [piece] to the text of an answer in progress. Immediate: see
  /// [ChatRepository] for when it is saved. Does nothing once the answer ended
  /// or its conversation was deleted.
  void appendText(String answerId, String piece) {
    final arriving = _arriving[answerId];
    if (arriving == null || piece.isEmpty) return;
    arriving.text.write(piece);
    arriving.isSaved = false;
    _saveSoon(answerId, arriving);
  }

  void _saveSoon(String answerId, _ArrivingText arriving) {
    if (arriving.isEnding || arriving.saving != null) return;
    arriving.timer ??= Timer(_saveInterval, () {
      arriving.timer = null;
      arriving.saving = _saveText(answerId, arriving);
    });
  }

  Future<void> _saveText(String answerId, _ArrivingText arriving) async {
    arriving.isSaved = true;
    var hasFailed = false;
    try {
      await _updateInProgress(
        answerId,
        MessagesCompanion(content: Value(arriving.text.toString())),
      );
    } catch (_) {
      // Phone full. Nothing is lost: the next piece, or the end, tries again.
      hasFailed = true;
    }
    arriving.saving = null;
    if (hasFailed) {
      arriving.isSaved = false;
    } else if (!arriving.isSaved) {
      // Pieces arrived during the writing.
      _saveSoon(answerId, arriving);
    }
  }

  /// Saves what one call to the AI gave besides the text, all together: what it
  /// used, the documents that the app read for it, and the history to send with
  /// the next call.
  ///
  /// [usage]: one element per model that worked. [messageId]: the answer, or
  /// the question for its own [history]. A document
  /// already there is not added twice. What was used is billed: it is counted
  /// in the expenses even if the conversation was deleted meanwhile.
  Future<void> saveCall(
    String messageId, {
    List<AiUsage> usage = const [],
    List<UsedDocument> documents = const [],
    List<ChatHistoryEntry> history = const [],
  }) => _db.transaction(() async {
    for (final used in usage) {
      await _addExpense(used);
    }
    final message = await _messageById(messageId).getSingleOrNull();
    if (message == null) return;
    if (usage.isNotEmpty) {
      await _messageUpdate(messageId)
          .write(MessagesCompanion(usage: Value([...message.usage, ...usage])));
    }
    final known = await (_db.select(
      _db.messageDocuments,
    )..where((d) => d.messageId.equals(messageId))).get();
    final knownIds = {for (final document in known) ?document.courseId};
    var position = known.length;
    for (final document in documents) {
      final courseId = document.courseId;
      if (courseId != null && !knownIds.add(courseId)) continue;
      await _db
          .into(_db.messageDocuments)
          .insert(
            MessageDocumentsCompanion.insert(
              messageId: messageId,
              position: position++,
              courseId: Value(await _courseIfExists(courseId)),
              title: document.title,
            ),
          );
    }
    for (final entry in history) {
      await _db
          .into(_db.chatHistory)
          .insert(
            ChatHistoryCompanion.insert(
              conversationId: message.conversationId,
              messageId: Value(messageId),
              provider: entry.provider,
              model: entry.model,
              content: entry.content,
            ),
          );
    }
  });

  /// Marks an answer in progress as ended, with all its text, or without any if
  /// [keepText] is false. [error]: only, and always, for [AnswerState.failed].
  ///
  /// Does nothing if it already ended. If it throws (phone full), the text is
  /// still in memory: call it again.
  Future<void> endAnswer(
    String answerId,
    AnswerState state, {
    AiException? error,
    bool keepText = true,
  }) async {
    if (state == AnswerState.inProgress) throw ArgumentError.value(state);
    if ((state == AnswerState.failed) != (error != null)) {
      throw ArgumentError('An error goes with a failed answer, and only it.');
    }
    final arriving = _arriving[answerId];
    if (arriving != null) {
      arriving
        ..isEnding = true
        ..timer?.cancel()
        ..timer = null;
      await arriving.saving;
    }
    try {
      await _updateInProgress(
        answerId,
        MessagesCompanion(
          content: !keepText
              ? const Value('')
              : arriving == null
              ? const Value.absent()
              : Value(arriving.text.toString()),
          state: Value(state),
          errorKind: Value(error?.kind),
          errorDetail: Value(error?.detail),
        ),
      );
    } catch (_) {
      arriving?.isEnding = false;
      rethrow;
    }
    _arriving.remove(answerId);
  }

  /// Puts an answer that did not end well back in progress, without its text,
  /// its documents and its history, for a new attempt. What the first one used
  /// is kept: it was paid for.
  ///
  /// Returns false, and changes nothing, if the answer is complete, already in
  /// progress (double tap), or deleted.
  Future<bool> restartAnswer(String answerId) async {
    final conversationId = await _emptyAnswer(answerId);
    if (conversationId == null) return false;
    _arriving[answerId] = _ArrivingText(conversationId);
    return true;
  }

  /// The id of the conversation, or null if nothing changed.
  Future<String?> _emptyAnswer(String answerId) => _db.transaction(() async {
    final row = await _messageById(answerId).getSingleOrNull();
    if (row == null ||
        row.role != ChatRole.assistant ||
        row.state == AnswerState.complete ||
        row.state == AnswerState.inProgress) {
      return null;
    }
    await (_db.delete(
      _db.messageDocuments,
    )..where((d) => d.messageId.equals(answerId))).go();
    await (_db.delete(
      _db.chatHistory,
    )..where((h) => h.messageId.equals(answerId))).go();
    await _messageUpdate(answerId).write(
      const MessagesCompanion(
        content: Value(''),
        state: Value(AnswerState.inProgress),
        errorKind: Value(null),
        errorDetail: Value(null),
      ),
    );
    return row.conversationId;
  });

  /// Marks the answers cut by the closing of the app as interrupted. They are
  /// never continued alone: a new attempt is paid for.
  ///
  /// Only at launch, before the first question: later, it would stop an answer
  /// that is really in progress.
  Future<void> markInterruptedAnswers() =>
      (_db.update(
        _db.messages,
      )..where((m) => m.state.equalsValue(AnswerState.inProgress))).write(
        const MessagesCompanion(state: Value(AnswerState.interrupted)),
      );

  /// The title chosen by the user.
  Future<void> renameConversation(String id, String title) {
    _generatedTitles.remove(id);
    return _conversationUpdate(id)
        .write(ConversationsCompanion(title: Value(title)));
  }

  /// The title written by the AI from the answer [answerId]. Ignored if there is
  /// one already: the user may have chosen it meanwhile.
  ///
  /// Returns false, and changes nothing, if this answer was deleted meanwhile
  /// (question corrected): the title would be about something else.
  Future<bool> saveGeneratedTitle(
    String id,
    String title, {
    required String answerId,
  }) => _db.transaction(() async {
    if (await _messageById(answerId).getSingleOrNull() == null) return false;
    final changed =
        await (_conversationUpdate(id)..where((c) => c.title.isNull())).write(
          ConversationsCompanion(title: Value(title)),
        );
    if (changed > 0) _generatedTitles[id] = (title: title, answerId: answerId);
    return true;
  });

  /// Saves the summary of a conversation from its start to the message
  /// [messageId] included. It starts a new history: the old one is deleted.
  Future<void> saveSummary(String messageId, String summary) =>
      _db.transaction(() async {
        final message = await _messageById(messageId).getSingleOrNull();
        if (message == null) return;
        await _messageUpdate(messageId)
            .write(MessagesCompanion(summary: Value(summary)));
        await clearHistory(message.conversationId);
      });

  /// What the provider must receive again, oldest first. Empty for a new
  /// history, to start from the messages: after a restored backup, for example.
  Future<List<ChatHistoryEntry>> getHistory(String conversationId) async {
    final rows =
        await (_db.select(_db.chatHistory)
              ..where((h) => h.conversationId.equals(conversationId))
              ..orderBy([(h) => OrderingTerm.asc(h.id)]))
            .get();
    return [
      for (final row in rows)
        ChatHistoryEntry(
          provider: row.provider,
          model: row.model,
          content: row.content,
          messageId: row.messageId,
        ),
    ];
  }

  /// Starts a new history, for another provider for example, with [start].
  Future<void> clearHistory(
    String conversationId, {
    List<ChatHistoryEntry> start = const [],
  }) => _db.transaction(() async {
    await (_db.delete(
      _db.chatHistory,
    )..where((h) => h.conversationId.equals(conversationId))).go();
    for (final entry in start) {
      await _db
          .into(_db.chatHistory)
          .insert(
            ChatHistoryCompanion.insert(
              conversationId: conversationId,
              messageId: Value(entry.messageId),
              provider: entry.provider,
              model: entry.model,
              content: entry.content,
            ),
          );
    }
  });

  /// null if the conversation does not exist (any more).
  Future<Conversation?> getConversation(String id) async {
    final row = await (_db.select(
      _db.conversations,
    )..where((c) => c.id.equals(id))).getSingleOrNull();
    return row == null ? null : _toConversation(row);
  }

  /// One of ChatMessage.photos. Throws a FileSystemException if it is missing.
  Future<AiFile> readPhoto(String path) async =>
      (await _files.read([path])).single;

  /// Throws a FileSystemException if a photo is missing.
  Future<List<AiFile>> readPhotos(ChatMessage message) =>
      _files.read(message.photos);

  /// Deletes a conversation with its messages and its photos. An answer in
  /// progress is no longer saved.
  Future<void> deleteConversation(String id) async {
    final photos = await _db.transaction(() async {
      final rows = await (_db.select(
        _db.messages,
      )..where((m) => m.conversationId.equals(id))).get();
      await (_db.delete(_db.conversations)..where((c) => c.id.equals(id))).go();
      return [for (final row in rows) ...row.photos];
    });
    _generatedTitles.remove(id);
    _arriving.removeWhere((_, arriving) {
      if (arriving.conversationId != id) return false;
      arriving
        ..isEnding = true
        ..timer?.cancel();
      return true;
    });
    await _deleteFiles(photos);
  }

  /// Deletes the photos whose message no longer exists (backup restored). Only
  /// at launch: later, it could delete those of a question being saved.
  Future<void> deleteUnusedFiles() async {
    final photos = _db.messages.photos;
    final rows = await (_db.selectOnly(
      _db.messages,
    )..addColumns([photos])).get();
    await _files.deleteAllExcept(
      rows.expand((row) => row.readWithConverter(photos)!),
    );
  }

  Future<void> _deleteFiles(List<String> paths) async {
    if (paths.isEmpty) return;
    try {
      await _files.delete(paths);
    } on FileSystemException {
      // Only wasted space: see deleteUnusedFiles.
    }
  }

  Future<void> _addExpense(AiUsage usage) => _db
      .into(_db.aiExpenses)
      .insert(
        AiExpensesCompanion.insert(
          spentAt: _now().toUtc(),
          model: usage.model,
          inputTokens: usage.inputTokens,
          outputTokens: usage.outputTokens,
          cacheWriteTokens: Value(usage.cacheWriteTokens),
          cacheReadTokens: Value(usage.cacheReadTokens),
        ),
      );

  /// Saves what a title or a summary used, even if it failed: it is billed. It
  /// is in the expenses even if the conversation was deleted meanwhile.
  Future<void> addConversationUsage(String id, List<AiUsage> usage) =>
      _db.transaction(() async {
        for (final used in usage) {
          await _addExpense(used);
        }
        final row = await (_db.select(
          _db.conversations,
        )..where((c) => c.id.equals(id))).getSingleOrNull();
        if (row == null) return;
        await _conversationUpdate(
          id,
        ).write(ConversationsCompanion(usage: Value([...row.usage, ...usage])));
      });

  /// [id] if this course exists: a link to a missing one would be refused.
  Future<int?> _courseIfExists(int? id) async {
    if (id == null) return null;
    final query = _db.selectOnly(_db.courses)
      ..addColumns([_db.courses.id])
      ..where(_db.courses.id.equals(id));
    return (await query.getSingleOrNull())?.read(_db.courses.id);
  }

  Future<int?> _cardIfExists(int? id) async {
    if (id == null) return null;
    final query = _db.selectOnly(_db.cards)
      ..addColumns([_db.cards.id])
      ..where(_db.cards.id.equals(id));
    return (await query.getSingleOrNull())?.read(_db.cards.id);
  }

  SimpleSelectStatement<$MessagesTable, MessageRow> _messageById(String id) =>
      _db.select(_db.messages)..where((m) => m.id.equals(id));

  UpdateStatement<$MessagesTable, MessageRow> _messageUpdate(String id) =>
      _db.update(_db.messages)..where((m) => m.id.equals(id));

  UpdateStatement<$ConversationsTable, ConversationRow> _conversationUpdate(
    String id,
  ) => _db.update(_db.conversations)..where((c) => c.id.equals(id));

  /// Changes nothing if the answer ended: a late piece of text must not come
  /// back over it.
  Future<void> _updateInProgress(String id, MessagesCompanion changes) =>
      (_messageUpdate(id)
            ..where((m) => m.state.equalsValue(AnswerState.inProgress)))
          .write(changes);

  /// One row per message and document; a message without document has one row.
  JoinedSelectStatement<HasResultSet, dynamic> _messagesOf(
    String conversationId,
  ) =>
      _db.select(_db.messages).join([
          leftOuterJoin(
            _db.messageDocuments,
            _db.messageDocuments.messageId.equalsExp(_db.messages.id),
          ),
        ])
        ..where(_db.messages.conversationId.equals(conversationId))
        ..orderBy([
          OrderingTerm.asc(_db.messages.position),
          OrderingTerm.asc(_db.messageDocuments.position),
        ]);

  List<ChatMessage> _toMessages(List<TypedResult> rows) {
    final messages = <String, MessageRow>{};
    final documents = <String, List<UsedDocument>>{};
    for (final row in rows) {
      final message = row.readTable(_db.messages);
      messages[message.id] ??= message;
      final document = row.readTableOrNull(_db.messageDocuments);
      if (document == null) continue;
      documents
          .putIfAbsent(message.id, () => [])
          .add(
            UsedDocument(courseId: document.courseId, title: document.title),
          );
    }
    return [
      for (final row in messages.values)
        ChatMessage(
          id: row.id,
          conversationId: row.conversationId,
          role: row.role,
          text: row.content,
          createdAt: row.createdAt,
          photos: row.photos,
          photoCount: row.photoCount,
          state: row.state,
          error: row.errorKind == null
              ? null
              : AiException(row.errorKind!, row.errorDetail),
          documents: documents[row.id] ?? const [],
          usage: row.usage,
          summary: row.summary,
        ),
    ];
  }

  static Conversation _toConversation(ConversationRow row) => Conversation(
    id: row.id,
    title: row.title,
    createdAt: row.createdAt,
    lastMessageAt: row.lastMessageAt,
    card: row.cardFront == null
        ? null
        : AttachedCard(
            cardId: row.cardId,
            context: row.cardContext ?? '',
            front: row.cardFront!,
            back: row.cardBack ?? '',
            courseId: row.courseId,
            courseTitle: row.courseTitle ?? '',
          ),
    usage: row.usage,
  );
}

/// The text of an answer in progress.
class _ArrivingText {
  _ArrivingText(this.conversationId);

  final String conversationId;
  final text = StringBuffer();

  /// False if [text] has pieces that are not in the database.
  bool isSaved = true;

  /// The next writing, and the one under way: one of them at most.
  Timer? timer;
  Future<void>? saving;

  /// The last writing is made by endAnswer.
  bool isEnding = false;
}
