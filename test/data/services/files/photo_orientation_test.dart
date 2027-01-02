import 'package:big_brain/data/services/files/photo_orientation.dart';
import 'package:flutter_test/flutter_test.dart';

List<ReadLine> _read(
  String text, {
  double? angle = 0,
  double? confidence = 0.9,
}) => [
  ReadLine([
    for (final word in text.split(' ')) ReadWord(word, confidence: confidence),
  ], angle: angle),
];

const _page = 'Une suite croissante et majorée converge vers une limite réelle';

/// What upside-down letters look like when they are read as they come.
const _garbage = 'euq snld e uoIssnH 3lle9 xnv wq jnod';

void main() {
  const nothing = <ReadLine>[];

  test('text in one direction only: turned to it', () {
    for (var turns = 0; turns < 4; turns++) {
      final readings = [
        for (var i = 0; i < 4; i++)
          i == turns ? _read(_page) : _read(_garbage, confidence: 0.4),
      ];
      expect(chooseQuarterTurns(readings), turns);
    }
  });

  test('a recognizer that reads in every direction: the angle decides', () {
    expect(
      chooseQuarterTurns([
        _read(_page, angle: 178),
        _read(_page, angle: -91),
        _read(_page, angle: -3),
        _read(_page, angle: 88),
      ]),
      2,
    );
    // The same text everywhere, and no direction to tell them apart.
    expect(chooseQuarterTurns(List.filled(4, _read(_page))), 0);
    expect(chooseQuarterTurns(List.filled(4, _read(_page, angle: null))), 0);
  });

  test('little or no text: left as it is', () {
    for (final reading in [
      nothing,
      _read('Figure Paris'), // A drawing with two names.
      _read('les des une par sur'), // Five words, but short ones.
      _read('anticonstitutionnellement'), // A single word.
      _read(_page, confidence: 0.3),
      _read(_page, confidence: null),
      _read('x²+3x=12 f(x) 2024 A4 12:30 bcd xyz kg'),
      _read(_page, angle: 45),
    ]) {
      expect(chooseQuarterTurns([nothing, nothing, reading, nothing]), 0);
    }
  });

  test('no clear margin: left as it is', () {
    const half = 'Une suite croissante et majorée converge';
    // Over the photo as it is, and over another turn.
    expect(
      chooseQuarterTurns([_read(half), nothing, _read(_page), nothing]),
      0,
    );
    expect(
      chooseQuarterTurns([nothing, _read(half), _read(_page), nothing]),
      0,
    );
    expect(
      chooseQuarterTurns([_read('Une note'), nothing, _read(_page), nothing]),
      2,
    );
  });

  test('isClearlyUpright needs a lot of text', () {
    expect(isClearlyUpright([..._read(_page), ..._read(_page)]), isTrue);
    expect(isClearlyUpright(_read(_page)), isFalse);
    expect(isClearlyUpright(nothing), isFalse);
    expect(
      isClearlyUpright([
        ..._read(_page, angle: 180),
        ..._read(_page, angle: 180),
      ]),
      isFalse,
    );
  });
}
