import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:big_brain/data/repositories/backup_repository.dart';
import 'package:big_brain/data/repositories/card_repository.dart';
import 'package:big_brain/data/repositories/course_repository.dart';
import 'package:big_brain/data/repositories/import_lock.dart';
import 'package:big_brain/data/repositories/note_import_repository.dart';
import 'package:big_brain/data/repositories/subject_repository.dart';
import 'package:big_brain/data/services/backup/backup_codec.dart';
import 'package:big_brain/data/services/database/app_database.dart';
import 'package:big_brain/data/services/database/subject_subtree.dart';
import 'package:big_brain/domain/models/band_color.dart';
import 'package:big_brain/domain/models/card_draft.dart';
import 'package:big_brain/domain/models/card_flag.dart';
import 'package:big_brain/domain/models/card_phase.dart';
import 'package:big_brain/domain/models/card_type.dart';
import 'package:big_brain/domain/models/ai_exception.dart';
import 'package:big_brain/domain/models/ai_usage.dart';
import 'package:big_brain/domain/models/chat_message.dart';
import 'package:big_brain/domain/models/document_kind.dart';
import 'package:big_brain/domain/models/review_grade.dart';
import 'package:big_brain/domain/notes/note_import.dart';
import 'package:big_brain/domain/text/uuid.dart';
import 'package:big_brain/domain/scheduling/fsrs_scheduler.dart';
import 'package:big_brain/domain/scheduling/review_queue.dart';
import 'package:drift/drift.dart' show Value, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../helpers/test_files.dart';

const _roundTripSeed = 20261201;
const _oldFormatsSeed = 20261202;
const _truncatedSeed = 20261203;
const _brokenSeed = 20261204;
const _structureSeed = 20261205;
const _textSeed = 20261206;
const _appDataSeed = 20261207;

typedef Json = Map<String, dynamic>;

/// Pieces of text that a program could damage: quotes, line ends, zero
/// character, accents in one or two parts, emoji, half an emoji.
const _pieces = [
  'a', 'B', ' ', '7', '"', r'\', r'\n', '\n', '\r\n', '\t', '\u0000', //
  'é', 'e\u0301', 'İ', 'ß', 'Œ', '\u00A0', '\u2028', '\uFEFF', '\u200B',
  '🔥', '👩‍🔬', '\uFFFD', r'$\frac{a}{b}$', '{', '}', '[', ']', ':', ',',
];
const _halfEmojis = ['\uD83D', '\uDD25'];

String _randomText(Random rng, {int max = 8, bool halfEmojis = true}) {
  final pieces = [..._pieces, if (halfEmojis) ..._halfEmojis];
  return [
    for (var i = rng.nextInt(max + 1); i > 0; i--)
      pieces[rng.nextInt(pieces.length)],
  ].join();
}

T _oneOf<T>(Random rng, List<T> values) => values[rng.nextInt(values.length)];

DateTime _randomDate(Random rng) => switch (rng.nextInt(12)) {
  0 => DateTime.utc(1),
  1 => DateTime.utc(9999, 12, 31, 23, 59, 59, 999, 999),
  _ => DateTime.utc(
    2020 + rng.nextInt(120),
    1 + rng.nextInt(12),
    1 + rng.nextInt(31),
    rng.nextInt(24),
    rng.nextInt(60),
    rng.nextInt(60),
    rng.nextInt(3) == 0 ? 0 : rng.nextInt(1000),
    rng.nextInt(3) == 0 ? 0 : rng.nextInt(1000),
  ),
};

int _randomCount(Random rng) =>
    rng.nextInt(20) == 0 ? 0x7fffffffffffffff : rng.nextInt(400);

double _randomFactor(Random rng) => switch (rng.nextInt(10)) {
  0 => double.minPositive,
  1 => double.maxFinite,
  2 => 1,
  _ => rng.nextDouble() * 400 + 0.001,
};

/// Different ids, with gaps, in any order.
List<int> _randomIds(Random rng, int count) {
  final ids = <int>{};
  while (ids.length < count) {
    ids.add(
      rng.nextInt(20) == 0
          ? (1 << 40) + rng.nextInt(1000)
          : 1 + rng.nextInt(99),
    );
  }
  return ids.toList();
}

/// A backup that respects every rule, in any order: a folder can come before
/// its parent. [flat]: every subject at the root, as before format 3.
Backup _randomBackup(Random rng, {bool flat = false, bool halfEmojis = true}) {
  final subjects = <SubjectRow>[];
  final names = <(int?, String)>{};
  for (final id in _randomIds(rng, rng.nextInt(8))) {
    final parentId = flat || subjects.isEmpty || rng.nextInt(3) == 0
        ? null
        : _oneOf(rng, subjects).id;
    // The same few names come back, so that some are in several folders.
    var name = rng.nextInt(3) == 0
        ? _oneOf(rng, [
            'Analyse',
            'ANALYSE',
            'Électronique',
            'E\u0301lectronique',
          ])
        : 'n${_randomText(rng, halfEmojis: halfEmojis)}';
    while (!names.add((parentId, name.toLowerCase()))) {
      name += '$id';
    }
    subjects.add(
      SubjectRow(
        id: id,
        name: name,
        parentId: parentId,
        bandColor: parentId == null ? _oneOf(rng, BandColor.values) : null,
      ),
    );
  }
  String text() => _randomText(rng, halfEmojis: halfEmojis);
  final courses = [
    if (subjects.isNotEmpty)
      for (final id in _randomIds(rng, rng.nextInt(6)))
        CourseRow(
          id: id,
          subjectId: _oneOf(rng, subjects).id,
          title: text(),
          content: text(),
          kind: _oneOf(rng, DocumentKind.values),
          createdAt: _randomDate(rng),
        ),
  ];
  final cards = [
    if (courses.isNotEmpty)
      for (final id in _randomIds(rng, rng.nextInt(10)))
        () {
          final phase = _oneOf(rng, CardPhase.values);
          final isNew = phase == CardPhase.newCard;
          return CardRow(
            id: id,
            courseId: _oneOf(rng, courses).id,
            type: _oneOf(rng, CardType.values),
            context: text(),
            front: text(),
            back: text(),
            flag: _oneOf(rng, CardFlag.values),
            suspended: rng.nextInt(4) == 0,
            repetitions: _randomCount(rng),
            intervalDays: _randomCount(rng),
            easeFactor: _randomFactor(rng),
            dueAt: _randomDate(rng),
            phase: phase,
            step: isNew ? 0 : _randomCount(rng),
            scheduledDays: isNew ? 0 : _randomCount(rng),
            stability: isNew ? null : _randomFactor(rng),
            difficulty: isNew ? null : 1 + 9 * rng.nextDouble(),
            lastReviewedAt: isNew ? null : _randomDate(rng),
          );
        }(),
  ];
  final reviews = [
    if (cards.isNotEmpty)
      for (final id in _randomIds(rng, rng.nextInt(12)))
        ReviewRow(
          id: id,
          cardId: _oneOf(rng, cards).id,
          reviewedAt: _randomDate(rng),
          grade: _oneOf(rng, ReviewGrade.values).quality,
          intervalBeforeDays: _randomCount(rng),
          intervalAfterDays: _randomCount(rng),
          phaseBefore: rng.nextInt(4) == 0
              ? null
              : _oneOf(rng, CardPhase.values),
        ),
  ];
  int? courseId() =>
      courses.isEmpty || rng.nextBool() ? null : _oneOf(rng, courses).id;
  List<AiUsage> usage() => [
    for (var i = rng.nextInt(3); i > 0; i--)
      AiUsage(
        // Saved inside JSON, which keeps the half emojis: no strange text.
        model: _oneOf(rng, ['claude-sonnet-5-6', 'é "🔥"', '']),
        inputTokens: _randomCount(rng),
        outputTokens: _randomCount(rng),
        cacheWriteTokens: _randomCount(rng),
        cacheReadTokens: _randomCount(rng),
        isEstimated: rng.nextBool(),
      ),
  ];
  final conversations = [
    for (var i = rng.nextInt(4); i > 0; i--)
      () {
        final hasCard = rng.nextBool();
        return ConversationRow(
          id: newUuid(rng),
          title: rng.nextBool() ? null : text(),
          titleAnswerId: rng.nextBool() ? null : newUuid(rng),
          createdAt: _randomDate(rng),
          lastMessageAt: _randomDate(rng),
          cardId: hasCard && cards.isNotEmpty && rng.nextBool()
              ? _oneOf(rng, cards).id
              : null,
          cardContext: hasCard ? text() : null,
          cardFront: hasCard ? text() : null,
          cardBack: hasCard ? text() : null,
          courseId: hasCard ? courseId() : null,
          courseTitle: hasCard ? text() : null,
          usage: usage(),
        );
      }(),
  ];
  final messages = [
    for (final conversation in conversations)
      for (var position = rng.nextInt(5); position > 0; position--)
        () {
          final state = _oneOf(rng, [
            for (final state in AnswerState.values)
              if (state != AnswerState.inProgress) state,
          ]);
          return MessageRow(
            id: newUuid(rng),
            conversationId: conversation.id,
            position: position,
            role: _oneOf(rng, ChatRole.values),
            content: text(),
            photos: const [],
            photoCount: rng.nextInt(3),
            createdAt: _randomDate(rng),
            state: state,
            errorKind: state == AnswerState.failed
                ? _oneOf(rng, AiErrorKind.values)
                : null,
            usage: usage(),
            summary: rng.nextBool() ? null : text(),
          );
        }(),
  ];
  return Backup(
    conversations: conversations,
    messages: messages,
    messageDocuments: [
      for (final message in messages)
        for (var i = 0, count = rng.nextInt(3); i < count; i++)
          MessageDocumentRow(
            messageId: message.id,
            position: i,
            courseId: courseId(),
            title: text(),
          ),
    ],
    exportedAt: _randomDate(rng),
    subjects: subjects..shuffle(rng),
    courses: courses,
    cards: cards,
    reviews: reviews,
  );
}

Json _jsonOf(Backup backup) =>
    jsonDecode(utf8.decode(encodeBackup(backup))) as Json;

List<int> _bytesOf(Object? json) => utf8.encode(jsonEncode(json));

/// Everything in [backup], in the order of the ids, as read from the database.
List<Object> _rowsOf(Backup backup) {
  // In UTF-8, half an emoji becomes "�", and a mark at the start is ignored.
  String saved(String text) => utf8.decode(utf8.encode(text));
  List<T> byId<T>(Iterable<T> rows, int Function(T row) id) =>
      rows.toList()..sort((a, b) => id(a).compareTo(id(b)));
  return [
    ...byId<SubjectRow>(
      backup.subjects.map((s) => s.copyWith(name: saved(s.name))),
      (s) => s.id,
    ),
    ...byId<CourseRow>(
      backup.courses.map(
        (c) => c.copyWith(title: saved(c.title), content: saved(c.content)),
      ),
      (c) => c.id,
    ),
    ...byId<CardRow>(
      backup.cards.map(
        (c) => c.copyWith(
          context: saved(c.context),
          front: saved(c.front),
          back: saved(c.back),
        ),
      ),
      (c) => c.id,
    ),
    ...byId<ReviewRow>(backup.reviews, (r) => r.id),
    ..._chatsOf(backup, saved),
  ];
}

/// The conversations of [backup], in the order of the ids. As texts: two lists
/// with the same content are not equal in Dart. [saved] is applied to them.
List<Object> _chatsOf(Backup backup, String Function(String text) saved) {
  String usage(List<AiUsage> usage) => [
    for (final u in usage)
      (
        u.model,
        u.inputTokens,
        u.outputTokens,
        u.cacheWriteTokens,
        u.cacheReadTokens,
      ),
  ].join();
  String? savedOrNull(String? text) => text == null ? null : saved(text);
  return [
    ...[
      for (final c in backup.conversations)
        '${(c.id, savedOrNull(c.title), c.createdAt, c.lastMessageAt)}'
            '${(c.cardId, savedOrNull(c.cardContext))}'
            '${(savedOrNull(c.cardFront), savedOrNull(c.cardBack))}'
            '${(c.courseId, savedOrNull(c.courseTitle), usage(c.usage))}',
    ]..sort(),
    ...[
      for (final m in backup.messages)
        '${(m.id, m.conversationId, m.position, m.role, saved(m.content))}'
            '${(m.photos, m.photoCount, m.createdAt, m.state, m.errorKind)}'
            '${(usage(m.usage), savedOrNull(m.summary))}',
    ]..sort(),
    ...[
      for (final d in backup.messageDocuments)
        '${(d.messageId, d.position, d.courseId, saved(d.title))}',
    ]..sort(),
  ];
}

Future<List<Object>> _rowsIn(AppDatabase db) async => [
  ...await db.select(db.subjects).get(),
  ...await db.select(db.courses).get(),
  ...await db.select(db.cards).get(),
  ...await db.select(db.reviews).get(),
  ..._chatsOf(await _backupOf(db), (text) => text),
];

Future<Backup> _backupOf(AppDatabase db) async => Backup(
  exportedAt: DateTime.utc(2026),
  subjects: await db.select(db.subjects).get(),
  courses: await db.select(db.courses).get(),
  cards: await db.select(db.cards).get(),
  reviews: await db.select(db.reviews).get(),
  conversations: await db.select(db.conversations).get(),
  messages: await db.select(db.messages).get(),
  messageDocuments: await db.select(db.messageDocuments).get(),
);

/// The rules of the data, written again without the code of the app.
void _checkRules(Backup backup) {
  final parents = {for (final s in backup.subjects) s.id: s.parentId};
  expect(parents, hasLength(backup.subjects.length));
  for (final subject in backup.subjects) {
    expect(subject.name.trim(), isNotEmpty);
    int? above = subject.id;
    var steps = 0;
    while (above != null) {
      expect(parents, contains(above));
      expect(steps++, lessThan(parents.length), reason: 'folders in a circle');
      above = parents[above];
    }
  }
  expect({
    for (final s in backup.subjects) (s.parentId, s.name.toLowerCase()),
  }, hasLength(backup.subjects.length));

  final courses = {for (final c in backup.courses) c.id};
  final cards = {for (final c in backup.cards) c.id};
  expect(courses, hasLength(backup.courses.length));
  expect(cards, hasLength(backup.cards.length));
  expect({
    for (final r in backup.reviews) r.id,
  }, hasLength(backup.reviews.length));
  expect(backup.courses.map((c) => c.subjectId), everyElement(isIn(parents)));
  expect(backup.cards.map((c) => c.courseId), everyElement(isIn(courses)));
  expect(backup.reviews.map((r) => r.cardId), everyElement(isIn(cards)));

  final conversations = {for (final c in backup.conversations) c.id};
  expect(conversations, hasLength(backup.conversations.length));
  expect({
    for (final m in backup.messages) (m.conversationId, m.position),
  }, hasLength(backup.messages.length));
  for (final message in backup.messages) {
    expect(conversations, contains(message.conversationId));
    expect(message.state, isNot(AnswerState.inProgress));
    expect(message.errorKind != null, message.state == AnswerState.failed);
  }
  for (final id in [
    ...backup.conversations.map((c) => c.courseId),
    ...backup.messageDocuments.map((d) => d.courseId),
  ].nonNulls) {
    expect(courses, contains(id));
  }

  for (final card in backup.cards) {
    final state = [card.stability, card.difficulty, card.lastReviewedAt];
    if (card.phase == CardPhase.newCard) {
      expect(state, everyElement(isNull));
      expect((card.step, card.scheduledDays), (0, 0));
    } else {
      expect(state, everyElement(isNotNull));
      expect(card.stability!.isFinite && card.stability! > 0, isTrue);
      expect(card.difficulty, inInclusiveRange(1, 10));
    }
    expect([
      card.step,
      card.scheduledDays,
      card.repetitions,
      card.intervalDays,
    ], everyElement(isNonNegative));
    expect(card.easeFactor.isFinite && card.easeFactor > 0, isTrue);
  }
  for (final review in backup.reviews) {
    expect(ReviewGrade.values.map((g) => g.quality), contains(review.grade));
    expect(review.intervalBeforeDays, isNonNegative);
    expect(review.intervalAfterDays, isNonNegative);
  }
}

/// Runs [body], and adds what is needed to replay a failure to its message.
Future<void> _replayable(
  int seed,
  int iteration,
  Object? Function() input,
  Future<void> Function() body,
) async {
  try {
    await body();
  } catch (error, stack) {
    final value = input();
    fail(
      'seed=$seed, iteration=$iteration\n'
      '  input=${value is List<int> ? jsonEncode(utf8.decode(value, allowMalformed: true)) : jsonEncode(value)}\n'
      '  unexpected error (${error.runtimeType}): $error\n$stack',
    );
  }
}

void main() {
  // One database for the export, one for the import.
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late AppDatabase db;
  late FakeBackupFiles files;
  late BackupRepository backups;
  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    files = FakeBackupFiles();
    backups = BackupRepository(db, files);
  });
  tearDown(() => db.close());

  final now = DateTime.utc(2026, 12, 28, 12);

  /// Really imports [backup], then uses it like the screens do.
  Future<void> importAndUse(Backup backup) async {
    await backups.restore(backup);
    // The import gives a color to the main folders that have none.
    final rows = _rowsOf(backup);
    final colors = missingBandColors(
      subjectTreeOf(rows.whereType<SubjectRow>().toList()).childrenOf(null),
    );
    expect(await _rowsIn(db), [
      for (final row in rows)
        if (row is SubjectRow && colors.containsKey(row.id))
          row.copyWith(bandColor: Value(colors[row.id]))
        else
          row,
    ]);
    expect(await db.customSelect('PRAGMA foreign_key_check').get(), isEmpty);

    final subjects = SubjectRepository(db);
    final tree = await subjects.watchTree().first;
    expect(
      tree.inOrder.map((s) => s.id),
      unorderedEquals(backup.subjects.map((s) => s.id)),
    );
    expect(tree.inCourseOrder, unorderedEquals(tree.inOrder));

    final cards = CardRepository(db);
    final end = DateTime.utc(9999, 12, 31);
    final due = await cards.getDueCards(before: end);
    final fresh = await cards.getNewCards(limit: 1000);
    expect(
      [...due, ...fresh].map((card) => card.id),
      unorderedEquals([
        for (final card in backup.cards)
          if (!card.suspended &&
              (card.phase == CardPhase.newCard || card.dueAt.isBefore(end)))
            card.id,
      ]),
    );
    ReviewQueue().fill(due: due, fresh: fresh, now: now);
    for (final card in [...due, ...fresh]) {
      for (final grade in ReviewGrade.values) {
        final next = const FsrsScheduler().schedule(
          card.reviewState,
          grade,
          now,
          cardId: card.id,
        );
        expect(next.dueAt.isAfter(now), isTrue);
        expect(next.memory!.stability, inInclusiveRange(0.001, 36500));
        expect(next.memory!.difficulty, inInclusiveRange(1, 10));
      }
    }

    // The tables still accept new rows.
    final subjectId = await subjects.addSubject('nouveau dossier');
    final courseId = await CourseRepository(db)
        .addCourse(subjectId: subjectId, title: 't', content: 'c');
    await cards.addCards(courseId, const [
      CardDraft(type: CardType.memorize, context: '', front: 'f', back: 'b'),
    ]);
    final [card] = await cards.watchCardsOfCourse(courseId).first;
    await cards.saveReview(
      card: card,
      newState: const FsrsScheduler().schedule(
        card.reviewState,
        ReviewGrade.good,
        now,
        cardId: card.id,
      ),
      grade: ReviewGrade.good,
      reviewedAt: now,
    );
  }

  test('format 5: any valid data comes back identical', () async {
    final rng = Random(_roundTripSeed);
    for (var i = 0; i < 300; i++) {
      final backup = _randomBackup(rng);
      final bytes = encodeBackup(backup);
      await _replayable(_roundTripSeed, i, () => bytes, () async {
        final decoded = decodeBackup(bytes);
        expect(decoded.exportedAt, backup.exportedAt);
        expect(decoded.subjects, backup.subjects);
        expect(decoded.courses, backup.courses);
        expect(decoded.cards, backup.cards);
        expect(decoded.reviews, backup.reviews);
        expect(
          _chatsOf(decoded, (text) => text),
          _chatsOf(backup, (text) => text),
        );
        _checkRules(decoded);
        // Some programs add this mark at the start of a text file.
        expect(decodeBackup([0xEF, 0xBB, 0xBF, ...bytes]).cards, backup.cards);
        await importAndUse(decoded);
      });
    }
  });

  test('formats 1 to 4: same data, without what they do not have', () async {
    final rng = Random(_oldFormatsSeed);
    for (var i = 0; i < 300; i++) {
      final backup = _randomBackup(rng, flat: true);
      final format = 1 + rng.nextInt(4);
      final json = _jsonOf(backup)..['format'] = format;
      json
        ..remove('conversations')
        ..remove('messages');
      for (final course in json['courses'] as List) {
        (course as Json).remove('kind');
      }
      for (final subject in json['subjects'] as List) {
        (subject as Json).remove('bandColor');
        if (format < 3) subject.remove('parentId');
      }
      if (format == 1) {
        for (final card in json['cards'] as List) {
          (card as Json).removeWhere(
            (key, _) => const {
              'phase',
              'step',
              'scheduledDays',
              'stability',
              'difficulty',
              'lastReviewedAt',
            }.contains(key),
          );
        }
        for (final review in json['reviews'] as List) {
          (review as Json).remove('phaseBefore');
        }
      }
      await _replayable(_oldFormatsSeed, i, () => json, () async {
        final decoded = decodeBackup(_bytesOf(json));
        _checkRules(decoded);
        expect(decoded.subjects, [
          for (final subject in backup.subjects)
            subject.copyWith(bandColor: const Value(null)),
        ]);
        expect(decoded.courses, [
          for (final course in backup.courses)
            course.copyWith(kind: DocumentKind.course),
        ]);
        expect(decoded.conversations, isEmpty);
        expect(decoded.messages, isEmpty);
        expect(decoded.cards, [
          for (final card in backup.cards)
            format >= 2
                ? card
                : card.copyWith(
                    phase: CardPhase.newCard,
                    step: 0,
                    scheduledDays: 0,
                    stability: const Value(null),
                    difficulty: const Value(null),
                    lastReviewedAt: const Value(null),
                  ),
        ]);
        expect(decoded.reviews, [
          for (final review in backup.reviews)
            format >= 2
                ? review
                : review.copyWith(phaseBefore: const Value(null)),
        ]);
        await importAndUse(decoded);
      });
    }
  });

  test('a file cut anywhere is unreadable', () async {
    final rng = Random(_truncatedSeed);
    for (var i = 0; i < 40; i++) {
      final bytes = Uint8List.fromList(encodeBackup(_randomBackup(rng)));
      for (var j = 0; j < 60; j++) {
        final length = rng.nextInt(bytes.length);
        final cut = Uint8List.sublistView(bytes, 0, length);
        await _replayable(_truncatedSeed, i, () => cut, () async {
          expect(
            () => decodeBackup(cut),
            throwsA(
              isA<BackupException>().having(
                (e) => e.problem,
                'problem',
                BackupProblem.unreadable,
              ),
            ),
          );
        });
      }
    }
  });

  test('one broken rule is enough to refuse the file', () async {
    final rng = Random(_brokenSeed);
    var tried = 0;
    for (var i = 0; i < 2000; i++) {
      final json = _jsonOf(_randomBackup(rng));
      final broken = _breakOneRule(rng, json);
      if (broken == null) continue; // Not enough rows for this one.
      tried++;
      await _replayable(_brokenSeed, i, () => [broken, json], () async {
        expect(
          () => decodeBackup(_bytesOf(json)),
          throwsA(
            isA<BackupException>().having(
              (e) => e.problem,
              'problem',
              BackupProblem.damaged,
            ),
          ),
          reason: broken,
        );
      });
    }
    expect(tried, greaterThan(1000));
  });

  test('structure changed at random: refused, or valid and usable', () async {
    final rng = Random(_structureSeed);
    var accepted = 0;
    for (var i = 0; i < 4000; i++) {
      final json = _jsonOf(_randomBackup(rng));
      if (rng.nextInt(4) == 0) json['format'] = 1 + rng.nextInt(4);
      for (var changes = rng.nextInt(3); changes >= 0; changes--) {
        _changeSomething(rng, json);
      }
      await _replayable(_structureSeed, i, () => json, () async {
        final Backup backup;
        try {
          backup = decodeBackup(_bytesOf(json));
        } on BackupException {
          return;
        }
        _checkRules(backup);
        if (++accepted % 4 == 0) await importAndUse(backup);
      });
    }
    // Otherwise, the test would check nothing.
    expect(accepted, inInclusiveRange(400, 3600));
  });

  test('bytes changed at random: refused, or valid and usable', () async {
    final rng = Random(_textSeed);
    var accepted = 0;
    for (var i = 0; i < 4000; i++) {
      final bytes = _changeBytes(rng, encodeBackup(_randomBackup(rng)));
      await _replayable(_textSeed, i, () => bytes, () async {
        final Backup backup;
        try {
          backup = decodeBackup(bytes);
        } on BackupException {
          return;
        }
        _checkRules(backup);
        if (++accepted % 4 == 0) await importAndUse(backup);
      });
    }
    expect(accepted, inInclusiveRange(200, 3800));
  });

  test(
    'whatever the user did in the app, the backup can be imported',
    () async {
      final rng = Random(_appDataSeed);
      for (var i = 0; i < 25; i++) {
        final source = AppDatabase(NativeDatabase.memory());
        final log = <String>[];
        await _replayable(_appDataSeed, i, () => log, () async {
          await _useApp(rng, source, log);
          await BackupRepository(
            source,
            files,
          ).export(BackupDestination.otherApp);
          files.toChoose = files.shared;
          final backup = (await backups.choose())!;
          _checkRules(backup);
          await backups.restore(backup);
          expect(_rowsOf(backup), _rowsOf(await _backupOf(source)));
          expect(await _rowsIn(db), _rowsOf(backup));
        });
        await source.close();
      }
    },
  );
}

/// Breaks one rule of [json], a valid file of format 5. Returns its name, or
/// null if there are not enough rows for it.
String? _breakOneRule(Random rng, Json json) {
  Json? rowOf(String list) {
    final rows = json[list] as List;
    return rows.isEmpty ? null : _oneOf(rng, rows) as Json;
  }

  Json? reviewedCard() {
    final cards = [
      for (final card in (json['cards'] as List).cast<Json>())
        if (card['phase'] != 'newCard') card,
    ];
    return cards.isEmpty ? null : _oneOf(rng, cards);
  }

  final list = _oneOf(rng, [
    'subjects',
    'courses',
    'cards',
    'reviews',
    'conversations',
    'messages',
  ]);
  switch (rng.nextInt(9)) {
    case 0:
      final row = rowOf(list);
      if (row == null) return null;
      // The name is different: only the id is a problem.
      (json[list] as List).add({...row, 'name': 'copie'});
      return 'same id twice in $list';
    case 1:
      final folders = (json['subjects'] as List).cast<Json>();
      if (folders.isEmpty) return null;
      // Each one inside the next one, and the last inside the first.
      final circle = [...folders]..shuffle(rng);
      final length = 1 + rng.nextInt(circle.length);
      for (var i = 0; i < length; i++) {
        circle[i]
          ..['parentId'] = circle[(i + 1) % length]['id']
          ..['name'] = 'cercle $i';
      }
      return 'circle of $length folders';
    case 2:
      final (child, key, parents) = _oneOf(rng, [
        ('subjects', 'parentId', 'subjects'),
        ('courses', 'subjectId', 'subjects'),
        ('cards', 'courseId', 'courses'),
        ('reviews', 'cardId', 'cards'),
        ('messages', 'conversationId', 'conversations'),
      ]);
      final row = rowOf(child);
      if (row == null) return null;
      final ids = {for (final parent in json[parents] as List) parent['id']};
      row[key] = parents == 'conversations'
          ? newUuid(rng)
          : Iterable<int>.generate(
              200,
              (i) => i + 1,
            ).firstWhere((id) => !ids.contains(id));
      return '$child.$key of a missing row';
    case 3:
      final row = rowOf('subjects');
      if (row == null) return null;
      (json['subjects'] as List).add({
        'id': 12345678,
        'name': (row['name'] as String).toLowerCase(),
        'parentId': row['parentId'],
      });
      return 'same name twice in a folder';
    case 4:
      final row = rowOf(list);
      if (row == null) return null;
      final key = _oneOf(rng, [
        for (final key in row.keys)
          if (!_canBeNullOrEmpty.contains(key)) key,
      ]);
      // Not read for a new card.
      if (row['phase'] == 'newCard' && _isFsrsKey(key)) return null;
      row[key] = _oneOf(rng, [null, <Object?>[], <String, Object?>{}]);
      return '$list.$key of the wrong type';
    case 5:
      final row = reviewedCard();
      if (row == null) return null;
      final (key, value) = _oneOf<(String, Object)>(rng, [
        ('stability', 0),
        ('stability', -1.5),
        ('difficulty', 0.99),
        ('difficulty', 10.01),
        ('step', -1),
        ('scheduledDays', -1),
        ('repetitions', -1),
        ('intervalDays', 1.0000001),
        ('phase', 'NewCard'),
      ]);
      row[key] = value;
      return 'cards.$key = $value';
    case 6:
      final (child, key) = _oneOf(rng, [
        ('courses', 'createdAt'),
        ('cards', 'dueAt'),
        ('reviews', 'reviewedAt'),
      ]);
      final row = rowOf(child);
      if (row == null) return null;
      final value = _oneOf(rng, [
        '',
        '2026-12-28',
        '2026-12-28T10:00:00',
        '1766916000000',
        // SQLite only compares the dates of the years 0 to 9999.
        '+010000-01-01T00:00:00.000Z',
        '-000001-01-01T00:00:00.000Z',
        '+275760-09-13T00:00:00.000Z',
      ]);
      row[key] = value;
      return '$child.$key = $value';
    case 7:
      final row = rowOf(list);
      if (row == null) return null;
      // The last one: SQLite could not number the next row.
      final value = _oneOf(rng, [0, -1, 0x7fffffffffffffff]);
      row['id'] = value;
      return '$list.id = $value';
    default:
      json[list] = _oneOf(rng, [null, 'x', <String, Object?>{}]);
      return '$list is not a list';
  }
}

/// The keys that a null, or an empty list, does not break.
const _canBeNullOrEmpty = {
  'titleAnswerId',
  'parentId',
  'bandColor',
  'phaseBefore',
  'title',
  'card',
  'usage',
  'errorKind',
  'summary',
  'documents',
};

bool _isFsrsKey(String key) => const {
  'step',
  'scheduledDays',
  'stability',
  'difficulty',
  'lastReviewedAt',
}.contains(key);

/// Changes one value anywhere in [json], without wondering if it is allowed.
void _changeSomething(Random rng, Json json) {
  if (rng.nextInt(12) == 0) {
    final key = _oneOf(rng, json.keys.toList());
    rng.nextBool() ? json.remove(key) : json[key] = _randomValue(rng);
    return;
  }
  final lists = json.values.whereType<List>().where((l) => l.isNotEmpty);
  if (lists.isEmpty) return;
  final rows = _oneOf(rng, lists.toList());
  final row = _oneOf(rng, rows);
  if (row is! Json || row.isEmpty) return;
  final key = _oneOf(rng, row.keys.toList());
  switch (rng.nextInt(10)) {
    case 0:
      row.remove(key);
    case 1:
      rows.remove(row);
    case 2:
      rows.add({...row});
    case 3:
      rows.shuffle(rng);
    case 4:
      rows[rng.nextInt(rows.length)] = _randomValue(rng);
    case 5 || 6:
      // The value of another row: same id, folders in a circle...
      final other = _oneOf(rng, rows);
      if (other is Json && other.isNotEmpty) {
        row[key] = other[_oneOf(rng, other.keys.toList())];
      }
    default:
      row[key] = _randomValue(rng);
  }
}

Object? _randomValue(Random rng) => switch (rng.nextInt(9)) {
  0 => null,
  1 => rng.nextBool(),
  2 => rng.nextInt(120) - 10,
  3 => _oneOf<num>(rng, [
    0,
    -1,
    1.0,
    2.5,
    1e300,
    -0.0,
    0x7fffffffffffffff,
    -0x8000000000000000,
    0x7ffffffffffffffe,
  ]),
  4 => _randomText(rng),
  5 => _oneOf(rng, [
    ...CardPhase.values.map((v) => v.name),
    ...CardType.values.map((v) => v.name),
    ...CardFlag.values.map((v) => v.name),
    ...AnswerState.values.map((v) => v.name),
    ...DocumentKind.values.map((v) => v.name),
  ]),
  6 => _oneOf(rng, [
    '2026-12-28T10:00:00.000Z',
    '2026-12-28T10:00:00.000+02:00',
    '2026-12-28T10:00:00',
    '2026-99-99T99:99:99Z',
    '20261228T100000Z',
    '0000-01-01T00:00:00Z',
    '9999-12-31T23:59:59-23:59',
    '-271821-04-20T00:00:00.000Z',
    '+275760-09-13T00:00:00.000Z',
  ]),
  7 => <Object?>[],
  _ => <String, Object?>{},
};

/// Changes a few bytes of a file, like a bad copy or a program would.
List<int> _changeBytes(Random rng, List<int> original) {
  final bytes = [...original];
  final digits = [
    for (final (i, byte) in bytes.indexed)
      if (byte >= 0x30 && byte <= 0x39) i,
  ];
  for (var changes = rng.nextInt(2); changes >= 0; changes--) {
    final at = rng.nextInt(bytes.length);
    final end = min(bytes.length, at + 1 + rng.nextInt(20));
    switch (rng.nextInt(7)) {
      case 0:
        bytes[at] = rng.nextInt(256);
      case 1:
        bytes.removeRange(at, end);
      case 2:
        bytes.insertAll(at, bytes.sublist(at, end));
      case 3:
        bytes.insert(at, 0x20 + rng.nextInt(95));
      case 4:
        bytes[at] = 0x20 + rng.nextInt(95);
      default:
        // Most often still valid JSON.
        final digit = digits[rng.nextInt(digits.length)];
        if (digit < bytes.length) bytes[digit] = 0x30 + rng.nextInt(10);
    }
    if (bytes.isEmpty) return bytes;
  }
  return bytes;
}

/// Creates, moves, renames, reviews and deletes at random, with the
/// repositories of the app.
Future<void> _useApp(Random rng, AppDatabase db, List<String> log) async {
  final subjects = SubjectRepository(db);
  final courses = CourseRepository(db);
  final cards = CardRepository(db);
  var now = DateTime.utc(2026, 12, 20, rng.nextInt(24));

  Future<int?> anySubject() async {
    final rows = await db.select(db.subjects).get();
    return rows.isEmpty ? null : _oneOf(rng, rows).id;
  }

  for (var step = 0; step < 40; step++) {
    now = now.add(Duration(minutes: rng.nextInt(3 * 24 * 60)));
    final subjectId = await anySubject();
    final otherId = rng.nextInt(3) == 0 ? null : await anySubject();
    final allCards = await db.select(db.cards).get();
    final name = _oneOf(rng, [
      'Algèbre',
      'ALGÈBRE',
      'analyse',
      'É',
      'E\u0301',
      'Z',
    ]);
    try {
      switch (rng.nextInt(10)) {
        case 0 || 1:
          log.add('add folder $name in $otherId');
          await subjects.addSubject(name, parentId: otherId);
        case 2 when subjectId != null:
          log.add('move $subjectId into $otherId');
          await subjects.moveSubject(subjectId, parentId: otherId);
        case 3 when subjectId != null:
          log.add('rename $subjectId to $name');
          await subjects.renameSubject(subjectId, name);
        case 4 when subjectId != null && rng.nextInt(4) == 0:
          log.add('delete $subjectId');
          await subjects.deleteSubject(subjectId);
        case 6 when rng.nextBool():
          log.add('import notes in $name / É, in $otherId');
          final notes = NoteImportRepository(
            db,
            FakeNotePicker(),
            ImportLock(),
          );
          await notes.save(
            [
              for (final last in ['É', 'E\u0301', _randomText(rng)])
                ImportedNote(
                  folders: [name, if (last.trim().isNotEmpty) last.trim()],
                  title: _randomText(rng),
                  content: _randomText(rng),
                ),
            ],
            destinationId: otherId,
            choice: _oneOf(rng, ConflictChoice.values),
          );
        case 5 when subjectId != null:
          log.add('add course to $subjectId');
          final courseId = await courses.addCourse(
            subjectId: subjectId,
            title: _randomText(rng),
            content: _randomText(rng),
          );
          await cards.addCards(courseId, [
            for (var i = 0; i < 3; i++)
              CardDraft(
                type: _oneOf(rng, CardType.values),
                context: '',
                front: 'f${_randomText(rng)}',
                back: 'b${_randomText(rng)}',
              ),
          ]);
        case _ when allCards.isNotEmpty:
          final card = await cards.getCard(_oneOf(rng, allCards).id);
          final grade = _oneOf(rng, ReviewGrade.values);
          final undo = rng.nextInt(5) == 0;
          log.add('review ${card.id}: ${grade.name} at $now, undo: $undo');
          final reviewId = await cards.saveReview(
            card: card,
            newState: const FsrsScheduler().schedule(
              card.reviewState,
              grade,
              now,
              cardId: card.id,
            ),
            grade: grade,
            reviewedAt: now,
          );
          if (undo) {
            await cards.undoReview(reviewId: reviewId, cardBefore: card);
          }
          if (rng.nextInt(6) == 0) {
            await cards.restoreCard(await cards.deleteCard(card.id));
          }
        default:
          break;
      }
    } on SubjectNameTakenException {
      log.add('refused');
    } on SubjectMovedIntoItselfException {
      log.add('refused');
    }
  }
}
