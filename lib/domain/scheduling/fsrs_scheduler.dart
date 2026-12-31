import 'dart:math' as math;

import '../models/card_phase.dart';
import '../models/review_grade.dart';
import '../models/review_state.dart';
import 'fsrs.dart';
import 'review_day.dart';
import 'scheduler.dart';

/// Schedules the cards with FSRS, and behaves like Anki with its default
/// settings: learning steps in minutes, then intervals in days.
///
/// The behaviour comes from the Anki manual, and was checked with Anki 26.11:
/// https://docs.ankiweb.net/deck-options.html
///
/// No clock read, no hidden randomness: the same values always give the same
/// result.
class FsrsScheduler implements Scheduler {
  const FsrsScheduler({this.fsrs = const Fsrs(), this.fuzz = true});

  final Fsrs fsrs;

  /// Changes the intervals a little, so that cards learned together do not
  /// always come back together.
  final bool fuzz;

  /// Delays of a card being learned.
  static const learningSteps = [Duration(minutes: 1), Duration(minutes: 10)];

  /// Delays of a known card that was forgotten.
  static const relearningSteps = [Duration(minutes: 10)];

  /// Longest interval (100 years, like Anki).
  static const int maxIntervalDays = 36500;

  @override
  ReviewState schedule(
    ReviewState state,
    ReviewGrade grade,
    DateTime now, {
    required int cardId,
  }) {
    final last = state.lastReviewedAt;
    final elapsedDays = last == null
        ? 0
        : math.max(0, ReviewDay.of(last).daysUntil(ReviewDay.of(now)));
    final memory = fsrs.next(state.memory, grade, elapsedDays: elapsedDays);

    ReviewState inSteps(CardPhase phase, int step, Duration delay) =>
        ReviewState(
          phase: phase,
          step: step,
          intervalDays: phase == CardPhase.relearning
              ? fsrs.interval(memory).round().clamp(1, maxIntervalDays)
              : 0,
          memory: memory,
          lastReviewedAt: now.toUtc(),
          dueAt: now.toUtc().add(delay),
        );

    if (state.phase == CardPhase.review) {
      if (grade == ReviewGrade.again) {
        return inSteps(CardPhase.relearning, 0, relearningSteps.first);
      }
    } else {
      final phase = state.phase == CardPhase.relearning
          ? CardPhase.relearning
          : CardPhase.learning;
      final steps = phase == CardPhase.relearning
          ? relearningSteps
          : learningSteps;
      // If a later version has fewer steps than when the card was saved.
      final step = math.min(state.step, steps.length - 1);
      switch (grade) {
        case ReviewGrade.again:
          return inSteps(phase, 0, steps.first);
        case ReviewGrade.hard:
          return inSteps(phase, step, _hardDelay(steps, step));
        case ReviewGrade.good when step + 1 < steps.length:
          return inSteps(phase, step + 1, steps[step + 1]);
        case ReviewGrade.good || ReviewGrade.easy:
          break; // The steps are finished.
      }
    }

    final days = _intervalDays(state, grade, elapsedDays, cardId);
    return ReviewState(
      phase: CardPhase.review,
      intervalDays: days,
      memory: memory,
      lastReviewedAt: now.toUtc(),
      dueAt: _daysLater(now, days),
    );
  }

  /// The same time of day as [now], even if the clocks change in between, and
  /// always in the review day which is [days] after the one of [now].
  static DateTime _daysLater(DateTime now, int days) {
    final local = now.toLocal();
    final later = DateTime(
      local.year,
      local.month,
      local.day + days,
      local.hour,
      local.minute,
      local.second,
    );
    // In some countries, the clocks go from 3 to 4 in the morning: Dart turns
    // 3:30, which does not exist, into 4:30, already in the next review day.
    final isNextReviewDay =
        local.hour < reviewDayStartHour && later.hour >= reviewDayStartHour;
    return (isNextReviewDay ? later.subtract(const Duration(hours: 1)) : later)
        .toUtc();
  }

  /// "Hard" repeats the step. On the first one, which "again" also gives, the
  /// delay is a bit longer: halfway to the next step.
  static Duration _hardDelay(List<Duration> steps, int step) {
    if (step > 0) return steps[step];
    return steps.length > 1 ? (steps[0] + steps[1]) ~/ 2 : steps[0] * 3 ~/ 2;
  }

  /// Interval of a card that has no step left. Each grade gives at least one
  /// day more than the grade below it.
  int _intervalDays(
    ReviewState state,
    ReviewGrade grade,
    int elapsedDays,
    int cardId,
  ) {
    final isReview = state.phase == CardPhase.review;
    final position = _fuzzPosition(state, cardId);

    int daysFor(ReviewGrade grade, int minimum) {
      final exact = fsrs.interval(
        fsrs.next(state.memory, grade, elapsedDays: elapsedDays),
      );
      // The first interval after the steps is rounded before the fuzz.
      final interval = isReview ? exact : exact.roundToDouble();
      final least = isReview
          ? math.max(minimum, _leastAfter(state.intervalDays, interval))
          : minimum;
      return _pickDay(interval, math.max(1, least), position);
    }

    var days = 0;
    for (final lower in [
      // "Hard" never ends the steps, so it does not count there.
      if (isReview) ReviewGrade.hard,
      ReviewGrade.good,
      ReviewGrade.easy,
    ]) {
      days = daysFor(lower, days + 1);
      if (lower == grade) break;
    }
    return days;
  }

  /// The fuzz must not hide progress: when FSRS gives a longer interval than
  /// the [previous] one, the result is longer too.
  static int _leastAfter(int previous, double interval) {
    if (interval.round() > previous) return previous + 1;
    final (_, latest) = _fuzzRange(interval, 1);
    // Beyond, the interval has really become shorter.
    return previous <= latest ? previous : 1;
  }

  /// Chooses one day in the range allowed around [interval].
  /// [position] says where, from 0 to 1 (excluded); null for no fuzz.
  static int _pickDay(double interval, int minimum, double? position) {
    if (position == null) {
      return math.min(math.max(interval.round(), minimum), maxIntervalDays);
    }
    final (first, last) = _fuzzRange(interval, minimum);
    return first + (position * (last - first + 1)).floor();
  }

  /// First and last day allowed around [interval]: a wider range for a longer
  /// interval, and only one day below 2.5 days.
  static (int, int) _fuzzRange(double interval, int minimum) {
    final least = math.min(minimum, maxIntervalDays);
    final center = interval.clamp(least, maxIntervalDays).toDouble();
    var margin = 0.0;
    if (center >= 2.5) {
      margin = 1;
      // Same values as in py-fsrs.
      for (final (start, end, factor) in const [
        (2.5, 7.0, 0.15),
        (7.0, 20.0, 0.1),
        (20.0, double.infinity, 0.05),
      ]) {
        margin += factor * math.max(0, math.min(center, end) - start);
      }
    }
    final first = (center - margin).round().clamp(least, maxIntervalDays);
    var last = (center + margin).round().clamp(least, maxIntervalDays);
    // The minimum can leave a single day: one more, to still have a choice.
    if (last == first && last > 2 && last < maxIntervalDays) last++;
    return (first, last);
  }

  /// Random, but always the same for one card and one review: the last answer
  /// date changes at each review.
  double? _fuzzPosition(ReviewState state, int cardId) {
    if (!fuzz) return null;
    final last = state.lastReviewedAt?.millisecondsSinceEpoch ?? 0;
    // Not Object.hash: it changes each time the app is started.
    return math.Random(last + cardId * 1000003).nextDouble();
  }
}
