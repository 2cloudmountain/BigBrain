import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:big_brain/data/repositories/card_repository.dart';
import 'package:big_brain/data/services/database/app_database.dart';
import 'package:big_brain/domain/models/card.dart';
import 'package:big_brain/domain/models/card_draft.dart';
import 'package:big_brain/domain/models/card_flag.dart';
import 'package:big_brain/domain/models/card_type.dart';
import 'package:big_brain/domain/models/review_grade.dart';
import 'package:big_brain/domain/models/review_state.dart';

void main() {
  late AppDatabase db;
  late CardRepository repository;
  late int courseId;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    repository = CardRepository(db);
    // Cards need an existing course. We insert it directly with Drift so
    // these tests do not depend on CourseRepository.
    final subjectId = await db
        .into(db.subjects)
        .insert(SubjectsCompanion.insert(name: 'Algèbre'));
    courseId = await db
        .into(db.courses)
        .insert(
          CoursesCompanion.insert(
            subjectId: subjectId,
            title: 'Groupes',
            content: '# Groupes',
            createdAt: DateTime.utc(2026, 11, 28),
          ),
        );
  });

  tearDown(() async {
    await db.close();
  });

  const drafts = [
    CardDraft(
      type: CardType.memorize,
      context: 'Groupes – morphismes',
      front: 'Recto 1',
      back: 'Verso 1',
    ),
    CardDraft(
      type: CardType.understand,
      context: 'Groupes – noyau',
      front: 'Recto 2',
      back: 'Verso 2',
      flag: CardFlag.extra,
    ),
  ];

  test(
    'addCards saves the drafts, in order, with a new review state',
    () async {
      final before = DateTime.now().toUtc();
      await repository.addCards(courseId, drafts);

      final cards = await repository.watchCardsOfCourse(courseId).first;

      expect(cards.map((c) => c.front), ['Recto 1', 'Recto 2']);
      expect(cards[1].type, CardType.understand);
      expect(cards[1].flag, CardFlag.extra);
      expect(cards[1].context, 'Groupes – noyau');
      expect(cards[0].flag, CardFlag.none);
      expect(cards[0].suspended, isFalse);

      final state = cards[0].reviewState;
      expect(state.repetitions, 0);
      expect(state.intervalDays, 0);
      expect(state.easeFactor, 2.5);
      // Due right away, stored in UTC.
      expect(state.dueAt.isUtc, isTrue);
      expect(state.dueAt.isBefore(before), isFalse);
    },
  );

  test('watchCardsOfCourse only returns the cards of that course', () async {
    final otherCourse = await db
        .into(db.courses)
        .insert(
          CoursesCompanion.insert(
            subjectId: 1,
            title: 'Anneaux',
            content: '# Anneaux',
            createdAt: DateTime.utc(2026, 11, 28),
          ),
        );
    await repository.addCards(courseId, drafts);
    await repository.addCards(otherCourse, [drafts.first]);

    final cards = await repository.watchCardsOfCourse(otherCourse).first;

    expect(cards, hasLength(1));
    expect(cards.single.courseId, otherCourse);
  });

  test(
    'watchCardsOfSubject returns cards of all courses of that subject, '
    'sorted by course title then card id, including suspended cards',
    () async {
      // setUp already created subject 1 ("Algèbre") with course "Groupes".
      // Add "Anneaux" AFTER "Groupes" so its course id is bigger, while its
      // title comes first alphabetically.
      final ringsCourse = await db
          .into(db.courses)
          .insert(
            CoursesCompanion.insert(
              subjectId: 1,
              title: 'Anneaux',
              content: '# Anneaux',
              createdAt: DateTime.utc(2026, 11, 28),
            ),
          );
      final otherSubject = await db
          .into(db.subjects)
          .insert(SubjectsCompanion.insert(name: 'Analyse'));
      final otherSubjectCourse = await db
          .into(db.courses)
          .insert(
            CoursesCompanion.insert(
              subjectId: otherSubject,
              title: 'Suites',
              content: '# Suites',
              createdAt: DateTime.utc(2026, 11, 28),
            ),
          );

      await repository.addCards(courseId, [
        const CardDraft(
          type: CardType.memorize,
          context: 'Groupes',
          front: 'G1',
          back: 'BG1',
        ),
        const CardDraft(
          type: CardType.memorize,
          context: 'Groupes',
          front: 'G2',
          back: 'BG2',
        ),
      ]);
      await repository.addCards(ringsCourse, [
        const CardDraft(
          type: CardType.memorize,
          context: 'Anneaux',
          front: 'A1',
          back: 'BA1',
        ),
        const CardDraft(
          type: CardType.understand,
          context: 'Anneaux',
          front: 'A2',
          back: 'BA2',
        ),
      ]);
      // Mark one card as suspended: Browse mode must still receive it.
      final ringsCards = await repository.watchCardsOfCourse(ringsCourse).first;
      await (db.update(db.cards)..where((c) => c.id.equals(ringsCards[1].id)))
          .write(const CardsCompanion(suspended: Value(true)));

      await repository.addCards(otherSubjectCourse, [
        const CardDraft(
          type: CardType.memorize,
          context: 'Suites',
          front: 'S1',
          back: 'BS1',
        ),
      ]);

      final cards = await repository.watchCardsOfSubject(1).first;

      expect(cards.map((c) => c.front), ['A1', 'A2', 'G1', 'G2']);
      expect(cards[1].suspended, isTrue);
    },
  );

  test('watchCardsOfSubject emits a new list when a card is added', () async {
    final check = expectLater(
      repository.watchCardsOfSubject(1).map((list) => list.length),
      emitsInOrder([0, 2]),
    );
    await repository.addCards(courseId, drafts);
    await check;
  });

  group('getDueCards', () {
    test('returns only non-suspended reviewed cards with dueAt < before, '
        'ordered by dueAt then id, optionally filtered by subject', () async {
      final otherSubject = await db
          .into(db.subjects)
          .insert(SubjectsCompanion.insert(name: 'Analyse'));
      final otherCourse = await db
          .into(db.courses)
          .insert(
            CoursesCompanion.insert(
              subjectId: otherSubject,
              title: 'Suites',
              content: '# Suites',
              createdAt: DateTime.utc(2026, 12, 1),
            ),
          );

      final endOfToday = DateTime.utc(2026, 12, 22, 0, 0);

      Future<int> insertCard({
        required int targetCourseId,
        required String front,
        required int intervalDays,
        required DateTime dueAt,
        bool suspended = false,
      }) {
        return db
            .into(db.cards)
            .insert(
              CardsCompanion.insert(
                courseId: targetCourseId,
                type: CardType.memorize,
                context: 'Test',
                front: front,
                back: 'Back',
                suspended: Value(suspended),
                intervalDays: Value(intervalDays),
                repetitions: Value(intervalDays > 0 ? 1 : 0),
                dueAt: dueAt,
              ),
            );
      }

      // Due earlier (same timestamp -> tie-broken by id).
      await insertCard(
        targetCourseId: courseId,
        front: 'Due 1',
        intervalDays: 1,
        dueAt: DateTime.utc(2026, 12, 21, 8, 0),
      );
      await insertCard(
        targetCourseId: courseId,
        front: 'Due 2',
        intervalDays: 6,
        dueAt: DateTime.utc(2026, 12, 21, 8, 0),
      );
      // Due earlier than Due 1, in another subject.
      await insertCard(
        targetCourseId: otherCourse,
        front: 'Other subject earliest',
        intervalDays: 2,
        dueAt: DateTime.utc(2026, 12, 20, 18, 0),
      );
      // Due later today (strictly before endOfToday): included.
      await insertCard(
        targetCourseId: courseId,
        front: 'Due tonight',
        intervalDays: 1,
        dueAt: DateTime.utc(2026, 12, 21, 20, 0),
      );
      // Exact boundary (dueAt == before): excluded.
      await insertCard(
        targetCourseId: courseId,
        front: 'Exact boundary',
        intervalDays: 1,
        dueAt: endOfToday,
      );
      // Due tomorrow: excluded.
      await insertCard(
        targetCourseId: courseId,
        front: 'Future',
        intervalDays: 3,
        dueAt: DateTime.utc(2026, 12, 23, 10, 0),
      );
      // New card (intervalDays == 0) with past dueAt: excluded (not due).
      await insertCard(
        targetCourseId: courseId,
        front: 'New card',
        intervalDays: 0,
        dueAt: DateTime.utc(2026, 12, 20, 10, 0),
      );
      // Suspended due card: excluded.
      await insertCard(
        targetCourseId: courseId,
        front: 'Suspended',
        intervalDays: 1,
        dueAt: DateTime.utc(2026, 12, 20, 10, 0),
        suspended: true,
      );

      final allDue = await repository.getDueCards(before: endOfToday);
      expect(allDue.map((c) => c.front), [
        'Other subject earliest',
        'Due 1',
        'Due 2',
        'Due tonight',
      ]);

      final algebraDue = await repository.getDueCards(
        subjectId: 1,
        before: endOfToday,
      );
      expect(algebraDue.map((c) => c.front), ['Due 1', 'Due 2', 'Due tonight']);

      final analysisDue = await repository.getDueCards(
        subjectId: otherSubject,
        before: endOfToday,
      );
      expect(analysisDue.map((c) => c.front), ['Other subject earliest']);
    });
  });

  group('getNewCards', () {
    test(
      'returns non-suspended new cards ordered by course title then card id, '
      'respecting limit and subject filter',
      () async {
        final ringsCourse = await db
            .into(db.courses)
            .insert(
              CoursesCompanion.insert(
                subjectId: 1,
                title: 'Anneaux',
                content: '# Anneaux',
                createdAt: DateTime.utc(2026, 12, 1),
              ),
            );
        final otherSubject = await db
            .into(db.subjects)
            .insert(SubjectsCompanion.insert(name: 'Analyse'));
        final analysisCourse = await db
            .into(db.courses)
            .insert(
              CoursesCompanion.insert(
                subjectId: otherSubject,
                title: 'Analyse réelle',
                content: '# Analyse réelle',
                createdAt: DateTime.utc(2026, 12, 1),
              ),
            );

        await repository.addCards(courseId, const [
          CardDraft(
            type: CardType.memorize,
            context: 'G',
            front: 'G1',
            back: 'BG1',
          ),
          CardDraft(
            type: CardType.memorize,
            context: 'G',
            front: 'G2',
            back: 'BG2',
          ),
        ]);
        await repository.addCards(ringsCourse, const [
          CardDraft(
            type: CardType.memorize,
            context: 'A',
            front: 'A1',
            back: 'BA1',
          ),
          CardDraft(
            type: CardType.memorize,
            context: 'A',
            front: 'A2 (suspended)',
            back: 'BA2',
          ),
          CardDraft(
            type: CardType.memorize,
            context: 'A',
            front: 'A3 (reviewed)',
            back: 'BA3',
          ),
        ]);
        await repository.addCards(analysisCourse, const [
          CardDraft(
            type: CardType.memorize,
            context: 'AR',
            front: 'AR1',
            back: 'BAR1',
          ),
        ]);

        final ringsCards = await repository
            .watchCardsOfCourse(ringsCourse)
            .first;
        // Mark A2 suspended and A3 reviewed (intervalDays = 1).
        await (db.update(db.cards)..where((c) => c.id.equals(ringsCards[1].id)))
            .write(const CardsCompanion(suspended: Value(true)));
        await (db.update(db.cards)..where((c) => c.id.equals(ringsCards[2].id)))
            .write(const CardsCompanion(intervalDays: Value(1)));

        // limit 0 -> empty list.
        expect(await repository.getNewCards(limit: 0), isEmpty);

        // All subjects: "Analyse réelle" < "Anneaux" < "Groupes".
        final allNew = await repository.getNewCards(limit: 10);
        expect(allNew.map((c) => c.front), ['AR1', 'A1', 'G1', 'G2']);

        // Limit caps the result.
        final limited = await repository.getNewCards(limit: 2);
        expect(limited.map((c) => c.front), ['AR1', 'A1']);

        // Subject filter.
        final algebraNew = await repository.getNewCards(
          subjectId: 1,
          limit: 10,
        );
        expect(algebraNew.map((c) => c.front), ['A1', 'G1', 'G2']);
      },
    );
  });

  group('countNewCardsReviewedSince', () {
    test('counts only reviews with intervalBeforeDays == 0 '
        'and reviewedAt >= since', () async {
      await repository.addCards(courseId, drafts);
      final cards = await repository.watchCardsOfCourse(courseId).first;
      final since = DateTime.utc(2026, 12, 21, 0, 0);

      // Yesterday's new card review: excluded.
      await db
          .into(db.reviews)
          .insert(
            ReviewsCompanion.insert(
              cardId: cards[0].id,
              reviewedAt: DateTime.utc(2026, 12, 20, 23, 59, 59),
              grade: ReviewGrade.good.quality,
              intervalBeforeDays: 0,
              intervalAfterDays: 1,
            ),
          );
      // Exact boundary at since: included.
      await db
          .into(db.reviews)
          .insert(
            ReviewsCompanion.insert(
              cardId: cards[0].id,
              reviewedAt: since,
              grade: ReviewGrade.again.quality,
              intervalBeforeDays: 0,
              intervalAfterDays: 1,
            ),
          );
      // Today's second review of the same card (intervalBeforeDays == 1): excluded.
      await db
          .into(db.reviews)
          .insert(
            ReviewsCompanion.insert(
              cardId: cards[0].id,
              reviewedAt: DateTime.utc(2026, 12, 21, 10, 0),
              grade: ReviewGrade.good.quality,
              intervalBeforeDays: 1,
              intervalAfterDays: 1,
            ),
          );
      // Today's first review of card 2: included.
      await db
          .into(db.reviews)
          .insert(
            ReviewsCompanion.insert(
              cardId: cards[1].id,
              reviewedAt: DateTime.utc(2026, 12, 21, 14, 30),
              grade: ReviewGrade.easy.quality,
              intervalBeforeDays: 0,
              intervalAfterDays: 1,
            ),
          );

      expect(await repository.countNewCardsReviewedSince(since), 2);
    });
  });

  group('saveReview', () {
    test(
      'updates card review state and inserts one review row in UTC',
      () async {
        await repository.addCards(courseId, [drafts.first]);
        final card =
            (await repository.watchCardsOfCourse(courseId).first).single;

        final reviewedAt = DateTime.utc(2026, 12, 21, 10, 0);
        final nextState = ReviewState(
          repetitions: 1,
          intervalDays: 1,
          easeFactor: 2.5,
          dueAt: DateTime.utc(2026, 12, 22, 10, 0),
        );

        await repository.saveReview(
          card: card,
          newState: nextState,
          grade: ReviewGrade.good,
          reviewedAt: reviewedAt,
        );

        final updated =
            (await repository.watchCardsOfCourse(courseId).first).single;
        expect(updated.reviewState, nextState);
        expect(updated.reviewState.dueAt.isUtc, isTrue);

        final reviews = await db.select(db.reviews).get();
        expect(reviews, hasLength(1));
        final row = reviews.single;
        expect(row.cardId, card.id);
        expect(row.reviewedAt, reviewedAt);
        expect(row.reviewedAt.isUtc, isTrue);
        expect(row.grade, ReviewGrade.good.quality);
        expect(row.intervalBeforeDays, 0);
        expect(row.intervalAfterDays, 1);
      },
    );

    test('rejects a nonexistent card id via foreign key constraint and leaves '
        'reviews empty', () async {
      final missingCard = Card(
        id: 999,
        courseId: courseId,
        type: CardType.memorize,
        context: 'Missing',
        front: 'Q',
        back: 'A',
        flag: CardFlag.none,
        suspended: false,
        reviewState: ReviewState(
          repetitions: 0,
          intervalDays: 0,
          easeFactor: 2.5,
          dueAt: DateTime.utc(2026, 12, 21),
        ),
      );

      await expectLater(
        repository.saveReview(
          card: missingCard,
          newState: missingCard.reviewState.copyWith(
            repetitions: 1,
            intervalDays: 1,
            dueAt: DateTime.utc(2026, 12, 22),
          ),
          grade: ReviewGrade.good,
          reviewedAt: DateTime.utc(2026, 12, 21, 10, 0),
        ),
        throwsA(isA<SqliteException>()),
      );

      expect(await db.select(db.reviews).get(), isEmpty);
    });

    test(
      'rolls back the card update when inserting the review row fails',
      () async {
        await repository.addCards(courseId, [drafts.first]);
        final card =
            (await repository.watchCardsOfCourse(courseId).first).single;
        final originalState = card.reviewState;

        // Test-only SQLite trigger that aborts every insert into reviews so we
        // can verify that the preceding card UPDATE is rolled back.
        await db.customStatement(
          'CREATE TRIGGER fail_review_insert '
          'BEFORE INSERT ON reviews '
          "BEGIN SELECT RAISE(ABORT, 'simulated insert failure'); END;",
        );

        await expectLater(
          repository.saveReview(
            card: card,
            newState: ReviewState(
              repetitions: 1,
              intervalDays: 6,
              easeFactor: 2.6,
              dueAt: DateTime.utc(2026, 12, 27, 10, 0),
            ),
            grade: ReviewGrade.easy,
            reviewedAt: DateTime.utc(2026, 12, 21, 10, 0),
          ),
          throwsA(isA<SqliteException>()),
        );

        // Card state must be completely unchanged because the transaction
        // rolled back, and no review row was inserted.
        final after =
            (await repository.watchCardsOfCourse(courseId).first).single;
        expect(after.reviewState, originalState);
        expect(await db.select(db.reviews).get(), isEmpty);
      },
    );
  });
}
