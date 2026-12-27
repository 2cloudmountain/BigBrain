import 'dart:async';

import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:big_brain/data/repositories/card_repository.dart';
import 'package:big_brain/data/repositories/course_repository.dart';
import 'package:big_brain/data/repositories/settings_repository.dart';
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

/// Repository wrapper that can fail or pause on writes to test error recovery,
/// double-tap protection, and undo-during-save races.
class _ControllableCardRepository extends CardRepository {
  _ControllableCardRepository(super.db);

  bool failNextSave = false;
  bool failNextSuspend = false;
  bool failNextDelete = false;
  bool failNextRestore = false;
  bool failNextUndo = false;
  bool failLoad = false;
  Completer<void>? pendingSave;
  Completer<void>? pendingSuspend;
  Completer<void>? pendingDelete;
  Completer<void>? pendingRestore;
  int saveCalls = 0;
  int suspendCalls = 0;
  int deleteCalls = 0;

  @override
  Future<List<Card>> getDueCards({
    int? subjectId,
    List<int>? courseIds,
    required DateTime before,
  }) {
    if (failLoad) throw Exception('Simulated load failure');
    return super.getDueCards(
      subjectId: subjectId,
      courseIds: courseIds,
      before: before,
    );
  }

  @override
  Future<int> saveReview({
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

  @override
  Future<void> undoReview({
    required int reviewId,
    required Card cardBefore,
  }) async {
    if (failNextUndo) {
      failNextUndo = false;
      throw Exception('Simulated undo failure');
    }
    return super.undoReview(reviewId: reviewId, cardBefore: cardBefore);
  }

  @override
  Future<void> setSuspended(int cardId, bool suspended) async {
    suspendCalls++;
    if (pendingSuspend != null) {
      await pendingSuspend!.future;
    }
    if (failNextSuspend) {
      failNextSuspend = false;
      throw Exception('Simulated suspend failure');
    }
    return super.setSuspended(cardId, suspended);
  }

  @override
  Future<DeletedCard> deleteCard(int cardId) async {
    deleteCalls++;
    if (pendingDelete != null) {
      await pendingDelete!.future;
    }
    if (failNextDelete) {
      failNextDelete = false;
      throw Exception('Simulated delete failure');
    }
    return super.deleteCard(cardId);
  }

  @override
  Future<void> restoreCard(DeletedCard deleted) async {
    if (pendingRestore != null) {
      await pendingRestore!.future;
    }
    if (failNextRestore) {
      failNextRestore = false;
      throw Exception('Simulated restore failure');
    }
    return super.restoreCard(deleted);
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
    final settings = SettingsRepository(db);
    await settings.setNewCardsPerDay(newCardsPerDay);
    final vm = ReviewSessionViewModel(
      repository ?? cards,
      scheduler,
      settings,
      subjectId: subjectId,
      clock: clock,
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
    // Added in this order: it is the one of the session (the titles of the
    // courses do not matter).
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
      'New Groupes',
      'New Anneaux',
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
    final endOfToday = startOfToday.add(const Duration(days: 1));
    expect(
      await cards.countNewCardsReviewedBetween(startOfToday, endOfToday),
      2,
    );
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
    final early = ReviewSessionViewModel(
      cards,
      scheduler,
      SettingsRepository(db),
      clock: () => now,
    );
    early.dispose();
    await pumpEventQueue();
  });

  test('a loading failure is an error, not an empty session', () async {
    final repo = _ControllableCardRepository(db)..failLoad = true;
    final vm = await startSession(
      repository: repo,
      clock: () => DateTime(2026, 12, 21, 10),
    );
    expect(vm.state, ReviewSessionState.error);
    vm.dispose();
  });

  // The user taps a grade, then "back" before the database has answered.
  // Without the _isDisposed checks, notifyListeners would throw here.
  for (final fails in [false, true]) {
    test('closing during a save that ${fails ? 'fails' : 'works'} causes no '
        'error', () async {
      final repo = _ControllableCardRepository(db)
        ..pendingSave = Completer<void>()
        ..failNextSave = fails;
      await insertCard(courseId: groupsCourse, front: 'Card');
      final vm = await startSession(
        repository: repo,
        clock: () => DateTime(2026, 12, 21, 10),
      );
      vm.showAnswer();
      final answering = vm.answer(ReviewGrade.good);

      vm.dispose();
      repo.pendingSave!.complete();
      await answering;

      expect(await db.select(db.reviews).get(), hasLength(fails ? 0 : 1));
    });
  }

  group('suspend and delete during review', () {
    test('suspend removes card without changing counts, transitions to empty '
        'when 0 answers and finished when >= 1 answer, and undo puts it back '
        'at the end with its current reviewState', () async {
      final now = DateTime(2026, 12, 21, 10, 0);
      final id1 = await insertCard(courseId: ringsCourse, front: 'Card 1');
      final id2 = await insertCard(courseId: ringsCourse, front: 'Card 2');

      final vm = await startSession(clock: () => now);

      // Suspend Card 1 from the answer side: moves to Card 2 (question), no counts.
      vm.showAnswer();
      final suspended1 = await vm.suspendCurrentCard();
      expect(suspended1.error, isNull);
      expect(suspended1.card!.id, id1);
      expect(vm.state, ReviewSessionState.question);
      expect(vm.currentCard!.id, id2);
      expect(vm.remaining, 1);
      expect(vm.totalAnswers, 0);
      expect(vm.distinctCardsReviewed, 0);
      expect(
        (await cards.watchCardsOfCourse(ringsCourse).first)
            .firstWhere((c) => c.id == id1)
            .suspended,
        isTrue,
      );

      // Suspend Card 2 too -> queue empty with 0 answers -> empty state.
      final suspended2 = await vm.suspendCurrentCard();
      expect(suspended2.error, isNull);
      expect(vm.state, ReviewSessionState.empty);
      expect(vm.totalAnswers, 0);

      // Undo suspend on Card 2 -> returns from empty to question.
      expect(await vm.undoSuspend(suspended2.card!), isNull);
      expect(vm.state, ReviewSessionState.question);
      expect(vm.currentCard!.id, id2);

      // Undo suspend on Card 1 -> appended at END (after Card 2).
      expect(await vm.undoSuspend(suspended1.card!), isNull);
      expect(vm.currentCard!.id, id2);
      expect(vm.remaining, 2);

      // Answer Card 2 with "again" so its reviewState updates, then suspend
      // Card 1, then suspend Card 2 -> finished (because 1 answer was given).
      vm.showAnswer();
      await vm.answer(ReviewGrade.again);
      expect(vm.currentCard!.id, id1);

      await vm.suspendCurrentCard();
      expect(vm.currentCard!.id, id2);
      final updatedState = vm.currentCard!.reviewState;
      expect(updatedState.intervalDays, 1);
      expect(updatedState.easeFactor, closeTo(1.96, 1e-9));

      final suspended2Again = await vm.suspendCurrentCard();
      expect(vm.state, ReviewSessionState.finished);
      expect(vm.totalAnswers, 1);

      // Undo after finished -> returns to question with updated reviewState!
      expect(await vm.undoSuspend(suspended2Again.card!), isNull);
      expect(vm.state, ReviewSessionState.question);
      expect(vm.currentCard!.id, id2);
      expect(vm.currentCard!.reviewState, updatedState);

      vm.dispose();
    });

    test('delete removes card and history without changing counts, and undo '
        'restores both in DB and at the end of the queue', () async {
      final now = DateTime(2026, 12, 21, 10, 0);
      final id1 = await insertCard(courseId: ringsCourse, front: 'Card 1');
      final id2 = await insertCard(courseId: ringsCourse, front: 'Card 2');

      final vm = await startSession(clock: () => now);

      // Answer Card 1 with "again" so it has a review row and moves to end.
      vm.showAnswer();
      await vm.answer(ReviewGrade.again);
      // Answer Card 2 with "good" so Card 1 is back in front.
      vm.showAnswer();
      await vm.answer(ReviewGrade.good);
      expect(vm.currentCard!.id, id1);
      final stateBeforeDelete = vm.currentCard!.reviewState;
      final reviewsBefore = await (db.select(
        db.reviews,
      )..where((r) => r.cardId.equals(id1))).get();
      expect(reviewsBefore, hasLength(1));

      // Delete Card 1 -> queue empty with 2 answers -> finished.
      final deleteResult = await vm.deleteCurrentCard();
      expect(deleteResult.error, isNull);
      expect(vm.state, ReviewSessionState.finished);
      expect(vm.totalAnswers, 2);
      expect(
        await (db.select(db.cards)..where((c) => c.id.equals(id1))).get(),
        isEmpty,
      );
      expect(
        await (db.select(db.reviews)..where((r) => r.cardId.equals(id1))).get(),
        isEmpty,
      );

      // Undo delete after finished -> restores DB rows and returns to question.
      expect(
        await vm.undoDelete(deleteResult.deleted!, deleteResult.card!),
        isNull,
      );
      expect(vm.state, ReviewSessionState.question);
      expect(vm.currentCard!.id, id1);
      expect(vm.currentCard!.reviewState, stateBeforeDelete);
      expect(
        await (db.select(db.reviews)..where((r) => r.cardId.equals(id1))).get(),
        equals(reviewsBefore),
      );
      expect(id2, isNot(equals(id1)));

      vm.dispose();
    });

    test(
      'undo works after dispose without throwing or calling notifyListeners',
      () async {
        final now = DateTime(2026, 12, 21, 10, 0);
        final id1 = await insertCard(courseId: ringsCourse, front: 'Card 1');
        final id2 = await insertCard(courseId: ringsCourse, front: 'Card 2');

        final vm = await startSession(clock: () => now);
        var notificationsAfterDispose = 0;

        final suspended = await vm.suspendCurrentCard();
        final deleted = await vm.deleteCurrentCard();

        vm.addListener(() => notificationsAfterDispose++);
        vm.dispose();

        // Both undos still persist to SQLite after dispose.
        expect(await vm.undoSuspend(suspended.card!), isNull);
        expect(await vm.undoDelete(deleted.deleted!, deleted.card!), isNull);
        expect(notificationsAfterDispose, 0);

        final dbCards = await cards.watchCardsOfCourse(ringsCourse).first;
        expect(dbCards.map((c) => c.id), unorderedEquals([id1, id2]));
        expect(dbCards.firstWhere((c) => c.id == id1).suspended, isFalse);
      },
    );

    test(
      'actions are ignored while isSaving, and undo during an in-flight '
      'answer never removes the wrong card (both completion orders)',
      () async {
        final repo = _ControllableCardRepository(db);
        final now = DateTime(2026, 12, 21, 10, 0);
        final id1 = await insertCard(courseId: ringsCourse, front: 'Card 1');
        final id2 = await insertCard(courseId: ringsCourse, front: 'Card 2');

        final vm = await startSession(repository: repo, clock: () => now);

        // Pause suspendCurrentCard to verify isSaving guards all actions.
        repo.pendingSuspend = Completer<void>();
        final suspendFuture = vm.suspendCurrentCard();
        expect(vm.isSaving, isTrue);

        vm.showAnswer();
        expect(vm.state, ReviewSessionState.question);
        await vm.suspendCurrentCard();
        await vm.deleteCurrentCard();
        expect(repo.suspendCalls, 1);
        expect(repo.deleteCalls, 0);

        repo.pendingSuspend!.complete();
        repo.pendingSuspend = null;
        final suspended1 = await suspendFuture;
        expect(vm.isSaving, isFalse);
        expect(vm.currentCard!.id, id2);

        // Case 1: answer(Card 2) is in flight; undoSuspend(Card 1) completes
        // BEFORE answer finishes. answer must still remove Card 2 (not Card 1)
        // and transition to question with Card 1.
        vm.showAnswer();
        repo.pendingSave = Completer<void>();
        final answerFuture = vm.answer(ReviewGrade.good);
        expect(vm.isSaving, isTrue);

        expect(await vm.undoSuspend(suspended1.card!), isNull);
        // Card 2 is still being saved on screen; Card 1 was queued at the end.
        expect(vm.currentCard!.id, id2);
        expect(vm.remaining, 2);
        expect(vm.state, ReviewSessionState.answer);

        repo.pendingSave!.complete();
        repo.pendingSave = null;
        await answerFuture;

        expect(vm.isSaving, isFalse);
        expect(vm.state, ReviewSessionState.question);
        expect(vm.currentCard!.id, id1);
        expect(vm.remaining, 1);

        // Case 2: delete(Card 1) -> queue empty, then undoDelete while a save
        // finishes BEFORE undoDelete completes.
        final id3 = await insertCard(courseId: ringsCourse, front: 'Card 3');
        final vm2 = await startSession(repository: repo, clock: () => now);
        // Queue is [Card 1, Card 3].
        final del1 = await vm2.deleteCurrentCard();
        expect(vm2.currentCard!.id, id3);

        vm2.showAnswer();
        repo.pendingSave = Completer<void>();
        repo.pendingRestore = Completer<void>();

        final answerCard3 = vm2.answer(ReviewGrade.good);
        final undoCard1 = vm2.undoDelete(del1.deleted!, del1.card!);

        // Answer finishes FIRST -> session temporarily finished.
        repo.pendingSave!.complete();
        repo.pendingSave = null;
        await answerCard3;
        expect(vm2.state, ReviewSessionState.finished);

        // Undo finishes SECOND -> session returns to question with Card 1.
        repo.pendingRestore!.complete();
        repo.pendingRestore = null;
        expect(await undoCard1, isNull);
        expect(vm2.state, ReviewSessionState.question);
        expect(vm2.currentCard!.id, id1);

        vm.dispose();
        vm2.dispose();
      },
    );

    test('database failures leave the card where it is and return a French '
        'error message', () async {
      final repo = _ControllableCardRepository(db);
      final now = DateTime(2026, 12, 21, 10, 0);
      final id1 = await insertCard(courseId: ringsCourse, front: 'Keep me');

      final vm = await startSession(repository: repo, clock: () => now);
      vm.showAnswer();

      repo.failNextSuspend = true;
      final suspendErr = await vm.suspendCurrentCard();
      expect(suspendErr.card, isNull);
      expect(suspendErr.error, 'Impossible de suspendre la fiche.');
      expect(vm.isSaving, isFalse);
      expect(vm.state, ReviewSessionState.answer);
      expect(vm.currentCard!.id, id1);

      repo.failNextDelete = true;
      final deleteErr = await vm.deleteCurrentCard();
      expect(deleteErr.deleted, isNull);
      expect(deleteErr.error, 'Impossible de supprimer la fiche.');
      expect(vm.isSaving, isFalse);
      expect(vm.state, ReviewSessionState.answer);
      expect(vm.currentCard!.id, id1);

      // Delete succeeds, then course is deleted -> undoDelete fails cleanly.
      final okDelete = await vm.deleteCurrentCard();
      expect(okDelete.deleted, isNotNull);
      await courses.deleteCourse(ringsCourse);
      expect(
        await vm.undoDelete(okDelete.deleted!, okDelete.card!),
        'Impossible de restaurer la fiche.',
      );
      expect(vm.state, ReviewSessionState.empty);

      vm.dispose();
    });
  });

  group('undoLastAnswer', () {
    final now = DateTime(2026, 12, 21, 10);

    Future<ReviewSessionViewModel> start(
      CardRepository repository, {
      int count = 2,
    }) async {
      for (var i = 1; i <= count; i++) {
        await insertCard(courseId: groupsCourse, front: 'Card $i');
      }
      return startSession(repository: repository, clock: () => now);
    }

    Future<void> grade(ReviewSessionViewModel vm, ReviewGrade grade) {
      vm.showAnswer();
      return vm.answer(grade);
    }

    test('gives the card back its state and shows its answer again', () async {
      final vm = await start(cards);
      final before = vm.currentCard!;
      expect(vm.canUndoLastAnswer, isFalse);

      await grade(vm, ReviewGrade.again);
      expect(vm.canUndoLastAnswer, isTrue);
      expect(await vm.undoLastAnswer(), isNull);

      expect(vm.state, ReviewSessionState.answer);
      expect(vm.currentCard!.id, before.id);
      // Not twice in the queue ("again" had put it at the end).
      expect(vm.remaining, 2);
      expect(vm.totalAnswers, 0);
      expect(vm.distinctCardsReviewed, 0);
      expect(vm.gradeCounts[ReviewGrade.again], 0);
      expect(vm.canUndoLastAnswer, isFalse);
      expect(await db.select(db.reviews).get(), isEmpty);
      final saved = (await cards.watchCardsOfCourse(groupsCourse).first).first;
      expect(saved.reviewState, before.reviewState);

      // Graded again: the cancelled failure left no trace on the ease.
      await vm.answer(ReviewGrade.again);
      final row = (await db.select(db.cards).get()).first;
      expect(row.easeFactor, closeTo(1.96, 1e-9));
      vm.dispose();
    });

    test('works from the summary screen', () async {
      final vm = await start(cards, count: 1);
      await grade(vm, ReviewGrade.easy);
      expect(vm.state, ReviewSessionState.finished);

      await vm.undoLastAnswer();

      expect(vm.state, ReviewSessionState.answer);
      expect(vm.remaining, 1);
      vm.dispose();
    });

    test('keeps the count of a card already answered before', () async {
      final vm = await start(cards, count: 1);
      await grade(vm, ReviewGrade.again);
      await grade(vm, ReviewGrade.good);
      await vm.undoLastAnswer();
      expect(vm.distinctCardsReviewed, 1);
      expect(vm.totalAnswers, 1);
      expect(await db.select(db.reviews).get(), hasLength(1));
      vm.dispose();
    });

    test('is no longer possible once the card is deleted', () async {
      final vm = await start(cards, count: 1);
      await grade(vm, ReviewGrade.again);
      await vm.deleteCurrentCard();
      expect(vm.canUndoLastAnswer, isFalse);
      vm.dispose();
    });

    test('a failure returns a message and changes nothing', () async {
      final repo = _ControllableCardRepository(db)..failNextUndo = true;
      final vm = await start(repo);
      await grade(vm, ReviewGrade.good);

      expect(await vm.undoLastAnswer(), isNotNull);

      expect(vm.totalAnswers, 1);
      expect(vm.isSaving, isFalse);
      expect(vm.canUndoLastAnswer, isTrue); // Can be tried again.
      expect(await db.select(db.reviews).get(), hasLength(1));
      vm.dispose();
    });
  });

  test('only the first "again" of the session lowers the ease', () async {
    await insertCard(courseId: groupsCourse, front: 'Card');
    final vm = await startSession(
      repository: cards,
      clock: () => DateTime(2026, 12, 21, 10),
    );
    for (var i = 0; i < 3; i++) {
      vm.showAnswer();
      await vm.answer(ReviewGrade.again);
    }
    final row = (await db.select(db.cards).get()).single;
    expect(row.easeFactor, closeTo(2.5 - 0.54, 1e-9));
    // The history still keeps the 3 answers.
    expect(await db.select(db.reviews).get(), hasLength(3));
    vm.dispose();
  });

  test('applyEdit replaces the content in the queue and in the last answer, '
      'without touching the review states', () async {
    final now = DateTime(2026, 12, 21, 9);
    await insertCard(courseId: groupsCourse, front: 'Q1');
    await insertCard(courseId: groupsCourse, front: 'Q2');
    final vm = await startSession(clock: () => now);
    vm.showAnswer();
    await vm.answer(ReviewGrade.again); // Q1 goes to the end of the queue.
    final first = (await db.select(db.cards).get()).first;
    expect(vm.currentCard!.front, 'Q2');

    // The review state of the edited card is ignored: here, a wrong one.
    vm.applyEdit(
      vm.currentCard!.copyWith(id: first.id, front: 'Q1 neuve', back: 'R1'),
    );
    expect(vm.currentCard!.front, 'Q2');
    expect(vm.state, ReviewSessionState.question);
    expect(vm.remaining, 2);

    vm.showAnswer();
    await vm.answer(ReviewGrade.easy);
    expect(vm.currentCard!.front, 'Q1 neuve');
    expect(vm.currentCard!.reviewState.intervalDays, first.intervalDays);

    // Edited while it is the last answer, on the summary: undo shows it.
    vm.showAnswer();
    await vm.answer(ReviewGrade.good);
    expect(vm.state, ReviewSessionState.finished);
    vm.applyEdit((await cards.getCard(first.id)).copyWith(front: 'Q1 encore'));
    expect(await vm.undoLastAnswer(), isNull);
    expect(vm.state, ReviewSessionState.answer);
    expect(vm.currentCard!.front, 'Q1 encore');
    expect(vm.currentCard!.reviewState.intervalDays, first.intervalDays);
    expect(
      (await db.select(db.cards).get()).first.intervalDays,
      first.intervalDays,
    );
    vm.dispose();
  });
}
