import 'dart:math' as math;

import '../models/review_grade.dart';
import '../models/review_state.dart';
import 'scheduler.dart';

/// Spaced repetition scheduler implementing the SM-2 algorithm.
///
/// Pure function: no clock read, no randomness, no I/O. Given the same
/// [ReviewState], [ReviewGrade], and [DateTime], [schedule] always returns the
/// same next [ReviewState] without modifying the input.
class Sm2Scheduler implements Scheduler {
  const Sm2Scheduler();

  /// Starting ease factor for a new card.
  static const double initialEaseFactor = 2.5;

  /// Floor for the ease factor so intervals never collapse to a standstill.
  static const double minEaseFactor = 1.3;

  /// Interval (in days) after the first successful review or after a failure.
  static const int firstIntervalDays = 1;

  /// Interval (in days) after the second successful review in a row.
  static const int secondIntervalDays = 6;

  /// Longest interval (100 years, like Anki). Without a limit, a long run of
  /// successes would give a date too far away for DateTime to represent.
  static const int maxIntervalDays = 36500;

  /// Lowest SM-2 quality score that counts as a successful recall.
  static const int minPassingQuality = 3;

  @override
  ReviewState schedule(
    ReviewState state,
    ReviewGrade grade,
    DateTime now, {
    bool alreadyFailed = false,
  }) {
    final q = grade.quality;

    // 1. Repetitions and interval, always computed from the OLD state values.
    final int nextRepetitions;
    final int nextIntervalDays;

    if (q < minPassingQuality) {
      // Failure (again): reset streak to 0 and schedule the card for tomorrow.
      nextRepetitions = 0;
      nextIntervalDays = firstIntervalDays;
    } else {
      // Success (hard, good, easy): advance repetitions and pick the interval.
      if (state.repetitions == 0) {
        nextIntervalDays = firstIntervalDays;
      } else if (state.repetitions == 1) {
        nextIntervalDays = secondIntervalDays;
      } else {
        // From the 3rd success onward, multiply old interval by OLD ease,
        // up to the maximum.
        nextIntervalDays = math.min(
          (state.intervalDays * state.easeFactor).round(),
          maxIntervalDays,
        );
      }
      nextRepetitions = state.repetitions + 1;
    }

    // 2. Ease factor, updated for every grade (failures included) from the
    //    old ease, except for a repeated failure in the same session: only
    //    the first one counts. Otherwise 3 failures in one evening would take
    //    a well-known card down to the minimum ease for months.
    //      EF' = EF + (0.1 - (5 - q) * (0.08 + 0.02 * (5 - q)))
    //    Deltas: q=5 -> +0.10, q=4 -> 0.00, q=3 -> -0.14, q=1 -> -0.54.
    final diff = 5 - q;
    final isRepeatedFailure = alreadyFailed && q < minPassingQuality;
    final rawEase = isRepeatedFailure
        ? state.easeFactor
        : state.easeFactor + (0.1 - diff * (0.08 + 0.02 * diff));
    final nextEaseFactor = rawEase < minEaseFactor ? minEaseFactor : rawEase;

    // 3. Next due date, always in UTC (even when `now` is a local DateTime).
    final nextDueAt = now.toUtc().add(Duration(days: nextIntervalDays));

    return state.copyWith(
      repetitions: nextRepetitions,
      intervalDays: nextIntervalDays,
      easeFactor: nextEaseFactor,
      dueAt: nextDueAt,
    );
  }
}
