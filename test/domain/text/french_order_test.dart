import 'package:big_brain/domain/text/french_order.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('sortedFrench: same order, and equal texts are not moved', () {
    final items = [
      (1, 'Topologie'),
      (2, 'Chapitre 10'),
      (3, 'été'),
      (4, 'Chapitre 2'),
      (5, 'été'),
    ];
    expect(sortedFrench(items, (item) => item.$2).map((item) => item.$1), [
      4,
      2,
      3,
      5,
      1,
    ]);
  });

  List<String> sorted(List<String> texts) => [...texts]..sort(compareFrench);

  test('ignores accents and capitals', () {
    expect(
      sorted([
        'Topologie',
        'analyse',
        'Électronique',
        'Probabilités',
        'Écologie',
      ]),
      ['analyse', 'Écologie', 'Électronique', 'Probabilités', 'Topologie'],
    );
  });

  test('ignores accents stored apart from their letter', () {
    // "É" in two characters, as in the names of the files of a Mac.
    const electronics = 'E\u0301lectronique';
    expect(sorted(['Ezio', electronics, 'Topologie']), [
      electronics,
      'Ezio',
      'Topologie',
    ]);
    expect(sorted(['C\u0327a', 'Cz']), ['C\u0327a', 'Cz']);
  });

  test('compares the numbers as numbers', () {
    expect(
      sorted(['Chapitre 10', 'Chapitre 2 – B', 'Chapitre 1', 'Chapitre 2 – A']),
      ['Chapitre 1', 'Chapitre 2 – A', 'Chapitre 2 – B', 'Chapitre 10'],
    );
  });

  test('puts the shorter text first when it starts the other one', () {
    expect(sorted(['Suites 2', 'Suites', '']), ['', 'Suites', 'Suites 2']);
  });

  test('always gives the same order to texts that only differ by accents', () {
    expect(sorted(['Côté', 'Cote']), sorted(['Cote', 'Côté']));
    expect(compareFrench('Cote', 'Côté'), isNot(0));
    expect(compareFrench('Cote', 'Cote'), 0);
  });

  test('accepts numbers too long for an int', () {
    expect(compareFrench('9' * 30, '1${'0' * 30}'), isNegative);
  });
}
