import 'package:big_brain/domain/scheduling/review_day.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('defaultNewCardsPerDay is 20', () {
    expect(defaultNewCardsPerDay, 20);
  });

  test('ReviewDay.of computes local midnight bounds in UTC', () {
    final morning = DateTime(2026, 12, 21, 9, 30);
    final evening = DateTime(2026, 12, 21, 23, 59);
    final nextDay = DateTime(2026, 12, 22, 0, 0);

    final dayMorning = ReviewDay.of(morning);
    final dayEvening = ReviewDay.of(evening);
    final dayNext = ReviewDay.of(nextDay);

    expect(dayMorning.start.isUtc, isTrue);
    expect(dayMorning.end.isUtc, isTrue);
    expect(dayMorning.start, DateTime(2026, 12, 21).toUtc());
    expect(dayMorning.end, DateTime(2026, 12, 22).toUtc());
    expect(dayMorning, equals(dayEvening));
    expect(dayMorning.hashCode, equals(dayEvening.hashCode));
    expect(dayMorning, isNot(equals(dayNext)));
    expect(dayMorning.end, equals(dayNext.start));
  });
}
