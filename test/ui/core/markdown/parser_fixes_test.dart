import 'dart:convert';
import 'dart:math';

import 'package:big_brain/ui/core/markdown/markdown_blocks.dart';
import 'package:big_brain/ui/core/markdown/math_markdown.dart';
import 'package:big_brain/ui/core/markdown/math_syntax.dart';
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

/// Texts above an empty bullet, which the Markdown package dropped, and the
/// HTML they must give.
const _aboveEmptyBullet = {
  'an element of a list': (
    '- mot\n  - \n- deux\n',
    '<ul><li>mot<ul><li></li></ul></li><li>deux</li></ul>',
  ),
  'an element, with a tab': (
    '- mot\n\t- \n- deux',
    '<ul><li>mot<ul><li></li></ul></li><li>deux</li></ul>',
  ),
  'a bullet without a space': (
    '- mot\n  -',
    '<ul><li>mot<ul><li></li></ul></li></ul>',
  ),
  'a numbered element': (
    '1. mot\n   - \n2. deux',
    '<ol><li>mot<ul><li></li></ul></li><li>deux</li></ol>',
  ),
  'a paragraph': ('mot\n- ', '<p>mot</p><ul><li></li></ul>'),
  'a paragraph of two lines': (
    'un\nmot\n- \n- deux',
    '<p>un\nmot</p><ul><li></li><li>deux</li></ul>',
  ),
  'the text after a formula': (
    '\$\$\nx\n\$\$ mot\n- ',
    '<p><math display="true">x</math>mot</p><ul><li></li></ul>',
  ),
  'a quote': (
    '> mot\n> - ',
    '<blockquote><p>mot</p><ul><li></li></ul></blockquote>',
  ),
  'a line with a tag': ('<b> mot\n- ', '<p><b> mot</p><ul><li></li></ul>'),
  'an empty bullet and a table': (
    'mot\n-\n|---|',
    '<p>mot</p><table><thead><tr><th>-</th></tr></thead></table>',
  ),
};

String _toHtml(String text) => md
    .renderToHtml(
      md.Document(
        blockSyntaxes: appBlockSyntaxes,
        extensionSet: md.ExtensionSet.gitHubFlavored,
        encodeHtml: false,
      ).parseLines(const LineSplitter().convert(text)),
    )
    // The line breaks between two tags are only there for the eye.
    .replaceAll(RegExp(r'(?<=>)\n|\n(?=<)'), '');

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

  for (final MapEntry(key: name, value: (text, html))
      in _aboveEmptyBullet.entries) {
    test('the text above an empty bullet is kept: $name', () {
      expect(_toHtml(text), html);
      expect(splitMarkdownBlocks(text).map(_toHtml).join(), html);
    });
  }

  test('the text of a task above an empty bullet is kept', () {
    expect(
      _toHtml('- [ ] mot\n  - \n- [x] deux'),
      allOf(contains('mot<ul><li></li></ul>'), contains('deux')),
    );
  });

  testWidgets('the text above an empty bullet is on the screen', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: lightTheme,
        home: const Scaffold(body: MathMarkdown('- Important\n  - \n- deux\n')),
      ),
    );
    expect(
      find.textContaining('Important', findRichText: true),
      findsOneWidget,
    );
    expect(find.text('•'), findsNWidgets(3));
  });

  test('a line of - or = under a text still makes a heading', () {
    expect(_toHtml('Titre\n---'), '<h2>Titre</h2>');
    expect(_toHtml('Titre\n--'), '<h2>Titre</h2>');
    expect(_toHtml('Titre\n==='), '<h1>Titre</h1>');
    expect(_toHtml('Titre\n='), '<h1>Titre</h1>');
    expect(_toHtml('- Titre\n  ---'), '<ul><li><h2>Titre</h2></li></ul>');
  });

  test('a real table, a heading and a list keep their meaning', () {
    // Below a rule with another number of cells, only "[" was a problem.
    expect(splitMarkdownBlocks('[a] | b\n|---|---|\n| 1 | 2 |'), hasLength(1));
    expect(splitMarkdownBlocks('# a | b | c\n|---|---|'), hasLength(2));
    expect(splitMarkdownBlocks('[a]: https://exemple.fr\n\ntexte'), [
      '[a]: https://exemple.fr\n\ntexte',
    ]);
  });

  group('a formula with | stuck under a table', () {
    const table = '| a | b |\n|---|---|\n| 1 | 2 |';

    /// With the formulas, without the punctuation that the reader draws.
    String toHtml(String text) => md.markdownToHtml(
      text,
      blockSyntaxes: appBlockSyntaxes,
      inlineSyntaxes: [MathInlineSyntax()],
      extensionSet: md.ExtensionSet.gitHubFlavored,
      encodeHtml: false,
    );
    const row = '<td>1</td>\n<td>2</td>\n</tr>\n';

    test('in a new block', () {
      for (final under in ['- Soit \$|x|\$', '1. \$|x|\$', '# \$|x|\$']) {
        expect(toHtml('$table\n$under'), contains('<math>|x|</math>'));
      }
    });

    test('in a line without any other |, which is a row', () {
      expect(
        toHtml('$table\nSoit \$|x|\$ et \$|y|\$'),
        contains(
          '$row<tr>\n<td>Soit <math>|x|</math> et <math>|y|</math></td>\n'
          '<td></td>',
        ),
      );
      expect(
        toHtml('$table\n\$\$|x|\$\$\n| 3 | 4 |\n\nfin'),
        allOf(
          contains('$row<tr>\n<td><math display="true">|x|</math></td>'),
          contains('<td>3</td>\n<td>4</td>'),
          contains('</table>\n<p>fin</p>'),
        ),
      );
      expect(toHtml('$table\n2. \$|x|\$'), contains('<math>|x|</math>'));
      expect(
        toHtml('> $table\nSoit \$|x|\$'.replaceAll('\n|', '\n> |')),
        contains('<math>|x|</math>'),
      );
      // Already written as Markdown needs it.
      expect(toHtml('$table\n\$\\|x\\|\$'), contains('<math>|x|</math>'));
    });

    test('a course is still cut into the same blocks', () {
      expect(splitMarkdownBlocks('$table\nSoit \$|x|\$\n\n- fin'), [
        '$table\nSoit \$|x|\$',
        '- fin',
      ]);
    });

    test('many tables are read fast', () {
      final watch = Stopwatch()..start();
      toHtml('\$|x|\$ | b\n|---|---|\n' * 3000);
      toHtml('$table\n${'Soit \$|x|\$\n' * 3000}');
      toHtml('${'> ' * 50}a\n|---|---|\n\$|x|\$\n' * 50);
      expect(watch.elapsed, lessThan(const Duration(seconds: 10)));
    });

    test('does not change the other rows', () {
      for (final line in [
        r'| $|x|$ | b |',
        r'$a$ | $b$',
        r'5 $ | 10 $',
        r'Soit $a$',
        'Soit',
        r'`$|x|$`',
      ]) {
        final usual = md.markdownToHtml(
          '$table\n$line',
          inlineSyntaxes: [MathInlineSyntax()],
          extensionSet: md.ExtensionSet.gitHubFlavored,
          encodeHtml: false,
        );
        expect(toHtml('$table\n$line'), usual, reason: line);
      }
    });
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
