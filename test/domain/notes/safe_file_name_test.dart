import 'dart:convert';
import 'dart:math';

import 'package:big_brain/domain/notes/safe_file_name.dart';
import 'package:flutter_test/flutter_test.dart';

/// Signs that Android or Windows refuse in a name.
final _forbidden = RegExp(r'[/\\:*?"<>|\u0000-\u001F\u007F-\u009F]');

/// Characters that change the direction of the text.
final _direction = RegExp('[\u200E\u200F\u202A-\u202E\u2066-\u2069]');

final _reserved = RegExp(
  r'^(?:con|prn|aux|nul|com[0-9¹²³]|lpt[0-9¹²³]) *(?:\.|$)',
  caseSensitive: false,
);

/// Everything that must be true for any name.
void expectSafe(String safe, {required String from}) {
  final reason = 'from ${jsonEncode(from)}: ${jsonEncode(safe)}';
  expect(safe, isNotEmpty, reason: reason);
  expect(safe, isNot(contains(_forbidden)), reason: reason);
  expect(safe, isNot(contains(_direction)), reason: reason);
  expect(safe, isNot(matches(RegExp(r'^[\s.]|[\s.]$'))), reason: reason);
  expect(safe, isNot(matches(_reserved)), reason: reason);
  // One more than the limit: the "_" added to a reserved name.
  expect(safe.runes.length, lessThanOrEqualTo(101), reason: reason);
  expect(utf8.encode(safe).length, lessThanOrEqualTo(201), reason: reason);
  // Half an emoji would come back as another character.
  expect(utf8.decode(utf8.encode(safe)), safe, reason: reason);
}

void main() {
  /// The expected name, for a folder and for a note.
  void check(Map<String, String> names) {
    names.forEach((name, expected) {
      expect(safeFolderName(name), expected, reason: 'folder $name');
      expect(safeNoteName(name), expected, reason: 'note $name');
      expectSafe(expected, from: name);
    });
  }

  test('a normal name is not changed', () {
    for (final name in [
      'Suites',
      'Élève, cœur, naïve, ÇA',
      "L'été – partie 2 (fin)",
      'Chapitre 1.2',
      'a & b = c + d ; 100 % @ ~ !',
      'Ανάλυση 数学 📐',
      'Suites.md',
    ]) {
      check({name: name});
    }
  });

  test('forbidden signs are replaced or removed', () {
    check({
      'a/b': 'a-b',
      r'a\b': 'a-b',
      'a:b': 'a-b',
      'a|b': 'a-b',
      'a*b': 'ab',
      'a?b': 'ab',
      'a<b': 'ab',
      'a>b': 'ab',
      'a"b"': "a'b'",
      'Chapitre 2 : groupes ?': 'Chapitre 2 - groupes',
    });
  });

  test('a note also loses the signs that break the links of Obsidian', () {
    expect(safeNoteName('C# [a] x^2'), 'C a x 2');
    expect(safeFolderName('C# [a] x^2'), 'C# [a] x^2');
  });

  test('names reserved by Windows', () {
    check({
      'con': 'con_',
      'CON': 'CON_',
      'Nul': 'Nul_',
      'prn': 'prn_',
      'aux': 'aux_',
      'com1': 'com1_',
      'LPT9': 'LPT9_',
      'com¹': 'com¹_',
      'con.txt': 'con_.txt',
      'aux.tar.gz': 'aux_.tar.gz',
      'con .txt': 'con_ .txt',
      'con.': 'con_',
      '?con*': 'con_',
      // Not reserved.
      'conique': 'conique',
      'com': 'com',
      'com12': 'com12',
      'Le con': 'Le con',
    });
  });

  test('dots and spaces around', () {
    check({
      'a.': 'a',
      'a...': 'a',
      'a. . ': 'a',
      '  a  ': 'a',
      '.a': 'a',
      '...a': 'a',
      '. . a': 'a',
      'a  \t b': 'a b',
      // The signs removed at the end can leave a dot or a space there.
      'a. ?': 'a',
      'a...b': 'a...b',
    });
  });

  test('a name never leads to another folder', () {
    check({
      '../../x': '-..-x',
      r'..\..\x': '-..-x',
      '/etc/passwd': '-etc-passwd',
      'C:/x': 'C--x',
      './x': '-x',
    });
  });

  test('nothing left: a default name', () {
    for (final name in [
      '',
      ' ',
      '.',
      '..',
      '. .. .',
      '???',
      '\u0000',
      '\u202E',
      '\n',
      '\uD83D',
      r'$$',
      r'$\{\}$',
    ]) {
      expect(safeFolderName(name), 'Dossier', reason: jsonEncode(name));
      expect(safeNoteName(name), 'Cours sans titre', reason: jsonEncode(name));
    }
    expect(safeNoteName('#^[]'), 'Cours sans titre');
  });

  test('invisible characters', () {
    check({
      'a\u0000b': 'ab',
      'a\u0007\u001B\u007F\u0085b': 'ab',
      'a\nb\r\nc': 'a b c',
      'a\u2028b\u2029c': 'a b c',
      'a\u00A0b': 'a b',
      'a\u200Bb\uFEFFc\u00ADd': 'ab cd',
      // "gpj.exe" shown as "exe.jpg".
      '\u202Egpj.exe': 'gpj.exe',
      'a\u200Eb\u200Fc\u202Ad\u202Be\u202Cf\u202Dg': 'abcdefg',
      'a\u2066b\u2067c\u2068d\u2069e': 'abcde',
    });
  });

  test('the Arabic letter mark also changes the direction', () {
    check({'a\u061Cb': 'ab'});
  });

  test('half a character is removed', () {
    check({'a\uD83Db': 'ab', 'a\uDE00b': 'ab', '\uDE00\uD83D😀': '😀'});
  });

  group('a long name', () {
    test('is limited in characters', () {
      check({
        'a' * 100: 'a' * 100,
        'a' * 101: 'a' * 100,
        'a' * 100000: 'a' * 100,
        // The cut leaves a space or a dot at the end.
        '${'a' * 99} b': 'a' * 99,
        '${'a' * 98}. b': 'a' * 98,
      });
    });

    test('is limited in bytes', () {
      check({
        'é' * 150: 'é' * 100,
        '数' * 150: '数' * 66,
        // Never half an emoji.
        '😀' * 150: '😀' * 50,
        'a${'😀' * 150}': 'a${'😀' * 49}',
      });
    });

    test('is limited after the cleaning', () {
      check({'${'?' * 500}Suites': 'Suites'});
    });

    test('and reserved keeps the limit', () {
      final safe = safeFolderName('con.${'x' * 200}');
      expect(safe, startsWith('con_.'));
      expect(safeFolderName(safe), safe);
    });
  });

  test('formulas can still be read', () {
    check({
      r'Fonction $f$': 'Fonction f',
      r'Le corps $\mathbb{R}$': 'Le corps mathbbR',
      r'$\frac{1}{2}$ et $x_n$': 'frac12 et x_n',
      r'$a/b$': 'a-b',
      r'$$x$$': 'x',
      // A price is not a formula.
      r'5 $': r'5 $',
      r'\alpha': '-alpha',
    });
    expect(safeNoteName(r'$x^2$'), 'x 2');
  });

  test('any name is safe, and a safe name does not change', () {
    final random = Random(20261228);
    const pieces = [
      '/', r'\', ':', '*', '?', '"', '<', '>', '|', '.', '..', ' ', '  ', //
      r'$', '{', '}', '#', '^', '[', ']', '-', '_', "'", '(2)', '.md', '~',
      'con', 'NUL', 'com1', 'lpt³', 'a', 'B', 'é', 'e\u0301', 'œ', '数', '😀',
      '👨‍👩‍👧', '\uD83D', '\uDE00', '\u0000', '\u001F', '\u007F', '\u0085',
      '\n', '\r', '\t', '\u00A0', '\u00AD', '\u200B', '\u200D', '\u200E',
      '\u202E', '\u2028', '\u2066', '\uFEFF', '\uFFFF', 'mot',
    ];
    final long = 'x' * 95;
    for (var i = 0; i < 20000; i++) {
      final name = StringBuffer(random.nextInt(20) == 0 ? long : '');
      for (var j = random.nextInt(12); j > 0; j--) {
        final piece = pieces[random.nextInt(pieces.length)];
        name.write(random.nextInt(30) == 0 ? piece * 60 : piece);
      }
      for (final safeName in [safeFolderName, safeNoteName]) {
        final safe = safeName('$name');
        expectSafe(safe, from: '$name');
        // Except a long reserved name, see "and reserved keeps the limit".
        if (safe.runes.length <= 100 && utf8.encode(safe).length <= 200) {
          expect(safeName(safe), safe, reason: jsonEncode('$name'));
        }
      }
      expect(safeNoteName('$name'), isNot(contains(RegExp(r'[#^\[\]]'))));
    }
  });
}
