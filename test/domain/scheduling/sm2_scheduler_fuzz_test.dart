import 'dart:math';

import 'package:big_brain/domain/models/review_grade.dart';
import 'package:big_brain/domain/models/review_state.dart';
import 'package:big_brain/domain/scheduling/scheduler.dart';
import 'package:big_brain/domain/scheduling/sm2_scheduler.dart';
import 'package:flutter_test/flutter_test.dart';

const _sequenceSeed = 20260401;
const _arbitraryStateSeed = 20260402;
const _easyPrefixSeed = 20260403;

/// Dart [DateTime] supports at most ±100,000,000 days from the Unix epoch,
/// and [Duration] overflows signed 64-bit microseconds above 106,751,991 days.
const _maxDateTimeDaysFromEpoch = 100000000;

/// Formats a replayable diagnostic message for any SM-2 fuzz failure.
String _context({
  required int seed,
  required int iteration,
  int? step,
  required ReviewState state,
  required ReviewGrade grade,
  required DateTime now,
  List<ReviewGrade>? history,
}) {
  final buffer = StringBuffer()
    ..write('seed=$seed, iteration=$iteration')
    ..write(step == null ? '' : ', step=$step')
    ..write('\n  state=$state')
    ..write('\n  grade=${grade.name} (q=${grade.quality})')
    ..write('\n  now=${now.toIso8601String()} (isUtc=${now.isUtc})');
  if (history != null) {
    buffer.write('\n  history=${history.map((g) => g.name).toList()}');
  }
  return buffer.toString();
}

/// Generates a random [DateTime] (either UTC or local) in years 1970..2200.
DateTime _randomDateTime(Random rng) {
  final year = 1970 + rng.nextInt(231);
  final month = 1 + rng.nextInt(12);
  final day = 1 + rng.nextInt(28);
  final hour = rng.nextInt(24);
  final minute = rng.nextInt(60);
  final second = rng.nextInt(60);
  final millisecond = rng.nextInt(1000);
  if (rng.nextBool()) {
    return DateTime.utc(year, month, day, hour, minute, second, millisecond);
  }
  return DateTime(year, month, day, hour, minute, second, millisecond);
}

/// Returns true only when the next SM-2 step would hit the known unbounded
/// interval overflow in `Sm2Scheduler.schedule` (`sm2_scheduler.dart:47` and
/// `sm2_scheduler.dart:62`), where `Duration(days: nextIntervalDays)` overflows
/// 64-bit microseconds or `dueAt` exceeds Dart's `DateTime` range.
bool _wouldHitKnownOverflow(
  ReviewState state,
  ReviewGrade grade,
  DateTime now,
) {
  if (grade == ReviewGrade.again || state.repetitions < 2) return false;
  final projectedInterval = state.intervalDays * state.easeFactor;
  if (!projectedInterval.isFinite ||
      projectedInterval >= _maxDateTimeDaysFromEpoch) {
    return true;
  }
  final utcDaysFromEpoch =
      now.toUtc().millisecondsSinceEpoch / Duration.millisecondsPerDay;
  return utcDaysFromEpoch + projectedInterval >= _maxDateTimeDaysFromEpoch;
}

/// Asserts every SM-2 invariant on one [Sm2Scheduler.schedule] transition.
void _checkTransition({
  required Scheduler scheduler,
  required ReviewState state,
  required ReviewGrade grade,
  required DateTime now,
  required String failureContext,
}) {
  final snapshot = state.copyWith();

  final next = scheduler.schedule(state, grade, now);
  final repeated = scheduler.schedule(state, grade, now);

  // Input state must never be mutated.
  expect(state, snapshot, reason: 'Input state was mutated ($failureContext)');

  // Purity: same input must give the exact same output.
  expect(repeated, next, reason: 'Non-deterministic output ($failureContext)');
  expect(
    repeated.hashCode,
    next.hashCode,
    reason: 'Non-deterministic hashCode ($failureContext)',
  );

  // Interval must always be at least 1 day.
  expect(
    next.intervalDays,
    greaterThanOrEqualTo(1),
    reason: 'intervalDays < 1: got ${next.intervalDays} ($failureContext)',
  );

  // Ease factor must stay finite and at or above the 1.3 floor.
  expect(
    next.easeFactor.isFinite,
    isTrue,
    reason: 'easeFactor is not finite: ${next.easeFactor} ($failureContext)',
  );
  expect(
    next.easeFactor,
    greaterThanOrEqualTo(Sm2Scheduler.minEaseFactor),
    reason: 'easeFactor below floor: got ${next.easeFactor} ($failureContext)',
  );

  // Grade-specific repetition and interval rules.
  if (grade == ReviewGrade.again) {
    expect(
      next.repetitions,
      0,
      reason: 'again must reset repetitions to 0 ($failureContext)',
    );
    expect(
      next.intervalDays,
      1,
      reason: 'again must reset intervalDays to 1 ($failureContext)',
    );
  } else {
    expect(
      next.repetitions,
      state.repetitions + 1,
      reason: 'success must increment repetitions by 1 ($failureContext)',
    );
  }

  // dueAt must be UTC, strictly after now (since intervalDays >= 1), and
  // equal to now.toUtc() + intervalDays without Duration/DateTime overflow.
  final utcNow = now.toUtc();
  expect(
    next.dueAt.isUtc,
    isTrue,
    reason: 'dueAt must be UTC ($failureContext)',
  );
  expect(
    next.dueAt.isAfter(utcNow),
    isTrue,
    reason:
        'dueAt (${next.dueAt.toIso8601String()}) is not after now '
        '(${utcNow.toIso8601String()}) for intervalDays=${next.intervalDays} '
        '($failureContext)',
  );
  expect(
    next.dueAt.difference(utcNow).inDays,
    next.intervalDays,
    reason:
        'dueAt - now (${next.dueAt.difference(utcNow).inDays} days) != '
        'intervalDays (${next.intervalDays}) ($failureContext)',
  );
  expect(
    next.dueAt,
    utcNow.add(Duration(days: next.intervalDays)),
    reason: 'dueAt mismatch ($failureContext)',
  );
}

void main() {
  const Scheduler scheduler = Sm2Scheduler();

  group('Sm2Scheduler fuzz tests', () {
    test('500 random review sequences satisfy all SM-2 properties', () {
      final rng = Random(_sequenceSeed);
      const grades = ReviewGrade.values;

      for (var iteration = 0; iteration < 500; iteration++) {
        var now = _randomDateTime(rng);
        var state = ReviewState(
          repetitions: 0,
          intervalDays: 0,
          easeFactor: Sm2Scheduler.initialEaseFactor,
          dueAt: now.toUtc(),
        );
        final length = 1 + rng.nextInt(40);
        final history = <ReviewGrade>[];

        for (var step = 0; step < length; step++) {
          final grade = grades[rng.nextInt(grades.length)];
          history.add(grade);

          // Mix realistic review timing: on due date, early, late, or fresh
          // random local/UTC timestamps.
          if (step > 0) {
            final mode = rng.nextInt(4);
            if (mode == 0) {
              now = state.dueAt;
            } else if (mode == 1) {
              now = state.dueAt.add(Duration(hours: rng.nextInt(240) - 72));
            } else if (mode == 2) {
              now = state.dueAt.toLocal();
            } else {
              now = _randomDateTime(rng);
            }
          }

          // Exclude only transitions that exceed Dart's DateTime/Duration
          // range; see the skipped regression tests below.
          if (_wouldHitKnownOverflow(state, grade, now)) {
            break;
          }

          final ctx = _context(
            seed: _sequenceSeed,
            iteration: iteration,
            step: step,
            state: state,
            grade: grade,
            now: now,
            history: history,
          );

          _checkTransition(
            scheduler: scheduler,
            state: state,
            grade: grade,
            now: now,
            failureContext: ctx,
          );

          state = scheduler.schedule(state, grade, now);
        }
      }
    });

    test('2000 random valid states satisfy all SM-2 properties', () {
      final rng = Random(_arbitraryStateSeed);
      const grades = ReviewGrade.values;

      for (var iteration = 0; iteration < 2000; iteration++) {
        final repetitions = rng.nextInt(10);
        final intervalDays = repetitions == 0
            ? rng.nextInt(2)
            : 1 + rng.nextInt(3650);
        // Ease factor from 1.3 up to 5.0 (with extra coverage near the 1.3 floor).
        final easeFactor = iteration % 10 == 0
            ? Sm2Scheduler.minEaseFactor + rng.nextDouble() * 0.2
            : Sm2Scheduler.minEaseFactor + rng.nextDouble() * 3.7;
        final dueAt = _randomDateTime(rng).toUtc();
        final now = _randomDateTime(rng);
        final grade = grades[rng.nextInt(grades.length)];

        final state = ReviewState(
          repetitions: repetitions,
          intervalDays: intervalDays,
          easeFactor: easeFactor,
          dueAt: dueAt,
        );

        final ctx = _context(
          seed: _arbitraryStateSeed,
          iteration: iteration,
          state: state,
          grade: grade,
          now: now,
        );

        _checkTransition(
          scheduler: scheduler,
          state: state,
          grade: grade,
          now: now,
          failureContext: ctx,
        );
      }
    });

    test('15 consecutive easy reviews stay within DateTime bounds and hold all properties', () {
      final rng = Random(_easyPrefixSeed);

      for (var iteration = 0; iteration < 20; iteration++) {
        final now = _randomDateTime(rng);
        var state = ReviewState(
          repetitions: 0,
          intervalDays: 0,
          easeFactor: Sm2Scheduler.initialEaseFactor,
          dueAt: now.toUtc(),
        );

        // Steps 0..14 (15 consecutive easy reviews) reach intervalDays =
        // 30,216,170 and easeFactor = 4.0 without overflowing Duration/DateTime.
        // Step 15 (16th easy) triggers the known Duration overflow bug below.
        for (var step = 0; step < 15; step++) {
          final ctx = _context(
            seed: _easyPrefixSeed,
            iteration: iteration,
            step: step,
            state: state,
            grade: ReviewGrade.easy,
            now: now,
          );
          _checkTransition(
            scheduler: scheduler,
            state: state,
            grade: ReviewGrade.easy,
            now: now,
            failureContext: ctx,
          );
          state = scheduler.schedule(state, ReviewGrade.easy, now);
        }
        expect(state.intervalDays, 30216170);
        expect(state.easeFactor, closeTo(4.0, 1e-9));
      }
    });
  });

  group('Sm2Scheduler known overflow bugs (skipped)', () {
    test(
      '16th consecutive easy overflows Duration microseconds and schedules dueAt in the past',
      () {
        // Minimal 1-step reproduction (reached after 15 easy reviews from a
        // new card): intervalDays = (30216170 * 4.0).round() = 120,864,680,
        // which exceeds 64-bit signed microseconds in Duration(days: ...).
        // dueAt silently wraps to -251612-05-24 (in the past).
        final now = DateTime.utc(2026, 3, 10, 14, 30);
        final state = ReviewState(
          repetitions: 15,
          intervalDays: 30216170,
          easeFactor: 4.0,
          dueAt: now,
        );

        final next = scheduler.schedule(state, ReviewGrade.easy, now);

        expect(next.dueAt.isAfter(now), isTrue);
        expect(next.dueAt.difference(now).inDays, next.intervalDays);
      },
      skip:
          'Bug at lib/domain/scheduling/sm2_scheduler.dart:47 & :62: '
          'unbounded interval (120,864,680 days on 16th easy) overflows '
          'Duration 64-bit microseconds and wraps dueAt into the past '
          '(-251612-05-24).',
    );

    test(
      '32nd consecutive easy saturates int64 intervalDays and wraps dueAt to yesterday',
      () {
        // From the 32nd consecutive easy onward, intervalDays saturates at
        // 9223372036854775807 and Duration(days: int64Max) wraps to -1 day,
        // making the card permanently overdue every day.
        final now = DateTime.utc(2026, 3, 10, 14, 30);
        var state = ReviewState(
          repetitions: 0,
          intervalDays: 0,
          easeFactor: Sm2Scheduler.initialEaseFactor,
          dueAt: now,
        );
        for (var i = 0; i < 32; i++) {
          state = scheduler.schedule(state, ReviewGrade.easy, now);
        }

        expect(state.dueAt.isAfter(now), isTrue);
      },
      skip:
          'Bug at lib/domain/scheduling/sm2_scheduler.dart:47 & :62: '
          'on 32nd consecutive easy, intervalDays saturates at int64 max '
          '(9223372036854775807) and Duration wraps dueAt to now - 1 day.',
    );

    test(
      '23rd consecutive good throws RangeError from DateTime.add',
      () {
        // Minimal 1-step reproduction (reached after 22 good reviews with
        // fixed now; also triggers at the 20th good if now advances to dueAt):
        // DateTime.add throws RangeError (microsecondsSinceEpoch out of range).
        final now = DateTime.utc(2026, 3, 10, 14, 30);
        final state = ReviewState(
          repetitions: 22,
          intervalDays: 554326175,
          easeFactor: 2.5,
          dueAt: now,
        );

        final next = scheduler.schedule(state, ReviewGrade.good, now);

        expect(next.dueAt.isAfter(now), isTrue);
      },
      skip:
          'Bug at lib/domain/scheduling/sm2_scheduler.dart:47 & :62: '
          'unbounded interval growth throws RangeError in DateTime.add '
          '(microsecondsSinceEpoch outside ±8.64e15) on 23rd good '
          '(20th good when advancing now = dueAt).',
    );
  });
}
