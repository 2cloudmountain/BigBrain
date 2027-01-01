import 'package:markdown/markdown.dart' as md;

import 'math_syntax.dart';

/// Reads as text the lines starting with "[" on which the Markdown package
/// stops with an error: the course could not be opened.
///
/// - "[a] | b | c" above "|---|---|", which has another number of cells: tried
///   as a table, then as a link definition, then as a table again, without end.
/// - "[a\" or "[a]: <" at the end of a paragraph: read as a link definition,
///   beyond the end of the text.
class BracketTextSyntax extends md.ParagraphSyntax {
  const BracketTextSyntax();

  static const _table = md.TableSyntax();
  static const _definition = md.LinkReferenceDefinitionSyntax();
  static final _start = RegExp(r'^ {0,3}\[');
  static final _never = RegExp(r'(?!)');

  /// Only [canParse] decides. The package also reads the patterns alone, to
  /// know where a footnote ends.
  @override
  RegExp get pattern => _never;

  /// The rules are also tried on each next line of a paragraph, to know if it
  /// ends there. This one never ends a paragraph, so it only reads the first
  /// line of a block. Otherwise each line would read all the next ones, which
  /// would do the same: twice as long for each line more.
  @override
  bool canParse(md.BlockParser parser) =>
      _start.hasMatch(parser.current.content) &&
      parser.linesToConsume.length == 1 &&
      (_isBrokenTable(parser) || _isBrokenDefinition(parser));

  static bool _isBrokenTable(md.BlockParser parser) {
    if (!_table.canParse(parser)) return false;
    // On a copy of the lines: the parser itself must not move.
    final copy = [parser.current, parser.next!];
    return _table.parse(md.BlockParser(copy, parser.document)) == null;
  }

  static bool _isBrokenDefinition(md.BlockParser parser) {
    final copy = <md.Line>[];
    for (var i = 0; parser.peek(i)?.content.trim().isNotEmpty ?? false; i++) {
      copy.add(parser.peek(i)!);
    }
    // Another document: a link found here must not be added to the real one.
    final document = md.Document(blockSyntaxes: parser.document.blockSyntaxes);
    try {
      _definition.parse(md.BlockParser(copy, document));
      return false;
    } on RangeError {
      return true;
    }
  }
}

/// Reads a link definition ("[a]: address") followed by another line in
/// brackets, without looking further.
///
/// The Markdown package reads all the lines up to the end of the paragraph for
/// each definition: a list of a thousand links took seconds. The result is the
/// same: a line starting with "[" cannot go on with a complete definition.
class DefinitionLineSyntax extends md.LinkReferenceDefinitionSyntax {
  const DefinitionLineSyntax();

  /// Not "[^": it is a footnote.
  static final _start = RegExp(r'^ {0,3}\[(?!\^)');
  static final _next = RegExp(r'^ {0,3}\[');

  @override
  bool canParse(md.BlockParser parser) =>
      _start.hasMatch(parser.current.content) &&
      parser.matchesNext(_next) &&
      parser.linesToConsume.length == 1 &&
      // Another document: the link is added to the real one by parse.
      _isComplete(parser.current, md.Document());

  @override
  md.Node? parse(md.BlockParser parser) {
    _isComplete(parser.current, parser.document);
    parser.advance();
    return null;
  }

  /// True if [line] alone is a definition, which is then added to [document].
  static bool _isComplete(md.Line line, md.Document document) {
    final alone = md.BlockParser([line], document);
    try {
      const md.LinkReferenceDefinitionSyntax().parse(alone);
      return alone.isDone;
    } on RangeError {
      return false; // See BracketTextSyntax.
    }
  }
}

/// Ends a paragraph at an empty bullet ("-" alone), which then starts a list.
///
/// The Markdown package takes this "-" for the underline of a heading, so it
/// does not make a paragraph of the lines above. But the rule of the lists comes
/// before the one of these headings and takes the "-": the lines were lost.
class EmptyBulletSyntax extends md.BlockSyntax {
  const EmptyBulletSyntax();

  static final _bullet = RegExp(r'^ {0,3}-\s*$');
  static final _never = RegExp(r'(?!)');

  /// Only [canParse] decides, as in [BracketTextSyntax].
  @override
  RegExp get pattern => _never;

  /// Only inside a paragraph, or the text after a formula: at the start of a
  /// block, the "-" is left to the lists.
  @override
  bool canParse(md.BlockParser parser) =>
      _bullet.hasMatch(parser.current.content) &&
      (parser.currentSyntax is md.ParagraphSyntax ||
          parser.currentSyntax is MathBlockSyntax) &&
      parser.linesToConsume.length > 1;

  /// Never called at the start of a block: see [canParse].
  @override
  md.Node? parse(md.BlockParser parser) => null;
}

/// Reads a footnote that ends with a list or a table.
///
/// The Markdown package adds a link at its end, but a list or a table only
/// accepts elements, not the text of this link: the course could not be opened.
class FootnoteSyntax extends md.FootnoteDefSyntax {
  const FootnoteSyntax();

  @override
  md.Node? parse(md.BlockParser parser) {
    final footnote = super.parse(parser);
    if (footnote is md.Element) {
      final children = footnote.children!;
      final last = children.lastOrNull;
      if (last is md.Element && last.children != null) {
        children.last = md.Element(last.tag, [...last.children!])
          ..attributes.addAll(last.attributes);
      }
    }
    return footnote;
  }
}
