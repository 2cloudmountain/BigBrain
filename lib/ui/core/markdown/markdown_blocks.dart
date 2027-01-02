import 'dart:convert';

import 'package:markdown/markdown.dart' as md;

import 'callout_syntax.dart';
import 'html_as_text_syntax.dart';
import 'math_syntax.dart';
import 'parser_fixes.dart';

/// The block rules of the app, tried before the usual Markdown rules.
///
/// Shared by MathMarkdown and [splitMarkdownBlocks]: both must agree on where
/// a block starts and ends. Created once: they keep nothing from one text to
/// the next.
final appBlockSyntaxes = List<md.BlockSyntax>.unmodifiable([
  MathBlockSyntax(),
  CalloutSyntax(),
  HtmlAsTextSyntax(),
  const DefinitionLineSyntax(),
  const BracketTextSyntax(),
  const EmptyBulletSyntax(),
  const FootnoteSyntax(),
  const FormulaRowSyntax(),
]);

/// Cuts a Markdown text into its top-level blocks (a paragraph, a heading, a
/// whole list, a whole callout, a whole table...), in order.
///
/// Each block can be drawn alone by MathMarkdown and gives the same result as
/// inside the full text, so a long course can be drawn piece by piece.
///
/// The Markdown parser itself says where each block starts, so a code block,
/// a $$ formula, a callout, a table or a list is never cut in the middle.
///
/// A text with link definitions ("[name]: address") or footnotes stays in one
/// piece, because its blocks need each other.
List<String> splitMarkdownBlocks(String text) {
  // Same way of cutting lines and same rules as flutter_markdown_plus.
  final lines = const LineSplitter().convert(text).map(md.Line.new).toList();
  final probe = _BlockStartProbe(lines);
  final document = md.Document(
    blockSyntaxes: [probe, ...appBlockSyntaxes],
    extensionSet: md.ExtensionSet.gitHubFlavored,
    encodeHtml: false,
  );
  // Only finds the blocks: the text inside them (bold, formulas...) is not
  // read here, which keeps this fast.
  md.BlockParser(lines, document).parseLines();

  if (document.linkReferences.isNotEmpty ||
      document.footnoteReferences.isNotEmpty) {
    return [text];
  }

  final starts = probe.starts.toList()..sort();
  final blocks = <String>[];
  for (final (index, start) in starts.indexed) {
    final end = index + 1 < starts.length ? starts[index + 1] : lines.length;
    final block = lines
        .getRange(start, end)
        .map((line) => line.content)
        .join('\n');
    // The blank lines between two blocks are not a block.
    if (block.trim().isNotEmpty) blocks.add(block);
  }
  return blocks;
}

/// A rule that never matches: it only notes where the top-level blocks start.
///
/// The parser tries every rule on the first line of each block, this one
/// first.
class _BlockStartProbe extends md.BlockSyntax {
  _BlockStartProbe(this._lines) {
    for (final (index, line) in _lines.indexed) {
      _indexOf[line] = index;
    }
  }

  final List<md.Line> _lines;
  final Map<md.Line, int> _indexOf = Map.identity();

  /// Indices of the lines that start a block.
  final Set<int> starts = {};

  @override
  RegExp get pattern => _never;
  static final _never = RegExp(r'(?!)');

  @override
  bool canParse(md.BlockParser parser) {
    // The inside of a list or a quote is read by another parser, with its own
    // lines: not a top-level block.
    if (parser.isDone || !identical(parser.lines, _lines)) return false;
    // The rules are also tried inside a paragraph, to know if it ends there.
    // The block then already has several lines.
    if (parser.linesToConsume.length == 1) {
      starts.add(_indexOf[parser.current]!);
    }
    return false;
  }

  @override
  md.Node? parse(md.BlockParser parser) => null;
}
