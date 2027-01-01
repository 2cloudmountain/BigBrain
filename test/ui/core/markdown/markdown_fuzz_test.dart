import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:big_brain/ui/core/markdown/callout_syntax.dart';
import 'package:big_brain/ui/core/markdown/callout_type.dart';
import 'package:big_brain/ui/core/markdown/markdown_blocks.dart';
import 'package:big_brain/ui/core/markdown/math_syntax.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:markdown/markdown.dart' as md;

const _randomStringsSeed = 20260601;
const _grammarSeed = 20260602;
const _wordPreservationSeed = 20260603;
const _mutationSeed = 20260604;
const _blocksSeed = 20260605;

/// Parses [text] with the exact syntaxes and document configuration used by
/// `MathMarkdown` (via `flutter_markdown_plus`: GitHub Flavored Markdown,
/// `encodeHtml: false`, `LineSplitter`, `MathBlockSyntax`, `CalloutSyntax`,
/// `MathInlineSyntax`).
List<md.Node> _parseLikeMathMarkdown(
  String text, {
  required List<md.BlockSyntax> blockSyntaxes,
  required List<md.InlineSyntax> inlineSyntaxes,
}) {
  final document = md.Document(
    blockSyntaxes: blockSyntaxes,
    inlineSyntaxes: inlineSyntaxes,
    extensionSet: md.ExtensionSet.gitHubFlavored,
    encodeHtml: false,
  );
  final lines = const LineSplitter().convert(text);
  return document.parseLines(lines);
}

/// Deterministic structural serialization of an AST, including recursive
/// parsing of every callout's title (`**title**`) and body just as
/// `CalloutBuilder` does.
String _serializeAst(
  List<md.Node> nodes, {
  required List<md.BlockSyntax> blockSyntaxes,
  required List<md.InlineSyntax> inlineSyntaxes,
  int depth = 0,
}) {
  final buffer = StringBuffer();
  for (final node in nodes) {
    if (node is md.Text) {
      buffer.write('T(${jsonEncode(node.text)})');
    } else if (node is md.Element) {
      buffer.write('E<${node.tag}');
      if (node.attributes.isNotEmpty) {
        final keys = node.attributes.keys.toList()..sort();
        buffer.write('{');
        for (final k in keys) {
          buffer.write('$k=${jsonEncode(node.attributes[k])},');
        }
        buffer.write('}');
      }
      buffer.write('>');
      if (node.tag == calloutTag && depth < 32) {
        final title = node.attributes[calloutTitleAttribute]!;
        final body = node.attributes[calloutBodyAttribute]!;
        final titleNodes = _parseLikeMathMarkdown(
          '**$title**',
          blockSyntaxes: blockSyntaxes,
          inlineSyntaxes: inlineSyntaxes,
        );
        buffer.write(
          '[TITLE:${_serializeAst(titleNodes, blockSyntaxes: blockSyntaxes, inlineSyntaxes: inlineSyntaxes, depth: depth + 1)}]',
        );
        if (body.isNotEmpty) {
          final bodyNodes = _parseLikeMathMarkdown(
            body,
            blockSyntaxes: blockSyntaxes,
            inlineSyntaxes: inlineSyntaxes,
          );
          buffer.write(
            '[BODY:${_serializeAst(bodyNodes, blockSyntaxes: blockSyntaxes, inlineSyntaxes: inlineSyntaxes, depth: depth + 1)}]',
          );
        }
      }
      final children = node.children;
      if (children != null && children.isNotEmpty) {
        buffer.write(
          '[${_serializeAst(children, blockSyntaxes: blockSyntaxes, inlineSyntaxes: inlineSyntaxes, depth: depth + 1)}]',
        );
      }
      buffer.write(';');
    }
  }
  return buffer.toString();
}

/// Collects all visible text from an AST, including formula nodes and
/// recursively parsed callout titles and bodies.
void _collectText(
  List<md.Node> nodes,
  StringBuffer out, {
  required List<md.BlockSyntax> blockSyntaxes,
  required List<md.InlineSyntax> inlineSyntaxes,
  int depth = 0,
}) {
  for (final node in nodes) {
    if (node is md.Text) {
      out.write(node.text);
      out.write(' ');
    } else if (node is md.Element) {
      if (node.tag == calloutTag && depth < 32) {
        final title = node.attributes[calloutTitleAttribute]!;
        final body = node.attributes[calloutBodyAttribute]!;
        _collectText(
          _parseLikeMathMarkdown(
            '**$title**',
            blockSyntaxes: blockSyntaxes,
            inlineSyntaxes: inlineSyntaxes,
          ),
          out,
          blockSyntaxes: blockSyntaxes,
          inlineSyntaxes: inlineSyntaxes,
          depth: depth + 1,
        );
        if (body.isNotEmpty) {
          _collectText(
            _parseLikeMathMarkdown(
              body,
              blockSyntaxes: blockSyntaxes,
              inlineSyntaxes: inlineSyntaxes,
            ),
            out,
            blockSyntaxes: blockSyntaxes,
            inlineSyntaxes: inlineSyntaxes,
            depth: depth + 1,
          );
        }
      }
      final children = node.children;
      if (children != null) {
        _collectText(
          children,
          out,
          blockSyntaxes: blockSyntaxes,
          inlineSyntaxes: inlineSyntaxes,
          depth: depth + 1,
        );
      }
    }
  }
}

/// Validates invariants on every custom `callout` and `math` node in [nodes].
void _validateCustomNodes(List<md.Node> nodes, {required String reason}) {
  final validTypes = {for (final t in CalloutType.values) t.name};
  for (final node in nodes) {
    if (node is! md.Element) continue;
    if (node.tag == calloutTag) {
      final type = node.attributes[calloutTypeAttribute];
      final title = node.attributes[calloutTitleAttribute];
      final body = node.attributes[calloutBodyAttribute];
      expect(
        validTypes,
        contains(type),
        reason: 'Invalid callout type ($reason)',
      );
      expect(title, isNotNull, reason: 'Missing callout title ($reason)');
      expect(
        title!.isNotEmpty,
        isTrue,
        reason: 'Empty callout title ($reason)',
      );
      expect(body, isNotNull, reason: 'Missing callout body ($reason)');
      expect(
        ['', '+', '-'],
        contains(node.attributes[calloutFoldAttribute]),
        reason: 'Invalid callout fold ($reason)',
      );
    } else if (node.tag == mathTag) {
      final display = node.attributes[displayAttribute];
      expect(
        display == null || display == 'true',
        isTrue,
        reason: 'Unexpected display attribute "$display" ($reason)',
      );
    }
    if (node.children != null) {
      _validateCustomNodes(node.children!, reason: reason);
    }
  }
}

String _replayInfo({
  required int seed,
  required int iteration,
  required String input,
}) {
  return 'seed=$seed, iteration=$iteration, input=${jsonEncode(input)}';
}

const _randomTokens = <String>[
  'a',
  'b',
  'x',
  '0',
  '1',
  ' ',
  '  ',
  '\t',
  '\n',
  '\r\n',
  '\r',
  r'$',
  r'$$',
  r'\$',
  r'\$$',
  r'\',
  r'\\',
  '>',
  '> ',
  '>> ',
  '[!',
  ']',
  '[!info]',
  '[!unknown]',
  '[!info]-',
  '[!tip]+',
  '{',
  '}',
  r'\{',
  r'\}',
  '(',
  ')',
  '*',
  '**',
  '_',
  '`',
  '```',
  '~~~',
  '|',
  '-',
  '#',
  '+',
  '=',
  '<',
  '&',
  ':',
  '/',
  'é',
  'è',
  'ê',
  'à',
  'ç',
  'œ',
  'û',
  'π',
  '∑',
  '📐',
  '🔥',
  '👨‍👩‍👧‍👦',
];

String _randomRawDocument(Random rng, {int maxTokens = 160}) {
  final count = rng.nextInt(maxTokens + 1);
  final buffer = StringBuffer();
  for (var i = 0; i < count; i++) {
    buffer.write(_randomTokens[rng.nextInt(_randomTokens.length)]);
  }
  return buffer.toString();
}

const _calloutTypes = [
  'abstract',
  'info',
  'important',
  'tip',
  'note',
  'warning',
  'question',
  'success',
  'INFO',
  'Warning',
  'unknown',
  'customtype',
  'ALERT',
];

/// What can follow the ] of a callout: the folding signs, and near misses.
const _foldSigns = ['', '', '-', '+', '--', '+-', ' -'];

const _trickyFragments = <String>[
  r'$x^2 + 1$',
  r'$a \$ b$',
  r'$\frac{1}{n} + \lbrace x \in \mathbb{R} \rbrace$',
  r'$ $',
  r'$unclosed inline formula',
  r'$$unclosed display on one line',
  r'$$\int_0^1 x^2 \thinspace dx$$',
  '\$\$\nf(x) = x^2\n\$\$',
  '\$\$ f(x)\n+ g(x) \$\$',
  '\$\$\na \\\$\$\nb\n\$\$',
  '\$\$\nx\n\$\$.\nDonc \$y\$',
  '\$\$\nx\n\$\$ où \$y\$ et \$\$\nz\n\$\$,',
  'On a \$\$\nx\n\$\$ où \$y\$\nsuite',
  '\$\$\nunclosed display block\nx + y',
  r'5 \$ et 10 \$ et un $ seul et $$ seul',
  r'\\ \{ \} \lbrace \rbrace $a * b * c$ $e_G + e_H$',
  '> [!info] Définition : \$x \\in G\$\n> Corps avec **gras** et \$y\$.',
  '> [!tip]\n> Sans titre, avec formule :\n>\n> \$\$\n> f(x) = x^2\n> \$\$',
  '> [!unknown] Type inconnu 🔥\n> Ligne 1\n>\n> Ligne 2',
  '> [!success]- Réponses \$x\$\n> Caché avec **gras**.',
  '> [!question]+\n> Ouvert, sans titre.\n> > [!tip]- Fermé dedans\n> > \$y\$',
  '> [!WARNING] **Titre déjà en gras** \$a \\neq b\$',
  '> Citation normale\n> sur deux lignes',
  '> > Citation imbriquée\n> > [!note] Encadré imbriqué\n> > \$x + 1\$',
  '> [!abstract] Imbriqué\n> > [!tip] Sous-encadré\n> > Texte accentué : été, cœur, naïve',
  '| Col A | Col B |\n|---|---|\n| \$x\$ | \$\\lvert y \\rvert\$ |\n| éàç | 🔥 |',
  '- élément 1 avec \$a\$\n  - sous-élément\n1. point un\n2. point deux',
  '- élément\n  - \n- suite',
  '- liste avec encadré\n\n  > [!note] Dans liste\n  > Contenu',
  '```dart\n> [!info] Pas un encadré\n\$x + y\$\n```',
  '~~~\n\$\$\npas une formule\n\$\$\n~~~',
  '```\nbloc de code non fermé\n\$x\$',
  '![Texte alternatif](https://example.com/image.png)',
  '---',
  '### Titre avec accent été et \$x\$',
  '',
];

/// Fragments that are self-contained (do not leave a fence or display math
/// block unclosed), used when verifying that ordinary words outside markup
/// remain visible after parsing.
const _balancedFragments = <String>[
  r'Texte avec $x^2 + 1$ et $a \$ b$.',
  r'Bloc sur une ligne : $$\sum_{k=1}^{n} k$$ ici.',
  '\$\$\nf(x) = x^2\n\$\$',
  '\$\$\nf(x) = x^2\n\$\$.\nDonc \$y\$.',
  r'Prix 5 \$ et 10 \$ et un $ seul.',
  '> [!info] Définition \$x\$\n> Corps avec \$y\$ et **gras**.',
  '> [!unknown]\n> Encadré de type inconnu.',
  '> [!success]- Réponses\n> Fermé \$x\$.',
  '> [!tip]+\n> Ouvert.',
  '> Citation simple\n> deuxième ligne.',
  '| A | B |\n|---|---|\n| \$x\$ | éàç |',
  '- un\n- deux\n  - deux bis',
  '```text\n> [!info] code\n\$x\$\n```',
  '---',
  '## Section accentuée : cœur & été 🔥',
];

String _grammarDocument(Random rng) {
  final parts = <String>[];
  final count = 1 + rng.nextInt(14);
  for (var i = 0; i < count; i++) {
    final choice = rng.nextInt(10);
    if (choice == 0) {
      // Dynamic callout with random type and random body.
      final type = _calloutTypes[rng.nextInt(_calloutTypes.length)];
      final title = rng.nextBool()
          ? ''
          : ' Titre ${_randomRawDocument(rng, maxTokens: 8).replaceAll('\n', ' ').replaceAll('\r', ' ')}';
      final bodyLines = rng.nextInt(4);
      final buf = StringBuffer(
        '> [!$type]${_foldSigns[rng.nextInt(_foldSigns.length)]}$title',
      );
      for (var l = 0; l < bodyLines; l++) {
        buf.write('\n> ');
        buf.write(
          _trickyFragments[rng.nextInt(_trickyFragments.length)].replaceAll(
            '\n',
            '\n> ',
          ),
        );
      }
      parts.add(buf.toString());
    } else if (choice == 1) {
      // Very long line.
      final unit = rng.nextBool() ? r'$x$ ' : 'mot ';
      parts.add(unit * (100 + rng.nextInt(400)));
    } else {
      parts.add(_trickyFragments[rng.nextInt(_trickyFragments.length)]);
    }
  }
  final separator = switch (rng.nextInt(4)) {
    0 => '\n\n',
    1 => '\r\n\r\n',
    2 => '\n',
    _ => '\r\n',
  };
  return parts.join(separator);
}

String _mutateMarkdown(Random rng, String source) {
  final lines = const LineSplitter().convert(source);
  final ops = 1 + rng.nextInt(5);

  // Mix line-level and raw string mutations.
  if (rng.nextBool() && lines.isNotEmpty) {
    final mutated = List<String>.of(lines);
    for (var i = 0; i < ops; i++) {
      if (mutated.isEmpty) break;
      switch (rng.nextInt(5)) {
        case 0: // Delete a range of lines
          final start = rng.nextInt(mutated.length);
          final end = min(mutated.length, start + 1 + rng.nextInt(15));
          mutated.removeRange(start, end);
        case 1: // Duplicate a range of lines
          final start = rng.nextInt(mutated.length);
          final end = min(mutated.length, start + 1 + rng.nextInt(10));
          mutated.insertAll(end, mutated.sublist(start, end));
        case 2: // Swap two lines
          final a = rng.nextInt(mutated.length);
          final b = rng.nextInt(mutated.length);
          final tmp = mutated[a];
          mutated[a] = mutated[b];
          mutated[b] = tmp;
        case 3: // Truncate at a random line
          mutated.length = rng.nextInt(mutated.length);
        case 4: // Inject a tricky fragment
          final pos = rng.nextInt(mutated.length + 1);
          mutated.insert(
            pos,
            _trickyFragments[rng.nextInt(_trickyFragments.length)],
          );
      }
    }
    final eol = rng.nextBool() ? '\n' : '\r\n';
    return mutated.join(eol);
  }

  var text = source;
  for (var i = 0; i < ops; i++) {
    if (text.isEmpty) break;
    switch (rng.nextInt(4)) {
      case 0: // Truncate at arbitrary character index
        text = text.substring(0, rng.nextInt(text.length));
      case 1: // Delete arbitrary slice
        final start = rng.nextInt(text.length);
        final end = min(text.length, start + 1 + rng.nextInt(120));
        text = text.substring(0, start) + text.substring(end);
      case 2: // Duplicate slice
        final start = rng.nextInt(text.length);
        final end = min(text.length, start + 1 + rng.nextInt(80));
        text =
            text.substring(0, end) +
            text.substring(start, end) +
            text.substring(end);
      case 3: // Swap two slices
        final a = rng.nextInt(text.length);
        final b = rng.nextInt(text.length);
        final low = min(a, b);
        final high = max(a, b);
        text =
            text.substring(high) +
            text.substring(low, high) +
            text.substring(0, low);
    }
  }
  return text;
}

void main() {
  // Share the syntax instances across parses, just like MathMarkdown does,
  // to verify they hold no mutable state across calls.
  final sharedBlocks = <md.BlockSyntax>[MathBlockSyntax(), CalloutSyntax()];
  final sharedInlines = <md.InlineSyntax>[MathInlineSyntax()];

  void assertParseProperties(
    String input, {
    required int seed,
    required int iteration,
  }) {
    final info = _replayInfo(seed: seed, iteration: iteration, input: input);
    final first = _parseLikeMathMarkdown(
      input,
      blockSyntaxes: sharedBlocks,
      inlineSyntaxes: sharedInlines,
    );
    final second = _parseLikeMathMarkdown(
      input,
      blockSyntaxes: sharedBlocks,
      inlineSyntaxes: sharedInlines,
    );

    _validateCustomNodes(first, reason: info);

    final serializedFirst = _serializeAst(
      first,
      blockSyntaxes: sharedBlocks,
      inlineSyntaxes: sharedInlines,
    );
    final serializedSecond = _serializeAst(
      second,
      blockSyntaxes: sharedBlocks,
      inlineSyntaxes: sharedInlines,
    );
    expect(
      serializedSecond,
      serializedFirst,
      reason: 'Non-deterministic parse ($info)',
    );
  }

  group('Markdown + math + callout parser fuzz tests', () {
    test(
      '500 fully random strings parse without throwing and deterministically',
      () {
        final rng = Random(_randomStringsSeed);
        for (var i = 0; i < 500; i++) {
          final input = _randomRawDocument(rng);
          assertParseProperties(input, seed: _randomStringsSeed, iteration: i);
        }
      },
    );

    test('500 grammar-based tricky documents parse without throwing and deterministically', () {
      final rng = Random(_grammarSeed);
      for (var i = 0; i < 500; i++) {
        final input = _grammarDocument(rng);
        assertParseProperties(input, seed: _grammarSeed, iteration: i);
      }
    });

    test('400 documents preserve ordinary words placed outside markup', () {
      final rng = Random(_wordPreservationSeed);

      for (var i = 0; i < 400; i++) {
        final sentinels = <String>[];
        final sections = <String>[];

        // 1. A plain word before any markup.
        final leadWord = 'leadword${i}x';
        sentinels.add(leadWord);
        sections.add('Intro $leadWord fin.');

        // 2. Interleave balanced markup fragments with plain paragraphs,
        //    plus a callout carrying a plain word in its title and body.
        final count = 2 + rng.nextInt(6);
        for (var j = 0; j < count; j++) {
          sections.add(
            _balancedFragments[rng.nextInt(_balancedFragments.length)],
          );
          if (rng.nextBool()) {
            final word = 'plainword${i}n$j';
            sentinels.add(word);
            sections.add('Paragraphe ordinaire avec $word dedans.');
          }
        }

        final calloutTitleWord = 'titleword${i}z';
        final calloutBodyWord = 'bodyword${i}z';
        sentinels.addAll([calloutTitleWord, calloutBodyWord]);
        final type = _calloutTypes[rng.nextInt(_calloutTypes.length)];
        final sign = _foldSigns[rng.nextInt(_foldSigns.length)];
        sections.add(
          '> [!$type]$sign Titre $calloutTitleWord\n> Contenu $calloutBodyWord avec \$x\$.',
        );

        final eol = rng.nextBool() ? '\n\n' : '\r\n\r\n';
        final input = sections.join(eol);
        final info = _replayInfo(
          seed: _wordPreservationSeed,
          iteration: i,
          input: input,
        );

        final nodes = _parseLikeMathMarkdown(
          input,
          blockSyntaxes: sharedBlocks,
          inlineSyntaxes: sharedInlines,
        );
        _validateCustomNodes(nodes, reason: info);

        final textOut = StringBuffer();
        _collectText(
          nodes,
          textOut,
          blockSyntaxes: sharedBlocks,
          inlineSyntaxes: sharedInlines,
        );
        final collected = textOut.toString();

        for (final word in sentinels) {
          expect(
            collected,
            contains(word),
            reason: 'Missing ordinary word "$word" ($info)',
          );
        }
      }
    });

    test('300 mutations of course.md and latex.md parse cleanly and deterministically', () {
      final rng = Random(_mutationSeed);
      final course = File('assets/examples/course.md').readAsStringSync();
      final latex = File('assets/examples/latex.md').readAsStringSync();

      for (var i = 0; i < 300; i++) {
        final base = i.isEven ? course : latex;
        final mutated = _mutateMarkdown(rng, base);
        assertParseProperties(mutated, seed: _mutationSeed, iteration: i);
      }
    });

    test('pathological repeated inputs terminate without blow-up', () {
      // Note: upstream package:markdown's GFM inline parser is O(n^2) on a
      // single unbroken word of 10,000 characters without spaces (even with no
      // custom syntaxes). We therefore test long unclosed formulas both with
      // spaces through the full Document (6,000 chars) and directly against
      // MathInlineSyntax's RegExp (20,000 chars without spaces) to verify our
      // regexes have no catastrophic backtracking.
      final mathInline = MathInlineSyntax();
      expect(mathInline.pattern.matchAsPrefix('\$${'x' * 20000}', 0), isNull);
      expect(
        mathInline.pattern.matchAsPrefix('\$\$${'x' * 20000}', 0),
        isNotNull,
      );

      final cases = <String, String>{
        '5000 consecutive dollars': r'$' * 5000,
        '2000 spaced dollars': r'$ ' * 2000,
        '2000 alternating dollar-a': r'$a' * 2000,
        '2000 double dollars': r'$$' * 2000,
        '2000 escaped dollars': r'\$' * 2000,
        'unclosed dollar followed by 2000 escaped dollars':
            r'$' + (r'\$' * 2000),
        '6000-char unclosed inline formula with spaces': '\$${'x ' * 3000}',
        '1000-char unclosed single-token inline formula': '\$${'x' * 1000}',
        '6000-char unclosed one-line display formula': '\$\$${'x ' * 3000}',
        '1000-line unclosed display block': '\$\$\n${'x + y = z\n' * 1000}',
        'closing regex trap with many double dollars': '\$\$\n${r'$$' * 1000}a',
        'closing regex trap with spaced double dollars':
            '\$\$\n${r'$$   ' * 500}a',
        'closing regex trap with 5000 backslashes': '\$\$\n${r'\' * 5000}\$\$',
        'closing regex trap with trailing spaces and non-space':
            '\$\$\n${'a' * 5000}${' ' * 2000}x',
        '2000 consecutive > characters': '>' * 2000,
        '100-level nested quotes': [
          for (var d = 1; d <= 100; d++) '${'> ' * d}x',
        ].join('\n'),
        '5000-char callout type and title':
            '> [!${'a' * 5000}] ${'b' * 5000}\n> ${'c' * 5000}',
        '300 sequential callouts': '> [!info] Titre\n> Corps \$x\$\n\n' * 300,
        'nested callouts 12 levels deep': [
          for (var d = 0; d < 12; d++) '${'> ' * d}> [!info] Niveau $d',
          '${'> ' * 12}Feuille \$x^2\$',
        ].join('\n'),
      };

      var index = 0;
      for (final entry in cases.entries) {
        final first = _parseLikeMathMarkdown(
          entry.value,
          blockSyntaxes: sharedBlocks,
          inlineSyntaxes: sharedInlines,
        );
        final second = _parseLikeMathMarkdown(
          entry.value,
          blockSyntaxes: sharedBlocks,
          inlineSyntaxes: sharedInlines,
        );
        expect(
          _serializeAst(
            second,
            blockSyntaxes: sharedBlocks,
            inlineSyntaxes: sharedInlines,
          ),
          _serializeAst(
            first,
            blockSyntaxes: sharedBlocks,
            inlineSyntaxes: sharedInlines,
          ),
          reason:
              'Pathological case #${index++} (${entry.key}) not deterministic',
        );
      }
    });
  });

  test('blocks parsed one by one give the same result as the full text', () {
    final rng = Random(_blocksSeed);
    final inlineSyntaxes = <md.InlineSyntax>[MathInlineSyntax()];
    String parse(String text) => _serializeAst(
      _parseLikeMathMarkdown(
        text,
        blockSyntaxes: appBlockSyntaxes,
        inlineSyntaxes: inlineSyntaxes,
      ),
      blockSyntaxes: appBlockSyntaxes,
      inlineSyntaxes: inlineSyntaxes,
    );
    final course = File('assets/examples/course.md').readAsStringSync();

    for (var i = 0; i < 3000; i++) {
      final input = switch (i % 10) {
        0 => _mutateMarkdown(rng, course),
        < 5 => _randomRawDocument(rng),
        _ => _grammarDocument(rng),
      };
      expect(
        splitMarkdownBlocks(input).map(parse).join(),
        parse(input),
        reason: _replayInfo(seed: _blocksSeed, iteration: i, input: input),
      );
    }
  });
}
