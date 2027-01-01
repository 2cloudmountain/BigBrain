import 'package:markdown/markdown.dart' as md;

/// Tag of the nodes holding a formula. MathBuilder (math_builder.dart) is
/// registered for this tag and turns each node into a widget.
const mathTag = 'math';

/// Attribute set to 'true' on a display formula ($$...$$), absent on an
/// inline formula ($...$).
const displayAttribute = 'display';

/// The punctuation right after an inline formula, absent if there is none. The
/// formula is a widget: on its own, Flutter would accept to go to the next line
/// between both.
const punctuationAttribute = 'punctuation';

/// Creates the node of one formula. [tex] is the LaTeX code, without the $.
md.Element mathElement(
  String tex, {
  required bool display,
  String punctuation = '',
}) {
  final element = md.Element.text(mathTag, tex.trim());
  if (display) element.attributes[displayAttribute] = 'true';
  if (punctuation.isNotEmpty) {
    element.attributes[punctuationAttribute] = punctuation;
  }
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
/// The formula ends at the first $$; the text after it, if any, stays in the
/// same paragraph.
///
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

  /// A $$, or an escaped character, which is not the start of one.
  static final _closing = RegExp(r'\\.|\$\$');

  /// What can hold a $$ in the text before an opening line: an escaped
  /// character, a code, a $$ formula or a $ formula.
  /// Group 1: the closing $$ of the $$ formula, absent if it is still open.
  static final _textPart = RegExp(
    r'\\[^]|`[^`]*`'
    r'|\$\$(?:\\[^]|[^\\$]|\$(?!\$))*(\$\$)?'
    r'|\$(?:\\.|[^\\$\n])+\$',
  );

  static final _blank = RegExp(r'^\s*$');

  @override
  RegExp get pattern => _opening;

  /// A $$ alone followed by a blank line does not open a formula: it is most
  /// likely the end of one that started in the middle of a line.
  ///
  /// Same for the $$ that closes a formula started in the text just above it
  /// ("On a : $$"): MathInlineSyntax finds this formula.
  @override
  bool canParse(md.BlockParser parser) {
    final opening = _opening.firstMatch(parser.current.content);
    if (opening == null) return false;
    final next = parser.next;
    return (opening[1]!.trim().isNotEmpty ||
            (next != null && !_blank.hasMatch(next.content))) &&
        !_closesTextFormula(parser);
  }

  /// True if the text above the current line, in the same paragraph, has a $$
  /// still open.
  bool _closesTextFormula(md.BlockParser parser) {
    final syntax = parser.currentSyntax;
    if (syntax is! md.ParagraphSyntax && syntax is! MathBlockSyntax) {
      return false;
    }
    final above = parser.linesToConsume..removeLast();
    return _textPart
        .allMatches(above.map((line) => line.content).join('\n'))
        .any((part) => part[0]!.startsWith(r'$$') && part[1] == null);
  }

  @override
  md.Node parse(md.BlockParser parser) {
    final lines = <String>[];
    final firstLine = _opening.firstMatch(parser.current.content)![1]!;
    if (firstLine.trim().isNotEmpty) lines.add(firstLine);
    parser.advance(); // Done with the opening line.

    // Takes every line up to the closing $$. If it is missing, stops at the
    // first blank line (LaTeX has none inside a formula), so that the rest
    // of the course is not taken for a formula.
    var after = '';
    while (!parser.isDone) {
      final line = parser.current.content;
      if (_blank.hasMatch(line)) break;
      parser.advance();
      final closing = _closing
          .allMatches(line)
          .where((match) => match[0] == r'$$')
          .firstOrNull;
      if (closing == null) {
        lines.add(line);
        continue;
      }
      // Closing line: keeps the end of the formula written before the $$.
      final before = line.substring(0, closing.start);
      if (before.trim().isNotEmpty) lines.add(before);
      after = line.substring(closing.end).trim();
      break;
    }

    // Put in a paragraph ('p'), like any text: the builder of the paragraph
    // then shows the formula on its own line.
    return md.Element('p', [
      mathElement(lines.join('\n'), display: true),
      if (after.isNotEmpty) _readText(after, parser),
    ]);
  }

  /// The text after the closing $$, which goes on with the next lines like any
  /// paragraph ("$$." then "Donc..."). Its formulas and styles are read later,
  /// by the inline syntaxes.
  md.Node _readText(String firstLine, md.BlockParser parser) {
    final lines = [firstLine];
    while (!parser.isDone && interruptedBy(parser) == null) {
      lines.add(parser.current.content);
      parser.advance();
    }
    return md.UnparsedContent(lines.join('\n').trimRight());
  }
}

/// Finds the formulas inside a text: $...$ (inline) and $$...$$ (display).
///
/// Only these two delimiters are recognized. Inside $...$, a backslash
/// protects the next character: $a \$ b$ is one formula.
class MathInlineSyntax extends md.InlineSyntax {
  MathInlineSyntax()
    : super(
        // Group 1: content of $$...$$ (anything, on one line).
        // Group 2: content of $$...$$ on several lines of one paragraph,
        //   when it starts after some text ("On a : $$"). No $ inside, so
        //   that it cannot run over other formulas.
        // Third choice: a $$ that is never closed. Taken as plain text;
        //   otherwise its second $ would open a formula and shift all the
        //   next ones ("a $$ b $x$").
        // Group 3: content of $...$: escaped characters (\ then any
        //   character) or characters other than \, $ and line breaks.
        // Group 4: the punctuation glued to it, maybe after the space of a
        //   French "?". Not the "![" of an image.
        r'\$\$(.+?)\$\$'
        r'|\$\$((?:\\[^]|[^\\$])+)\$\$'
        r'|\$\$'
        r'|\$((?:\\.|[^\\$\n])+)\$'
        r'((?:[.,)…]|[ \u00A0\u202F]?(?:[;:?»]|!(?!\[)))+)?',
        // Quick check: only tries the pattern where the text has a $.
        startCharacter: 0x24, // Code of the $ character.
      );

  @override
  bool onMatch(md.InlineParser parser, Match match) {
    final displayTex = match[1] ?? match[2];
    final inlineTex = match[3];
    if (displayTex != null) {
      parser.addNode(mathElement(displayTex, display: true));
    } else if (inlineTex != null) {
      parser.addNode(
        mathElement(inlineTex, display: false, punctuation: match[4] ?? ''),
      );
    } else {
      parser.addNode(md.Text(r'$$')); // The lone $$, kept as text.
    }
    return true; // The text of the match is consumed.
  }
}
