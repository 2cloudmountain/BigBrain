import 'dart:math';

import 'package:big_brain/domain/models/card_phase.dart';
import 'package:big_brain/domain/models/memory_state.dart';
import 'package:big_brain/domain/models/review_grade.dart';
import 'package:big_brain/domain/models/review_state.dart';
import 'package:big_brain/domain/scheduling/fsrs.dart';
import 'package:big_brain/domain/scheduling/fsrs_scheduler.dart';
import 'package:big_brain/domain/scheduling/review_day.dart';
import 'package:big_brain/domain/scheduling/review_queue.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const exact = FsrsScheduler(fuzz: false);
  const again = ReviewGrade.again;
  const hard = ReviewGrade.hard;
  const good = ReviewGrade.good;
  const easy = ReviewGrade.easy;

  final now = DateTime(2026, 12, 21, 10);
  final fresh = ReviewState(dueAt: now.toUtc());

  ReviewState known(int days, {double difficulty = 5, DateTime? last}) =>
      ReviewState(
        phase: CardPhase.review,
        intervalDays: days,
        memory: MemoryState(stability: days.toDouble(), difficulty: difficulty),
        lastReviewedAt:
            last ?? DateTime(now.year, now.month, now.day - days, 10).toUtc(),
        dueAt: now.toUtc(),
      );

  ReviewState answer(
    ReviewState state,
    List<ReviewGrade> grades, {
    FsrsScheduler scheduler = exact,
  }) {
    for (final grade in grades) {
      state = scheduler.schedule(state, grade, now, cardId: 1);
    }
    return state;
  }

  /// (phase, step, minutes or days before the next review)
  (CardPhase, int, int) summary(ReviewState state) => (
    state.phase,
    state.step,
    state.phase.hasSteps
        ? state.dueAt.difference(now).inSeconds
        : state.intervalDays,
  );

  group('learning steps of 1 and 10 minutes', () {
    test('first step', () {
      expect(summary(answer(fresh, [again])), (CardPhase.learning, 0, 60));
      // Halfway between the two steps.
      expect(summary(answer(fresh, [hard])), (CardPhase.learning, 0, 330));
      expect(summary(answer(fresh, [good])), (CardPhase.learning, 1, 600));
      expect(summary(answer(fresh, [easy])), (CardPhase.review, 0, 8));
    });

    test('second step', () {
      final second = answer(fresh, [good]);
      expect(summary(answer(second, [again])), (CardPhase.learning, 0, 60));
      expect(summary(answer(second, [hard])), (CardPhase.learning, 1, 600));
      expect(summary(answer(second, [good])), (CardPhase.review, 0, 2));
      expect(answer(second, [easy]).phase, CardPhase.review);
    });
  });

  group('relearning step of 10 minutes', () {
    test('a forgotten card goes through it, then waits for days again', () {
      final failed = answer(known(30), [again]);
      expect(summary(failed), (CardPhase.relearning, 0, 600));
      expect(failed.intervalDays, greaterThanOrEqualTo(1));

      expect(summary(answer(failed, [again])), (CardPhase.relearning, 0, 600));
      // Only one step: 1.5 times its delay.
      expect(summary(answer(failed, [hard])), (CardPhase.relearning, 0, 900));
      for (final grade in [good, easy]) {
        final back = answer(failed, [grade]);
        expect(back.phase, CardPhase.review);
        expect(back.intervalDays, inInclusiveRange(1, 29));
      }
    });

    test('each failure of the same day counts', () {
      var state = answer(known(100), [again]);
      for (var i = 0; i < 3; i++) {
        final next = answer(state, [again]);
        expect(next.memory!.stability, lessThan(state.memory!.stability));
        expect(next.memory!.difficulty, greaterThan(state.memory!.difficulty));
        state = next;
      }
    });
  });

  test('a step saved by a version with more steps still works', () {
    final state = answer(fresh, [good]).copyWith(step: 7);
    expect(summary(answer(state, [hard])), (CardPhase.learning, 1, 600));
    expect(answer(state, [good]).phase, CardPhase.review);
  });

  group('dates', () {
    test('saved in UTC, at local midday some days later', () {
      final next = answer(fresh, [easy]);
      expect(next.dueAt.isUtc, isTrue);
      expect(next.lastReviewedAt, now.toUtc());
      expect(next.lastReviewedAt!.isUtc, isTrue);
      expect(next.dueAt, DateTime(2026, 12, 29, 12).toUtc());
      expect(answer(fresh, [good]).dueAt.isUtc, isTrue);
    });

    test('a trip to another time zone keeps the review day', () {
      /// Review day of [instant] on a clock [hours] ahead of the one here.
      DateTime dayAway(DateTime instant, int hours) {
        final t = instant.toLocal();
        return DateTime.utc(
          t.year,
          t.month,
          t.day,
          t.hour + hours - reviewDayStartHour,
          t.minute,
        ).copyWith(hour: 0, minute: 0);
      }

      for (final (answered, day) in [
        (DateTime(2026, 12, 15, 9), 15),
        (DateTime(2026, 12, 15, 23, 50), 15),
        // Before 4 in the morning: still the day before.
        (DateTime(2026, 12, 16, 3, 30), 15),
        (DateTime(2026, 12, 16, 4), 16),
      ]) {
        final next = exact.schedule(
          known(3, last: DateTime(2026, 12, 12, 9).toUtc()),
          good,
          answered,
          cardId: 1,
        );
        for (var hours = -8; hours <= 15; hours++) {
          expect(
            dayAway(next.dueAt, hours),
            DateTime.utc(2026, 12, day + next.intervalDays),
            reason: 'answered $answered, $hours h',
          );
        }
      }
    });

    test(
      'an hour skipped by the clocks does not add a review day',
      () {
        // Answered at 3:30 in the night of the 9th to the 10th of March.
        final night = DateTime(2026, 3, 10, 3, 30);
        for (var days = 1; days <= 40; days++) {
          final next = exact.schedule(
            known(days, last: night.toUtc()),
            hard,
            night,
            cardId: 1,
          );
          expect(
            ReviewDay.of(night).daysUntil(ReviewDay.of(next.dueAt)),
            next.intervalDays,
            reason: '$next',
          );
        }
      },
      // Run it with TZ=Europe/Athens to check this case.
      skip: DateTime(2026, 3, 29, 3, 30).hour == 3
          ? 'The clocks of this time zone never skip 3:30.'
          : false,
    );

    test('days are review days, not blocks of 24 hours', () {
      ReviewState reviewedAt(DateTime last, DateTime now) =>
          exact.schedule(known(10, last: last.toUtc()), good, now, cardId: 1);
      final memory = known(10).memory;
      // 14 hours later, but the next day.
      expect(
        reviewedAt(
          DateTime(2026, 12, 20, 20),
          DateTime(2026, 12, 21, 10),
        ).memory,
        const Fsrs().next(memory, good, elapsedDays: 1),
      );
      // After midnight, but before 4 in the morning: the same day.
      expect(
        reviewedAt(
          DateTime(2026, 12, 20, 23),
          DateTime(2026, 12, 21, 2),
        ).memory,
        const Fsrs().next(memory, good, elapsedDays: 0),
      );
    });

    test('a clock set back does not break anything', () {
      final next = exact.schedule(
        known(10, last: DateTime.utc(2027, 6)),
        good,
        now,
        cardId: 1,
      );
      expect(next.memory!.stability.isFinite, isTrue);
      expect(next.intervalDays, greaterThanOrEqualTo(10));
    });

    test('a UTC date gives the same result as the same local date', () {
      expect(
        exact.schedule(known(10), good, now.toUtc(), cardId: 1),
        exact.schedule(known(10), good, now, cardId: 1),
      );
    });
  });

  group('intervals', () {
    test('never above 100 years', () {
      var state = known(36500);
      for (final grade in [hard, good, easy]) {
        state = answer(known(36500), [grade], scheduler: const FsrsScheduler());
        expect(state.intervalDays, lessThanOrEqualTo(36500));
        expect(state.dueAt.year, lessThan(2130));
      }
    });

    test('random answers: limits respected, each grade above the lower one, '
        'and the same result twice', () {
      const scheduler = FsrsScheduler();
      final random = Random(42);
      for (var card = 1; card <= 300; card++) {
        var state = fresh;
        var time = now;
        for (var i = 0; i < 15; i++) {
          final next = {
            for (final grade in ReviewGrade.values)
              grade: scheduler.schedule(state, grade, time, cardId: card),
          };
          final where = 'card $card, answer $i, $state';
          if (state.phase == CardPhase.review) {
            final days = [
              for (final grade in [hard, good, easy]) next[grade]!.intervalDays,
            ];
            expect(days[0], greaterThanOrEqualTo(1), reason: where);
            if (days[1] < 36500) {
              expect(days[1], greaterThan(days[0]), reason: where);
            }
            if (days[2] < 36500) {
              expect(days[2], greaterThan(days[1]), reason: where);
            }
          }
          final grade = ReviewGrade.values[random.nextInt(4)];
          expect(
            scheduler.schedule(state, grade, time, cardId: card),
            next[grade],
            reason: where,
          );
          state = next[grade]!;
          expect(state.dueAt.isAfter(time), isTrue, reason: where);
          if (state.phase == CardPhase.review) {
            expect(state.intervalDays, inInclusiveRange(1, 36500));
            expect(
              ReviewDay.of(time).daysUntil(ReviewDay.of(state.dueAt)),
              state.intervalDays,
              reason: where,
            );
          }
          // Reviewed on time, or up to 20 days late.
          time = state.dueAt.add(Duration(days: random.nextInt(21)));
          if (time.year > 2300) break;
        }
      }
    });
  });

  group('fuzz', () {
    Set<int> daysOf(ReviewState state, ReviewGrade grade) => {
      for (var card = 1; card <= 400; card++)
        const FsrsScheduler()
            .schedule(state, grade, now, cardId: card)
            .intervalDays,
    };

    test('spreads the cards around the exact interval', () {
      final interval = answer(known(30), [good]).intervalDays;
      final days = daysOf(known(30), good);
      expect(days.length, greaterThan(5));
      // 1 day, 15 % from 2.5 to 7, 10 % up to 20, then 5 %.
      final margin = 1 + 0.675 + 1.3 + (interval - 20) * 0.05;
      expect(days.reduce(min), greaterThanOrEqualTo(interval - margin - 1));
      expect(days.reduce(max), lessThanOrEqualTo(interval + margin + 1));
    });

    test('changes at each review of a card', () {
      final days = {
        for (var minute = 0; minute < 60; minute++)
          const FsrsScheduler()
              .schedule(
                known(30, last: DateTime(2026, 11, 21, 10, minute).toUtc()),
                good,
                now,
                cardId: 1,
              )
              .intervalDays,
      };
      expect(days.length, greaterThan(5));
    });

    group('of the steps', () {
      int seconds(ReviewState state, ReviewGrade grade, int card) =>
          const FsrsScheduler()
              .schedule(state, grade, now, cardId: card)
              .dueAt
              .difference(now)
              .inSeconds;

      final second = answer(fresh, [good]);
      final failed = answer(known(30), [again]);

      test('up to 25 % more, never less, and spread out', () {
        for (final (state, grade, delay, more) in [
          (fresh, again, 60, 15),
          (fresh, hard, 330, 82),
          (fresh, good, 600, 150),
          (second, hard, 600, 150),
          (known(30), again, 600, 150),
          (failed, hard, 900, 225),
        ]) {
          final all = [
            for (var card = 1; card <= 400; card++) seconds(state, grade, card),
          ];
          final where = '$state $grade';
          expect(all, everyElement(inInclusiveRange(delay, delay + more - 1)));
          expect(all.reduce(min), lessThan(delay + more * 0.1), reason: where);
          expect(
            all.reduce(max),
            greaterThan(delay + more * 0.9),
            reason: where,
          );
          // Cards added together do not keep the same order.
          final pairs = all.length - 1;
          var swapped = 0;
          for (var i = 0; i < pairs; i++) {
            if (all[i] > all[i + 1]) swapped++;
          }
          expect(swapped / pairs, inInclusiveRange(0.35, 0.65), reason: where);
        }
      });

      test('always the same for one card and one review', () {
        for (var card = 1; card <= 50; card++) {
          expect(seconds(fresh, good, card), seconds(fresh, good, card));
        }
      });

      test('stays within the time a session can show a card in advance', () {
        for (final state in [fresh, second, known(30), failed]) {
          for (final grade in ReviewGrade.values) {
            for (var card = 1; card <= 400; card++) {
              final next = const FsrsScheduler().schedule(
                state,
                grade,
                now,
                cardId: card,
              );
              if (!next.phase.hasSteps) continue;
              expect(
                next.dueAt.difference(now),
                lessThan(ReviewQueue.learnAhead),
              );
            }
          }
        }
      });
    });

    test('none for the shortest intervals', () {
      expect(daysOf(answer(fresh, [good]), good), {2});
    });
  });
}
