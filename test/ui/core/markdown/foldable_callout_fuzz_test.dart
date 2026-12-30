import 'dart:convert';
import 'dart:math';

import 'package:big_brain/ui/core/markdown/callout_builder.dart';
import 'package:big_brain/ui/core/markdown/callout_syntax.dart';
import 'package:big_brain/ui/core/markdown/markdown_blocks.dart';
import 'package:big_brain/ui/core/markdown/math_markdown.dart';
import 'package:big_brain/ui/core/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:markdown/markdown.dart' as md;
import 'package:material_ui/material_ui.dart';

const _treeSeed = 20261228;
const _tapSeed = 20261229;

/// A callout of a random text, with what the reader must find in it.
class _Node {
  _Node(this.id, this.sign, this.hasText, this.children);

  final int id;
  final String sign;
  final bool hasText;
  final List<_Node> children;

  String get title => 'titre${id}z';
  String get text => 'corps${id}z';
  bool get hasBody => hasText || children.isNotEmpty;
  bool get isFoldable => sign.isNotEmpty && hasBody;
  late bool isOpen = !(isFoldable && sign == '-');

  /// Same form as [_treeOf].
  String describe() =>
      '($title$sign${hasText ? ' $text' : ''}${children.map((c) => c.describe()).join()})';
}

class _Generator {
  _Generator(this.rng);

  final Random rng;
  var _nextId = 0;

  _Node node({int depth = 0}) {
    final id = _nextId++;
    return _Node(
      id,
      const ['', '-', '-', '+'][rng.nextInt(4)],
      rng.nextInt(4) > 0,
      [
        if (depth < 3)
          for (var i = rng.nextInt(3); i > 0; i--) node(depth: depth + 1),
      ],
    );
  }

  /// The Markdown of [node], with the spaces, the capitals and the blank lines
  /// that a hand-written note can have.
  List<String> lines(_Node node) {
    final type = const ['info', 'TIP', 'Question', 'inconnu'][rng.nextInt(4)];
    final body = <String>[
      if (node.hasText) ...[
        if (rng.nextBool()) '',
        node.text,
        ...switch (rng.nextInt(5)) {
          0 => ['', r'$$', 'x > 0', r'$$'],
          1 => ['', '```', '> [!tip]- code', '```'],
          2 => ['', '- un', '- deux'],
          _ => const <String>[],
        },
      ],
      for (final child in node.children) ...['', ...lines(child)],
      if (rng.nextInt(4) == 0) '',
    ];
    return [
      '> [!$type]${node.sign} ${node.title}',
      for (final line in body) rng.nextInt(4) == 0 ? '>$line' : '> $line',
    ];
  }
}

md.Document _document() => md.Document(
  blockSyntaxes: appBlockSyntaxes,
  extensionSet: md.ExtensionSet.gitHubFlavored,
  encodeHtml: false,
);

List<md.Node> _parse(String text) =>
    _document().parseLines(const LineSplitter().convert(text));

/// The callouts of [nodes], with their own text, as [_Node.describe] does.
String _treeOf(List<md.Node> nodes) {
  final out = StringBuffer();
  for (final node in nodes) {
    if (node is! md.Element) {
      final word = RegExp(r'corps\d+z').stringMatch(node.textContent);
      if (word != null) out.write(' $word');
    } else if (node.tag == calloutTag) {
      out
        ..write('(${node.attributes[calloutTitleAttribute]}')
        ..write(node.attributes[calloutFoldAttribute])
        ..write(_treeOf(_parse(node.attributes[calloutBodyAttribute]!)))
        ..write(')');
    } else {
      out.write(_treeOf(node.children ?? const []));
    }
  }
  return out.toString();
}

String _serialize(List<md.Node> nodes) => [
  for (final node in nodes)
    node is md.Element
        ? '<${node.tag} ${node.attributes}>${_serialize(node.children ?? const [])}</>'
        : jsonEncode(node.textContent),
].join();

/// Blocks around the callouts. The last ones make the blocks need each other:
/// link definitions and footnotes.
const _neighbours = [
  'Un paragraphe\nsur deux lignes.',
  'Titre\n=====',
  'Autre titre\n---',
  '## Titre',
  '1. un\n\n   suite\n2. deux',
  '- liste\n\n  > [!note]- Dedans\n  > Texte.',
  '> Citation\nsans signe',
  '<div>\n\ntexte\n\n</div>',
  '```\n> [!tip]- code\n\n```',
  '\$\$\nx\n\n> 0\n\$\$',
  '| a | b |\n|---|---|\n| 1 | 2 |',
  'Voir [ici] et [^1].',
  '[ici]: https://example.com',
  '[^1]: Une note.',
];

void main() {
  test('nested foldable callouts keep their order, sign and text, and the '
      'blocks of a course match its full text', () {
    final rng = Random(_treeSeed);
    for (var i = 0; i < 1500; i++) {
      final generator = _Generator(rng);
      final nodes = <_Node>[];
      final parts = <String>[];
      for (var k = 1 + rng.nextInt(5); k > 0; k--) {
        if (rng.nextBool()) {
          final node = generator.node();
          nodes.add(node);
          parts.add(generator.lines(node).join('\n'));
        } else {
          parts.add(_neighbours[rng.nextInt(_neighbours.length)]);
        }
      }
      final text = parts.join('\n\n');
      final reason = 'seed=$_treeSeed, iteration=$i, input=${jsonEncode(text)}';

      final whole = _parse(text);
      // Without the callout of the neighbours, which has no number.
      expect(
        _treeOf(whole).replaceAll('(Dedans-)', ''),
        nodes.map((n) => n.describe()).join(),
        reason: reason,
      );
      expect(
        splitMarkdownBlocks(text).map((b) => _serialize(_parse(b))).join(),
        _serialize(whole),
        reason: reason,
      );
    }
  });

  testWidgets('tapping any title shows exactly what is open', (tester) async {
    tester.view.physicalSize = const Size(800, 20000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final rng = Random(_tapSeed);

    for (var i = 0; i < 40; i++) {
      final generator = _Generator(rng);
      final roots = [generator.node(), generator.node()];
      final text = roots.map((n) => generator.lines(n).join('\n')).join('\n\n');
      final still = rng.nextBool();
      await tester.pumpWidget(
        MaterialApp(
          key: ValueKey(i),
          theme: lightTheme,
          home: MediaQuery(
            data: MediaQueryData(disableAnimations: still),
            child: Scaffold(
              body: SingleChildScrollView(child: MathMarkdown(text)),
            ),
          ),
        ),
      );

      final taps = <String>[];
      for (var tap = 0; tap < 8; tap++) {
        final visible = <_Node>[];
        void check(_Node node, bool isShown) {
          final reason =
              'seed=$_tapSeed, iteration=$i, still=$still, taps=$taps, '
              'input=${jsonEncode(text)}';
          Finder shown(String word) =>
              find.textContaining(word, findRichText: true);
          expect(
            shown(node.title),
            isShown ? findsWidgets : findsNothing,
            reason: '${node.title}: $reason',
          );
          if (node.hasText) {
            expect(
              shown(node.text),
              isShown && node.isOpen ? findsWidgets : findsNothing,
              reason: '${node.text}: $reason',
            );
          }
          if (isShown) visible.add(node);
          for (final child in node.children) {
            check(child, isShown && node.isOpen);
          }
        }

        for (final root in roots) {
          check(root, true);
        }
        final node = visible[rng.nextInt(visible.length)];
        taps.add(node.title);
        await tester.tapAt(
          tester.getTopLeft(
                find.byWidgetPredicate(
                  (w) => w is Callout && w.title == node.title,
                ),
              ) +
              const Offset(40, 24),
        );
        if (node.isFoldable) node.isOpen = !node.isOpen;
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      }
    }
  });
}
