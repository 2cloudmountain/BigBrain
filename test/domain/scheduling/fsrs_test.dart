import 'package:big_brain/domain/models/memory_state.dart';
import 'package:big_brain/domain/models/review_grade.dart';
import 'package:big_brain/domain/scheduling/fsrs.dart';
import 'package:flutter_test/flutter_test.dart';

import 'py_fsrs_values.dart';

void main() {
  const fsrs = Fsrs();

  test('same results as py-fsrs, the reference implementation', () {
    for (final (c, answers) in pyFsrsCards.indexed) {
      MemoryState? memory;
      for (final (a, answer) in answers.indexed) {
        final (days, rating, stability, difficulty, interval) = answer;
        memory = fsrs.next(
          memory,
          ReviewGrade.values[rating - 1],
          elapsedDays: days,
        );
        final where = 'card $c, answer $a';
        expect(
          memory.stability,
          closeTo(stability, stability * 1e-9),
          reason: where,
        );
        expect(memory.difficulty, closeTo(difficulty, 1e-9), reason: where);
        expect(
          fsrs.interval(memory).round().clamp(1, 36500),
          interval,
          reason: where,
        );
      }
    }
  });

  test('the chance of remembering is 90 % after "stability" days', () {
    const memory = MemoryState(stability: 12, difficulty: 5);
    expect(fsrs.retrievability(memory, elapsedDays: 0), 1);
    expect(fsrs.retrievability(memory, elapsedDays: 12), closeTo(0.9, 1e-12));
    expect(fsrs.interval(memory), closeTo(12, 1e-9));
  });

  test('a higher retention gives shorter intervals', () {
    const memory = MemoryState(stability: 100, difficulty: 5);
    expect(
      const Fsrs(desiredRetention: 0.95).interval(memory),
      lessThan(fsrs.interval(memory)),
    );
  });

  test('stability and difficulty stay within their limits', () {
    for (final grade in ReviewGrade.values) {
      MemoryState? memory;
      for (var i = 0; i < 500; i++) {
        memory = fsrs.next(memory, grade, elapsedDays: i.isEven ? 0 : 36500);
        expect(memory.stability, inInclusiveRange(0.001, 36500));
        expect(memory.difficulty, inInclusiveRange(1, 10));
      }
    }
  });
}
