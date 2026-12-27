import 'package:markdown/markdown.dart' as md;

import 'callout_type.dart';

/// Tag of the nodes holding a callout. CalloutBuilder (callout_builder.dart)
/// is registered for this tag and turns each node into a Callout widget.
const calloutTag = 'callout';

/// Attribute holding the type of the callout: the name of a CalloutType
/// ("info", "tip"...), never an unknown type.
const calloutTypeAttribute = 'type';

/// Attribute holding the title of the callout, never empty (the default
/// title of the type when the course gives none). It may contain formulas.
const calloutTitleAttribute = 'title';

/// Attribute holding the inside of the callout: its Markdown text, lines
/// joined with \n, without the "> " at the start of each line.
const calloutBodyAttribute = 'body';

/// Attribute holding the folding sign of the callout: "+" (open at first),
/// "-" (closed at first) or "" (cannot be folded). See CalloutFold.
const calloutFoldAttribute = 'fold';

/// Finds the Obsidian callouts:
///
/// ```text
/// > [!info] Définition 10
/// > Le texte, avec du **Markdown** et des formules $x$.
/// ```
///
/// A sign right after the ] makes the callout foldable: [!info]- is closed at
/// first, [!info]+ is open at first.
///
/// Tried before the usual quote syntax. A quote whose first line does not
/// start with [!type] is left to it, and stays a normal quote.
class CalloutSyntax extends md.BlockSyntax {
  /// The FIRST line of a callout: "> [!type] Title". Group 1 is the type,
  /// group 2 the folding sign (maybe empty), group 3 the title (the rest of
  /// the line, maybe empty).
  @override
  RegExp get pattern => _pattern;

  /// static final: built once. The parser calls pattern at each line of the
  /// text, so a getter that wrote RegExp(...) built it again each time.
  static final _pattern = RegExp(
    // Strings written next to each other are joined into one string: the
    // pattern is cut into pieces only to explain each piece.
    r'^ {0,3}' // Start of the line, then up to 3 spaces.
    r'> ?' // The >, then an optional space.
    r'\[!' // [! ([ is escaped: alone, it starts a set like [abc]).
    r'([a-zA-Z]+)' // Group 1: the type (at least one letter).
    r'\]' // ] (escaped too).
    r'([+-]?)' // Group 2: the folding sign (+, - or nothing).
    r'(.*)' // Group 3: the title (anything, maybe nothing).
    r'$', // End of the line.
  );

  /// The start of a line of a quote: up to 3 spaces, the >, then an
  /// optional space. Only ONE space is taken after the >, so that an
  /// indented sub-list (">   - sous-élément") keeps its indentation.
  static final _quoteStart = RegExp(r'^ {0,3}> ?');

  @override
  md.Node parse(md.BlockParser parser) {
    // 1. The first line: the type, the folding sign and the title.
    // The parser only calls parse when pattern matches the current line,
    // so there is always a match: hence the !.
    final match = pattern.firstMatch(parser.current.content)!;
    // match[1], match[2] and match[3] are String? (null if the group found
    // nothing). The groups of pattern always find something, maybe empty:
    // hence the !.
    final type = CalloutType.fromName(match[1]!);
    final fold = match[2]!;
    var title = match[3]!.trim();
    if (title.isEmpty) {
      title = type.defaultTitle;
    }
    parser.advance(); // Done with the first line.

    // 2. The inside: every following line that starts with >. The first
    // line without > (a blank line, a paragraph...) ends the callout, and
    // is left to the parser: it is the current line when parse returns.
    final lines = <String>[];
    while (!parser.isDone && _quoteStart.hasMatch(parser.current.content)) {
      lines.add(parser.current.content.replaceFirst(_quoteStart, ''));
      parser.advance();
    }

    // 3. The node of the callout, with its 4 attributes. It has no
    // children: CalloutBuilder draws the body itself, from its text.
    final element = md.Element.empty(calloutTag);
    element.attributes[calloutTypeAttribute] = type.name;
    element.attributes[calloutTitleAttribute] = title;
    element.attributes[calloutBodyAttribute] = lines.join('\n');
    element.attributes[calloutFoldAttribute] = fold;
    return element;
  }
}
