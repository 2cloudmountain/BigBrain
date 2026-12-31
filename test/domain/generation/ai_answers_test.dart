import 'dart:convert';

import 'package:big_brain/domain/generation/ai_answers.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('withTitle changes only the title line', () {
    expect(
      withTitle('# Ancien\n\nTexte\n# Autre', 'Neuf'),
      '# Neuf\n\nTexte\n# Autre',
    );
    expect(withTitle('# Ancien', 'Neuf'), '# Neuf');
    // No title at the top: the text stays as it is.
    expect(withTitle('Texte\n# Autre', 'Neuf'), 'Texte\n# Autre');
  });

  test('withoutFence removes only the lines around the whole answer', () {
    expect(withoutFence(' {"a": 1}\n'), '{"a": 1}');
    expect(withoutFence('```json\n{"a": 1}\n```'), '{"a": 1}');
    expect(withoutFence('```markdown\n# T\n```\n'), '# T');
    const inside = '# T\n```python\nx = 1\n```\nFin';
    expect(withoutFence(inside), inside);
  });

  test('courseTitle', () {
    expect(courseTitle('# Suites\n\nTexte'), 'Suites');
    expect(courseTitle('\n# **Suites**  \r\nTexte'), 'Suites');
    expect(courseTitle('## Section'), 'Cours sans titre');
    expect(courseTitle('# \nTexte'), 'Cours sans titre');
    expect(courseTitle('Texte', untitled: 'Corrigé'), 'Corrigé');
  });

  group('applyFixes', () {
    String fixes(List<Object?> list) => jsonEncode({'fixes': list});

    test('replaces the text exactly as given', () {
      final result = applyFixes(
        r'Soit $x > 0$. Donc $x = 2$.',
        fixes([
          {'find': r'$x = 2$', 'replace': r'$x = \frac{1}{2}$', 'reason': 'r'},
        ]),
      );
      expect(result.course, r'Soit $x > 0$. Donc $x = \frac{1}{2}$.');
      expect((result.applied, result.ignored), (1, 0));
    });

    test('ignores a correction that cannot be placed or is malformed', () {
      final result = applyFixes(
        'a b a',
        fixes([
          {'find': 'a', 'replace': 'c'}, // Twice in the course.
          {'find': 'z', 'replace': 'c'},
          {'find': '', 'replace': 'c'},
          {'find': 'b', 'replace': '\$2 \times 3\$'}, // A real tab.
          {'find': 'b'},
          'b',
        ]),
      );
      expect(result.course, 'a b a');
      expect((result.applied, result.ignored), (0, 6));
    });

    test('refuses another format', () {
      for (final json in ['', '[]', '{}', '{"fixes": "none"}']) {
        expect(() => applyFixes('a', json), throwsFormatException);
      }
    });
  });

  group('readCards', () {
    Map<String, Object?> card(String front, {String type = 'memorize'}) => {
      'type': type,
      'context': 'c',
      'front': front,
      'back': 'b',
    };

    test('ignores only the unusable cards', () {
      final result = readCards(
        jsonEncode({
          'cards': [
            card('Q1'),
            card('  '),
            card('Q', type: 'other'),
            card('\$2 \times 3\$'),
            'Q',
            card('Q2'),
          ],
        }),
      );
      expect(result.cards.map((c) => c.front), ['Q1', 'Q2']);
      expect(result.ignored, 4);
    });

    test('no card at all is accepted only if allowed', () {
      final result = readCards('{"cards": []}', allowNone: true);
      expect(result.cards, isEmpty);
      expect(result.ignored, 0);
      // Unusable is not the same as none.
      expect(
        () => readCards(
          jsonEncode({
            'cards': [card('')],
          }),
          allowNone: true,
        ),
        throwsFormatException,
      );
    });

    test('refuses an answer without any usable card', () {
      for (final json in [
        'Voici les fiches',
        '[]',
        '{"cards": []}',
        jsonEncode({
          'cards': [card('')],
        }),
      ]) {
        expect(() => readCards(json), throwsFormatException, reason: json);
      }
    });
  });
}
