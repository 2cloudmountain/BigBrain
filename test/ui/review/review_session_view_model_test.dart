import 'dart:async';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:big_brain/data/repositories/card_repository.dart';
import 'package:big_brain/data/repositories/course_repository.dart';
import 'package:big_brain/data/repositories/subject_repository.dart';
import 'package:big_brain/data/services/database/app_database.dart';
import 'package:big_brain/domain/models/card.dart';
import 'package:big_brain/domain/models/card_draft.dart';
import 'package:big_brain/domain/models/card_type.dart';
import 'package:big_brain/domain/models/review_grade.dart';
import 'package:big_brain/domain/models/review_state.dart';
import 'package:big_brain/domain/scheduling/sm2_scheduler.dart';
import 'package:big_brain/ui/review/review_session_view_model.dart';

import '../courses/courses_view_model_test.dart' show changeUntil;

/// Repository wrapper that can fail or pause on [saveReview] to test error
/// recovery and double-tap protection.
class _ControllableCardRepository extends CardRepository {
  _ControllableCardRepository(super.db);

  bool failNextSave = false;
  Completer<void>? pendingSave;
  int saveCalls = 0;

  @override
  Future<void> saveReview({
    required Card card,
    required ReviewState newState,
    required ReviewGrade grade,
    required DateTime reviewedAt,
  }) async {
    saveCalls++;
    if (pendingSave != null) {
      await pendingSave!.future;
    }
    if (failNextSave) {
      failNextSave = false;
      throw Exception('Simulated DB failure');
    }
    return super.saveReview(
      card: card,
      newState: newState,
      grade: grade,
      reviewedAt: reviewedAt,
    );
  }
}

void main() {
  late AppDatabase db;
  late SubjectRepository subjects;
  late CourseRepository courses;
  late CardRepository cards;
  late int algebra;
  late int analysis;
  late int groupsCourse;
  late int ringsCourse;
  late int sequencesCourse;

  const scheduler = Sm2Scheduler();

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    subjects = SubjectRepository(db);
    courses = CourseRepository(db);
    cards = CardRepository(db);

    algebra = await subjects.addSubject('Algèbre');
    analysis = await subjects.addSubject('Analyse');

    groupsCourse = await courses.addCourse(
      subjectId: algebra,
      title: 'Groupes',
      content: '',
    );
    ringsCourse = await courses.addCourse(
      subjectId: algebra,
      title: 'Anneaux',
      content: '',
    );
    sequencesCourse = await courses.addCourse(
      subjectId: analysis,
      title: 'Suites',
      content: '',
    );
  });

  tearDown(() async {
    await db.close();
  });

  Future<int> insertCard({
    required int courseId,
    required String front,
    String back = 'Réponse',
    int repetitions = 0,
    int intervalDays = 0,
    double easeFactor = 2.5,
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
            back: back,
            suspended: Value(suspended),
            repetitions: Value(repetitions),
            intervalDays: Value(intervalDays),
            easeFactor: Value(easeFactor),
            dueAt: (dueAt ?? DateTime.utc(2026, 12, 21)).toUtc(),
          ),
        );
  }

  Future<ReviewSessionViewModel> startSession({
    CardRepository? repository,
    int? subjectId,
    required DateTime Function() clock,
    int newCardsPerDay = 20,
  }) async {
    final vm = ReviewSessionViewModel(
      repository ?? cards,
      scheduler,
      subjectId: subjectId,
      clock: clock,
      newCardsPerDay: newCardsPerDay,
    );
    if (vm.state == ReviewSessionState.loading) {
      await changeUntil(vm, () => vm.state != ReviewSessionState.loading);
    }
    return vm;
  }

  test('queue order: due cards first (including due later today), then new '
      'cards; excludes suspended and future due cards', () async {
    // Local 09:00 on 2026-12-21.
    final now = DateTime(2026, 12, 21, 9, 0);

    // Due yesterday.
    await insertCard(
      courseId: groupsCourse,
      front: 'Due yesterday',
      repetitions: 1,
      intervalDays: 1,
      dueAt: DateTime(2026, 12, 20, 15, 0),
    );
    // Due tonight at 20:00 local: must ALREADY be shown at 09:00 local!
    await insertCard(
      courseId: groupsCourse,
      front: 'Due tonight',
      repetitions: 1,
      intervalDays: 1,
      dueAt: DateTime(2026, 12, 21, 20, 0),
    );
    // Due tomorrow at 08:00 local: must NOT appear today.
    await insertCard(
      courseId: groupsCourse,
      front: 'Due tomorrow',
      repetitions: 1,
      intervalDays: 1,
      dueAt: DateTime(2026, 12, 22, 8, 0),
    );
    // Suspended due card: never appears.
    await insertCard(
      courseId: groupsCourse,
      front: 'Suspended due',
      repetitions: 1,
      intervalDays: 1,
      dueAt: DateTime(2026, 12, 19, 10, 0),
      suspended: true,
    );
    // Suspended new card: never appears.
    await insertCard(
      courseId: ringsCourse,
      front: 'Suspended new',
      suspended: true,
    );
    // New cards: "Anneaux" comes before "Groupes".
    await insertCard(courseId: groupsCourse, front: 'New Groupes');
    await insertCard(courseId: ringsCourse, front: 'New Anneaux');

    final vm = await startSession(clock: () => now);
    expect(vm.state, ReviewSessionState.question);
    expect(vm.remaining, 4);

    final seen = <String>[];
    while (vm.state != ReviewSessionState.finished) {
      seen.add(vm.currentCard!.front);
      vm.showAnswer();
      await vm.answer(ReviewGrade.good);
    }

    expect(seen, [
      'Due yesterday',
      'Due tonight',
      'New Anneaux',
      'New Groupes',
    ]);
    vm.dispose();
  });

  test('new cards daily limit: 25 new cards -> 20 today, after 5 answered -> '
      '15 remaining today, next day -> back to 20', () async {
    var currentTime = DateTime(2026, 12, 21, 10, 0);

    await cards.addCards(groupsCourse, [
      for (var i = 1; i <= 25; i++)
        CardDraft(
          type: CardType.memorize,
          context: 'G',
          front: 'Card $i',
          back: 'Back $i',
        ),
    ]);

    // First session: capped at 20 new cards.
    final session1 = await startSession(clock: () => currentTime);
    expect(session1.remaining, 20);

    // Answer 5 new cards today.
    for (var i = 0; i < 5; i++) {
      session1.showAnswer();
      await session1.answer(ReviewGrade.good);
    }
    session1.dispose();

    // Second session the same day: only 15 new cards remain for today
    // (the 5 answered cards are now due tomorrow, not today).
    final session2 = await startSession(clock: () => currentTime);
    expect(session2.remaining, 15);
    session2.dispose();

    // Next day: the 5 previously reviewed cards are now DUE (due tomorrow at
    // 10:00 < endOfTomorrow), AND the daily new-card cap resets to 20 (so all
    // 20 remaining new cards are also included -> 5 due + 20 new = 25).
    currentTime = DateTime(2026, 12, 22, 10, 0);
    final nextDaySession = await startSession(clock: () => currentTime);
    expect(nextDaySession.remaining, 25);
    nextDaySession.dispose();

    // Also verify reset with a small cap (newCardsPerDay: 2).
    final capped = await startSession(
      clock: () => currentTime,
      newCardsPerDay: 2,
    );
    // 5 due cards + 2 new cards = 7.
    expect(capped.remaining, 7);
    capped.dispose();
  });

  test('again puts the card back at the end of the queue with its updated '
      'reviewState and session finishes only when answered otherwise', () async {
    final now = DateTime(2026, 12, 21, 10, 0);
    final id1 = await insertCard(courseId: ringsCourse, front: 'Card 1');
    final id2 = await insertCard(courseId: ringsCourse, front: 'Card 2');

    final vm = await startSession(clock: () => now);
    expect(vm.currentCard!.id, id1);
    expect(vm.remaining, 2);

    // Answer Card 1 with "again": it goes to the back of the queue with its
    // new ReviewState (intervalDays == 1, easeFactor == 1.96).
    vm.showAnswer();
    await vm.answer(ReviewGrade.again);

    expect(vm.state, ReviewSessionState.question);
    expect(vm.currentCard!.id, id2);
    expect(vm.remaining, 2);

    // Answer Card 2 with "good".
    vm.showAnswer();
    await vm.answer(ReviewGrade.good);

    // Card 1 is back, carrying the updated ReviewState from the "again" answer.
    expect(vm.state, ReviewSessionState.question);
    expect(vm.currentCard!.id, id1);
    expect(vm.currentCard!.reviewState.intervalDays, 1);
    expect(vm.currentCard!.reviewState.easeFactor, closeTo(1.96, 1e-9));
    expect(vm.remaining, 1);

    // Answer Card 1 with "hard": now the session finishes.
    vm.showAnswer();
    await vm.answer(ReviewGrade.hard);

    expect(vm.state, ReviewSessionState.finished);
    expect(vm.remaining, 0);
    expect(vm.currentCard, isNull);

    // Summary: 2 distinct cards, 3 total answers.
    expect(vm.distinctCardsReviewed, 2);
    expect(vm.totalAnswers, 3);
    expect(vm.gradeCounts, {
      ReviewGrade.again: 1,
      ReviewGrade.hard: 1,
      ReviewGrade.good: 1,
      ReviewGrade.easy: 0,
    });

    // Only 2 new cards were introduced today (Card 1's second answer had
    // intervalBeforeDays == 1, so it was not double-counted).
    final startOfToday = DateTime(now.year, now.month, now.day).toUtc();
    expect(await cards.countNewCardsReviewedSince(startOfToday), 2);
    vm.dispose();
  });

  test('each answer updates the card and adds exactly one reviews row '
      'with expected values', () async {
    final now = DateTime(2026, 12, 21, 14, 15);
    final cardId = await insertCard(
      courseId: groupsCourse,
      front: 'Q',
      repetitions: 1,
      intervalDays: 1,
      easeFactor: 2.5,
      dueAt: DateTime(2026, 12, 21, 9, 0),
    );

    final vm = await startSession(clock: () => now);
    final beforeState = vm.currentCard!.reviewState;

    vm.showAnswer();
    await vm.answer(ReviewGrade.good);

    final expectedState = scheduler.schedule(
      beforeState,
      ReviewGrade.good,
      now,
    );
    final savedCard =
        (await cards.watchCardsOfCourse(groupsCourse).first).single;
    expect(savedCard.id, cardId);
    expect(savedCard.reviewState, expectedState);

    final reviewRows = await db.select(db.reviews).get();
    expect(reviewRows, hasLength(1));
    final row = reviewRows.single;
    expect(row.cardId, cardId);
    expect(row.reviewedAt, now.toUtc());
    expect(row.grade, ReviewGrade.good.quality);
    expect(row.intervalBeforeDays, 1);
    expect(row.intervalAfterDays, 6);
    vm.dispose();
  });

  test(
    'previewIntervalDays matches what answer() saves and saves nothing',
    () async {
      final now = DateTime(2026, 12, 21, 10, 0);
      await insertCard(
        courseId: groupsCourse,
        front: 'Reviewed twice',
        repetitions: 2,
        intervalDays: 6,
        easeFactor: 2.5,
        dueAt: DateTime(2026, 12, 21, 8, 0),
      );

      final vm = await startSession(clock: () => now);
      vm.showAnswer();

      final previews = {
        for (final grade in ReviewGrade.values)
          grade: vm.previewIntervalDays(grade),
      };
      expect(previews[ReviewGrade.again], 1);
      expect(previews[ReviewGrade.hard], 15);
      expect(previews[ReviewGrade.good], 15);
      expect(previews[ReviewGrade.easy], 15);

      // Calling previewIntervalDays must not write anything to the database.
      expect(await db.select(db.reviews).get(), isEmpty);

      await vm.answer(ReviewGrade.good);
      final saved = (await cards.watchCardsOfCourse(groupsCourse).first).single;
      expect(saved.reviewState.intervalDays, previews[ReviewGrade.good]);
      vm.dispose();
    },
  );

  test('reviewed cards do not come back before their due date, and come back '
      'once the clock moves past it', () async {
    var currentTime = DateTime(2026, 12, 21, 10, 0);
    await insertCard(courseId: groupsCourse, front: 'C1');
    await insertCard(courseId: groupsCourse, front: 'C2');

    // First session: answer both cards "good" -> interval 1 day (due Dec 22).
    final session1 = await startSession(clock: () => currentTime);
    while (session1.state != ReviewSessionState.finished) {
      session1.showAnswer();
      await session1.answer(ReviewGrade.good);
    }
    session1.dispose();

    // Same day, a few hours later: nothing to review.
    currentTime = DateTime(2026, 12, 21, 18, 0);
    final sameDay = await startSession(clock: () => currentTime);
    expect(sameDay.state, ReviewSessionState.empty);
    expect(sameDay.remaining, 0);
    sameDay.dispose();

    // Next day morning (before the exact 10:00 due time, still same local day):
    // both cards are due again!
    currentTime = DateTime(2026, 12, 22, 8, 0);
    final nextDay = await startSession(clock: () => currentTime);
    expect(nextDay.state, ReviewSessionState.question);
    expect(nextDay.remaining, 2);
    nextDay.dispose();
  });

  test(
    'subject filter includes only due and new cards of that subject',
    () async {
      final now = DateTime(2026, 12, 21, 10, 0);
      await insertCard(
        courseId: groupsCourse,
        front: 'Alg due',
        repetitions: 1,
        intervalDays: 1,
        dueAt: DateTime(2026, 12, 20, 10, 0),
      );
      await insertCard(courseId: ringsCourse, front: 'Alg new');
      await insertCard(
        courseId: sequencesCourse,
        front: 'Ana due',
        repetitions: 1,
        intervalDays: 1,
        dueAt: DateTime(2026, 12, 20, 10, 0),
      );
      await insertCard(courseId: sequencesCourse, front: 'Ana new');

      final vm = await startSession(subjectId: analysis, clock: () => now);
      final fronts = <String>[];
      while (vm.state != ReviewSessionState.finished) {
        fronts.add(vm.currentCard!.front);
        vm.showAnswer();
        await vm.answer(ReviewGrade.good);
      }

      expect(fronts, ['Ana due', 'Ana new']);
      vm.dispose();
    },
  );

  test('save error keeps the card in answer state and exposes an error '
      'message without losing the card', () async {
    final repo = _ControllableCardRepository(db)..failNextSave = true;
    final now = DateTime(2026, 12, 21, 10, 0);
    await insertCard(courseId: groupsCourse, front: 'Keep me');

    final vm = await startSession(repository: repo, clock: () => now);
    vm.showAnswer();
    await vm.answer(ReviewGrade.good);

    expect(vm.state, ReviewSessionState.answer);
    expect(vm.isSaving, isFalse);
    expect(vm.currentCard!.front, 'Keep me');
    expect(vm.remaining, 1);
    expect(vm.totalAnswers, 0);
    expect(vm.saveError, "Impossible d'enregistrer la réponse.");

    // Retrying succeeds and finishes the session cleanly.
    await vm.answer(ReviewGrade.good);
    expect(vm.state, ReviewSessionState.finished);
    expect(vm.saveError, isNull);
    expect(vm.totalAnswers, 1);
    vm.dispose();
  });

  test('ignores concurrent answer calls while saving (double-tap guard) and '
      'handles early dispose safely', () async {
    final repo = _ControllableCardRepository(db);
    final now = DateTime(2026, 12, 21, 10, 0);
    await insertCard(courseId: groupsCourse, front: 'Card 1');

    final vm = await startSession(repository: repo, clock: () => now);
    vm.showAnswer();

    repo.pendingSave = Completer<void>();
    final firstCall = vm.answer(ReviewGrade.good);
    expect(vm.isSaving, isTrue);

    // Second call while saving must be ignored.
    await vm.answer(ReviewGrade.easy);
    expect(repo.saveCalls, 1);

    repo.pendingSave!.complete();
    await firstCall;
    expect(vm.state, ReviewSessionState.finished);
    expect(vm.totalAnswers, 1);
    vm.dispose();

    // Disposing right after construction (while _load is still running) must
    // not throw.
    final early = ReviewSessionViewModel(cards, scheduler, clock: () => now);
    early.dispose();
    await pumpEventQueue();
  });
}
