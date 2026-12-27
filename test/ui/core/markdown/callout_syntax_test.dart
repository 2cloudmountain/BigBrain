import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:markdown/markdown.dart' as md;
import 'package:big_brain/ui/core/markdown/callout_syntax.dart';
import 'package:big_brain/ui/core/markdown/callout_type.dart';
import 'package:big_brain/ui/core/markdown/math_syntax.dart';

/// Parses [text] with the same rules as the app (GitHub Markdown + our
/// syntaxes) and returns the tree of nodes.
List<md.Node> parse(String text) {
  final document = md.Document(
    extensionSet: md.ExtensionSet.gitHubFlavored,
    blockSyntaxes: [MathBlockSyntax(), CalloutSyntax()],
    inlineSyntaxes: [MathInlineSyntax()],
  );
  return document.parse(text);
}

/// Every element of [nodes] with the tag [tag], at any depth (a callout
/// inside a list, for example).
List<md.Element> findElements(List<md.Node> nodes, String tag) {
  final found = <md.Element>[];
  for (final node in nodes) {
    if (node is md.Element) {
      if (node.tag == tag) found.add(node);
      found.addAll(findElements(node.children ?? [], tag));
    }
  }
  return found;
}

/// Parses [text], checks that it gives exactly one callout, and returns it.
md.Element singleCallout(String text) {
  final callouts = findElements(parse(text), calloutTag);
  expect(callouts, hasLength(1));
  return callouts.single;
}

String typeOf(md.Element callout) => callout.attributes[calloutTypeAttribute]!;
String titleOf(md.Element callout) =>
    callout.attributes[calloutTitleAttribute]!;
String bodyOf(md.Element callout) => callout.attributes[calloutBodyAttribute]!;
String foldOf(md.Element callout) => callout.attributes[calloutFoldAttribute]!;

void main() {
  group('CalloutType', () {
    test('fromName finds each type, in any case', () {
      for (final type in CalloutType.values) {
        expect(CalloutType.fromName(type.name), type);
        expect(CalloutType.fromName(type.name.toUpperCase()), type);
      }
    });

    test('fromName gives note for an unknown type', () {
      expect(CalloutType.fromName('truc'), CalloutType.note);
      expect(CalloutType.fromName(''), CalloutType.note);
    });

    test('each type has its French default title', () {
      expect(CalloutType.abstract.defaultTitle, 'Résumé');
      expect(CalloutType.info.defaultTitle, 'Info');
      expect(CalloutType.important.defaultTitle, 'Important');
      expect(CalloutType.tip.defaultTitle, 'Astuce');
      expect(CalloutType.note.defaultTitle, 'Note');
      expect(CalloutType.warning.defaultTitle, 'Attention');
      expect(CalloutType.question.defaultTitle, 'Question');
      expect(CalloutType.success.defaultTitle, 'Succès');
    });
  });

  group('recognized types', () {
    test('each of the 8 types gives a callout of this type', () {
      for (final type in CalloutType.values) {
        final callout = singleCallout('> [!${type.name}] Titre\n> Corps');
        expect(typeOf(callout), type.name, reason: type.name);
        expect(titleOf(callout), 'Titre', reason: type.name);
        expect(bodyOf(callout), 'Corps', reason: type.name);
      }
    });

    test('the type is read in any case', () {
      expect(typeOf(singleCallout('> [!INFO] Titre')), 'info');
      expect(typeOf(singleCallout('> [!Warning] Titre')), 'warning');
    });

    test('a title of several words is kept whole, without outer spaces', () {
      final callout = singleCallout(
        '> [!info]   Définition 10 (morphisme de groupes)  \n> Corps',
      );
      expect(titleOf(callout), 'Définition 10 (morphisme de groupes)');
    });

    test('a title with a formula keeps its formula as it is', () {
      final callout = singleCallout(
        r'> [!warning] Piège : $\widetilde{\exp} \neq \exp$',
      );
      expect(titleOf(callout), r'Piège : $\widetilde{\exp} \neq \exp$');
    });

    test('the body loses its "> ", and a line with only ">" is blank', () {
      final callout = singleCallout(
        '> [!note] Remarque\n'
        '> Ligne 1\n'
        '>\n'
        '> Ligne 2',
      );
      expect(bodyOf(callout), 'Ligne 1\n\nLigne 2');
    });

    test('the body keeps its Markdown as it is', () {
      final callout = singleCallout(
        '> [!abstract] Lecture\n'
        '> - **Définition** : à connaître.\n'
        '> - _Remarque_ : complément.',
      );
      expect(
        bodyOf(callout),
        '- **Définition** : à connaître.\n- _Remarque_ : complément.',
      );
    });

    test('an indented sub-list keeps its indentation', () {
      expect(
        bodyOf(singleCallout('> [!note] Titre\n> - a\n>   - b')),
        '- a\n  - b',
      );
    });

    test('the space after > is optional, and up to 3 come before it', () {
      final callout = singleCallout('>[!note] Titre\n>Un\n  > Deux');
      expect(bodyOf(callout), 'Un\nDeux');
    });

    test('a callout with only its first line has an empty body', () {
      expect(bodyOf(singleCallout('> [!tip] Titre')), '');
    });
  });

  group('no title', () {
    test('the default title of the type is used', () {
      // Without our syntax, GitHub Markdown would read "> [!tip]" alone as
      // a GitHub alert: ours must be tried first.
      final callout = singleCallout('> [!tip]\n> Corps');
      expect(typeOf(callout), 'tip');
      expect(titleOf(callout), 'Astuce');
      expect(bodyOf(callout), 'Corps');
    });

    test('spaces after ] do not make a title', () {
      expect(titleOf(singleCallout('> [!success]   \n> Corps')), 'Succès');
    });
  });

  group('folding sign', () {
    test('fromSign finds each fold, and none for anything else', () {
      for (final fold in CalloutFold.values) {
        expect(CalloutFold.fromSign(fold.sign), fold);
      }
      expect(CalloutFold.fromSign('*'), CalloutFold.none);
    });

    test('- and + are read, and are not in the title or the body', () {
      for (final sign in ['-', '+', '']) {
        final callout = singleCallout('> [!success]$sign Réponses\n> Corps');
        expect(foldOf(callout), sign);
        expect(typeOf(callout), 'success', reason: sign);
        expect(titleOf(callout), 'Réponses', reason: sign);
        expect(bodyOf(callout), 'Corps', reason: sign);
      }
    });

    test('a sign without title gives the default title', () {
      for (final sign in ['-', '+']) {
        final callout = singleCallout('> [!tip]$sign\n> Corps');
        expect(foldOf(callout), sign);
        expect(titleOf(callout), 'Astuce');
      }
    });

    test('only a sign right after ] folds, and only the first one', () {
      final spaced = singleCallout('> [!info] - Titre');
      expect(foldOf(spaced), '');
      expect(titleOf(spaced), '- Titre');

      final twice = singleCallout('> [!info]-+ Titre');
      expect(foldOf(twice), '-');
      expect(titleOf(twice), '+ Titre');
    });

    test('a callout inside the body keeps its own sign', () {
      final outer = singleCallout('> [!note]- A\n> > [!tip]+ B\n> > Corps');
      expect(foldOf(outer), '-');
      final inner = singleCallout(bodyOf(outer));
      expect(foldOf(inner), '+');
      expect(titleOf(inner), 'B');
    });
  });

  group('unknown type', () {
    test('becomes a note, with its own title', () {
      final callout = singleCallout('> [!truc] Mon titre\n> Corps');
      expect(typeOf(callout), 'note');
      expect(titleOf(callout), 'Mon titre');
    });

    test('becomes a note, with the title of note if it has none', () {
      final callout = singleCallout('> [!truc]\n> Corps');
      expect(typeOf(callout), 'note');
      expect(titleOf(callout), 'Note');
    });
  });

  group('display formula inside', () {
    test(r'the $$ lines are kept in the body', () {
      final callout = singleCallout(
        '> [!info] Définition\n'
        '> L\'image de \$A\$ par \$f\$ est\n'
        '>\n'
        '> \$\$\n'
        '> f(A) = \\lbrace f(x) \\mid x \\in A \\rbrace\n'
        '> \$\$\n'
        '>\n'
        '> avec une phrase après le bloc.',
      );
      expect(
        bodyOf(callout),
        'L\'image de \$A\$ par \$f\$ est\n'
        '\n'
        '\$\$\n'
        'f(A) = \\lbrace f(x) \\mid x \\in A \\rbrace\n'
        '\$\$\n'
        '\n'
        'avec une phrase après le bloc.',
      );
    });

    test(r'the body gives the display formula when it is parsed', () {
      final callout = singleCallout(
        '> [!info] Définition\n> \$\$\n> f(x) = x^2\n> \$\$',
      );
      final formulas = findElements(parse(bodyOf(callout)), mathTag);
      expect(formulas, hasLength(1));
      expect(formulas.single.textContent, 'f(x) = x^2');
      expect(formulas.single.attributes[displayAttribute], 'true');
    });
  });

  group('end of a callout', () {
    test('a line without > ends it: the next paragraph is outside', () {
      final nodes = parse('> [!note] Titre\n> Corps\n\nUn paragraphe.');
      expect(nodes, hasLength(2));
      expect((nodes[0] as md.Element).tag, calloutTag);
      expect((nodes[1] as md.Element).tag, 'p');
      expect(bodyOf(nodes[0] as md.Element), 'Corps');
    });

    test('two callouts separated by a blank line stay two callouts', () {
      final callouts = findElements(
        parse('> [!info] Un\n> A\n\n> [!tip] Deux\n> B'),
        calloutTag,
      );
      expect(callouts, hasLength(2));
      expect(titleOf(callouts[0]), 'Un');
      expect(bodyOf(callouts[0]), 'A');
      expect(titleOf(callouts[1]), 'Deux');
      expect(bodyOf(callouts[1]), 'B');
    });

    test('a callout inside a list item is found', () {
      final nodes = parse(
        '- Un élément\n'
        '\n'
        '  > [!note] Titre\n'
        '  > Corps',
      );
      final items = findElements(nodes, 'li');
      expect(items, hasLength(1));
      final callouts = findElements(items.single.children!, calloutTag);
      expect(callouts, hasLength(1));
      expect(bodyOf(callouts.single), 'Corps');
    });
  });

  group('normal quotes', () {
    test('a quote without [!type] stays a quote', () {
      final nodes = parse('> Une citation\n> sur deux lignes.');
      expect(findElements(nodes, calloutTag), isEmpty);
      expect(findElements(nodes, 'blockquote'), hasLength(1));
    });

    test('[!type] not at the start of the quote does not make a callout', () {
      final nodes = parse('> Voir [!info] plus bas.');
      expect(findElements(nodes, calloutTag), isEmpty);
      expect(findElements(nodes, 'blockquote'), hasLength(1));
    });

    test('[!type] without > is a normal paragraph', () {
      final nodes = parse('[!info] Titre');
      expect(findElements(nodes, calloutTag), isEmpty);
      expect((nodes.single as md.Element).tag, 'p');
    });

    test('a > [!type] line inside a code block stays code', () {
      final nodes = parse('```\n> [!info] Titre\n```');
      expect(findElements(nodes, calloutTag), isEmpty);
      expect(findElements(nodes, 'pre'), hasLength(1));
    });
  });

  test('the sample course has 21 callouts and no quote left', () {
    final nodes = parse(File('assets/examples/course.md').readAsStringSync());
    expect(findElements(nodes, calloutTag), hasLength(21));
    expect(findElements(nodes, 'blockquote'), isEmpty);
  });
}
