import 'package:flutter_test/flutter_test.dart';
import 'package:big_brain/domain/models/memory_state.dart';
import 'package:big_brain/domain/models/card_phase.dart';
import 'package:big_brain/domain/models/review_grade.dart';
import 'package:big_brain/domain/models/review_state.dart';

void main() {
  group('ReviewState', () {
    final base = ReviewState(
      phase: CardPhase.learning,
      step: 1,
      intervalDays: 6,
      memory: const MemoryState(stability: 2.5, difficulty: 5),
      lastReviewedAt: DateTime.utc(2026, 3, 4),
      dueAt: DateTime.utc(2026, 3, 10, 9),
    );
    // One change per field.
    final changed = [
      base.copyWith(phase: CardPhase.review),
      base.copyWith(step: 0),
      base.copyWith(intervalDays: 7),
      base.copyWith(memory: const MemoryState(stability: 3, difficulty: 5)),
      base.copyWith(memory: const MemoryState(stability: 2.5, difficulty: 6)),
      base.copyWith(lastReviewedAt: DateTime.utc(2026, 3, 5)),
      base.copyWith(dueAt: DateTime.utc(2026, 3, 11)),
    ];

    test('by default, a new card', () {
      final state = ReviewState(dueAt: DateTime.utc(2026));
      expect(state.phase, CardPhase.newCard);
      expect(state.memory, isNull);
      expect(state.lastReviewedAt, isNull);
    });

    test('copyWith keeps every field when called with no arguments', () {
      expect(base.copyWith(), base);
      expect(base.copyWith().hashCode, base.hashCode);
    });

    test('equality and copyWith take every field into account', () {
      expect({base, ...changed}, hasLength(changed.length + 1));
    });

    test('toString includes all fields', () {
      expect({
        for (final state in changed) '$state',
      }, hasLength(changed.length));
    });
  });

  group('ReviewGrade', () {
    test('the numbers saved in the history never change', () {
      expect(ReviewGrade.values, hasLength(4));
      expect(ReviewGrade.again.quality, 1);
      expect(ReviewGrade.hard.quality, 3);
      expect(ReviewGrade.good.quality, 4);
      expect(ReviewGrade.easy.quality, 5);
      expect(ReviewGrade.values.map((g) => g.fsrsRating), [1, 2, 3, 4]);
    });
  });
}
