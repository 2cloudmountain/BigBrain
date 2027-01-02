import 'package:drift/drift.dart' show OrderingTerm, Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:big_brain/domain/models/memory_state.dart';
import 'package:big_brain/domain/models/card_phase.dart';
import 'package:big_brain/data/repositories/card_repository.dart';
import 'package:big_brain/data/services/database/app_database.dart';
import 'package:big_brain/domain/models/card.dart';
import 'package:big_brain/domain/models/card_draft.dart';
import 'package:big_brain/domain/models/card_flag.dart';
import 'package:big_brain/domain/models/card_type.dart';
import 'package:big_brain/domain/models/review_grade.dart';
import 'package:big_brain/domain/models/review_state.dart';

import '../../helpers/add_review.dart';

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
      expect(state.phase, CardPhase.newCard);
      expect(state.intervalDays, 0);
      expect(state.memory, isNull);
      expect(state.lastReviewedAt, isNull);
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
                phase: Value(
                  intervalDays > 0 ? CardPhase.review : CardPhase.newCard,
                ),
                scheduledDays: Value(intervalDays),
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
      // New card with past dueAt: excluded (not due).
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
    test('returns non-suspended new cards in the order they were added, '
        'respecting limit and subject filter', () async {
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

      final ringsCards = await repository.watchCardsOfCourse(ringsCourse).first;
      // Mark A2 suspended and A3 reviewed.
      await (db.update(db.cards)..where((c) => c.id.equals(ringsCards[1].id)))
          .write(const CardsCompanion(suspended: Value(true)));
      await (db.update(db.cards)..where((c) => c.id.equals(ringsCards[2].id)))
          .write(const CardsCompanion(phase: Value(CardPhase.review)));

      // limit 0 -> empty list.
      expect(await repository.getNewCards(limit: 0), isEmpty);

      // All subjects: in the order they were added above.
      final allNew = await repository.getNewCards(limit: 10);
      expect(allNew.map((c) => c.front), ['G1', 'G2', 'A1', 'AR1']);

      // Limit caps the result.
      final limited = await repository.getNewCards(limit: 2);
      expect(limited.map((c) => c.front), ['G1', 'G2']);

      // Subject filter.
      final algebraNew = await repository.getNewCards(subjectId: 1, limit: 10);
      expect(algebraNew.map((c) => c.front), ['G1', 'G2', 'A1']);
    });
  });

  group('countNewCardsReviewedBetween', () {
    test('counts only reviews with intervalBeforeDays == 0 '
        'and start <= reviewedAt < end', () async {
      await repository.addCards(courseId, drafts);
      final cards = await repository.watchCardsOfCourse(courseId).first;
      final since = DateTime.utc(2026, 12, 21, 0, 0);

      // Yesterday's new card review: excluded.
      await addReview(
        db,
        ReviewsCompanion.insert(
          cardId: cards[0].id,
          reviewedAt: DateTime.utc(2026, 12, 20, 23, 59, 59),
          grade: ReviewGrade.good.quality,
          intervalBeforeDays: 0,
          intervalAfterDays: 1,
          phaseBefore: const Value(CardPhase.newCard),
        ),
      );
      // Exact boundary at since: included.
      await addReview(
        db,
        ReviewsCompanion.insert(
          cardId: cards[0].id,
          reviewedAt: since,
          grade: ReviewGrade.again.quality,
          intervalBeforeDays: 0,
          intervalAfterDays: 1,
          phaseBefore: const Value(CardPhase.newCard),
        ),
      );
      // Today's second review of the same card (intervalBeforeDays == 1): excluded.
      await addReview(
        db,
        ReviewsCompanion.insert(
          cardId: cards[0].id,
          reviewedAt: DateTime.utc(2026, 12, 21, 10, 0),
          grade: ReviewGrade.good.quality,
          intervalBeforeDays: 1,
          intervalAfterDays: 1,
        ),
      );
      // Today's first review of card 2: included.
      await addReview(
        db,
        ReviewsCompanion.insert(
          cardId: cards[1].id,
          reviewedAt: DateTime.utc(2026, 12, 21, 14, 30),
          grade: ReviewGrade.easy.quality,
          intervalBeforeDays: 0,
          intervalAfterDays: 1,
          phaseBefore: const Value(CardPhase.newCard),
        ),
      );

      // Exact boundary at the end, then a date far ahead (the phone's clock
      // was wrong for a while): both excluded.
      final end = DateTime.utc(2026, 12, 22);
      for (final reviewedAt in [end, DateTime.utc(2027, 6, 1)]) {
        await addReview(
          db,
          ReviewsCompanion.insert(
            cardId: cards[1].id,
            reviewedAt: reviewedAt,
            grade: ReviewGrade.good.quality,
            intervalBeforeDays: 0,
            intervalAfterDays: 1,
            phaseBefore: const Value(CardPhase.newCard),
          ),
        );
      }

      expect(await repository.countNewCardsReviewedBetween(since, end), 2);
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
          phase: CardPhase.review,
          intervalDays: 1,
          memory: const MemoryState(stability: 1, difficulty: 5),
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
        expect(row.phaseBefore, CardPhase.newCard);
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
        reviewState: ReviewState(dueAt: DateTime.utc(2026, 12, 21)),
      );

      await expectLater(
        repository.saveReview(
          card: missingCard,
          newState: missingCard.reviewState.copyWith(
            phase: CardPhase.review,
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
              phase: CardPhase.review,
              intervalDays: 6,
              memory: const MemoryState(stability: 6, difficulty: 5),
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

  group('setSuspended', () {
    test('suspends and reactivates a card while keeping its review state '
        'and excludes it from due and new queries while suspended', () async {
      await repository.addCards(courseId, drafts);
      final initialCards = await repository.watchCardsOfCourse(courseId).first;
      final dueCard = initialCards[0];
      final newCard = initialCards[1];

      final reviewedState = ReviewState(
        phase: CardPhase.review,
        intervalDays: 6,
        memory: const MemoryState(stability: 6, difficulty: 5),
        dueAt: DateTime.utc(2026, 12, 21, 10, 0),
      );
      await repository.saveReview(
        card: dueCard,
        newState: reviewedState,
        grade: ReviewGrade.easy,
        reviewedAt: DateTime.utc(2026, 12, 15, 10, 0),
      );

      final endOfToday = DateTime.utc(2026, 12, 22, 0, 0);
      expect(await repository.getDueCards(before: endOfToday), hasLength(1));
      expect(await repository.getNewCards(limit: 10), hasLength(1));

      // Suspend both cards.
      await repository.setSuspended(dueCard.id, true);
      await repository.setSuspended(newCard.id, true);

      final suspendedCards = await repository
          .watchCardsOfCourse(courseId)
          .first;
      expect(suspendedCards[0].suspended, isTrue);
      expect(suspendedCards[0].reviewState, reviewedState);
      expect(suspendedCards[1].suspended, isTrue);
      expect(await repository.getDueCards(before: endOfToday), isEmpty);
      expect(await repository.getNewCards(limit: 10), isEmpty);

      // Reactivate both cards: review state is still intact.
      await repository.setSuspended(dueCard.id, false);
      await repository.setSuspended(newCard.id, false);

      final reactivated = await repository.watchCardsOfCourse(courseId).first;
      expect(reactivated[0].suspended, isFalse);
      expect(reactivated[0].reviewState, reviewedState);
      expect(await repository.getDueCards(before: endOfToday), hasLength(1));
      expect(await repository.getNewCards(limit: 10), hasLength(1));
    });
  });

  group('deleteCard and restoreCard', () {
    test('deleteCard cascades reviews and restoreCard gives back the '
        'identical card and review history with the same ids', () async {
      await repository.addCards(courseId, drafts);
      final initialCards = await repository.watchCardsOfCourse(courseId).first;
      final card1 = initialCards[0];
      final card2 = initialCards[1];

      // Give card1 two reviews and card2 one review so we verify card2 is
      // untouched by card1's deletion.
      final state1 = ReviewState(
        phase: CardPhase.review,
        intervalDays: 1,
        memory: const MemoryState(stability: 1, difficulty: 5),
        dueAt: DateTime.utc(2026, 12, 20, 9, 0),
      );
      await repository.saveReview(
        card: card1,
        newState: state1,
        grade: ReviewGrade.good,
        reviewedAt: DateTime.utc(2026, 12, 19, 9, 0),
      );
      final state2 = ReviewState(
        phase: CardPhase.review,
        intervalDays: 6,
        memory: const MemoryState(stability: 6, difficulty: 5),
        dueAt: DateTime.utc(2026, 12, 26, 9, 0),
      );
      await repository.saveReview(
        card: card1.copyWith(reviewState: state1),
        newState: state2,
        grade: ReviewGrade.easy,
        reviewedAt: DateTime.utc(2026, 12, 20, 9, 0),
      );
      await repository.setSuspended(card1.id, true);

      await repository.saveReview(
        card: card2,
        newState: state1,
        grade: ReviewGrade.good,
        reviewedAt: DateTime.utc(2026, 12, 20, 12, 0),
      );

      final beforeCard1Row = await (db.select(
        db.cards,
      )..where((c) => c.id.equals(card1.id))).getSingle();
      final beforeCard1Reviews =
          await (db.select(db.reviews)
                ..where((r) => r.cardId.equals(card1.id))
                ..orderBy([(r) => OrderingTerm.asc(r.id)]))
              .get();
      expect(beforeCard1Reviews, hasLength(2));

      final deleted = await repository.deleteCard(card1.id);

      // Card 1 and its reviews are gone; card 2 and its review remain.
      final remainingCards = await repository
          .watchCardsOfCourse(courseId)
          .first;
      expect(remainingCards.map((c) => c.id), [card2.id]);
      final remainingReviews = await db.select(db.reviews).get();
      expect(remainingReviews.map((r) => r.cardId), [card2.id]);

      // Restore card 1: exact same card row and exact same review rows.
      await repository.restoreCard(deleted);

      final restoredCard1Row = await (db.select(
        db.cards,
      )..where((c) => c.id.equals(card1.id))).getSingle();
      final restoredCard1Reviews =
          await (db.select(db.reviews)
                ..where((r) => r.cardId.equals(card1.id))
                ..orderBy([(r) => OrderingTerm.asc(r.id)]))
              .get();

      expect(restoredCard1Row, equals(beforeCard1Row));
      expect(restoredCard1Reviews, equals(beforeCard1Reviews));
    });

    test(
      'restoreCard fails cleanly when the course was deleted meanwhile',
      () async {
        await repository.addCards(courseId, [drafts.first]);
        final card =
            (await repository.watchCardsOfCourse(courseId).first).single;

        final deleted = await repository.deleteCard(card.id);
        await (db.delete(db.courses)..where((c) => c.id.equals(courseId))).go();

        await expectLater(
          repository.restoreCard(deleted),
          throwsA(isA<SqliteException>()),
        );
        expect(await db.select(db.cards).get(), isEmpty);
        expect(await db.select(db.reviews).get(), isEmpty);
      },
    );
  });

  group('watchReviewCount', () {
    test('counts due cards, capped new cards, excludes suspended and future '
        'cards, and re-emits on saveReview, suspend, delete, restore and '
        'reviews-only changes', () async {
      final startOfToday = DateTime.utc(2026, 12, 21, 0, 0);
      final endOfToday = DateTime.utc(2026, 12, 22, 0, 0);

      Future<int> insertCard({
        required String front,
        int intervalDays = 0,
        DateTime? dueAt,
        bool suspended = false,
      }) {
        return db
            .into(db.cards)
            .insert(
              CardsCompanion.insert(
                courseId: courseId,
                type: CardType.memorize,
                context: 'Test',
                front: front,
                back: 'Back',
                suspended: Value(suspended),
                phase: Value(
                  intervalDays > 0 ? CardPhase.review : CardPhase.newCard,
                ),
                scheduledDays: Value(intervalDays),
                dueAt: dueAt ?? DateTime.utc(2026, 12, 21, 8, 0),
              ),
            );
      }

      // 1 due card, 1 future card, 1 suspended due card, 3 new cards,
      // 1 suspended new card. With newCardsPerDay = 2: 1 due + min(3, 2) = 3.
      final dueId = await insertCard(
        front: 'Due',
        intervalDays: 1,
        dueAt: DateTime.utc(2026, 12, 21, 18, 0),
      );
      await insertCard(
        front: 'Future',
        intervalDays: 2,
        dueAt: DateTime.utc(2026, 12, 22, 0, 0),
      );
      await insertCard(
        front: 'Suspended due',
        intervalDays: 1,
        dueAt: DateTime.utc(2026, 12, 20, 10, 0),
        suspended: true,
      );
      final newId1 = await insertCard(front: 'New 1');
      await insertCard(front: 'New 2');
      await insertCard(front: 'New 3');
      await insertCard(front: 'Suspended new', suspended: true);

      final emissions = <int>[];
      final sub = repository
          .watchReviewCount(
            startOfToday: startOfToday,
            endOfToday: endOfToday,
            newCardsPerDay: 2,
          )
          .listen(emissions.add);
      addTearDown(sub.cancel);

      Future<int> nextCount(Future<void> Function() action) async {
        final before = emissions.length;
        await action();
        while (emissions.length == before) {
          await pumpEventQueue();
        }
        return emissions.last;
      }

      // Initial emission: 1 due + 2 new (capped at 2) = 3.
      while (emissions.isEmpty) {
        await pumpEventQueue();
      }
      expect(emissions.last, 3);

      // saveReview on New 1 (moves dueAt to tomorrow, inserts review with
      // phaseBefore newCard -> quota drops to 1): 1 due + 1 new = 2.
      final allCards = await repository.watchCardsOfCourse(courseId).first;
      final newCard1 = allCards.firstWhere((c) => c.id == newId1);
      expect(
        await nextCount(
          () => repository.saveReview(
            card: newCard1,
            newState: ReviewState(
              phase: CardPhase.review,
              intervalDays: 1,
              memory: const MemoryState(stability: 1, difficulty: 5),
              dueAt: DateTime.utc(2026, 12, 22, 10, 0),
            ),
            grade: ReviewGrade.good,
            reviewedAt: DateTime.utc(2026, 12, 21, 10, 0),
          ),
        ),
        2,
      );

      // Suspend the due card -> 0 due + 1 new = 1.
      expect(await nextCount(() => repository.setSuspended(dueId, true)), 1);

      // Reactivate the due card -> 1 due + 1 new = 2.
      expect(await nextCount(() => repository.setSuspended(dueId, false)), 2);

      // Delete the due card -> 0 due + 1 new = 1.
      late DeletedCard deleted;
      expect(
        await nextCount(() async {
          deleted = await repository.deleteCard(dueId);
        }),
        1,
      );

      // Restore the due card -> 1 due + 1 new = 2.
      expect(await nextCount(() => repository.restoreCard(deleted)), 2);

      // Inserting a review row directly (no change of the cards)
      // uses up the remaining daily new-card quota -> 1 due + 0 new = 1.
      expect(
        await nextCount(
          () => addReview(
            db,
            ReviewsCompanion.insert(
              cardId: dueId,
              reviewedAt: DateTime.utc(2026, 12, 21, 12, 0),
              grade: ReviewGrade.good.quality,
              intervalBeforeDays: 0,
              intervalAfterDays: 1,
              phaseBefore: const Value(CardPhase.newCard),
            ),
          ),
        ),
        1,
      );
    });
  });

  /// Inserts a card already reviewed once, due at [dueAt].
  Future<int> insertReviewedCard(String front, DateTime dueAt) {
    return db
        .into(db.cards)
        .insert(
          CardsCompanion.insert(
            courseId: courseId,
            type: CardType.memorize,
            context: 'Test',
            front: front,
            back: 'Back',
            phase: const Value(CardPhase.review),
            scheduledDays: const Value(1),
            dueAt: dueAt,
          ),
        );
  }

  test('getDueCards of one subject puts the oldest due date first', () async {
    // Inserted in the "wrong" order, so sorting by id would fail.
    await insertReviewedCard('Second', DateTime.utc(2026, 12, 21));
    await insertReviewedCard('First', DateTime.utc(2026, 12, 20));

    final due = await repository.getDueCards(
      subjectId: 1,
      before: DateTime.utc(2026, 12, 22),
    );

    expect(due.map((c) => c.front), ['First', 'Second']);
  });

  test(
    'restoreCard restores nothing when the history cannot be restored',
    () async {
      final id = await insertReviewedCard('Card', DateTime.utc(2026, 12, 21));
      final card = (await repository.watchCardsOfCourse(courseId).first).single;
      await repository.saveReview(
        card: card,
        newState: card.reviewState,
        grade: ReviewGrade.good,
        reviewedAt: DateTime.utc(2026, 12, 21),
      );
      final deleted = await repository.deleteCard(id);
      // Same trick as for saveReview: every insertion into reviews fails.
      await db.customStatement(
        'CREATE TRIGGER fail_review_insert BEFORE INSERT ON reviews '
        "BEGIN SELECT RAISE(ABORT, 'simulated insert failure'); END;",
      );

      await expectLater(
        repository.restoreCard(deleted),
        throwsA(isA<SqliteException>()),
      );

      expect(await db.select(db.cards).get(), isEmpty);
    },
  );

  test('watchReviewCount still counts the due cards when more new cards were '
      'introduced than the limit', () async {
    final id = await insertReviewedCard('Due', DateTime.utc(2026, 12, 21));
    // 2 new cards introduced today, with a limit of 1 (lowered meanwhile).
    for (var i = 0; i < 2; i++) {
      await db
          .into(db.reviews)
          .insert(
            ReviewsCompanion.insert(
              cardId: id,
              reviewedAt: DateTime.utc(2026, 12, 21, 9),
              grade: ReviewGrade.good.quality,
              intervalBeforeDays: 0,
              intervalAfterDays: 1,
              phaseBefore: const Value(CardPhase.newCard),
            ),
          );
    }

    final count = await repository
        .watchReviewCount(
          startOfToday: DateTime.utc(2026, 12, 21),
          endOfToday: DateTime.utc(2026, 12, 22),
          newCardsPerDay: 1,
        )
        .first;

    expect(count, 1);
  });

  test('only the first answer of a new card counts in the daily limit: not its '
      'next steps, nor the history made with SM-2', () async {
    final id = await insertReviewedCard('Card', DateTime.utc(2026, 12, 21));
    for (final phase in [null, ...CardPhase.values]) {
      await addReview(
        db,
        ReviewsCompanion.insert(
          cardId: id,
          reviewedAt: DateTime.utc(2026, 12, 21, 9),
          grade: ReviewGrade.good.quality,
          intervalBeforeDays: 0,
          intervalAfterDays: 0,
          phaseBefore: Value(phase),
        ),
      );
    }
    expect(
      await repository.countNewCardsReviewedBetween(
        DateTime.utc(2026, 12, 21),
        DateTime.utc(2026, 12, 22),
      ),
      1,
    );
  });

  test('a card learned today counts once in the daily limit, even deleted, '
      'unless its grade is cancelled', () async {
    await repository.addCards(courseId, drafts);
    final start = DateTime.utc(2026, 12, 21);
    final end = DateTime.utc(2026, 12, 22);
    Future<int> count() => repository.countNewCardsReviewedBetween(start, end);
    Future<int> remaining() => repository
        .watchReviewCount(
          startOfToday: start,
          endOfToday: end,
          newCardsPerDay: 1,
        )
        .first;
    final card = (await repository.getNewCards(limit: 1)).single;
    Future<int> learn() => repository.saveReview(
      card: card,
      newState: ReviewState(
        phase: CardPhase.review,
        intervalDays: 4,
        memory: const MemoryState(stability: 4, difficulty: 5),
        dueAt: DateTime.utc(2026, 12, 25, 12),
      ),
      grade: ReviewGrade.easy,
      reviewedAt: DateTime.utc(2026, 12, 21, 10),
    );
    expect((await count(), await remaining()), (0, 1));

    final review = await learn();
    expect((await count(), await remaining()), (1, 0));
    await repository.undoReview(reviewId: review, cardBefore: card);
    expect((await count(), await remaining()), (0, 1));

    await learn();
    final deleted = await repository.deleteCard(card.id);
    expect((await count(), await remaining()), (1, 0));
    await repository.restoreCard(deleted);
    expect((await count(), await remaining()), (1, 0));
    // Its course, with all its cards.
    await (db.delete(db.courses)..where((c) => c.id.equals(courseId))).go();
    expect(await count(), 1);
  });

  test('undoReview throws and changes nothing if the review is gone', () async {
    await insertReviewedCard('Card', DateTime.utc(2026, 12, 21));
    final card = (await repository.watchCardsOfCourse(courseId).first).single;
    await expectLater(
      repository.undoReview(
        reviewId: 99,
        cardBefore: card.copyWith(
          reviewState: card.reviewState.copyWith(intervalDays: 50),
        ),
      ),
      throwsStateError,
    );
    final after = (await repository.watchCardsOfCourse(courseId).first).single;
    expect(after.reviewState, card.reviewState);
  });

  test('cards of a subject: courses in French order, cards of courses with '
      'the same title in order of id', () async {
    Future<int> addCourse(String title) => db
        .into(db.courses)
        .insert(
          CoursesCompanion.insert(
            subjectId: 1,
            title: title,
            content: 'Texte',
            createdAt: DateTime.utc(2026, 11, 28),
          ),
        );
    Future<void> addCard(int course, String front) => repository.addCards(
      course,
      [CardDraft(type: CardType.memorize, context: '', front: front, back: '')],
    );
    final ten = await addCourse('Chapitre 10');
    final two = await addCourse('Chapitre 2');
    final sameTitle = await addCourse('Chapitre 2');
    await addCard(ten, 'a');
    await addCard(two, 'b');
    await addCard(sameTitle, 'c');
    await addCard(two, 'd');

    final cards = await repository.watchCardsOfSubject(1).first;
    expect(cards.map((card) => card.front), ['b', 'c', 'd', 'a']);
  });

  test('updateCardContent keeps the review state, history and the other '
      'cards', () async {
    await repository.addCards(courseId, drafts);
    final before = await db.select(db.cards).get();
    final cardId = before.first.id;
    final reviewedAt = DateTime.utc(2026, 12, 1);
    await repository.saveReview(
      card: await repository.getCard(cardId),
      newState: ReviewState(
        phase: CardPhase.relearning,
        step: 1,
        intervalDays: 6,
        memory: const MemoryState(stability: 6, difficulty: 7),
        lastReviewedAt: reviewedAt,
        dueAt: DateTime.utc(2026, 12, 7),
      ),
      grade: ReviewGrade.good,
      reviewedAt: reviewedAt,
    );
    await repository.setSuspended(cardId, true);
    final reviewed = (await db.select(db.cards).get()).first;
    final reviews = await db.select(db.reviews).get();

    await repository.updateCardContent(
      cardId,
      const CardDraft(
        type: CardType.understand,
        context: '',
        front: r'Neuf $x$',
        back: 'Verso neuf',
        flag: CardFlag.uncertain,
      ),
    );

    final after = await db.select(db.cards).get();
    // The whole row: any other column that changed would fail here.
    expect(
      after.first,
      reviewed.copyWith(
        type: CardType.understand,
        context: '',
        front: r'Neuf $x$',
        back: 'Verso neuf',
        flag: CardFlag.uncertain,
      ),
    );
    expect(after.last, before.last);
    expect(await db.select(db.reviews).get(), reviews);
  });

  test('getCard and updateCardContent throw if the card is gone', () async {
    await expectLater(repository.getCard(99), throwsStateError);
    await expectLater(
      repository.updateCardContent(99, drafts.first),
      throwsStateError,
    );
  });
}
