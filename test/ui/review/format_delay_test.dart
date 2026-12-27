import 'package:big_brain/ui/review/format_delay.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('minutes, days, months, then years', () {
    for (final (delay, text) in const [
      (Duration(minutes: 1), '1 min'),
      (Duration(seconds: 330), '6 min'),
      (Duration(minutes: 10), '10 min'),
      (Duration(days: 1), '1 j'),
      (Duration(days: 30), '30 j'),
      (Duration(days: 31), '1 mois'),
      (Duration(days: 46), '1,5 mois'),
      (Duration(days: 365), '1 an'),
      (Duration(days: 400), '1,1 an'),
      (Duration(days: 730), '2 ans'),
      (Duration(days: 36500), '100 ans'),
    ]) {
      expect(formatDelay(delay), text);
    }
  });
}
