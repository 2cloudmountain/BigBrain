import 'package:big_brain/domain/scheduling/review_day.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('defaultNewCardsPerDay is 20', () {
    expect(defaultNewCardsPerDay, 20);
  });

  test('ReviewDay.of goes from 4 to 4 in the morning, in UTC', () {
    final morning = DateTime(2026, 12, 21, 9, 30);
    final evening = DateTime(2026, 12, 22, 3, 59);
    final nextDay = DateTime(2026, 12, 22, 4, 0);

    final dayMorning = ReviewDay.of(morning);
    final dayEvening = ReviewDay.of(evening);
    final dayNext = ReviewDay.of(nextDay);

    expect(dayMorning.start.isUtc, isTrue);
    expect(dayMorning.end.isUtc, isTrue);
    expect(dayMorning.start, DateTime(2026, 12, 21, 4).toUtc());
    expect(dayMorning.end, DateTime(2026, 12, 22, 4).toUtc());
    expect(dayMorning, equals(dayEvening));
    expect(dayMorning.hashCode, equals(dayEvening.hashCode));
    expect(dayMorning, isNot(equals(dayNext)));
    expect(dayMorning.end, equals(dayNext.start));
  });

  // Twice a year, a day lasts 23 or 25 hours. This test only proves something
  // in a time zone that changes its clocks, for example:
  //   TZ=Europe/Paris flutter test test/domain/scheduling
  test(
    'a day always ends at 4 in the morning, even when the clocks change',
    () {
      for (var i = 0; i < 365; i++) {
        final noon = DateTime(2027, 1, 1 + i, 12);
        final day = ReviewDay.of(noon);
        final next = ReviewDay.of(DateTime(2027, 1, 2 + i, 12));

        expect(day.end, next.start, reason: 'day of $noon');
        expect(day.start.toLocal().day, noon.day, reason: 'day of $noon');
        expect(day.end.toLocal().hour, 4, reason: 'day of $noon');
      }
    },
  );

  test('an instant in UTC gives the same day as the same local instant', () {
    final local = DateTime(2026, 12, 21, 4, 30);
    expect(ReviewDay.of(local.toUtc()), ReviewDay.of(local));
    expect(ReviewDay.of(local.toUtc()).localDay, 21);
  });

  test('daysUntil counts days of the calendar', () {
    int days(DateTime from, DateTime to) =>
        ReviewDay.of(from).daysUntil(ReviewDay.of(to));
    expect(days(DateTime(2026, 12, 21, 23), DateTime(2026, 12, 22, 3)), 0);
    expect(days(DateTime(2026, 12, 21, 23), DateTime(2026, 12, 22, 5)), 1);
    expect(days(DateTime(2026, 12, 31, 12), DateTime(2027, 1, 1, 2)), 0);
    expect(days(DateTime(2026, 7, 1, 12), DateTime(2027, 7, 1, 12)), 365);
    expect(days(DateTime(2026, 12, 21, 12), DateTime(2026, 12, 20, 12)), -1);
  });
}
