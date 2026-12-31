import 'package:big_brain/domain/models/card_phase.dart';
import 'package:big_brain/domain/models/review_grade.dart';
import 'package:big_brain/domain/scheduling/leech.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('only "again" on a known card is a lapse', () {
    for (final phase in CardPhase.values) {
      for (final grade in ReviewGrade.values) {
        expect(
          isLapse(phase, grade),
          phase == CardPhase.review && grade == ReviewGrade.again,
          reason: '$phase $grade',
        );
      }
    }
  });

  test('a card is a leech from 8 lapses', () {
    expect(
      [
        for (final n in [0, 7, 8, 9, 12, 16]) isLeech(n),
      ],
      [false, false, true, true, true, true],
    );
  });

  test('the alert comes at 8 lapses, then every 4', () {
    expect(
      [
        for (var n = 0; n <= 21; n++)
          if (isLeechAlert(n)) n,
      ],
      [8, 12, 16, 20],
    );
  });
}
