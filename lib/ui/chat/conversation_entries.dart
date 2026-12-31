import 'package:flutter/foundation.dart';

import '../../domain/models/ai_exception.dart';
import '../../domain/models/ai_usage.dart';
import '../../domain/models/chat_message.dart';
import '../../domain/models/document_kind.dart';
import '../../domain/use_cases/chat_engine.dart';
import '../core/markdown/arriving_markdown.dart';
import '../core/markdown/markdown_blocks.dart';

/// One item of the list of a conversation: a question, one block of an answer,
/// or what comes after it. Small, so that only what is near the visible part is
/// drawn.
///
/// Two equal entries look the same: the screen then keeps what it has drawn.
@immutable
sealed class ChatEntry {
  const ChatEntry(this.messageId);

  final String messageId;

  /// Unique in a conversation, and stable while an answer grows.
  String get key;

  /// What is shown, compared by ==.
  Object? get _content;

  @override
  bool operator ==(Object other) =>
      other is ChatEntry && key == other.key && _content == other._content;

  @override
  int get hashCode => Object.hash(key, _content);
}

class QuestionEntry extends ChatEntry {
  const QuestionEntry(
    super.messageId,
    this.text, {
    this.photos = const [],
    this.lostPhotos = 0,
    this.attachedCourse,
  });

  final String text;

  /// Their paths.
  final List<String> photos;

  /// How many photos are no longer on the phone.
  final int lostPhotos;

  /// The title of the course joined with a card, for the first question of a
  /// conversation started from this card.
  final String? attachedCourse;

  @override
  String get key => '$messageId/question';
  @override
  Object? get _content => (text, photos.join('|'), lostPhotos, attachedCourse);
}

/// One Markdown block of an answer (see splitMarkdownBlocks).
class AnswerBlockEntry extends ChatEntry {
  const AnswerBlockEntry(super.messageId, this.index, this.text);

  final int index;
  final String text;

  @override
  String get key => '$messageId/$index';
  @override
  Object? get _content => text;
}

/// What the AI is doing, at the end of an answer in progress.
class StatusEntry extends ChatEntry {
  const StatusEntry(super.messageId, this.status);

  final ChatStatus status;

  @override
  String get key => '$messageId/status';
  @override
  Object? get _content => status;
}

/// A document under an answer. [courseId] is null if it was deleted.
typedef DocumentLink = ({
  int? courseId,
  String title,
  DocumentKind? kind,
  String? subject,
});

/// "Cours utilisés".
class DocumentsEntry extends ChatEntry {
  const DocumentsEntry(super.messageId, this.documents);

  final List<DocumentLink> documents;

  @override
  String get key => '$messageId/documents';
  @override
  Object? get _content => Object.hashAll(documents);

  @override
  // ignore: hash_and_equals
  bool operator ==(Object other) =>
      other is DocumentsEntry &&
      key == other.key &&
      listEquals(documents, other.documents);
}

/// Why an answer did not end well.
class EndEntry extends ChatEntry {
  const EndEntry(
    super.messageId, {
    required this.state,
    required this.errorKind,
    required this.canRetry,
  });

  final AnswerState state;

  /// Not null if [state] is failed.
  final AiErrorKind? errorKind;

  /// Only for the last answer.
  final bool canRetry;

  @override
  String get key => '$messageId/end';
  @override
  Object? get _content => (state, errorKind, canRetry);
}

/// The AI only knows what is above by its summary.
class SummaryMarkEntry extends ChatEntry {
  const SummaryMarkEntry(super.messageId);

  @override
  String get key => '$messageId/summary';
  @override
  Object? get _content => null;
}

class CostEntry extends ChatEntry {
  const CostEntry(super.messageId, this.text);

  final String text;

  @override
  String get key => '$messageId/cost';
  @override
  Object? get _content => text;
}

/// The list of a conversation, in two parts. See ConversationViewModel.
@immutable
class ConversationEntries {
  ConversationEntries(this.older, this.recent);

  static final empty = ConversationEntries(const [], const []);

  /// Long before the end, the oldest first.
  final List<ChatEntry> older;

  /// The end of the conversation.
  final List<ChatEntry> recent;

  /// To find an entry of [recent] again after it moved.
  late final recentIndexes = {
    for (final (index, entry) in recent.indexed) entry.key: index,
  };
}

/// Makes the entries of the messages, and keeps those that did not change.
class ConversationEntriesBuilder {
  ConversationEntriesBuilder({required this._costText});

  /// null to show no cost.
  final String? Function(Iterable<AiUsage> usage)? _costText;

  var _cache = <String, ({Object inputs, List<ChatEntry> entries})>{};
  var _olderCount = 0;

  /// The key of the first entry of the recent part.
  String? _boundary;

  /// Entries in the recent part when a conversation is opened: more than a
  /// screen, and fast to draw.
  static const recentCount = 24;

  /// How many times a text was cut into blocks. For the tests.
  int splitCount = 0;

  /// [status]: null if no answer is in progress. [resolve] finds a document of
  /// an answer in the library; [libraryVersion] changes when the library does.
  /// [attachedCourse]: see [QuestionEntry].
  ConversationEntries build(
    List<ChatMessage> messages, {
    required ChatStatus? status,
    required DocumentLink Function(UsedDocument document) resolve,
    required int libraryVersion,
    String? attachedCourse,
  }) {
    final cache = <String, ({Object inputs, List<ChatEntry> entries})>{};
    final all = <ChatEntry>[];
    final summaryEnd = messages.lastIndexWhere((m) => m.summary != null);
    for (final (index, message) in messages.indexed) {
      final isSummaryEnd = index == summaryEnd;
      final attached = index == 0 ? attachedCourse : null;
      final isLast = index == messages.length - 1;
      final known = _cache[message.id];
      final inputs = (
        message.text,
        message.state,
        message.error?.kind,
        message.usage.length,
        message.documents.length,
        message.documents.isEmpty ? 0 : libraryVersion,
        isLast,
        isLast ? status : null,
        isSummaryEnd,
        attached,
      );
      final entries = known != null && known.inputs == inputs
          ? known.entries
          : _keepSame(known?.entries ?? const [], [
              if (message.role == ChatRole.user)
                QuestionEntry(
                  message.id,
                  message.text,
                  photos: message.photos,
                  lostPhotos: message.photoCount - message.photos.length,
                  attachedCourse: attached,
                )
              else
                ..._answerEntries(
                  message,
                  isLast,
                  isLast ? status : null,
                  resolve,
                ),
              if (isSummaryEnd) SummaryMarkEntry(message.id),
            ]);
      cache[message.id] = (inputs: inputs, entries: entries);
      all.addAll(entries);
    }
    final isFirst = _cache.isEmpty;
    _cache = cache;
    // The mark of a summary can appear in the older part: the border between
    // both stays at the same entry.
    final boundary = all.indexWhere((entry) => entry.key == _boundary);
    if (!isFirst && boundary >= 0) _olderCount = boundary;
    // The older part does not change afterwards, or the text would move. Only a
    // new attempt can shorten the conversation: the answer starts again.
    if (isFirst || all.length - _olderCount < recentCount ~/ 2) {
      final count = all.length - recentCount;
      if (isFirst || count < _olderCount) _olderCount = count < 0 ? 0 : count;
    }
    _boundary = all.elementAtOrNull(_olderCount)?.key;
    return ConversationEntries(
      all.sublist(0, _olderCount),
      all.sublist(_olderCount),
    );
  }

  List<ChatEntry> _answerEntries(
    ChatMessage message,
    bool isLast,
    ChatStatus? status,
    DocumentLink Function(UsedDocument document) resolve,
  ) {
    final id = message.id;
    final isComplete = message.state == AnswerState.complete;
    final isArriving =
        message.state == AnswerState.inProgress && status != null;
    if (message.text.isNotEmpty) splitCount++;
    final blocks = message.text.isEmpty
        ? const <String>[]
        : splitMarkdownBlocks(
            isComplete ? message.text : arrivingMarkdown(message.text),
          );
    final cost = _costText?.call(message.usage);
    return [
      for (final (index, block) in blocks.indexed)
        AnswerBlockEntry(id, index, block),
      if (isArriving)
        StatusEntry(id, status)
      else ...[
        if (message.documents.isNotEmpty)
          DocumentsEntry(id, [...message.documents.map(resolve)]),
        if (!isComplete)
          EndEntry(
            id,
            // In progress without the AI: its end could not be saved.
            state: message.state == AnswerState.inProgress
                ? AnswerState.interrupted
                : message.state,
            errorKind: message.error?.kind,
            canRetry: isLast && status == null,
          ),
        if (cost != null) CostEntry(id, cost),
      ],
    ];
  }

  /// [entries], with the objects of [old] where nothing changed.
  static List<ChatEntry> _keepSame(
    List<ChatEntry> old,
    List<ChatEntry> entries,
  ) {
    final known = {for (final entry in old) entry.key: entry};
    return [
      for (final entry in entries)
        if (known[entry.key] case final same? when same == entry)
          same
        else
          entry,
    ];
  }
}
