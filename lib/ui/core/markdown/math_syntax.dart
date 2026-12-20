import 'package:markdown/markdown.dart' as md;

/// Tag of the nodes holding a formula. MathBuilder (math_builder.dart) is
/// registered for this tag and turns each node into a widget.
const mathTag = 'math';

/// Attribute set to 'true' on a display formula ($$...$$), absent on an
/// inline formula ($...$).
const displayAttribute = 'display';

/// Creates the node of one formula. [tex] is the LaTeX code, without the $.
md.Element mathElement(String tex, {required bool display}) {
  final element = md.Element.text(mathTag, tex.trim());
  if (display) element.attributes[displayAttribute] = 'true';
  return element;
}

/// Finds the display formulas written on several lines:
///
/// ```text
/// $$
/// f(x) = x^2
/// $$
/// ```
///
/// A block syntax reads whole lines, before the text of the lines is parsed.
/// It also works inside a quote (callout): the quote gives its lines to the
/// block syntaxes without their "> ".
class MathBlockSyntax extends md.BlockSyntax {
  /// Opening line: starts with $$ (up to 3 spaces before). The formula may
  /// start on the same line ($$ f(x) =), but the line must not contain a
  /// second $$: "$$x$$" is a one-line formula, found by MathInlineSyntax.
  /// Group 1: what follows the $$.
  ///
  /// static final: the RegExp is built once, not at each line of the text.
  static final _opening = RegExp(r'^ {0,3}\$\$(?!.*\$\$)(.*)$');

  /// Closing line: ends with $$ (spaces after allowed), maybe after the end
  /// of the formula (x^2 $$). (?<!\\) refuses an escaped \$$.
  /// Group 1: what comes before the $$.
  static final _closing = RegExp(r'^(.*?)(?<!\\)\$\$\s*$');

  @override
  RegExp get pattern => _opening;

  @override
  md.Node parse(md.BlockParser parser) {
    final lines = <String>[];
    final firstLine = _opening.firstMatch(parser.current.content)![1]!;
    if (firstLine.trim().isNotEmpty) lines.add(firstLine);
    parser.advance(); // Done with the opening line.

    // Takes every line up to the closing $$ (or to the end of the text,
    // if the closing $$ is missing).
    while (!parser.isDone) {
      final line = parser.current.content;
      parser.advance();
      final closing = _closing.firstMatch(line);
      if (closing == null) {
        lines.add(line);
        continue;
      }
      // Closing line: keeps the end of the formula written before the $$.
      if (closing[1]!.trim().isNotEmpty) lines.add(closing[1]!);
      break;
    }

    // Put in a paragraph ('p'), like any text: the builder of the paragraph
    // then shows the formula on its own line.
    return md.Element('p', [mathElement(lines.join('\n'), display: true)]);
  }
}

/// Finds the formulas inside a line of text: $...$ (inline) and $$...$$
/// (display, written on one line).
///
/// Only these two delimiters are recognized. Inside $...$, a backslash
/// protects the next character: $a \$ b$ is one formula.
class MathInlineSyntax extends md.InlineSyntax {
  MathInlineSyntax()
    : super(
        // Group 1: content of $$...$$ (anything, on one line).
        // Middle choice: a $$ that is never closed on this line. Taken as
        //   plain text; otherwise its second $ would open a formula and
        //   shift all the next ones ("a $$ b $x$").
        // Group 2: content of $...$: escaped characters (\ then any
        //   character) or characters other than \, $ and line breaks.
        r'\$\$(.+?)\$\$|\$\$|\$((?:\\.|[^\\$\n])+)\$',
        // Quick check: only tries the pattern where the text has a $.
        startCharacter: 0x24, // Code of the $ character.
      );

  @override
  bool onMatch(md.InlineParser parser, Match match) {
    if (match[1] == null && match[2] == null) {
      parser.addNode(md.Text(r'$$')); // The lone $$, kept as text.
      return true;
    }
    final display = match[1] != null;
    final tex = display ? match[1]! : match[2]!;
    parser.addNode(mathElement(tex, display: display));
    return true; // The text of the match is consumed.
  }
}
