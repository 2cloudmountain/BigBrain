import 'dart:convert';

import '../../../domain/models/ai_exception.dart';
import '../../../domain/models/ai_usage.dart';
import '../../../domain/models/band_color.dart';
import '../../../domain/models/card_flag.dart';
import '../../../domain/models/card_phase.dart';
import '../../../domain/models/card_type.dart';
import '../../../domain/models/chat_message.dart';
import '../../../domain/models/document_kind.dart';
import '../../../domain/models/review_grade.dart';
import '../../../domain/text/uuid.dart';
import '../database/app_database.dart';

/// The content of a backup: every row the user would miss.
///
/// The generations are not in it: they are working data, tied to photos that
/// stay on the phone. Neither is the API key, which must never leave it. The
/// conversations have neither their photos, only their number, nor the history
/// in the format of the AI provider: a new one starts from the messages.
class Backup {
  const Backup({
    required this.exportedAt,
    required this.subjects,
    required this.courses,
    required this.cards,
    required this.reviews,
    this.conversations = const [],
    this.messages = const [],
    this.messageDocuments = const [],
  });

  /// In UTC.
  final DateTime exportedAt;

  final List<SubjectRow> subjects;
  final List<CourseRow> courses;
  final List<CardRow> cards;
  final List<ReviewRow> reviews;
  final List<ConversationRow> conversations;
  final List<MessageRow> messages;
  final List<MessageDocumentRow> messageDocuments;
}

enum BackupProblem {
  /// Another kind of file, or a file cut in the middle.
  unreadable,

  /// Made by a more recent version of the app.
  tooRecent,

  /// A backup, but it would fill the memory of the phone.
  tooLarge,

  /// A backup, but with missing or contradictory data.
  damaged,
}

class BackupException implements Exception {
  const BackupException(this.problem, [this.detail]);

  final BackupProblem problem;

  /// Where the problem is. Never quotes the content of the file.
  final String? detail;

  @override
  String toString() =>
      'BackupException(${problem.name}${detail == null ? '' : ', $detail'})';
}

/// Version of the file format, independent from the version of the database.
/// To increase when an older app could no longer read the file; [decodeBackup]
/// must then still read the older formats.
///
/// - 1: cards scheduled with SM-2.
/// - 2: cards scheduled with FSRS (their old SM-2 values are kept).
/// - 3: subjects arranged as a tree of folders.
/// - 4: cards of the type "method". Same structure, but an older app would call
///   the file damaged instead of too recent.
/// - 5: kind of each course, and conversations with the AI.
const backupFormat = 5;

const _appName = 'big_brain';

/// The first bytes of every file made by [encodeBackup], in all formats.
final backupStart = utf8.encode('{"app":"$_appName",');

/// Writes [backup] as JSON. The keys are written by hand, not generated from
/// the tables: renaming a column must not make the old files unreadable.
List<int> encodeBackup(Backup backup) => utf8.encode(
  jsonEncode({
    // First: see backupStart.
    'app': _appName,
    'format': backupFormat,
    'exportedAt': backup.exportedAt.toUtc().toIso8601String(),
    'subjects': [
      for (final s in backup.subjects)
        {
          'id': s.id,
          'name': s.name,
          'parentId': s.parentId,
          'bandColor': s.bandColor?.name,
        },
    ],
    'courses': [
      for (final c in backup.courses)
        {
          'id': c.id,
          'subjectId': c.subjectId,
          'title': c.title,
          'content': c.content,
          'kind': c.kind.name,
          'createdAt': c.createdAt.toUtc().toIso8601String(),
        },
    ],
    'cards': [
      for (final c in backup.cards)
        {
          'id': c.id,
          'courseId': c.courseId,
          'type': c.type.name,
          'context': c.context,
          'front': c.front,
          'back': c.back,
          'flag': c.flag.name,
          'suspended': c.suspended,
          'repetitions': c.repetitions,
          'intervalDays': c.intervalDays,
          'easeFactor': c.easeFactor,
          'dueAt': c.dueAt.toUtc().toIso8601String(),
          'phase': c.phase.name,
          'step': c.step,
          'scheduledDays': c.scheduledDays,
          'stability': c.stability,
          'difficulty': c.difficulty,
          'lastReviewedAt': c.lastReviewedAt?.toUtc().toIso8601String(),
        },
    ],
    'reviews': [
      for (final r in backup.reviews)
        {
          'id': r.id,
          'cardId': r.cardId,
          'reviewedAt': r.reviewedAt.toUtc().toIso8601String(),
          'grade': r.grade,
          'intervalBeforeDays': r.intervalBeforeDays,
          'intervalAfterDays': r.intervalAfterDays,
          'phaseBefore': r.phaseBefore?.name,
        },
    ],
    'conversations': [
      for (final c in backup.conversations)
        {
          'id': c.id,
          'title': c.title,
          'titleAnswerId': c.titleAnswerId,
          'createdAt': c.createdAt.toUtc().toIso8601String(),
          'lastMessageAt': c.lastMessageAt.toUtc().toIso8601String(),
          'card': c.cardFront == null
              ? null
              : {
                  'cardId': c.cardId,
                  'context': c.cardContext ?? '',
                  'front': c.cardFront,
                  'back': c.cardBack ?? '',
                  'courseId': c.courseId,
                  'courseTitle': c.courseTitle ?? '',
                },
          'usage': _encodeUsage(c.usage),
        },
    ],
    'messages': _encodeMessages(backup),
  }),
);

List<Object> _encodeMessages(Backup backup) {
  final documents = <String, List<MessageDocumentRow>>{};
  for (final document in backup.messageDocuments) {
    documents.putIfAbsent(document.messageId, () => []).add(document);
  }
  return [
    for (final m in backup.messages)
      {
        'id': m.id,
        'conversationId': m.conversationId,
        'position': m.position,
        'role': m.role.name,
        'content': m.content,
        'photoCount': m.photoCount,
        'createdAt': m.createdAt.toUtc().toIso8601String(),
        'state': m.state.name,
        'errorKind': m.errorKind?.name,
        'usage': _encodeUsage(m.usage),
        'summary': m.summary,
        'documents': [
          for (final d in [
            ...?documents[m.id],
          ]..sort((a, b) => a.position.compareTo(b.position)))
            {'courseId': d.courseId, 'title': d.title},
        ],
      },
  ];
}

List<Object> _encodeUsage(List<AiUsage> usage) => [
  for (final u in usage)
    {
      'model': u.model,
      'inputTokens': u.inputTokens,
      'outputTokens': u.outputTokens,
      'cacheWriteTokens': u.cacheWriteTokens,
      'cacheReadTokens': u.cacheReadTokens,
      if (u.isEstimated) 'isEstimated': true,
    },
];

/// Reads a file made by [encodeBackup] and checks everything in it, so that
/// nothing can go wrong once the current data has been deleted.
/// Throws a BackupException if anything is wrong.
Backup decodeBackup(List<int> bytes) {
  final Object? json;
  try {
    json = jsonDecode(utf8.decode(bytes));
  } on FormatException {
    throw const BackupException(BackupProblem.unreadable);
  }
  if (json is! Map<String, Object?> || json['app'] != _appName) {
    throw const BackupException(BackupProblem.unreadable);
  }
  final format = json['format'];
  if (format is! int || format < 1) throw _damaged('format');
  if (format > backupFormat) {
    throw const BackupException(BackupProblem.tooRecent);
  }
  // As in the migration of the database: the cards of an old file become new
  // cards, and keep their content, their history and their SM-2 values.
  final hasFsrs = format >= 2;
  // The subjects of an older file have no parent: they are all at the root.
  final hasFolders = format >= 3;
  // An older file does not say what its courses are: ordinary courses.
  final hasKindsAndChats = format >= 5;

  final subjects = _readList(json, 'subjects', (s) {
    final name = s.text('name');
    if (name.trim().isEmpty) throw _damaged('empty subject name');
    final parentId = hasFolders ? s.idOrNull('parentId') : null;
    return SubjectRow(
      id: s.id('id'),
      name: name,
      parentId: parentId,
      // Absent from the files made before the colors were saved, in the same
      // format: older apps ignore it. Only a main folder has one.
      bandColor: parentId == null && s.value<String?>('bandColor') != null
          ? s.oneOf('bandColor', BandColor.values)
          : null,
    );
  });
  final courses = _readList(
    json,
    'courses',
    (c) => CourseRow(
      id: c.id('id'),
      subjectId: c.id('subjectId'),
      title: c.text('title'),
      content: c.text('content'),
      kind: hasKindsAndChats
          ? c.oneOf('kind', DocumentKind.values)
          : DocumentKind.course,
      createdAt: c.date('createdAt'),
    ),
  );
  final cards = _readList(json, 'cards', (c) {
    final phase = hasFsrs
        ? c.oneOf('phase', CardPhase.values)
        : CardPhase.newCard;
    final isNew = phase == CardPhase.newCard;
    return CardRow(
      id: c.id('id'),
      courseId: c.id('courseId'),
      type: c.oneOf('type', CardType.values),
      context: c.text('context'),
      front: c.text('front'),
      back: c.text('back'),
      flag: c.oneOf('flag', CardFlag.values),
      suspended: c.value<bool>('suspended'),
      repetitions: c.count('repetitions'),
      intervalDays: c.count('intervalDays'),
      easeFactor: c.factor('easeFactor'),
      dueAt: c.date('dueAt'),
      phase: phase,
      step: isNew ? 0 : c.count('step'),
      scheduledDays: isNew ? 0 : c.count('scheduledDays'),
      stability: isNew ? null : c.factor('stability'),
      difficulty: isNew ? null : c.difficulty('difficulty'),
      lastReviewedAt: isNew ? null : c.date('lastReviewedAt'),
    );
  });
  final reviews = _readList(json, 'reviews', (r) {
    final grade = r.value<int>('grade');
    if (!ReviewGrade.values.any((g) => g.quality == grade)) {
      throw _damaged('grade');
    }
    return ReviewRow(
      id: r.id('id'),
      cardId: r.id('cardId'),
      reviewedAt: r.date('reviewedAt'),
      grade: grade,
      intervalBeforeDays: r.count('intervalBeforeDays'),
      intervalAfterDays: r.count('intervalAfterDays'),
      // null for a review made with SM-2.
      phaseBefore: hasFsrs && r.value<String?>('phaseBefore') != null
          ? r.oneOf('phaseBefore', CardPhase.values)
          : null,
    );
  });

  final conversations = hasKindsAndChats
      ? _readList(json, 'conversations', _readConversation)
      : const <ConversationRow>[];
  final messageDocuments = <MessageDocumentRow>[];
  final messages = hasKindsAndChats
      ? _readList(json, 'messages', (m) => _readMessage(m, messageDocuments))
      : const <MessageRow>[];

  // As in SubjectRepository: only inside the same folder, without capitals.
  _checkUnique(
    'subject names',
    subjects.map((s) => (s.parentId, s.name.toLowerCase())),
  );
  final subjectIds = _checkUnique('subject ids', subjects.map((s) => s.id));
  final courseIds = _checkUnique('course ids', courses.map((c) => c.id));
  final cardIds = _checkUnique('card ids', cards.map((c) => c.id));
  _checkUnique('review ids', reviews.map((r) => r.id));
  _checkParents(
    'subjects',
    subjects.map((s) => s.parentId).nonNulls,
    subjectIds,
  );
  parentsFirst(subjects);
  _checkParents('courses', courses.map((c) => c.subjectId), subjectIds);
  _checkParents('cards', cards.map((c) => c.courseId), courseIds);
  _checkParents('reviews', reviews.map((r) => r.cardId), cardIds);
  final conversationIds = _checkUnique(
    'conversation ids',
    conversations.map((c) => c.id),
  );
  _checkUnique('message ids', messages.map((m) => m.id));
  _checkUnique(
    'message positions',
    messages.map((m) => (m.conversationId, m.position)),
  );
  _checkParents(
    'messages',
    messages.map((m) => m.conversationId),
    conversationIds,
  );
  // A deleted card or document has no id any more: the others must exist.
  _checkParents(
    'attached cards',
    conversations.map((c) => c.cardId).nonNulls,
    cardIds,
  );
  _checkParents(
    'attached courses',
    conversations.map((c) => c.courseId).nonNulls,
    courseIds,
  );
  _checkParents(
    'documents',
    messageDocuments.map((d) => d.courseId).nonNulls,
    courseIds,
  );

  return Backup(
    exportedAt: _Fields(json, 'file').date('exportedAt'),
    subjects: subjects,
    courses: courses,
    cards: cards,
    reviews: reviews,
    conversations: conversations,
    messages: messages,
    messageDocuments: messageDocuments,
  );
}

ConversationRow _readConversation(_Fields c) {
  final card = c.object('card');
  return ConversationRow(
    id: c.uuid('id'),
    title: c.value<String?>('title'),
    // Missing from the files made before version 12 of the database.
    titleAnswerId: c.value<String?>('titleAnswerId'),
    createdAt: c.date('createdAt'),
    lastMessageAt: c.date('lastMessageAt'),
    cardId: card?.idOrNull('cardId'),
    cardContext: card?.text('context'),
    cardFront: card?.text('front'),
    cardBack: card?.text('back'),
    courseId: card?.idOrNull('courseId'),
    courseTitle: card?.text('courseTitle'),
    usage: c.list('usage', _readUsage),
  );
}

/// Adds the documents of the message to [documents].
MessageRow _readMessage(_Fields m, List<MessageDocumentRow> documents) {
  final id = m.uuid('id');
  final state = m.oneOf('state', AnswerState.values);
  final used = m.list(
    'documents',
    (d) => (courseId: d.idOrNull('courseId'), title: d.text('title')),
  );
  for (final (position, (:courseId, :title)) in used.indexed) {
    documents.add(
      MessageDocumentRow(
        messageId: id,
        position: position,
        courseId: courseId,
        title: title,
      ),
    );
  }
  return MessageRow(
    id: id,
    conversationId: m.uuid('conversationId'),
    position: m.count('position'),
    role: m.oneOf('role', ChatRole.values),
    content: m.text('content'),
    photos: const [],
    photoCount: m.count('photoCount'),
    createdAt: m.date('createdAt'),
    // Saved while it was arriving: nothing will ever continue it.
    state: state == AnswerState.inProgress ? AnswerState.interrupted : state,
    errorKind: state == AnswerState.failed
        ? m.oneOf('errorKind', AiErrorKind.values)
        : null,
    usage: m.list('usage', _readUsage),
    summary: m.value<String?>('summary'),
  );
}

AiUsage _readUsage(_Fields u) => AiUsage(
  model: u.text('model'),
  inputTokens: u.count('inputTokens'),
  outputTokens: u.count('outputTokens'),
  cacheWriteTokens: u.count('cacheWriteTokens'),
  cacheReadTokens: u.count('cacheReadTokens'),
  // Absent when the count is exact.
  isEstimated: u.value<bool?>('isEstimated') ?? false,
);

/// Sorts [subjects] so that each folder comes after its parent: the database
/// refuses a folder whose parent is not there yet.
///
/// Throws a BackupException if some of them are not linked to the root, for
/// example two folders that contain each other.
List<SubjectRow> parentsFirst(List<SubjectRow> subjects) {
  final children = <int?, List<SubjectRow>>{};
  for (final subject in subjects) {
    children.putIfAbsent(subject.parentId, () => []).add(subject);
  }
  // Starts with the roots. The list grows during the loop: each folder adds
  // its children at the end.
  final sorted = [...?children[null]];
  for (var i = 0; i < sorted.length; i++) {
    sorted.addAll(children[sorted[i].id] ?? const []);
  }
  if (sorted.length != subjects.length) {
    throw _damaged('subjects not linked to the root');
  }
  return sorted;
}

BackupException _damaged(String detail) =>
    BackupException(BackupProblem.damaged, detail);

List<T> _readList<T>(
  Map<String, Object?> json,
  String key,
  T Function(_Fields fields) read,
) {
  final list = json[key];
  if (list is! List) throw _damaged(key);
  return [
    for (final item in list)
      if (item is Map<String, Object?>)
        read(_Fields(item, key))
      else
        throw _damaged(key),
  ];
}

Set<T> _checkUnique<T>(String what, Iterable<T> values) {
  final seen = <T>{};
  for (final value in values) {
    if (!seen.add(value)) throw _damaged('duplicate $what');
  }
  return seen;
}

void _checkParents(String what, Iterable<Object> used, Set<Object> existing) {
  if (!existing.containsAll(used)) throw _damaged('$what without a parent');
}

/// The fields of one JSON object, each read with its type checked.
class _Fields {
  const _Fields(this._json, this._where);

  final Map<String, Object?> _json;
  final String _where;

  T value<T>(String key) {
    final value = _json[key];
    if (value is! T) throw _damaged('$_where.$key');
    return value;
  }

  String text(String key) => value<String>(key);

  /// null if the value is null.
  _Fields? object(String key) {
    final object = value<Map<String, Object?>?>(key);
    return object == null ? null : _Fields(object, '$_where.$key');
  }

  List<T> list<T>(String key, T Function(_Fields fields) read) =>
      _readList(_json, key, read);

  String uuid(String key) {
    final id = text(key);
    if (!isUuid(id)) throw _damaged('$_where.$key');
    return id;
  }

  int? idOrNull(String key) => value<int?>(key) == null ? null : id(key);

  /// SQLite numbers each new row after the largest id ever used. Without room
  /// after it, nothing could be added any more, even after another import.
  int id(String key) {
    final number = _atLeast(1, key);
    if (number > 1 << 53) throw _damaged('$_where.$key');
    return number;
  }

  int count(String key) => _atLeast(0, key);

  int _atLeast(int minimum, String key) {
    final number = value<int>(key);
    if (number < minimum) throw _damaged('$_where.$key');
    return number;
  }

  double factor(String key) {
    final number = value<num>(key).toDouble();
    // 1e999 is valid JSON, and read as infinity.
    if (!number.isFinite || number <= 0) throw _damaged('$_where.$key');
    return number;
  }

  /// FSRS only works with a difficulty from 1 to 10.
  double difficulty(String key) {
    final number = factor(key);
    if (number < 1 || number > 10) throw _damaged('$_where.$key');
    return number;
  }

  DateTime date(String key) {
    final date = DateTime.tryParse(text(key));
    if (date == null || !date.isUtc) throw _damaged('$_where.$key');
    // SQLite cannot compare the other years: the card would never be due.
    if (date.year < 0 || date.year > 9999) throw _damaged('$_where.$key');
    return date;
  }

  T oneOf<T extends Enum>(String key, List<T> values) =>
      values.asNameMap()[text(key)] ?? (throw _damaged('$_where.$key'));
}
