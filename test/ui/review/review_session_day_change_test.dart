import 'dart:async';

import 'package:big_brain/data/repositories/card_repository.dart';
import 'package:big_brain/domain/models/card.dart';
import 'package:big_brain/domain/models/card_draft.dart';
import 'package:big_brain/domain/models/card_phase.dart';
import 'package:big_brain/domain/models/review_grade.dart';
import 'package:big_brain/domain/models/review_state.dart';
import 'package:big_brain/domain/scheduling/fsrs_scheduler.dart';
import 'package:big_brain/domain/scheduling/scheduler.dart';
import 'package:big_brain/data/repositories/settings_repository.dart';
import 'package:big_brain/ui/core/flash_card.dart';
import 'package:big_brain/ui/core/theme.dart';
import 'package:big_brain/ui/review/review_session_screen.dart';
import 'package:big_brain/ui/review/review_session_view_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' hide Card;
import 'package:provider/provider.dart';

import '../../helpers/lapses.dart';
import '../../helpers/test_app.dart';
import '../courses/courses_view_model_test.dart' show changeUntil;

/// Can wait or fail when it reads the due cards, and counts these readings.
class _SlowCardRepository extends CardRepository {
  _SlowCardRepository(super.db);

  int loads = 0;
  bool failLoad = false;
  Completer<void>? pendingLoad;
  Completer<void>? pendingSave;

  @override
  Future<List<Card>> getDueCards({
    int? subjectId,
    List<int>? courseIds,
    required DateTime before,
  }) async {
    loads++;
    final cards = await super.getDueCards(
      subjectId: subjectId,
      courseIds: courseIds,
      before: before,
    );
    await pendingLoad?.future;
    if (failLoad) throw Exception('Simulated load failure');
    return cards;
  }

  @override
  Future<int> saveReview({
    required Card card,
    required ReviewState newState,
    required ReviewGrade grade,
    required DateTime reviewedAt,
  }) async {
    await pendingSave?.future;
    return super.saveReview(
      card: card,
      newState: newState,
      grade: grade,
      reviewedAt: reviewedAt,
    );
  }
}

void main() {
  final evening = DateTime(2026, 12, 21, 22);
  final morning = DateTime(2026, 12, 22, 8);

  late TestApp app;
  late _SlowCardRepository cards;
  late DateTime now;
  late int subject;
  late List<int> ids;

  /// One course of [count] new cards, "Question 1"...
  Future<void> addCards(int count) async {
    app = TestApp();
    cards = _SlowCardRepository(app.db);
    now = evening;
    subject = await app.subjects.addSubject('Algèbre');
    await app.addCourse(subject, 'Groupes', count: count);
    ids = [for (final row in await app.db.select(app.db.cards).get()) row.id];
  }

  Future<ReviewSessionViewModel> start({int? subjectId}) async {
    final vm = ReviewSessionViewModel(
      cards,
      const FsrsScheduler(),
      app.settings,
      subjectId: subjectId,
      clock: () => now,
    );
    await changeUntil(vm, () => vm.state != ReviewSessionState.loading);
    return vm;
  }

  Future<void> grade(ReviewSessionViewModel vm, ReviewGrade grade) {
    vm.showAnswer();
    return vm.answer(grade);
  }

  /// Answers until the end: the cards in the order they come.
  Future<List<int>> finish(ReviewSessionViewModel vm) async {
    final seen = <int>[];
    while (vm.currentCard != null) {
      expect(seen.length, lessThan(50));
      seen.add(vm.currentCard!.id);
      await grade(vm, ReviewGrade.easy);
    }
    return seen;
  }

  group('ViewModel', () {
    tearDown(() => app.db.close());

    test('the last card of the evening, answered the next morning, brings the '
        'cards of the new day', () async {
      await addCards(2);
      await makeKnown(app.db, ids[0], evening);
      await makeKnown(app.db, ids[1], morning.add(const Duration(hours: 2)));
      final vm = await start();
      expect(vm.remaining, 1);

      now = morning;
      await grade(vm, ReviewGrade.easy);

      expect(vm.state, ReviewSessionState.question);
      expect(vm.currentCard!.id, ids[1]);
      expect(vm.remaining, 1);
      expect(vm.totalAnswers, 1);
      expect(vm.distinctCardsReviewed, 1);
      expect(vm.gradeCounts[ReviewGrade.easy], 1);
      vm.dispose();
    });

    test('a step that goes past 4 in the morning comes back in the session '
        'still open', () async {
      await addCards(3);
      now = DateTime(2026, 12, 22, 3, 55);
      final vm = await start();
      await grade(vm, ReviewGrade.good); // Due at 4:05.
      expect(vm.remaining, 2);

      now = DateTime(2026, 12, 22, 4, 6);
      await grade(vm, ReviewGrade.easy);

      expect(vm.currentCard!.id, ids[0]);
      expect(vm.currentCard!.reviewState.phase, CardPhase.learning);
      expect(vm.remaining, 2);
      vm.dispose();
    });

    test('a step started by the answer that changes the day stays', () async {
      await addCards(1);
      final vm = await start();
      now = morning;
      await grade(vm, ReviewGrade.again);
      expect(vm.currentCard!.reviewState.phase, CardPhase.learning);
      expect(vm.state, ReviewSessionState.question);
      expect(vm.remaining, 1);
      vm.dispose();
    });

    test('the quota of new cards is the one of the new day', () async {
      await addCards(7);
      await app.settings.setNewCardsPerDay(2);
      final vm = await start();
      await grade(vm, ReviewGrade.easy);
      expect(vm.remaining, 1);

      now = morning;
      await vm.refreshIfDayChanged();
      // The one on screen and another one.
      expect(vm.currentCard!.id, ids[1]);
      expect(vm.remaining, 2);
      expect(await finish(vm), [ids[1], ids[2]]);
      vm.dispose();
    });

    test('the card on screen counts in the quota, even when others come '
        'before it', () async {
      await addCards(3);
      await app.settings.setNewCardsPerDay(1);
      await cards.setSuspended(ids[0], true);
      final vm = await start();
      await cards.setSuspended(ids[0], false);

      now = morning;
      await vm.refreshIfDayChanged();
      expect(await finish(vm), [ids[1]]);
      vm.dispose();
    });

    for (final isTurnedBack in [false, true]) {
      test('coming back on a new day keeps the card and its side '
          '(question read again: $isTurnedBack)', () async {
        await addCards(4);
        for (final id in ids) {
          await makeKnown(
            app.db,
            id,
            id == ids[3] ? evening : morning.add(const Duration(hours: 1)),
          );
        }
        final vm = await start();
        vm.showAnswer();
        if (isTurnedBack) vm.flipCard();

        now = morning;
        await vm.refreshIfDayChanged();

        expect(vm.currentCard!.id, ids[3]);
        expect(vm.state, ReviewSessionState.answer);
        expect(vm.isBackVisible, !isTurnedBack);
        expect(vm.isSaving, isFalse);
        expect(vm.remaining, 4);
        expect(await finish(vm), unorderedEquals(ids));
        vm.dispose();
      });
    }

    test('a card on screen deleted meanwhile does not stay', () async {
      await addCards(2);
      final vm = await start();
      vm.showAnswer();
      await cards.deleteCard(ids[0]);
      now = morning;
      await vm.refreshIfDayChanged();
      expect(vm.currentCard!.id, ids[1]);
      expect(vm.state, ReviewSessionState.question);
      vm.dispose();
    });

    test('the same day, nothing is read again or moved', () async {
      await addCards(4);
      final vm = await start();
      await grade(vm, ReviewGrade.again);
      final current = vm.currentCard;
      var changes = 0;
      vm.addListener(() => changes++);

      // Still the same review day after midnight.
      now = DateTime(2026, 12, 22, 3, 59);
      await vm.refreshIfDayChanged();

      expect(cards.loads, 1);
      expect(changes, 0);
      expect(vm.currentCard, same(current));
      vm.dispose();
    });

    for (final choice in [ReviewGrade.good, ReviewGrade.easy]) {
      test('the last answer (${choice.name}) can be cancelled after the '
          'change', () async {
        await addCards(3);
        now = DateTime(2026, 12, 22, 3, 55);
        final vm = await start();
        final before = vm.currentCard!;
        await grade(vm, choice);
        final onScreen = vm.currentCard!.id;

        now = morning;
        await vm.refreshIfDayChanged();
        expect(vm.currentCard!.id, onScreen);
        expect(vm.canUndoLastAnswer, isTrue);
        expect(await vm.undoLastAnswer(), isNull);

        expect(vm.currentCard!.id, before.id);
        expect(vm.currentCard!.reviewState, before.reviewState);
        expect(vm.state, ReviewSessionState.answer);
        expect(vm.totalAnswers, 0);
        expect(vm.distinctCardsReviewed, 0);
        expect(vm.remaining, 3);
        expect(await app.db.select(app.db.reviews).get(), isEmpty);
        final seen = await finish(vm);
        expect(seen, unorderedEquals(ids));
        vm.dispose();
      });
    }

    test('the answer that changes the day can be cancelled', () async {
      await addCards(2);
      final vm = await start();
      now = morning;
      await grade(vm, ReviewGrade.good);
      expect(vm.remaining, 2);
      await vm.undoLastAnswer();
      expect(vm.currentCard!.id, ids[0]);
      expect(vm.remaining, 2);
      expect(await finish(vm), ids);
      vm.dispose();
    });

    test('cancelling is what first sees the new day', () async {
      await addCards(2);
      await makeKnown(app.db, ids[1], morning);
      final vm = await start();
      await grade(vm, ReviewGrade.easy);
      expect(vm.state, ReviewSessionState.finished);
      now = morning;
      await vm.undoLastAnswer();
      expect(vm.currentCard!.id, ids[0]);
      expect(vm.state, ReviewSessionState.answer);
      expect(vm.remaining, 2);
      vm.dispose();
    });

    test('the new day keeps the filter', () async {
      await addCards(1);
      final other = await app.subjects.addSubject('Analyse');
      await app.addCourse(other, 'Suites', count: 2);
      final mine = await app.addCourse(subject, 'Anneaux', count: 1);
      final vm = await start(subjectId: subject);
      expect(vm.remaining, 2);
      await app.addCourse(subject, 'Corps', count: 1);

      now = morning;
      await grade(vm, ReviewGrade.easy);
      expect(vm.remaining, 2);
      vm.dispose();

      now = evening;
      final byCourse = ReviewSessionViewModel(
        cards,
        const FsrsScheduler(),
        app.settings,
        courseIds: [mine],
        clock: () => now,
      );
      await changeUntil(
        byCourse,
        () => byCourse.state != ReviewSessionState.loading,
      );
      now = morning;
      await byCourse.refreshIfDayChanged();
      expect(byCourse.remaining, 1);
      expect(byCourse.currentCard!.courseId, mine);
      byCourse.dispose();
    });

    test('suspending or deleting the last card also brings the new '
        'day', () async {
      await addCards(3);
      await app.settings.setNewCardsPerDay(1);
      final vm = await start();
      now = morning;
      await vm.suspendCurrentCard();
      expect(vm.currentCard!.id, ids[1]);
      now = now.add(const Duration(days: 1));
      await vm.deleteCurrentCard();
      expect(vm.currentCard!.id, ids[2]);
      vm.dispose();
    });

    test('suspending the last card from its message also brings the new '
        'day', () async {
      await addCards(2);
      await app.settings.setNewCardsPerDay(1);
      final vm = await start();
      await grade(vm, ReviewGrade.again);
      now = morning;
      final suspended = await vm.suspendAnsweredCard(ids[0]);
      expect(vm.state, ReviewSessionState.question);
      expect(vm.currentCard!.id, ids[1]);
      await suspended.undo!();
      expect(vm.currentCard!.id, ids[1]);
      expect(vm.remaining, 2);
      vm.dispose();
    });

    test('a card suspended after it left the session comes back if it is due '
        'on the new day', () async {
      await addCards(2);
      now = DateTime(2026, 12, 22, 3, 55);
      final vm = await start();
      await grade(vm, ReviewGrade.good); // Due at 4:05.
      final suspended = await vm.suspendAnsweredCard(ids[0]);
      now = DateTime(2026, 12, 22, 4, 6);
      await vm.refreshIfDayChanged();
      expect(vm.remaining, 1);
      expect(await suspended.undo!(), isNull);
      expect(vm.remaining, 2);
      vm.dispose();
    });

    test('a failure keeps the session, and the next answer tries '
        'again', () async {
      await addCards(3);
      await makeKnown(app.db, ids[2], morning);
      final vm = await start();
      await grade(vm, ReviewGrade.easy);
      vm.showAnswer();

      now = morning;
      cards.failLoad = true;
      await vm.refreshIfDayChanged();
      expect(vm.currentCard!.id, ids[1]);
      expect(vm.state, ReviewSessionState.answer);
      expect(vm.isSaving, isFalse);
      expect(vm.canUndoLastAnswer, isTrue);

      // The answer is saved even if the cards cannot be read.
      await vm.answer(ReviewGrade.again);
      expect(vm.saveError, isNull);
      expect(vm.totalAnswers, 2);
      expect(vm.currentCard!.id, ids[1]);
      expect(vm.remaining, 1);

      cards.failLoad = false;
      await grade(vm, ReviewGrade.easy);
      expect(vm.currentCard!.id, ids[2]);
      vm.dispose();
    });

    test('a session that could not be loaded tries again on a new day '
        'only', () async {
      await addCards(1);
      cards.failLoad = true;
      final vm = await start();
      expect(vm.state, ReviewSessionState.error);
      final other = await start();
      cards.failLoad = false;
      now = evening.add(const Duration(hours: 1));
      await vm.refreshIfDayChanged();
      expect(vm.state, ReviewSessionState.error);
      now = morning;
      for (final session in [vm, other]) {
        await session.refreshIfDayChanged();
        expect(session.state, ReviewSessionState.question);
        session.dispose();
      }
    });

    test('coming back during a save, with a double tap', () async {
      await addCards(3);
      await makeKnown(app.db, ids[2], morning);
      final vm = await start();
      vm.showAnswer();
      cards.pendingSave = Completer();
      final saving = vm.answer(ReviewGrade.easy);
      final second = vm.answer(ReviewGrade.again);
      now = morning;
      final refresh = vm.refreshIfDayChanged();
      cards.pendingSave!.complete();
      await Future.wait([saving, second, refresh]);

      expect(vm.totalAnswers, 1);
      expect(cards.loads, 2);
      expect(vm.isSaving, isFalse);
      expect(vm.remaining, 2);
      expect(await finish(vm), unorderedEquals([ids[1], ids[2]]));
      vm.dispose();
    });

    test('taps, edits and "Annuler" during the load', () async {
      await addCards(3);
      final vm = await start();
      final removed = await vm.suspendCurrentCard();
      vm.showAnswer();

      now = morning;
      cards.pendingLoad = Completer();
      final refresh = vm.refreshIfDayChanged();
      await pumpEventQueue();
      expect(vm.isSaving, isTrue);
      expect(vm.currentCard!.id, ids[1]);
      await vm.answer(ReviewGrade.easy); // Ignored.
      await vm.refreshIfDayChanged(); // Ignored.
      await vm.undoSuspend(removed.card!);
      final card = vm.currentCard!;
      final content = CardDraft(
        type: card.type,
        context: card.context,
        front: 'Modifiée',
        back: card.back,
      );
      await cards.updateCardContent(card.id, content);
      vm.applyEdit(card.withContent(content));
      cards.pendingLoad!.complete();
      await refresh;

      expect(vm.totalAnswers, 0);
      expect(vm.state, ReviewSessionState.answer);
      expect(vm.currentCard!.front, 'Modifiée');
      expect(vm.remaining, 3);
      expect(await finish(vm), unorderedEquals(ids));
      vm.dispose();
    });

    test('closing during the load', () async {
      await addCards(2);
      for (final answers in [false, true]) {
        now = evening;
        final vm = await start();
        vm.showAnswer();
        now = morning;
        cards.pendingLoad = Completer();
        final loading = answers
            ? vm.answer(ReviewGrade.easy)
            : vm.refreshIfDayChanged();
        await pumpEventQueue();
        vm.dispose();
        cards.pendingLoad!.complete();
        await loading;
        cards.pendingLoad = null;
      }
    });
  });

  group('screen', () {
    Future<void> open(WidgetTester tester) async {
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            Provider<CardRepository>.value(value: cards),
            Provider<SettingsRepository>.value(value: app.settings),
            Provider<Scheduler>.value(value: const FsrsScheduler()),
          ],
          child: MaterialApp(
            theme: lightTheme,
            home: ReviewSessionScreen(clock: () => now),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    Future<void> tap(WidgetTester tester, String text) async {
      await tester.tap(find.text(text));
      await tester.pumpAndSettle();
    }

    /// The app goes to the background and comes back at [time].
    Future<void> comeBackAt(WidgetTester tester, DateTime time) async {
      for (final state in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      now = time;
      for (final state in [
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        tester.binding.handleAppLifecycleStateChanged(state);
      }
      await tester.pumpAndSettle();
    }

    testWidgets('a card left on screen for the night, then the cards of the '
        'morning', (tester) async {
      await addCards(2);
      await makeKnown(app.db, ids[0], evening);
      await makeKnown(app.db, ids[1], morning);
      await open(tester);
      await tap(tester, 'Afficher la réponse');
      expect(find.text('1 restante'), findsOneWidget);
      final card = tester.state(find.byType(AnimatedSwitcher).first);

      await comeBackAt(tester, morning);
      expect(find.text('2 restantes'), findsOneWidget);
      expect(findMarkdown('Réponse 1'), findsOneWidget);
      // The same widget: what was opened or scrolled stays.
      expect(tester.state(find.byType(AnimatedSwitcher).first), same(card));

      await tap(tester, 'Facile');
      expect(find.text('Session terminée'), findsNothing);
      expect(findMarkdown('Question 2'), findsOneWidget);
      await tap(tester, 'Afficher la réponse');
      await tap(tester, 'Facile');
      expect(find.text('2 fiches révisées'), findsOneWidget);
      await app.close(tester);
    });

    testWidgets('the summary gives way to the cards of the morning', (
      tester,
    ) async {
      await addCards(2);
      await makeKnown(app.db, ids[1], morning);
      await open(tester);
      await tap(tester, 'Afficher la réponse');
      await tap(tester, 'Facile');
      expect(find.text('Session terminée'), findsOneWidget);

      await comeBackAt(tester, evening.add(const Duration(hours: 1)));
      expect(find.text('Session terminée'), findsOneWidget);
      expect(cards.loads, 1);

      await comeBackAt(tester, morning);
      expect(find.text('Session terminée'), findsNothing);
      expect(find.byType(FlashCard), findsOneWidget);
      expect(findMarkdown('Question 2'), findsOneWidget);
      await app.close(tester);
      // No listener is left behind.
      await comeBackAt(tester, morning.add(const Duration(days: 1)));
      expect(tester.takeException(), isNull);
    });
  });
}
