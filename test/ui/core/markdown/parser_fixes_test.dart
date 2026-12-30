import 'dart:convert';
import 'dart:math';

import 'package:big_brain/ui/core/markdown/markdown_blocks.dart';
import 'package:big_brain/ui/core/markdown/math_markdown.dart';
import 'package:big_brain/ui/core/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:markdown/markdown.dart' as md;
import 'package:material_ui/material_ui.dart';

const _fuzzSeed = 20261230;
const _fuzzTexts = 6000;

/// Texts that stopped the Markdown package with an error, and a word that must
/// be shown. The course could not be opened at all.
const _texts = {
  'a line in brackets above the rule of another table': (
    '[0, 1] | ouvert | fermé\n|---|---|\n| 1 | 2 |',
    'ouvert',
  ),
  'the same with a formula that contains a |': (
    '[a] | \$|x|\$\n|---|---|\n| 1 | 2 |',
    '[a]',
  ),
  'the same in a quote': ('> [a] | mot | c\n> |---|---|', 'mot'),
  'the same in a list': ('- [a] | mot | c\n  |---|---|', 'mot'),
  'the same in a callout': ('> [!info] T\n> [a] | mot | c\n> |---|---|', 'mot'),
  'a footnote that is a list': ('x[^1]\n\n[^1]: - mot\n    - b', 'mot'),
  'a footnote that ends with a list': (
    'x[^1]\n\n[^1]: note\n\n    - mot\n    - b',
    'mot',
  ),
  'a footnote that ends with a table': (
    'x[^1]\n\n[^1]: note\n\n    | mot | b |\n    |---|---|\n    | c | d |',
    'mot',
  ),
  'a bracket never closed': (r'mot [a\', 'mot'),
  'a bracket never closed at the start': ('[a\\\n\nmot', 'mot'),
  'an address never closed': ('mot\n\n[a]: <', 'mot'),
  'the same just before a formula': ('[a \\\n\$\$x\$\$\n\nmot', 'mot'),
  'a link definition never closed': ('[mot]: <a\\', 'mot'),
};

void main() {
  for (final MapEntry(key: name, value: (text, word)) in _texts.entries) {
    testWidgets('$name is shown', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: lightTheme,
          home: Scaffold(
            body: ListView(
              children: [
                for (final block in splitMarkdownBlocks(text))
                  MathMarkdown(block),
              ],
            ),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      expect(
        find.textContaining(word, findRichText: true),
        findsAtLeastNWidgets(1),
      );
    });
  }

  test('a real table, a heading and a list keep their meaning', () {
    // Below a rule with another number of cells, only "[" was a problem.
    expect(splitMarkdownBlocks('[a] | b\n|---|---|\n| 1 | 2 |'), hasLength(1));
    expect(splitMarkdownBlocks('# a | b | c\n|---|---|'), hasLength(2));
    expect(splitMarkdownBlocks('[a]: https://exemple.fr\n\ntexte'), [
      '[a]: https://exemple.fr\n\ntexte',
    ]);
  });

  // Once, the time doubled with each line: 10 seconds for 18 lines.
  for (final line in [
    '[1] Auteur, Titre, 2020.',
    '[0, 1] est un intervalle',
    '[Cours](https://exemple.fr/a)',
    '[a]: https://exemple.fr/a',
    r'[a\',
    '[a]: <',
  ]) {
    test('1000 lines "$line" are read fast', () {
      final text = List.filled(1000, line).join('\n');
      final watch = Stopwatch()..start();
      expect(splitMarkdownBlocks(text), [text]);
      expect(watch.elapsed, lessThan(const Duration(seconds: 2)));
    });
  }

  test('link definitions one under the other are all found', () {
    final document = md.Document(
      blockSyntaxes: appBlockSyntaxes,
      extensionSet: md.ExtensionSet.gitHubFlavored,
    );
    final nodes = document.parseLines(
      const LineSplitter().convert(
        '[a]: https://a.fr\n'
        '[b]: <https://b.fr> "B"\n'
        '[c]: https://c.fr\n'
        '[d]:\nhttps://d.fr\n'
        '\n'
        '[a] [b]',
      ),
    );
    expect(
      document.linkReferences.map((key, l) => MapEntry(key, l.destination)),
      {
        'a': 'https://a.fr',
        'b': 'https://b.fr',
        'c': 'https://c.fr',
        'd': 'https://d.fr',
      },
    );
    expect(md.renderToHtml(nodes), contains('<a href="https://b.fr"'));
  });

  test('random brackets, tables and footnotes never stop the parser', () {
    const pieces = [
      '[a]',
      '[a',
      '[^1]',
      '[^1]: ',
      '[a]: ',
      '<',
      '>',
      '> ',
      '> [!tip]- T\n',
      '- ',
      '1. ',
      '    ',
      '|',
      ' | b | c',
      '|---|---|',
      '|---|',
      '---',
      '===',
      '\\',
      r'$x$',
      r'$$',
      '`',
      '```\n',
      '# ',
      '(b)',
      '"t',
      '\n',
      '\n',
      '\n\n',
      'mot',
      ' ',
    ];
    final rng = Random(_fuzzSeed);
    for (var i = 0; i < _fuzzTexts; i++) {
      final text = [
        for (var n = 2 + rng.nextInt(14); n > 0; n--)
          pieces[rng.nextInt(pieces.length)],
      ].join();
      try {
        splitMarkdownBlocks(text);
        md.Document(
          blockSyntaxes: appBlockSyntaxes,
          extensionSet: md.ExtensionSet.gitHubFlavored,
          encodeHtml: false,
        ).parseLines(const LineSplitter().convert(text));
      } catch (error) {
        fail(
          'seed=$_fuzzSeed, iteration=$i\n'
          '  input=${jsonEncode(text)}\n  error: $error',
        );
      }
    }
  });
}
