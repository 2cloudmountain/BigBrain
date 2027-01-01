import 'dart:math';

import 'package:big_brain/domain/models/band_color.dart';
import 'package:big_brain/domain/models/subject.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Subject folder(int id, [BandColor? color]) =>
      Subject(id: id, name: '$id', bandColor: color);

  test('takes the color of the art panel when it is free', () {
    expect(missingBandColors([folder(1), folder(2), folder(3)]), {
      1: BandColor.blue,
      2: BandColor.apricot,
      3: BandColor.cream,
    });
  });

  test('avoids both neighbors', () {
    // The panel of 8 is coral, then blue is taken too.
    expect(
      missingBandColors([
        folder(1, BandColor.coral),
        folder(8),
        folder(2, BandColor.blue),
      ]),
      {8: BandColor.apricot},
    );
  });

  test('never changes a chosen color, even next to the same one', () {
    expect(
      missingBandColors([
        folder(1, BandColor.coral),
        folder(2, BandColor.coral),
      ]),
      isEmpty,
    );
  });

  test('folders added one by one never touch the same color', () {
    final random = Random(1);
    final roots = <Subject>[];
    for (var id = 1; id <= 200; id++) {
      roots.insert(random.nextInt(roots.length + 1), folder(id));
      final chosen = missingBandColors(roots);
      expect(chosen.keys, [id]);
      final index = roots.indexWhere((s) => s.id == id);
      roots[index] = folder(id, chosen[id]);
      for (var i = 1; i < roots.length; i++) {
        expect(roots[i].bandColor, isNot(roots[i - 1].bandColor));
      }
    }
  });
}
