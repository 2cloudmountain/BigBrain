import 'package:markdown/markdown.dart' as md;

/// Shows a line that starts with an HTML tag as normal text.
///
/// Markdown accepts HTML, but flutter_markdown_plus cannot draw it: such a
/// block disappeared without any message ("<p> est la balise de
/// paragraphe..."), and an unclosed "<!--" hid the rest of the course.
/// Tried before the usual HTML rule, this one keeps the text visible.
class HtmlAsTextSyntax extends md.ParagraphSyntax {
  static final _pattern = RegExp(r'^ {0,3}<[a-zA-Z/!?]');

  @override
  RegExp get pattern => _pattern;

  /// ParagraphSyntax accepts every line: only take those with a tag, and
  /// leave the others to the usual rules.
  @override
  bool canParse(md.BlockParser parser) {
    return _pattern.hasMatch(parser.current.content);
  }
}
