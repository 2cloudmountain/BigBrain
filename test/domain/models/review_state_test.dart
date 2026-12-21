import 'package:flutter_test/flutter_test.dart';
import 'package:big_brain/domain/models/review_grade.dart';
import 'package:big_brain/domain/models/review_state.dart';

void main() {
  group('ReviewState', () {
    final due = DateTime.utc(2026, 3, 10, 9, 0);
    final base = ReviewState(
      repetitions: 2,
      intervalDays: 6,
      easeFactor: 2.5,
      dueAt: due,
    );

    test('copyWith keeps every field when called with no arguments', () {
      final copy = base.copyWith();

      expect(copy, base);
      expect(copy.hashCode, base.hashCode);
    });

    test('copyWith replaces only the provided fields', () {
      final nextDue = DateTime.utc(2026, 3, 25, 9, 0);
      final updated = base.copyWith(
        repetitions: 3,
        intervalDays: 15,
        easeFactor: 2.36,
        dueAt: nextDue,
      );

      expect(updated.repetitions, 3);
      expect(updated.intervalDays, 15);
      expect(updated.easeFactor, 2.36);
      expect(updated.dueAt, nextDue);
      // Original state is untouched.
      expect(base.repetitions, 2);
      expect(base.intervalDays, 6);
      expect(base.easeFactor, 2.5);
      expect(base.dueAt, due);
    });

    test('copyWith can update a single field at a time', () {
      expect(base.copyWith(repetitions: 0).repetitions, 0);
      expect(base.copyWith(repetitions: 0).intervalDays, 6);
      expect(base.copyWith(intervalDays: 1).intervalDays, 1);
      expect(base.copyWith(easeFactor: 1.82).easeFactor, 1.82);

      final otherDue = DateTime.utc(2026, 4, 1);
      expect(base.copyWith(dueAt: otherDue).dueAt, otherDue);
    });

    test('equality and hashCode compare all fields', () {
      final same = ReviewState(
        repetitions: 2,
        intervalDays: 6,
        easeFactor: 2.5,
        dueAt: DateTime.utc(2026, 3, 10, 9, 0),
      );

      expect(base, same);
      expect(base.hashCode, same.hashCode);
      expect(base, isNot(base.copyWith(repetitions: 3)));
      expect(base, isNot(base.copyWith(intervalDays: 7)));
      expect(base, isNot(base.copyWith(easeFactor: 2.4)));
      expect(base, isNot(base.copyWith(dueAt: DateTime.utc(2026, 3, 11))));
    });

    test('toString includes all fields', () {
      final text = base.toString();

      expect(text, contains('ReviewState('));
      expect(text, contains('repetitions: 2'));
      expect(text, contains('intervalDays: 6'));
      expect(text, contains('easeFactor: 2.5'));
      expect(text, contains(due.toString()));
    });
  });

  group('ReviewGrade', () {
    test('maps the 4 buttons to their SM-2 quality scores', () {
      expect(ReviewGrade.values, hasLength(4));
      expect(ReviewGrade.again.quality, 1);
      expect(ReviewGrade.hard.quality, 3);
      expect(ReviewGrade.good.quality, 4);
      expect(ReviewGrade.easy.quality, 5);
    });
  });
}
