import 'dart:async';
import 'dart:io';
import 'dart:math';

import '../../data/repositories/chat_repository.dart';
import '../../data/services/ai/chat_service.dart';
import '../generation/ai_prompts.dart';
import '../generation/chat_turns.dart';
import '../models/ai_exception.dart';
import '../models/ai_request.dart';
import '../models/ai_usage.dart';
import '../models/chat_exchange.dart';
import '../models/chat_history_entry.dart';
import '../models/chat_message.dart';
import '../models/conversation.dart';
import 'library_tools.dart';

/// What the AI is doing for an answer in progress. Only for the screen: it is
/// not saved.
sealed class ChatStatus {
  const ChatStatus();
}

/// Waiting for the AI: it thinks, or the request is on its way.
class ChatThinking extends ChatStatus {
  const ChatThinking();
}

class ChatSearching extends ChatStatus {
  const ChatSearching(this.words);

  final String words;
}

class ChatReading extends ChatStatus {
  const ChatReading(this.title);

  /// Of the document.
  final String title;
}

/// The text is arriving.
class ChatWriting extends ChatStatus {
  const ChatWriting();
}

/// Thrown when a question is asked before the end of the previous answer.
class AnswerInProgressException implements Exception {
  const AnswerInProgressException();
}

/// Gets the answers of the chat: sends the questions to the AI, runs the tools
/// it asks for, and saves everything in ChatRepository as it arrives.
///
/// An answer continues when its screen is closed. The screens follow its text
/// with ChatRepository.watchMessages, and what the AI does with [watchStatus].
class ChatEngine {
  ChatEngine({
    required this._chats,
    required this._tools,
    required this._chooseService,
    required this._loadPrompt,
  });

  final ChatRepository _chats;
  final LibraryTools _tools;

  /// AiRepository.getChatService in the app.
  final Future<ChatService> Function() _chooseService;

  /// Reads a file of assets/ (rootBundle.loadString in the app).
  final Future<String> Function(String path) _loadPrompt;

  /// After that many rounds of tools for one question, the AI must answer.
  static const maxToolRounds = 6;

  /// In one round. More would fill the memory of the AI at once.
  static const maxCallsPerRound = 6;

  /// The answers in progress, by conversation.
  final _jobs = <String, _Job>{};

  /// The conversations whose status changed.
  final _changes = StreamController<String>.broadcast(sync: true);

  /// Saves a question and starts its answer, without waiting for it. See
  /// ChatRepository.addQuestion for the parameters and the errors; a FileSystem
  /// or database error means that nothing was saved or sent.
  ///
  /// Throws an [AnswerInProgressException] if the conversation is answering.
  Future<NewQuestion> ask(
    String text, {
    String? conversationId,
    AttachedCard? card,
    List<AiFile> photos = const [],
  }) async {
    if (text.trim().isEmpty && photos.isEmpty) {
      throw ArgumentError('Nothing to ask.');
    }
    final job = _Job();
    if (conversationId != null) _reserve(conversationId, job);
    final NewQuestion ids;
    try {
      ids = await _chats.addQuestion(
        text,
        conversationId: conversationId,
        card: card,
        photos: photos,
      );
    } catch (_) {
      if (conversationId != null) _release(conversationId, job);
      rethrow;
    }
    if (conversationId == null) _reserve(ids.conversationId, job);
    _start(job, ids.conversationId, ids.answerId);
    return ids;
  }

  /// Asks again for the last answer of a conversation, from its start: a paid
  /// call, so only when the user wants it.
  ///
  /// Returns false, and does nothing, if this answer is complete, in progress,
  /// not the last one, or deleted.
  Future<bool> retry(String conversationId, String answerId) async {
    if (_jobs.containsKey(conversationId)) return false;
    final job = _Job();
    _reserve(conversationId, job);
    var isRestarted = false;
    try {
      // Older answers cannot change: what follows them depends on them.
      final last = (await _chats.getMessages(conversationId)).lastOrNull;
      if (last == null || last.id != answerId) return false;
      if (last.state == AnswerState.inProgress) {
        // Its end could not be saved (phone full).
        await _chats.endAnswer(answerId, AnswerState.interrupted);
      }
      isRestarted = await _chats.restartAnswer(answerId);
    } finally {
      if (!isRestarted) _release(conversationId, job);
    }
    if (isRestarted) _start(job, conversationId, answerId);
    return isRestarted;
  }

  /// Stops the answer in progress. The text already received is kept. Does
  /// nothing if there is none.
  void stop(String conversationId) => _jobs[conversationId]?.stop();

  /// null if no answer is in progress.
  ChatStatus? statusOf(String conversationId) => _jobs[conversationId]?.status;

  /// The current status, then each change.
  Stream<ChatStatus?> watchStatus(String conversationId) =>
      Stream.multi((listener) {
        listener.add(statusOf(conversationId));
        final changes = _changes.stream
            .where((id) => id == conversationId)
            .listen((_) => listener.add(statusOf(conversationId)));
        listener.onCancel = changes.cancel;
      });

  /// Completes when no answer is in progress in this conversation.
  Future<void> whenIdle(String conversationId) async =>
      _jobs[conversationId]?.finished.future;

  /// How many tokens the AI had in front of it at the end of its last call: the
  /// size of the conversation. 0 before the first answer.
  static int contextTokens(List<ChatMessage> messages) =>
      messages
          .where((message) => message.usage.isNotEmpty)
          .lastOrNull
          ?.usage
          .last
          .contextTokens ??
      0;

  void _reserve(String conversationId, _Job job) {
    if (_jobs.containsKey(conversationId)) {
      throw const AnswerInProgressException();
    }
    _jobs[conversationId] = job;
    _changes.add(conversationId);
  }

  void _release(String conversationId, _Job job) {
    _jobs.remove(conversationId);
    _changes.add(conversationId);
    job.finished.complete();
  }

  void _start(_Job job, String conversationId, String answerId) {
    job
      ..conversationId = conversationId
      ..answerId = answerId;
    unawaited(_run(job).whenComplete(() => _release(conversationId, job)));
  }

  void _setStatus(_Job job, ChatStatus status) {
    // Hundreds of pieces of text arrive: one change is enough.
    if (job.status is ChatWriting && status is ChatWriting) return;
    job.status = status;
    _changes.add(job.conversationId);
  }

  /// From the question to the saved end of the answer. Never throws.
  Future<void> _run(_Job job) async {
    // Nobody waits for the answer of a deleted conversation.
    final deletion = _chats.watchConversation(job.conversationId).listen((
      conversation,
    ) {
      if (conversation == null) job.stop();
    }, onError: (_) {});
    AnswerState state;
    AiException? error;
    try {
      await _answer(job);
      state = AnswerState.complete;
    } on _StoppedException {
      state = AnswerState.stopped;
    } on AiException catch (e) {
      final isCut = e.kind == AiErrorKind.network && job.hasStarted;
      state = isCut ? AnswerState.interrupted : AnswerState.failed;
      if (!isCut) error = e;
    } on Exception catch (e) {
      // The database: phone full. The type only: a message could quote the
      // conversation.
      state = AnswerState.failed;
      error = AiException(AiErrorKind.notSaved, '${e.runtimeType}');
    } catch (e) {
      state = AnswerState.failed;
      error = AiException(AiErrorKind.unexpected, '${e.runtimeType}');
    }
    await deletion.cancel();

    // The AI may have refused something in the history (a photo, its length).
    // The next question starts a new one, or it would be refused too.
    if (const {
      AiErrorKind.tooLarge,
      AiErrorKind.unexpected,
      AiErrorKind.missingFiles,
    }.contains(error?.kind)) {
      await _try(() => _chats.clearHistory(job.conversationId));
    }
    Future<void> end() => _chats.endAnswer(
      job.answerId,
      state,
      error: error,
      // Required by the documentation of Claude: what was written before a
      // refusal must not be shown as an answer.
      keepText: error?.kind != AiErrorKind.refused,
    );
    // If it fails twice, the next launch marks the answer as interrupted, and
    // retry() works before that.
    if (!await _try(end)) await _try(end);
  }

  static Future<bool> _try(Future<void> Function() action) async {
    try {
      await action();
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> _answer(_Job job) async {
    final service = await _chooseService();
    final instructions = await buildChatPrompt(_loadPrompt);
    job.throwIfStopped();
    var history = await _prepare(job, service);
    var isNewHistory = false;

    for (var round = 0; ; round++) {
      job.throwIfStopped();
      _setStatus(job, const ChatThinking());
      final ChatCallEnded end;
      try {
        end = await _call(
          job,
          service,
          instructions,
          history,
          canUseTools: round < maxToolRounds,
        );
      } on UnusableHistoryException catch (error) {
        // Refused before any answer, so not billed: one new attempt, with a
        // history made again from the messages.
        if (round > 0 || isNewHistory) throw error.cause;
        isNewHistory = true;
        history = await _prepare(job, service, isForcedNew: true);
        round--;
        continue;
      }
      switch (end.reason) {
        case ChatEndReason.answered:
          if (!job.hasTextInCall) {
            throw const AiException(AiErrorKind.unexpected, 'empty answer');
          }
          await _save(job, history: [end.answer!]);
          return;
        case ChatEndReason.refused:
          throw const AiException(AiErrorKind.refused);
        case ChatEndReason.truncated:
          throw const AiException(AiErrorKind.truncated);
        case ChatEndReason.contextFull:
          throw const AiException(AiErrorKind.tooLarge);
        case ChatEndReason.toolCalls:
          final results = await _runTools(
            job,
            end.toolCalls,
            isLast: round == maxToolRounds - 1,
          );
          job.throwIfStopped();
          // Together: a call without its result makes a history invalid.
          final entries = [end.answer!, service.encode(results.content)];
          await _save(job, documents: results.documents, history: entries);
          history = [...history, ...entries];
      }
    }
  }

  Future<({ChatToolResults content, List<UsedDocument> documents})> _runTools(
    _Job job,
    List<ChatToolCall> calls, {
    required bool isLast,
  }) async {
    final results = <ChatToolResult>[];
    final documents = <UsedDocument>[];
    for (final (index, call) in calls.indexed) {
      job.throwIfStopped();
      if (index >= maxCallsPerRound) {
        results.add(
          ChatToolResult(
            callId: call.id,
            text: 'Au plus $maxCallsPerRound appels à la fois : redemande.',
            isError: true,
          ),
        );
        continue;
      }
      final (:result, :document) = await _tools.run(
        call,
        onAction: (action) => _setStatus(job, switch (action) {
          SearchingLibrary(:final words) => ChatSearching(words),
          ReadingDocument(:final title) => ChatReading(title),
        }),
      );
      results.add(result);
      if (document != null) documents.add(document);
    }
    return (
      content: ChatToolResults(results, note: isLast ? lastRoundNote : null),
      documents: documents,
    );
  }

  /// Makes one call, and saves its text and what it used, even if it does not
  /// end well.
  Future<ChatCallEnded> _call(
    _Job job,
    ChatService service,
    String instructions,
    List<ChatHistoryEntry> history, {
    required bool canUseTools,
  }) async {
    final ended = Completer<ChatCallEnded>();
    void fail(Object error, [StackTrace? trace]) {
      if (!ended.isCompleted) ended.completeError(error, trace);
    }

    var usage = const <AiUsage>[];
    var length = 0;
    job.hasTextInCall = false;
    final events = service
        .send(
          ChatRequest(
            instructions: instructions,
            tools: LibraryTools.definitions,
            history: history,
            readPhoto: _chats.readPhoto,
            whenStopped: job.stopped.future,
            isStopped: () => job.isStopped,
            canUseTools: canUseTools,
          ),
        )
        .listen(
          (event) {
            if (ended.isCompleted) return;
            switch (event) {
              case ChatAnswerStarted():
                job.hasStarted = true;
              case ChatTextPiece(:final text):
                _addText(job, text);
                length += text.length;
              case ChatUsageKnown(usage: final known):
                usage = known;
              case ChatCallEnded():
                ended.complete(event);
            }
          },
          onError: fail,
          onDone: () =>
              fail(const AiException(AiErrorKind.network, 'answer cut')),
        );
    unawaited(job.stopped.future.then((_) => fail(const _StoppedException())));

    Object? error;
    StackTrace? trace;
    ChatCallEnded? end;
    try {
      end = await ended.future;
    } catch (e, t) {
      (error, trace) = (e, t);
      // Not awaited: the service may be waiting for the network.
      events.cancel().ignore();
      if (usage.isNotEmpty) {
        // The AI only gives the final count at the end. Better a close
        // expense than almost none: about 3 characters per token in French
        // with formulas. The hidden thinking is not in it.
        final last = usage.last;
        usage = [
          ...usage.take(usage.length - 1),
          last.withEstimatedOutput(max(last.outputTokens, (length / 3).ceil())),
        ];
      }
    }
    // Already spent, so before anything that could fail.
    if (usage.isNotEmpty) await _save(job, usage: usage);
    if (end != null) return end;
    Error.throwWithStackTrace(error!, trace!);
  }

  void _addText(_Job job, String text) {
    if (!job.hasTextInCall) {
      // Empty lines before the text.
      if (text.trim().isEmpty) return;
      // The text of a new call: a new paragraph.
      if (job.hasText) _chats.appendText(job.answerId, '\n\n');
      job.hasTextInCall = job.hasText = true;
    }
    _setStatus(job, const ChatWriting());
    _chats.appendText(job.answerId, text);
  }

  Future<void> _save(
    _Job job, {
    List<AiUsage> usage = const [],
    List<UsedDocument> documents = const [],
    List<ChatHistoryEntry> history = const [],
  }) => _chats.saveCall(
    job.answerId,
    usage: usage,
    documents: documents,
    history: history,
  );

  /// The history to send, with the question at its end. All of it is saved.
  ///
  /// The saved history is continued if it was written by the same model and has
  /// all the messages. Otherwise (other provider, restored backup, refused
  /// history) a new one is made from the readable messages.
  Future<List<ChatHistoryEntry>> _prepare(
    _Job job,
    ChatService service, {
    bool isForcedNew = false,
  }) async {
    final messages = await _chats.getMessages(job.conversationId);
    final end = messages.indexWhere((message) => message.id == job.answerId);
    final conversation = await _chats.getConversation(job.conversationId);
    // Deleted.
    if (end < 1 || conversation == null) throw const _StoppedException();
    final question = messages[end - 1];
    final before = messages.sublist(0, end - 1);

    ChatHistoryEntry entryOf(ChatMessage message, ChatTurn turn) {
      final entry = service.encode(turn);
      return ChatHistoryEntry(
        provider: entry.provider,
        model: entry.model,
        content: entry.content,
        messageId: message.id,
      );
    }

    Future<ChatHistoryEntry> questionEntry(int index) async {
      final message = messages[index];
      final answer = messages.elementAtOrNull(index + 1);
      final wasRefused =
          message.id != question.id &&
          const {
            AiErrorKind.tooLarge,
            AiErrorKind.unexpected,
          }.contains(answer?.error?.kind);
      final card = index == 0 ? conversation.card : null;
      final courseId = card?.courseId;
      return entryOf(
        message,
        questionTurn(
          message,
          previous: index == 0 ? null : messages[index - 1],
          // Its photos may be the reason of the failure.
          photos: wasRefused ? const [] : await _availablePhotos(message),
          attached: card == null
              ? null
              : attachedCardText(
                  card,
                  courseId == null ? null : await _tools.open(courseId),
                ),
        ),
      );
    }

    final history = await _chats.getHistory(job.conversationId);
    final known = {for (final entry in history) ?entry.messageId};
    final isUsable =
        !isForcedNew &&
        history.every(
          (entry) =>
              entry.provider == service.provider &&
              entry.model == service.model,
        ) &&
        before.every(
          (message) =>
              known.contains(message.id) ||
              // Told in the question that follows it.
              (message.role == ChatRole.assistant &&
                  message.state != AnswerState.complete),
        );
    if (isUsable) {
      if (known.contains(question.id)) return history;
      final entry = await questionEntry(end - 1);
      await _chats.saveCall(question.id, history: [entry]);
      return [...history, entry];
    }

    final start = [
      for (final (index, message) in messages.take(end).indexed)
        if (message.role == ChatRole.user)
          await questionEntry(index)
        else if (message.state == AnswerState.complete &&
            message.text.trim().isNotEmpty)
          entryOf(message, ChatTurn(ChatRole.assistant, message.text)),
    ];
    await _chats.clearHistory(job.conversationId, start: start);
    return start;
  }

  Future<List<String>> _availablePhotos(ChatMessage message) async {
    final available = <String>[];
    for (final path in message.photos) {
      try {
        await _chats.readPhoto(path);
        available.add(path);
      } on FileSystemException {
        // The AI is told: see questionTurn.
      }
    }
    return available;
  }
}

/// One answer in progress.
class _Job {
  late final String conversationId;
  late final String answerId;

  ChatStatus status = const ChatThinking();

  final stopped = Completer<void>();
  final finished = Completer<void>();

  bool get isStopped => stopped.isCompleted;

  /// True once the AI has accepted a request.
  bool hasStarted = false;

  bool hasText = false;
  bool hasTextInCall = false;

  void stop() {
    if (!isStopped) stopped.complete();
  }

  void throwIfStopped() {
    if (isStopped) throw const _StoppedException();
  }
}

class _StoppedException implements Exception {
  const _StoppedException();
}
