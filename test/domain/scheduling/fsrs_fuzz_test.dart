import 'dart:math';

import 'package:big_brain/domain/models/card_phase.dart';
import 'package:big_brain/domain/models/memory_state.dart';
import 'package:big_brain/domain/models/review_grade.dart';
import 'package:big_brain/domain/models/review_state.dart';
import 'package:big_brain/domain/scheduling/fsrs.dart';
import 'package:big_brain/domain/scheduling/fsrs_scheduler.dart';
import 'package:big_brain/domain/scheduling/review_day.dart';
import 'package:flutter_test/flutter_test.dart';

const _reviewDaySeed = 20261201;
const _sequenceSeed = 20261202;
const _clockChangeSeed = 20261203;

const _maxDays = 36500;

/// The instants (UTC) at which the clocks of this machine change, from 2015 to
/// 2035. Empty if its time zone never changes them.
List<DateTime> _clockChanges() {
  final changes = <DateTime>[];
  final end = DateTime.utc(2035);
  for (
    var hour = DateTime.utc(2015);
    hour.isBefore(end);
    hour = hour.add(const Duration(hours: 1))
  ) {
    final next = hour.add(const Duration(hours: 1));
    if (hour.toLocal().timeZoneOffset != next.toLocal().timeZoneOffset) {
      changes.add(next);
    }
  }
  return changes;
}

/// Number of the review day of [instant]: what the clock on the wall says, 4
/// hours earlier, as a number of days. Does not use ReviewDay, to check it.
int _dayNumber(DateTime instant) {
  final wall = instant.toLocal();
  final shifted = DateTime.utc(wall.year, wall.month, wall.day, wall.hour - 4);
  // floor and not ~/, which would round up the days before 1970.
  return (shifted.millisecondsSinceEpoch / Duration.millisecondsPerDay).floor();
}

/// Any instant from 1971 to about 2200, to the microsecond.
DateTime _randomInstant(Random rng) => DateTime.utc(1971).add(
  Duration(
    days: rng.nextInt(365 * 230),
    seconds: rng.nextInt(86400),
    microseconds: rng.nextInt(1000000),
  ),
);

/// Less than two days before or after one of the [changes].
DateTime _nearClockChange(Random rng, List<DateTime> changes) =>
    changes[rng.nextInt(changes.length)].add(
      Duration(seconds: rng.nextInt(4 * 86400) - 2 * 86400),
    );

/// When the card in [state] is answered: often on time, but also at once, very
/// late, or before its last answer (clock of the phone set back).
DateTime _nextAnswerTime(Random rng, ReviewState state, DateTime last) =>
    switch (rng.nextInt(10)) {
      0 => last,
      1 => last.add(Duration(seconds: rng.nextInt(3600))),
      2 => last.add(Duration(hours: rng.nextInt(48))),
      3 => last.subtract(Duration(minutes: rng.nextInt(60 * 24 * 400))),
      4 => state.dueAt.add(Duration(days: rng.nextInt(60000))),
      5 => state.dueAt.add(Duration(days: rng.nextInt(400))),
      _ => state.dueAt.add(Duration(minutes: rng.nextInt(60 * 24))),
    };

/// Where the card must go: its phase, its step and, in minutes, the delay of
/// this step. Written as a table, unlike the scheduler.
(CardPhase, int, double?) _expectedStep(ReviewState state, ReviewGrade grade) {
  const learned = (CardPhase.review, 0, null);
  return switch ((state.phase, state.step, grade)) {
    (CardPhase.review, _, ReviewGrade.again) => (CardPhase.relearning, 0, 10),
    (CardPhase.review, _, _) => learned,
    (CardPhase.relearning, _, ReviewGrade.again) => (
      CardPhase.relearning,
      0,
      10,
    ),
    (CardPhase.relearning, _, ReviewGrade.hard) => (
      CardPhase.relearning,
      0,
      15,
    ),
    (CardPhase.relearning, _, _) => learned,
    (_, _, ReviewGrade.again) => (CardPhase.learning, 0, 1),
    (_, 0, ReviewGrade.hard) => (CardPhase.learning, 0, 5.5),
    (_, 0, ReviewGrade.good) => (CardPhase.learning, 1, 10),
    (_, _, ReviewGrade.hard) => (CardPhase.learning, 1, 10),
    (_, _, _) => learned,
  };
}

/// Largest change that the fuzz can make to [days] (Anki manual: 1 day, plus
/// 15 % from 2.5 to 7 days, 10 % up to 20, then 5 %).
double _fuzzMargin(double days) => days < 2.5
    ? 0
    : 1 +
          (min(days, 7) - 2.5) * 0.15 +
          (days > 7 ? (min(days, 20) - 7) * 0.1 : 0) +
          (days > 20 ? (days - 20) * 0.05 : 0);

/// Checks the four possible answers to the card in [state] at [now], and
/// returns the state after each of them.
Map<ReviewGrade, ReviewState> _checkAnswers(
  ReviewState state,
  DateTime now,
  int cardId,
  String where,
) {
  // Not const: a second scheduler must give the same result.
  // ignore: prefer_const_constructors
  final other = FsrsScheduler(fsrs: Fsrs());
  const scheduler = FsrsScheduler();
  const fsrs = Fsrs();

  final last = state.lastReviewedAt;
  final elapsedDays = last == null
      ? 0
      : max(0, _dayNumber(now) - _dayNumber(last));
  final after = <ReviewGrade, ReviewState>{};
  for (final grade in ReviewGrade.values) {
    final reason = '$where\n  grade=${grade.name}, now=$now, state=$state';
    final next = scheduler.schedule(state, grade, now, cardId: cardId);
    after[grade] = next;

    expect(
      other.schedule(state, grade, now.toLocal(), cardId: cardId),
      next,
      reason: reason,
    );

    final memory = next.memory!;
    expect(
      memory,
      fsrs.next(state.memory, grade, elapsedDays: elapsedDays),
      reason: '$reason\n  elapsedDays=$elapsedDays',
    );
    // False for NaN too.
    expect(memory.stability, inInclusiveRange(0.001, 36500), reason: reason);
    expect(memory.difficulty, inInclusiveRange(1, 10), reason: reason);
    final before = state.memory;
    if (before != null) {
      expect(
        memory.stability,
        grade == ReviewGrade.again
            ? lessThanOrEqualTo(before.stability)
            : greaterThanOrEqualTo(before.stability),
        reason: reason,
      );
    }

    expect(next.lastReviewedAt, now.toUtc(), reason: reason);
    expect(next.lastReviewedAt!.isUtc, isTrue, reason: reason);
    expect(next.dueAt.isUtc, isTrue, reason: reason);
    expect(next.dueAt.isAfter(now), isTrue, reason: '$reason\n  next=$next');

    final shown = scheduler.previewDelay(state, grade, now, cardId: cardId);
    final (phase, step, minutes) = _expectedStep(state, grade);
    expect((next.phase, next.step), (phase, step), reason: reason);
    if (minutes != null) {
      final seconds = (minutes * 60).round();
      // The button shows the exact delay; the saved one is up to 25 % longer.
      expect(shown, Duration(seconds: seconds), reason: reason);
      expect(
        next.dueAt.difference(now).inSeconds,
        inInclusiveRange(seconds, seconds + seconds ~/ 4),
        reason: reason,
      );
      expect(
        next.intervalDays,
        phase == CardPhase.relearning ? inInclusiveRange(1, _maxDays) : 0,
        reason: reason,
      );
    } else {
      expect(next.intervalDays, inInclusiveRange(1, _maxDays), reason: reason);
      expect(shown, Duration(days: next.intervalDays), reason: reason);
      // The date must agree with the number of days shown on the button.
      expect(
        _dayNumber(next.dueAt) - _dayNumber(now),
        next.intervalDays,
        reason: '$reason\n  next=$next',
      );
    }
  }

  for (var i = 1; i < ReviewGrade.values.length; i++) {
    final lower = after[ReviewGrade.values[i - 1]]!;
    final higher = after[ReviewGrade.values[i]]!;
    final reason =
        '$where\n  ${ReviewGrade.values[i].name}, now=$now, state=$state';
    expect(
      higher.memory!.stability,
      greaterThanOrEqualTo(lower.memory!.stability),
      reason: reason,
    );
    expect(
      higher.memory!.difficulty,
      lessThanOrEqualTo(lower.memory!.difficulty),
      reason: reason,
    );
    if (higher.phase != CardPhase.review) continue;

    final lowerIsKnown = lower.phase == CardPhase.review;
    if (lowerIsKnown && lower.intervalDays < _maxDays) {
      expect(
        higher.intervalDays,
        greaterThan(lower.intervalDays),
        reason: reason,
      );
    }
    // Never further from the interval of FSRS than what the fuzz allows, unless
    // the lower grade or the previous interval pushes it up.
    final exact = min(fsrs.interval(higher.memory!), _maxDays.toDouble());
    final lowerExact = fsrs.interval(lower.memory!);
    final pushed = [
      exact,
      // "Good" also counts below "easy" when it does not end the steps.
      lowerIsKnown
          ? lower.intervalDays + 1.0
          : lowerExact + _fuzzMargin(lowerExact) + 2,
      state.phase == CardPhase.review ? state.intervalDays + 1.0 : 0.0,
    ].reduce(max);
    expect(
      higher.intervalDays,
      inInclusiveRange(
        max(1, (exact - _fuzzMargin(exact)).floor()),
        (pushed + _fuzzMargin(pushed)).ceil() + 1,
      ),
      reason: reason,
    );
  }
  return after;
}

void main() {
  test('5000 random instants are in the right review day', () {
    final rng = Random(_reviewDaySeed);
    final changes = _clockChanges();
    var previous = _randomInstant(rng);

    for (var i = 0; i < 5000; i++) {
      final instant = changes.isNotEmpty && rng.nextBool()
          ? _nearClockChange(rng, changes)
          : _randomInstant(rng);
      final where = 'seed=$_reviewDaySeed, iteration=$i, instant=$instant';
      final day = ReviewDay.of(instant);

      expect(day.start.isAfter(instant), isFalse, reason: '$where, $day');
      expect(day.end.isAfter(instant), isTrue, reason: '$where, $day');
      expect(ReviewDay.of(day.start), day, reason: where);
      // The days follow each other: no hole, no overlap.
      final next = ReviewDay.of(day.end);
      expect(next.start, day.end, reason: where);
      expect(day.daysUntil(next), 1, reason: where);
      expect(
        day.daysUntil(ReviewDay.of(previous)),
        _dayNumber(previous) - _dayNumber(instant),
        reason: '$where, previous=$previous',
      );
      previous = instant;
    }
  });

  test('800 cards with up to 40 random answers each keep valid states', () {
    final rng = Random(_sequenceSeed);

    for (var card = 0; card < 800; card++) {
      final cardId = 1 + rng.nextInt(1 << 32);
      var now = _randomInstant(rng);
      var state = ReviewState(dueAt: now);
      // Some cards mostly get the same grade, to reach the limits.
      final usual = ReviewGrade.values[rng.nextInt(4)];
      final usualShare = rng.nextInt(10);

      for (var i = 0; i < 40; i++) {
        final where =
            'seed=$_sequenceSeed, iteration=$card, answer=$i, cardId=$cardId';
        final after = _checkAnswers(state, now, cardId, where);
        final grade = rng.nextInt(10) < usualShare
            ? usual
            : ReviewGrade.values[rng.nextInt(4)];
        state = after[grade]!;
        now = _nextAnswerTime(rng, state, now);
        if (now.year < 1950 || now.year > 5000) break;
      }
    }
  });

  test(
    '3000 answers around a change of the clocks are due on the right day',
    () {
      final rng = Random(_clockChangeSeed);
      final changes = _clockChanges();
      if (changes.isEmpty) return;

      for (var i = 0; i < 3000; i++) {
        final where = 'seed=$_clockChangeSeed, iteration=$i';
        final target = _nearClockChange(rng, changes);
        final interval = 1 + rng.nextInt(120);
        // Answered some days before a change, so that it comes back near it, or
        // answered near it: at the same time of day in both cases.
        final wall = target.toLocal();
        final now = rng.nextBool()
            ? target
            : DateTime(
                wall.year,
                wall.month,
                wall.day - interval,
                wall.hour,
                wall.minute,
                wall.second,
              ).toUtc();
        final state = ReviewState(
          phase: CardPhase.review,
          intervalDays: interval,
          memory: MemoryState(
            stability: interval * (0.1 + rng.nextDouble()),
            difficulty: 1 + rng.nextDouble() * 9,
          ),
          lastReviewedAt: now.subtract(
            Duration(minutes: rng.nextInt(60 * 24 * 3)),
          ),
          dueAt: now,
        );
        _checkAnswers(state, now, 1 + rng.nextInt(5000), where);
      }
    },
  );
}
