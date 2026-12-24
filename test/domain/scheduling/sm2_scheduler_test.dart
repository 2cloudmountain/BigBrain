import 'package:flutter_test/flutter_test.dart';
import 'package:big_brain/domain/models/review_grade.dart';
import 'package:big_brain/domain/models/review_state.dart';
import 'package:big_brain/domain/scheduling/scheduler.dart';
import 'package:big_brain/domain/scheduling/sm2_scheduler.dart';

void main() {
  const Scheduler scheduler = Sm2Scheduler();
  final baseTime = DateTime.utc(2026, 3, 10, 14, 30);

  ReviewState newCard() => ReviewState(
    repetitions: 0,
    intervalDays: 0,
    easeFactor: Sm2Scheduler.initialEaseFactor,
    dueAt: baseTime,
  );

  group('Sm2Scheduler — first review of a new card', () {
    test('again (q = 1): reps 0, interval 1, ease 1.96', () {
      // q = 1 < 3 -> repetitions = 0, intervalDays = 1
      // diff = 5 - 1 = 4
      // EF' = 2.5 + (0.1 - 4 * (0.08 + 0.02 * 4)) = 2.5 + (0.1 - 0.64) = 1.96
      final next = scheduler.schedule(newCard(), ReviewGrade.again, baseTime);

      expect(next.repetitions, 0);
      expect(next.intervalDays, 1);
      expect(next.easeFactor, closeTo(1.96, 1e-9));
      expect(next.dueAt, DateTime.utc(2026, 3, 11, 14, 30));
    });

    test('hard (q = 3): reps 1, interval 1, ease 2.36', () {
      // q = 3 >= 3, old repetitions = 0 -> intervalDays = 1, repetitions = 1
      // diff = 5 - 3 = 2
      // EF' = 2.5 + (0.1 - 2 * (0.08 + 0.02 * 2)) = 2.5 + (0.1 - 0.24) = 2.36
      final next = scheduler.schedule(newCard(), ReviewGrade.hard, baseTime);

      expect(next.repetitions, 1);
      expect(next.intervalDays, 1);
      expect(next.easeFactor, closeTo(2.36, 1e-9));
      expect(next.dueAt, DateTime.utc(2026, 3, 11, 14, 30));
    });

    test('good (q = 4): reps 1, interval 1, ease 2.5', () {
      // q = 4 >= 3, old repetitions = 0 -> intervalDays = 1, repetitions = 1
      // diff = 5 - 4 = 1
      // EF' = 2.5 + (0.1 - 1 * (0.08 + 0.02 * 1)) = 2.5 + 0.00 = 2.5
      final next = scheduler.schedule(newCard(), ReviewGrade.good, baseTime);

      expect(next.repetitions, 1);
      expect(next.intervalDays, 1);
      expect(next.easeFactor, closeTo(2.5, 1e-9));
      expect(next.dueAt, DateTime.utc(2026, 3, 11, 14, 30));
    });

    test('easy (q = 5): reps 1, interval 1, ease 2.6', () {
      // q = 5 >= 3, old repetitions = 0 -> intervalDays = 1, repetitions = 1
      // diff = 5 - 5 = 0
      // EF' = 2.5 + (0.1 - 0) = 2.6
      final next = scheduler.schedule(newCard(), ReviewGrade.easy, baseTime);

      expect(next.repetitions, 1);
      expect(next.intervalDays, 1);
      expect(next.easeFactor, closeTo(2.6, 1e-9));
      expect(next.dueAt, DateTime.utc(2026, 3, 11, 14, 30));
    });
  });

  group('Sm2Scheduler — intervals and sequences', () {
    test('second review (reps 1) with good sets interval to 6 days', () {
      final afterFirst = ReviewState(
        repetitions: 1,
        intervalDays: 1,
        easeFactor: 2.5,
        dueAt: baseTime,
      );

      // q = 4 >= 3, old repetitions = 1 -> intervalDays = 6, repetitions = 2
      // EF' = 2.5 + 0.00 = 2.5
      final next = scheduler.schedule(afterFirst, ReviewGrade.good, baseTime);

      expect(next.repetitions, 2);
      expect(next.intervalDays, 6);
      expect(next.easeFactor, closeTo(2.5, 1e-9));
      expect(next.dueAt, DateTime.utc(2026, 3, 16, 14, 30));
    });

    test('chain of good: intervals 1, 6, 15, 38 and ease stays 2.5', () {
      var state = newCard();
      var now = baseTime;

      // 1st good: old reps 0 -> interval 1, reps 1, ease 2.5
      state = scheduler.schedule(state, ReviewGrade.good, now);
      expect(state.repetitions, 1);
      expect(state.intervalDays, 1);
      expect(state.easeFactor, closeTo(2.5, 1e-9));

      // 2nd good: old reps 1 -> interval 6, reps 2, ease 2.5
      now = state.dueAt;
      state = scheduler.schedule(state, ReviewGrade.good, now);
      expect(state.repetitions, 2);
      expect(state.intervalDays, 6);
      expect(state.easeFactor, closeTo(2.5, 1e-9));

      // 3rd good: old reps 2 -> (6 * 2.5).round() = 15, reps 3, ease 2.5
      now = state.dueAt;
      state = scheduler.schedule(state, ReviewGrade.good, now);
      expect(state.repetitions, 3);
      expect(state.intervalDays, 15);
      expect(state.easeFactor, closeTo(2.5, 1e-9));

      // 4th good: old reps 3 -> (15 * 2.5).round() = (37.5).round() = 38,
      // reps 4, ease 2.5
      now = state.dueAt;
      state = scheduler.schedule(state, ReviewGrade.good, now);
      expect(state.repetitions, 4);
      expect(state.intervalDays, 38);
      expect(state.easeFactor, closeTo(2.5, 1e-9));
    });

    test('hand-traced sequence: good, good, hard, again, good', () {
      var state = newCard();
      var now = baseTime;

      // 1. good (q = 4):
      //    old reps = 0 -> interval = 1, reps = 1
      //    EF' = 2.5 + 0.00 = 2.5
      state = scheduler.schedule(state, ReviewGrade.good, now);
      expect(state.repetitions, 1);
      expect(state.intervalDays, 1);
      expect(state.easeFactor, closeTo(2.5, 1e-9));

      // 2. good (q = 4):
      //    old reps = 1 -> interval = 6, reps = 2
      //    EF' = 2.5 + 0.00 = 2.5
      now = state.dueAt;
      state = scheduler.schedule(state, ReviewGrade.good, now);
      expect(state.repetitions, 2);
      expect(state.intervalDays, 6);
      expect(state.easeFactor, closeTo(2.5, 1e-9));

      // 3. hard (q = 3):
      //    old reps = 2 -> interval = (6 * 2.5).round() = 15 (uses OLD ease)
      //    reps = 3
      //    EF' = 2.5 - 0.14 = 2.36
      now = state.dueAt;
      state = scheduler.schedule(state, ReviewGrade.hard, now);
      expect(state.repetitions, 3);
      expect(state.intervalDays, 15);
      expect(state.easeFactor, closeTo(2.36, 1e-9));

      // 4. again (q = 1):
      //    q < 3 -> reps = 0, interval = 1
      //    EF' = 2.36 - 0.54 = 1.82
      now = state.dueAt;
      state = scheduler.schedule(state, ReviewGrade.again, now);
      expect(state.repetitions, 0);
      expect(state.intervalDays, 1);
      expect(state.easeFactor, closeTo(1.82, 1e-9));

      // 5. good (q = 4):
      //    old reps = 0 -> interval = 1, reps = 1
      //    EF' = 1.82 + 0.00 = 1.82
      now = state.dueAt;
      state = scheduler.schedule(state, ReviewGrade.good, now);
      expect(state.repetitions, 1);
      expect(state.intervalDays, 1);
      expect(state.easeFactor, closeTo(1.82, 1e-9));
    });

    test('failure after 3 successes resets reps to 0, interval to 1, '
        'and drops ease by 0.54', () {
      final afterThree = ReviewState(
        repetitions: 3,
        intervalDays: 15,
        easeFactor: 2.5,
        dueAt: baseTime,
      );

      // q = 1 < 3 -> reps = 0, interval = 1
      // EF' = 2.5 - 0.54 = 1.96
      final next = scheduler.schedule(afterThree, ReviewGrade.again, baseTime);

      expect(next.repetitions, 0);
      expect(next.intervalDays, 1);
      expect(next.easeFactor, closeTo(1.96, 1e-9));
      expect(next.dueAt, DateTime.utc(2026, 3, 11, 14, 30));
    });
  });

  group('Sm2Scheduler — ease factor bounds', () {
    test('repeated again from 2.5 floors at 1.3 and stays at 1.3', () {
      var state = newCard();

      // 1st again: 2.5 - 0.54 = 1.96
      state = scheduler.schedule(state, ReviewGrade.again, baseTime);
      expect(state.easeFactor, closeTo(1.96, 1e-9));

      // 2nd again: 1.96 - 0.54 = 1.42
      state = scheduler.schedule(state, ReviewGrade.again, baseTime);
      expect(state.easeFactor, closeTo(1.42, 1e-9));

      // 3rd again: 1.42 - 0.54 = 0.88 -> floored to 1.3
      state = scheduler.schedule(state, ReviewGrade.again, baseTime);
      expect(state.easeFactor, closeTo(1.3, 1e-9));

      // 4th again: 1.3 - 0.54 = 0.76 -> stays at 1.3
      state = scheduler.schedule(state, ReviewGrade.again, baseTime);
      expect(state.easeFactor, closeTo(1.3, 1e-9));
    });

    test('hard at ease 1.35 floors at 1.3 instead of 1.21', () {
      final lowEase = ReviewState(
        repetitions: 2,
        intervalDays: 6,
        easeFactor: 1.35,
        dueAt: baseTime,
      );

      // interval = (6 * 1.35).round() = (8.1).round() = 8, reps = 3
      // EF' = 1.35 - 0.14 = 1.21 -> floored to 1.3
      final next = scheduler.schedule(lowEase, ReviewGrade.hard, baseTime);

      expect(next.repetitions, 3);
      expect(next.intervalDays, 8);
      expect(next.easeFactor, closeTo(1.3, 1e-9));
    });

    test('easy increases ease by 0.1 each time with no upper limit', () {
      var state = newCard();

      // 1st easy: 2.5 + 0.1 = 2.6 (reps 1, interval 1)
      state = scheduler.schedule(state, ReviewGrade.easy, baseTime);
      expect(state.repetitions, 1);
      expect(state.intervalDays, 1);
      expect(state.easeFactor, closeTo(2.6, 1e-9));

      // 2nd easy: 2.6 + 0.1 = 2.7 (reps 2, interval 6)
      state = scheduler.schedule(state, ReviewGrade.easy, baseTime);
      expect(state.repetitions, 2);
      expect(state.intervalDays, 6);
      expect(state.easeFactor, closeTo(2.7, 1e-9));

      // 3rd easy: (6 * 2.7).round() = (16.2).round() = 16, 2.7 + 0.1 = 2.8
      state = scheduler.schedule(state, ReviewGrade.easy, baseTime);
      expect(state.repetitions, 3);
      expect(state.intervalDays, 16);
      expect(state.easeFactor, closeTo(2.8, 1e-9));

      // Already high ease keeps growing with no cap: 4.0 + 0.1 = 4.1
      // interval = (10 * 4.0).round() = 40, reps = 4
      final highEase = ReviewState(
        repetitions: 3,
        intervalDays: 10,
        easeFactor: 4.0,
        dueAt: baseTime,
      );
      final nextHigh = scheduler.schedule(highEase, ReviewGrade.easy, baseTime);
      expect(nextHigh.repetitions, 4);
      expect(nextHigh.intervalDays, 40);
      expect(nextHigh.easeFactor, closeTo(4.1, 1e-9));
    });
  });

  group('Sm2Scheduler — UTC dueAt, immutability, purity', () {
    test('dueAt is now + intervalDays in UTC for a UTC input', () {
      final state = ReviewState(
        repetitions: 1,
        intervalDays: 1,
        easeFactor: 2.5,
        dueAt: DateTime.utc(2026, 1, 1),
      );
      final now = DateTime.utc(2026, 3, 28, 22, 15);

      // interval = 6 days -> 2026-03-28 + 6 days = 2026-04-03 22:15 UTC
      final next = scheduler.schedule(state, ReviewGrade.good, now);

      expect(next.dueAt.isUtc, isTrue);
      expect(next.dueAt, DateTime.utc(2026, 4, 3, 22, 15));
    });

    test(
      'local now still produces a UTC dueAt equal to now.toUtc() + interval',
      () {
        final state = ReviewState(
          repetitions: 1,
          intervalDays: 1,
          easeFactor: 2.5,
          dueAt: baseTime,
        );
        final localNow = DateTime(2026, 6, 15, 18, 45);

        // interval = 6 days -> localNow.toUtc() + 6 days
        final next = scheduler.schedule(state, ReviewGrade.good, localNow);

        expect(next.dueAt.isUtc, isTrue);
        expect(next.dueAt, localNow.toUtc().add(const Duration(days: 6)));
      },
    );

    test(
      'does not mutate the input state and is pure across repeated calls',
      () {
        final input = ReviewState(
          repetitions: 2,
          intervalDays: 6,
          easeFactor: 2.5,
          dueAt: baseTime,
        );
        final snapshot = input.copyWith();

        final first = scheduler.schedule(input, ReviewGrade.hard, baseTime);
        final second = scheduler.schedule(input, ReviewGrade.hard, baseTime);

        // Input is unchanged.
        expect(input, snapshot);
        // Same arguments always yield equal results.
        expect(first, second);
        expect(first.hashCode, second.hashCode);
      },
    );
  });

  test('the interval stops growing at 36500 days (100 years)', () {
    // The number is written here on purpose: comparing with
    // Sm2Scheduler.maxIntervalDays would accept any value of the constant.
    final next = scheduler.schedule(
      ReviewState(
        repetitions: 10,
        intervalDays: 30000,
        easeFactor: 2.5,
        dueAt: baseTime,
      ),
      ReviewGrade.good,
      baseTime,
    );
    expect(next.intervalDays, 36500);
  });

  test('a repeated failure in the same session keeps the ease', () {
    final state = ReviewState(
      repetitions: 0,
      intervalDays: 1,
      easeFactor: 1.96,
      dueAt: baseTime,
    );
    ReviewState next(ReviewGrade grade) =>
        scheduler.schedule(state, grade, baseTime, alreadyFailed: true);

    expect(next(ReviewGrade.again).easeFactor, 1.96);
    expect(next(ReviewGrade.again).intervalDays, 1);
    // The other grades still count.
    expect(next(ReviewGrade.hard).easeFactor, closeTo(1.82, 1e-9));
    expect(next(ReviewGrade.easy).easeFactor, closeTo(2.06, 1e-9));
  });
}
