import 'package:big_brain/domain/text/name_key.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('ignores the capitals', () {
    expect(nameKey('ALGÈBRE'), nameKey('algèbre'));
    expect(nameKey('Œuvre'), nameKey('œuvre'));
  });

  test('ignores the way an accent is stored', () {
    for (final (apart, together) in [
      ('Alge\u0300bre', 'Algèbre'),
      ('E\u0301TE\u0301', 'été'),
      ('Ge\u0301ne\u0301ralite\u0301s', 'Généralités'),
      ('Franc\u0327ais', 'Français'),
      ('E\u0302tre nai\u0308f, ou\u0300 ?', 'Être naïf, où ?'),
      ('Mo\u0308bius', 'Möbius'),
      ('Erdo\u030bs', 'Erdős'),
      ('C\u030cech', 'Čech'),
      ('Espan\u0303a', 'España'),
    ]) {
      expect(nameKey(apart), nameKey(together), reason: together);
      // One key for all: it can be compared with a key made elsewhere.
      expect(nameKey(nameKey(apart)), nameKey(apart));
    }
  });

  test('names that really differ keep different keys', () {
    const names = [
      'e', 'é', 'è', 'ê', 'ë', 'o', 'ô', 'ö', 'ø', 'c', 'ç', 'oe', 'œ', //
      'a b', 'ab', 'a  b', 'n', 'ñ', '1', '01', '',
    ];
    expect(names.map(nameKey).toSet(), hasLength(names.length));
  });

  test('keeps the other characters, even an accent on nothing', () {
    for (final text in ['\u0301', '1\u0301', 'q\u0301', '数学 🔥', 'дом', 'x²']) {
      expect(nameKey(text), text);
    }
  });
}
