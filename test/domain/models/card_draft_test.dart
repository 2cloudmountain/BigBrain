import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:big_brain/domain/models/card_draft.dart';
import 'package:big_brain/domain/models/card_flag.dart';
import 'package:big_brain/domain/models/card_type.dart';

void main() {
  group('CardDraft.fromJson', () {
    test('reads all the keys', () {
      final draft = CardDraft.fromJson({
        'type': 'understand',
        'context': 'Groupes – noyau',
        'front': r'Que vaut $\operatorname{Ker} f$ ?',
        'back': 'Ligne 1\nLigne 2',
        'flag': 'uncertain',
      });

      expect(draft.type, CardType.understand);
      expect(draft.context, 'Groupes – noyau');
      expect(draft.front, r'Que vaut $\operatorname{Ker} f$ ?');
      expect(draft.back, 'Ligne 1\nLigne 2');
      expect(draft.flag, CardFlag.uncertain);
    });

    test('reads a method card', () {
      final draft = CardDraft.listFromJson(
        r'[{"type": "method", "context": "Suites", "front": "Q", '
        r'"back": "**Déclic :** $\\ell$\n**Source :** TD 2", '
        r'"flag": "uncertain"}]',
      ).single;
      expect(draft.type, CardType.method);
      expect(draft.back, startsWith(r'**Déclic :** $\ell$'));
      expect(draft.flag, CardFlag.uncertain);
    });

    test('a missing flag means none', () {
      final draft = CardDraft.fromJson({
        'type': 'memorize',
        'context': 'c',
        'front': 'f',
        'back': 'b',
      });
      expect(draft.flag, CardFlag.none);
    });

    test('a missing key throws a FormatException', () {
      expect(
        () => CardDraft.fromJson({'type': 'memorize', 'front': 'f'}),
        throwsFormatException,
      );
    });

    test(
      r'a LaTeX command whose \ is not doubled throws a FormatException',
      () {
        // In this JSON, \t \b \f \r are read as control characters: without the
        // check, the card would be saved with a ruined formula.
        for (final command in [r'\times', r'\beta', r'\frac{1}{2}', r'\rho']) {
          expect(
            () => CardDraft.listFromJson(
              '[{"type": "memorize", "context": "", "front": "Q", '
              '"back": "\$x $command\$"}]',
            ),
            throwsFormatException,
            reason: command,
          );
        }
      },
    );

    test('line breaks and indented code are accepted', () {
      final cards = CardDraft.listFromJson(
        r'[{"type": "memorize", "context": "", "front": "a\nb\r\nc", '
        r'"back": "if x:\n\treturn $\\times$"}]',
      );
      expect(cards.single.front, 'a\nb\r\nc');
      expect(cards.single.back, 'if x:\n\treturn \$\\times\$');
    });

    test('a flag that is unknown or not a text throws a FormatException', () {
      for (final flag in ['unsure', 5, true]) {
        expect(
          () => CardDraft.fromJson({
            'type': 'memorize',
            'context': 'c',
            'front': 'f',
            'back': 'b',
            'flag': flag,
          }),
          throwsFormatException,
          reason: '$flag',
        );
      }
    });

    test('an unknown type throws a FormatException', () {
      expect(
        () => CardDraft.fromJson({
          'type': 'par_coeur',
          'context': 'c',
          'front': 'f',
          'back': 'b',
        }),
        throwsFormatException,
      );
    });
  });

  group('CardDraft.listFromJson', () {
    test('reads a list of cards', () {
      final drafts = CardDraft.listFromJson(
        '[{"type": "memorize", "context": "c", "front": "f", "back": "b"}]',
      );
      expect(drafts, hasLength(1));
    });

    test('refuses JSON that is not a list', () {
      expect(
        () => CardDraft.listFromJson('{"type": "memorize"}'),
        throwsFormatException,
      );
    });

    test('the sample file assets/examples/cards.json is valid', () {
      // Tests run from the project folder, so this relative path works.
      final source = File('assets/examples/cards.json').readAsStringSync();
      final drafts = CardDraft.listFromJson(source);

      expect(drafts.length, greaterThanOrEqualTo(10));
      for (final draft in drafts) {
        for (final text in [draft.front, draft.back]) {
          // In JSON, a LaTeX command needs a double backslash: "\\times".
          // With a single one, "\t" becomes a tab and "\f" a form feed.
          // So these control characters mean a forgotten backslash.
          expect(text, isNot(contains('\t')));
          expect(text, isNot(contains('\f')));
          expect(text, isNot(contains('\b')));
          expect(text, isNot(contains('\r')));
        }
      }
    });
  });
}
