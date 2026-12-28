import 'package:big_brain/data/repositories/card_repository.dart';
import 'package:big_brain/data/repositories/course_repository.dart';
import 'package:big_brain/data/repositories/subject_repository.dart';
import 'package:big_brain/data/services/database/app_database.dart';
import 'package:big_brain/domain/models/card_phase.dart';
import 'package:big_brain/domain/models/card_type.dart';
import 'package:big_brain/domain/models/review_counts.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;
  late CardRepository cards;
  late CourseRepository courses;
  late int algebra;
  late int groups;
  late int rings;
  late int fields;
  late int sequences;

  final start = DateTime.utc(2026, 12, 27);
  final end = DateTime.utc(2026, 12, 28);

  Future<int> addCard(
    int courseId,
    String front, {
    DateTime? reviewedDueAt,
    CardPhase phase = CardPhase.review,
    bool suspended = false,
  }) => db
      .into(db.cards)
      .insert(
        CardsCompanion.insert(
          courseId: courseId,
          type: CardType.memorize,
          context: '',
          front: front,
          back: '',
          suspended: Value(suspended),
          phase: Value(reviewedDueAt == null ? CardPhase.newCard : phase),
          dueAt: reviewedDueAt ?? start,
        ),
      );

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    cards = CardRepository(db);
    courses = CourseRepository(db);
    final subjects = SubjectRepository(db);
    algebra = await subjects.addSubject('Algèbre');
    final analysis = await subjects.addSubject('Analyse');
    Future<int> addCourse(int subjectId, String title) =>
        courses.addCourse(subjectId: subjectId, title: title, content: '');
    groups = await addCourse(algebra, 'Groupes');
    rings = await addCourse(algebra, 'Anneaux');
    fields = await addCourse(algebra, 'Corps');
    sequences = await addCourse(analysis, 'Suites');

    await addCard(groups, 'G due', reviewedDueAt: DateTime.utc(2026, 12, 26));
    await addCard(groups, 'G future', reviewedDueAt: end);
    await addCard(groups, 'G new');
    await addCard(groups, 'G suspended', suspended: true);
    await addCard(rings, 'R due', reviewedDueAt: DateTime.utc(2026, 12, 25));
    await addCard(
      rings,
      'R in its steps',
      reviewedDueAt: DateTime.utc(2026, 12, 27, 9),
      phase: CardPhase.learning,
    );
    await addCard(rings, 'R new 1');
    await addCard(rings, 'R new 2');
    await addCard(sequences, 'S due', reviewedDueAt: start);
    await addCard(sequences, 'S new');
  });

  tearDown(() => db.close());

  Future<List<String>> due(List<int> ids, {int? subjectId}) async => [
    for (final card in await cards.getDueCards(
      subjectId: subjectId,
      courseIds: ids,
      before: end,
    ))
      card.front,
  ];

  Future<List<String>> fresh(List<int> ids, {int limit = 10}) async => [
    for (final card in await cards.getNewCards(courseIds: ids, limit: limit))
      card.front,
  ];

  test('one course, or several from the oldest due date', () async {
    expect(await due([groups]), ['G due']);
    expect(await due([groups, rings]), ['R due', 'G due', 'R in its steps']);
    expect(await fresh([rings]), ['R new 1', 'R new 2']);
    expect(await fresh([groups, rings], limit: 2), ['G new', 'R new 1']);
  });

  test('no course, a deleted one, or one of another subject', () async {
    expect(await due([]), isEmpty);
    expect(await fresh([]), isEmpty);
    expect(await due([groups, sequences], subjectId: algebra), ['G due']);
    await courses.deleteCourse(rings);
    expect(await due([groups, rings]), ['G due']);
    expect(await fresh([rings]), isEmpty);
  });

  test('the counts match the lists, and follow the reviews', () async {
    final emissions = <SubjectReviewCounts>[];
    final subscription = cards
        .watchSubjectReviewCounts(
          subjectId: algebra,
          startOfToday: start,
          endOfToday: end,
        )
        .listen(emissions.add);
    addTearDown(subscription.cancel);
    Future<void> waitFor(int count) async {
      while (emissions.length < count) {
        await pumpEventQueue();
      }
    }

    await waitFor(1);
    final counts = emissions.last;
    expect(counts.byCourse.keys, unorderedEquals([groups, rings]));
    expect(counts.ofCourse(fields), (due: 0, newCards: 0));
    expect(counts.newCardsIntroducedToday, 0);
    for (final id in [groups, rings]) {
      expect(counts.ofCourse(id).due, (await due([id])).length);
      expect(counts.ofCourse(id).newCards, (await fresh([id])).length);
    }

    // Only the reviews table changes, for a card of another subject: the daily
    // limit is shared by all of them.
    final other = await addCard(sequences, 'S seen', reviewedDueAt: end);
    await pumpEventQueue();
    final before = emissions.length;
    await db
        .into(db.reviews)
        .insert(
          ReviewsCompanion.insert(
            cardId: other,
            reviewedAt: start.add(const Duration(hours: 8)),
            grade: 4,
            intervalBeforeDays: 0,
            intervalAfterDays: 1,
            phaseBefore: const Value(CardPhase.newCard),
          ),
        );
    await waitFor(before + 1);
    expect(emissions.last.newCardsIntroducedToday, 1);
  });

  test('a folder: its cards and those of the folders inside it', () async {
    final subjects = SubjectRepository(db);
    final year = await subjects.addSubject('Année');
    await subjects.moveSubject(algebra, parentId: year);
    // Same title as a course of Algèbre.
    final other = await courses.addCourse(
      subjectId: year,
      title: 'Anneaux',
      content: '',
    );
    await addCard(rings, 'R new 3');
    await addCard(other, 'O new');
    await addCard(rings, 'R new 4');

    Future<List<String>> dueIn(int id) async => [
      for (final c in await cards.getDueCards(subjectId: id, before: end))
        c.front,
    ];
    expect(await dueIn(year), ['R due', 'G due', 'R in its steps']);
    expect(await dueIn(year), await dueIn(algebra));
    expect(
      [
        for (final c in await cards.getNewCards(subjectId: year, limit: 5))
          c.front,
      ],
      ['G new', 'R new 1', 'R new 2', 'R new 3', 'O new'],
    );

    final counts = await cards
        .watchSubjectReviewCounts(
          subjectId: year,
          startOfToday: start,
          endOfToday: end,
        )
        .first;
    expect(counts.byCourse, {
      groups: (due: 1, newCards: 1),
      rings: (due: 2, newCards: 4),
      other: (due: 0, newCards: 1),
    });

    // Folder by folder in the order of the tree, not titles all together:
    // "Anneaux" of the first folder, then those of Algèbre.
    final browsed = await cards.watchCardsOfSubject(year).first;
    expect(browsed.map((c) => c.courseId), [
      other,
      ...List.filled(6, rings),
      ...List.filled(4, groups),
    ]);
  });

  test('the limit applies to the whole session', () {
    const counts = SubjectReviewCounts(
      byCourse: {1: (due: 3, newCards: 15), 2: (due: 0, newCards: 15)},
      newCardsIntroducedToday: 5,
    );
    int size(List<int> ids, int limit) =>
        counts.sessionSize(ids, newCardsPerDay: limit);
    expect(size([1], 25), 18);
    expect(size([1, 2], 25), 23);
    expect(size([1, 2], 5), 3);
    expect(size([2], 0), 0);
    expect(size([], 25), 0);
    expect(size([99], 25), 0);
  });
}
