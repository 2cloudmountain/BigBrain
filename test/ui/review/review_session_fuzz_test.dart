import 'dart:math';

import 'package:big_brain/data/repositories/card_repository.dart';
import 'package:big_brain/data/repositories/course_repository.dart';
import 'package:big_brain/data/repositories/settings_repository.dart';
import 'package:big_brain/data/repositories/subject_repository.dart';
import 'package:big_brain/data/services/database/app_database.dart';
import 'package:big_brain/domain/models/card.dart';
import 'package:big_brain/domain/models/card_draft.dart';
import 'package:big_brain/domain/models/card_phase.dart';
import 'package:big_brain/domain/models/card_type.dart';
import 'package:big_brain/domain/models/memory_state.dart';
import 'package:big_brain/domain/models/review_grade.dart';
import 'package:big_brain/domain/models/review_state.dart';
import 'package:big_brain/domain/scheduling/fsrs_scheduler.dart';
import 'package:big_brain/domain/scheduling/review_day.dart';
import 'package:big_brain/ui/review/review_session_view_model.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import '../courses/courses_view_model_test.dart' show changeUntil;

const _sessionSeed = 20261211;
const _runs = 60;
const _sessionsPerRun = 3;
const _actionsPerSession = 25;

const _scheduler = FsrsScheduler();

/// What the test knows about one card, without reading the database.
class _ModelCard {
  _ModelCard(this.id, this.courseId, this.front, this.state);

  final int id;
  final int courseId;
  String front;
  ReviewState state;
  bool isSuspended = false;
  bool isDeleted = false;

  /// The answers in the history: when, and if the card was new before.
  final List<({DateTime at, bool wasNew})> reviews = [];
}

/// One random life of a small collection of cards. The same actions are made
/// on the real session (with a real database) and on simple lists and sets.
class _Run {
  _Run(this.rng, this.where);

  final Random rng;
  final String where;
  final List<String> log = [];

  final db = AppDatabase(NativeDatabase.memory());
  late final cards = CardRepository(db);
  late final settings = SettingsRepository(db);

  DateTime now = DateTime(2026, 12, 21, 10);
  late int limit;
  final Map<int, _ModelCard> model = {};

  // Folders: root > child, and other. One course in each, two in the child.
  late final int root;
  late final int child;
  late final Map<int, List<int>> coursesInside;

  // The open session.
  late ReviewSessionViewModel vm;
  final Set<int> queue = {};
  late bool Function(int courseId) isInSession;

  /// The review day of the cards in [queue].
  late ReviewDay queueDay;
  final Map<ReviewGrade, int> grades = {};
  final Set<int> answered = {};
  ({int id, ReviewState before, ReviewGrade grade, bool isFirst})? last;

  /// The "Annuler" buttons of the messages.
  final List<(int, Future<String?> Function())> undos = [];

  String get reason => '$where\n  ${log.join('\n  ')}';

  T pick<T>(List<T> values) => values[rng.nextInt(values.length)];

  Future<void> fill() async {
    final subjects = SubjectRepository(db);
    final courses = CourseRepository(db);
    root = await subjects.addSubject('Racine');
    child = await subjects.addSubject('Dedans', parentId: root);
    final other = await subjects.addSubject('Autre');
    Future<int> addCourse(int subject, String title) =>
        courses.addCourse(subjectId: subject, title: title, content: '');
    final a = await addCourse(root, 'A');
    final b = await addCourse(child, 'B');
    final c = await addCourse(child, 'C');
    final d = await addCourse(other, 'D');
    coursesInside = {
      root: [a, b, c],
      child: [b, c],
    };
    limit = rng.nextInt(8);
    await settings.setNewCardsPerDay(limit);
    for (var i = 0; i < 4 + rng.nextInt(9); i++) {
      await addCard(pick([a, b, c, d]), 'Fiche $i');
    }
  }

  Future<void> addCard(int courseId, String front) async {
    await cards.addCards(courseId, [
      CardDraft(
        type: CardType.memorize,
        context: '',
        front: front,
        back: 'Réponse',
      ),
    ]);
    final saved = (await cards.watchCardsOfCourse(courseId).first).last;
    final card = _ModelCard(saved.id, courseId, front, saved.reviewState);
    model[card.id] = card;
    if (rng.nextInt(3) == 0) return; // Stays new.

    // Known, due from 3 days ago to tomorrow.
    final days = 1 + rng.nextInt(60);
    final due = now.add(Duration(minutes: rng.nextInt(5760) - 4320));
    final last = due.subtract(Duration(days: days));
    final state = ReviewState(
      phase: CardPhase.review,
      intervalDays: days,
      memory: MemoryState(stability: days.toDouble(), difficulty: 5),
      lastReviewedAt: last.toUtc(),
      dueAt: due.toUtc(),
    );
    await cards.saveReview(
      card: saved,
      newState: state,
      grade: ReviewGrade.good,
      reviewedAt: last,
    );
    card.state = state;
    card.reviews.add((at: last, wasNew: true));
  }

  /// The ids that a session opened now must contain. [onScreen] is the card
  /// that a new day must leave on screen: if it is new, it is one of the new
  /// cards of that day.
  Set<int> expectedSession(
    bool Function(int courseId) isChosen, {
    int? onScreen,
  }) {
    final today = ReviewDay.of(now);
    final active = model.values.where((c) => !c.isDeleted && !c.isSuspended);
    final introduced = model.values
        .where((c) => !c.isDeleted)
        .expand((c) => c.reviews)
        .where((r) => r.wasNew && ReviewDay.of(r.at) == today)
        .length;
    final chosen = active.where((c) => isChosen(c.courseId)).toList()
      ..sort((a, b) => a.id.compareTo(b.id));
    return {
      for (final card in chosen)
        if (card.state.phase != CardPhase.newCard &&
            card.state.dueAt.isBefore(today.end))
          card.id,
      ...{
        if (isNewOnScreen(onScreen)) onScreen!,
        ...chosen
            .where((c) => c.state.phase == CardPhase.newCard)
            .map((c) => c.id),
      }.take(max(isNewOnScreen(onScreen) ? 1 : 0, limit - introduced)),
    };
  }

  bool isNewOnScreen(int? id) {
    final card = model[id];
    return card != null &&
        !card.isDeleted &&
        !card.isSuspended &&
        card.state.phase == CardPhase.newCard;
  }

  bool get isNewDay => ReviewDay.of(now) != queueDay;

  /// The queue is filled again when something is done on a new day.
  void fillIfNewDay({int? onScreen}) {
    if (!isNewDay) return;
    queueDay = ReviewDay.of(now);
    final expected = expectedSession(isInSession, onScreen: onScreen);
    queue
      ..clear()
      ..addAll(expected);
  }

  Future<void> open() async {
    final subjectId = pick([null, root, child]);
    final inside = coursesInside[subjectId];
    final courseIds = inside != null && rng.nextBool()
        ? [
            for (final id in inside)
              if (rng.nextBool()) id,
          ]
        : null;
    log.add('open at $now, folder $subjectId, courses $courseIds');
    isInSession = (id) =>
        (inside?.contains(id) ?? true) && (courseIds?.contains(id) ?? true);
    final expected = expectedSession(isInSession);

    final today = queueDay = ReviewDay.of(now);
    // The number announced before opening the session.
    final announced = subjectId == null
        ? await cards
              .watchReviewCount(
                startOfToday: today.start,
                endOfToday: today.end,
                newCardsPerDay: limit,
              )
              .first
        : (await cards
                  .watchSubjectReviewCounts(
                    subjectId: subjectId,
                    startOfToday: today.start,
                    endOfToday: today.end,
                  )
                  .first)
              .sessionSize(courseIds ?? inside!, newCardsPerDay: limit);
    expect(announced, expected.length, reason: reason);

    vm = ReviewSessionViewModel(
      cards,
      _scheduler,
      settings,
      subjectId: subjectId,
      courseIds: courseIds,
      clock: () => now,
    );
    await changeUntil(vm, () => vm.state != ReviewSessionState.loading);
    queue
      ..clear()
      ..addAll(expected);
    grades.clear();
    answered.clear();
    undos.clear();
    last = null;
    await check();
  }

  /// Compares everything with the model.
  Future<void> check() async {
    expect(vm.isSaving, isFalse, reason: reason);
    expect(vm.saveError, isNull, reason: reason);
    expect(vm.remaining, queue.length, reason: reason);
    final total = grades.values.fold(0, (sum, count) => sum + count);
    expect(vm.totalAnswers, total, reason: reason);
    expect(vm.distinctCardsReviewed, answered.length, reason: reason);
    for (final grade in ReviewGrade.values) {
      expect(vm.gradeCounts[grade], grades[grade] ?? 0, reason: reason);
    }
    expect(vm.canUndoLastAnswer, last != null, reason: reason);

    final current = vm.currentCard;
    if (queue.isEmpty) {
      expect(current, isNull, reason: reason);
      expect(
        vm.state,
        total > 0 ? ReviewSessionState.finished : ReviewSessionState.empty,
        reason: reason,
      );
    } else {
      expect(queue, contains(current?.id), reason: reason);
      expect(vm.state, isIn(_cardStates), reason: reason);
      expect(current!.front, model[current.id]!.front, reason: reason);
      expect(current.reviewState, model[current.id]!.state, reason: reason);
    }

    final saved = {
      for (final row in await db.select(db.cards).get()) row.id: row,
    };
    final history = await db.select(db.reviews).get();
    for (final card in model.values) {
      expect(saved.containsKey(card.id), !card.isDeleted, reason: reason);
      expect(
        history.where((r) => r.cardId == card.id),
        hasLength(card.isDeleted ? 0 : card.reviews.length),
        reason: reason,
      );
      if (card.isDeleted) continue;
      final Card real = await cards.getCard(card.id);
      expect(real.reviewState, card.state, reason: reason);
      expect(real.suspended, card.isSuspended, reason: reason);
      expect(real.front, card.front, reason: reason);
    }
  }

  static const _cardStates = [
    ReviewSessionState.question,
    ReviewSessionState.answer,
  ];

  bool get hasCard => _cardStates.contains(vm.state);

  Future<void> answer(ReviewGrade grade) async {
    vm.showAnswer();
    final card = model[vm.currentCard!.id]!;
    final next = _scheduler.schedule(card.state, grade, now, cardId: card.id);
    log.add('${grade.name} for ${card.id} at $now');
    expect(
      vm.previewDelay(grade),
      next.phase.hasSteps
          ? next.dueAt.difference(now)
          : Duration(days: next.intervalDays),
      reason: reason,
    );

    final saving = vm.answer(grade);
    final others = [
      // The second tap of a double tap, which must do nothing.
      if (rng.nextInt(3) == 0) vm.answer(pick(ReviewGrade.values)),
      if (rng.nextInt(3) == 0) vm.undoLastAnswer(),
      if (rng.nextInt(3) == 0) vm.suspendCurrentCard(),
      if (rng.nextInt(3) == 0) vm.deleteCurrentCard(),
      if (rng.nextInt(3) == 0) vm.refreshIfDayChanged(),
      // "Annuler" in a message works even during a save. On a new day, the
      // queue would depend on which one ends first.
      if (!isNewDay && undos.isNotEmpty && rng.nextBool()) undoRemoval(),
    ];
    await Future.wait([saving, ...others]);

    last = (
      id: card.id,
      before: card.state,
      grade: grade,
      isFirst: answered.add(card.id),
    );
    grades[grade] = (grades[grade] ?? 0) + 1;
    card.reviews.add((at: now, wasNew: card.state.phase == CardPhase.newCard));
    card.state = next;
    if (!next.phase.hasSteps || !next.dueAt.isBefore(ReviewDay.of(now).end)) {
      queue.remove(card.id);
    }
    fillIfNewDay();
  }

  Future<void> undoAnswer() async {
    log.add('undo of the answer');
    final undone = last;
    final onScreen = vm.currentCard?.id;
    final others = [
      if (rng.nextInt(3) == 0) vm.undoLastAnswer(),
      if (!isNewDay && undos.isNotEmpty && rng.nextBool()) undoRemoval(),
    ];
    expect(await vm.undoLastAnswer(), isNull, reason: reason);
    await Future.wait(others);
    if (undone == null) return;
    final card = model[undone.id]!;
    card
      ..state = undone.before
      ..reviews.removeLast();
    if (undone.isFirst) answered.remove(card.id);
    grades[undone.grade] = grades[undone.grade]! - 1;
    fillIfNewDay(onScreen: onScreen);
    queue.add(card.id);
    last = null;
    expect(vm.currentCard!.id, card.id, reason: reason);
    expect(vm.state, ReviewSessionState.answer, reason: reason);
  }

  Future<void> removeCurrent({required bool delete}) async {
    final card = model[vm.currentCard!.id]!;
    log.add('${delete ? 'delete' : 'suspend'} ${card.id}');
    if (delete) {
      final result = await vm.deleteCurrentCard();
      expect(result.error, isNull, reason: reason);
      card.isDeleted = true;
      undos.add((card.id, () => vm.undoDelete(result.deleted!, result.card!)));
    } else {
      final result = await vm.suspendCurrentCard();
      expect(result.error, isNull, reason: reason);
      card.isSuspended = true;
      undos.add((card.id, () => vm.undoSuspend(result.card!)));
    }
    queue.remove(card.id);
    if (last?.id == card.id) last = null;
    fillIfNewDay();
  }

  /// The app comes back: the card on screen must not move.
  Future<void> comeBack() async {
    log.add('come back');
    final (card, state, isBack) = (vm.currentCard, vm.state, vm.isBackVisible);
    fillIfNewDay(onScreen: card?.id);
    await vm.refreshIfDayChanged();
    if (card == null) return;
    expect(vm.currentCard!.id, card.id, reason: reason);
    expect(vm.state, state, reason: reason);
    expect(vm.isBackVisible, isBack, reason: reason);
  }

  Future<void> undoRemoval() async {
    final (id, undo) = undos.removeAt(rng.nextInt(undos.length));
    log.add('undo of the removal of $id');
    expect(await undo(), isNull, reason: reason);
    model[id]!
      ..isDeleted = false
      ..isSuspended = false;
    queue.add(id);
  }

  Future<void> edit() async {
    final card = vm.currentCard!;
    final front = 'Modifiée ${rng.nextInt(1000)}';
    log.add('edit ${card.id}');
    final content = CardDraft(
      type: card.type,
      context: card.context,
      front: front,
      back: card.back,
    );
    await cards.updateCardContent(card.id, content);
    vm.applyEdit(card.withContent(content));
    model[card.id]!.front = front;
  }

  void waitABit() {
    // Sometimes until after 4 in the morning, with the session still open.
    now = now.add(
      rng.nextInt(8) == 0
          ? Duration(minutes: rng.nextInt(60 * 30))
          : Duration(seconds: rng.nextInt(900)),
    );
    log.add('now $now');
  }

  Future<void> act() async {
    switch (rng.nextInt(16)) {
      case 0 || 1 || 2:
        waitABit();
        if (rng.nextBool()) await comeBack();
      case 3 || 4:
        await undoAnswer();
      case 5 when hasCard:
        await removeCurrent(delete: false);
      case 6 when hasCard:
        await removeCurrent(delete: true);
      case 7 || 8 when undos.isNotEmpty:
        await undoRemoval();
      case 9 when hasCard:
        await edit();
      case 10:
        vm.flipCard();
      case _ when hasCard:
        await answer(pick(ReviewGrade.values));
    }
    await check();
  }

  /// Answers until the end: each card left must come on screen.
  Future<void> finish() async {
    log.add('finish');
    await comeBack();
    final expected = {...queue};
    final shown = <int>{};
    for (var i = 0; hasCard; i++) {
      expect(i, lessThan(200), reason: reason);
      shown.add(vm.currentCard!.id);
      vm.showAnswer();
      undos.clear();
      await answer(ReviewGrade.easy);
      await check();
    }
    expect(shown, expected, reason: reason);
  }
}

void main() {
  test('$_runs random collections: no card lost, shown twice or saved wrong, '
      'whatever is done during a session', () async {
    for (var i = 0; i < _runs; i++) {
      final run = _Run(
        Random(_sessionSeed + i),
        'seed=$_sessionSeed, iteration=$i',
      );
      await run.fill();
      for (var session = 0; session < _sessionsPerRun; session++) {
        await run.open();
        for (var action = 0; action < _actionsPerSession; action++) {
          await run.act();
        }
        if (run.rng.nextBool()) await run.finish();
        run.vm.dispose();
        run.now = run.now.add(Duration(minutes: run.rng.nextInt(60 * 40)));
      }
      await run.db.close();
    }
  });
}
