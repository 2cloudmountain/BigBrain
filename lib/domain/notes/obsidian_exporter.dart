import '../generation/ai_answers.dart';
import '../models/document_kind.dart';
import 'front_matter.dart';
import 'note_masker.dart';
import 'obsidian_converter.dart';

/// Writes a course as an Obsidian note: the opposite of [convertObsidianNote].
///
/// The courses already use the callouts and the formulas of Obsidian: most of
/// them are written, then imported again, without any change. Only what Obsidian
/// would read in another way is changed. The course that comes back then has a
/// few more "\" or empty lines, but looks the same.
///
/// Except for what the import rewrites in any note: footnotes, links to other
/// notes, images of the phone and unknown callouts.
///
/// [courseKey], and [kind] if it is not a course, are written in the properties
/// of the note: see [courseKeyLine] and [kindLine].
String exportObsidianNote({
  required String title,
  required String content,
  String? courseKey,
  DocumentKind kind = DocumentKind.course,
}) {
  final properties = [
    if (courseKey != null) courseKeyLine(courseKey),
    if (kind != DocumentKind.course) kindLine(kind),
  ];
  final text = content.replaceAll('\r\n', '\n').trimRight();
  final firstLine = text.trimLeft().split('\n').first.trimRight();
  final hasTitle =
      firstLine == '# $title' ||
      (firstLine.startsWith('# ') && courseTitle(text) == title);
  final note = _adapt(hasTitle ? withTitle(text, title) : '# $title\n\n$text')
      .trimRight();
  if (convertObsidianNote(note, fileName: '')?.title == title) {
    return properties.isEmpty
        ? '$note\n'
        : '---\n${properties.join('\n')}\n---\n\n$note\n';
  }

  // Rare: a title that a heading cannot hold, like "Langage C #". Obsidian and
  // the import also read it in the properties. The heading would then be there
  // twice after an import.
  final rest = hasTitle
      ? _adapt(text.trimLeft().split('\n').skip(1).join('\n'))
      : _adapt(text);
  // Not trim: spaces at the start of the first line can make it a code.
  final body = rest.replaceFirst(RegExp(r'^(?:[ \t]*\n)+'), '').trimRight();
  final quoted = title.replaceAll(r'\', r'\\').replaceAll('"', r'\"');
  // A note without any text would not be imported. "\" before each sign: the
  // import must find the same title in the heading.
  final heading = title.replaceAllMapped(_sign, (sign) => '\\${sign[0]}');
  final lines = ['title: "$quoted"', ...properties].join('\n');
  return '---\n$lines\n---\n\n'
      '${body.isEmpty ? '# $heading' : body}\n';
}

final _sign = RegExp(r'[!-/:-@\[-`{-~]');

/// What follows the ">" on the first line of a callout, as the reader of the
/// app finds it.
final _calloutStart = RegExp(r'^\[![a-zA-Z]+\]');

/// "[[1]](https://a.fr)": a link of the text "[1]". Group 1: "1".
final _bracketLink = RegExp(r'\[\[([^\[\]\n]*)\]\](?=\()');

/// A line, up to its last "]]": only there, "[[" can open a link.
final _lineWithLink = RegExp(r'^.*\]\]', multiLine: true);

/// Same, up to its last "]": there, "^[" can open a footnote.
final _lineWithBracket = RegExp(r'^.*\]', multiLine: true);

String _adapt(String course) {
  final masker = NoteMasker(isCourse: true);
  // "\" before a sign: it is shown as it is, without any special meaning.
  final text = masker
      .mask(course)
      .replaceAllMapped(_bracketLink, (link) => '[\\[${link[1]}\\]]')
      .replaceAllMapped(
        _lineWithLink,
        (line) => line[0]!.replaceAll('[[', r'\[\['),
      )
      .replaceAllMapped(
        _lineWithBracket,
        (line) => line[0]!.replaceAll('^[', r'\^['),
      )
      .replaceAllMapped(
        highlightPattern,
        (highlight) => highlight[1] == null
            ? highlight[0]!
            : '\\=\\=${highlight[1]}\\=\\=',
      );

  final lines = <String>[];
  var depth = 0;
  // How many ">" each callout around the line above has.
  final callouts = <int>[];
  for (final line in text.split('\n')) {
    final quote = quoteStartPattern.firstMatch(line);
    final newDepth = quote == null ? 0 : '>'.allMatches(quote[2]!).length;
    final content = line.substring(quote?.end ?? 0);
    if (callouts.isNotEmpty && newDepth < callouts.last) {
      // For the app, a line with fewer ">" ends the callout. For Obsidian, only
      // an empty line does.
      if (continuesParagraph(content, masker) ||
          masker.kindOfLine(content) == MaskKind.mathBlock ||
          (masker.kindOfLine(content) == MaskKind.codeBlock &&
              masker.unmask(content).startsWith(RegExp(r'[ \t]')))) {
        final before = ' ' * (quote?[1]!.length ?? 0);
        lines.add('$before${List.filled(newDepth, '>').join(' ')}'.trimRight());
      }
      callouts.removeWhere((calloutDepth) => calloutDepth > newDepth);
    }
    if (newDepth > depth && _calloutStart.hasMatch(content)) {
      callouts.add(newDepth);
    }
    depth = newDepth;
    lines.add(
      line.replaceFirstMapped(
        blockNumberPattern,
        (number) => number[0]!.replaceFirst('^', r'\^'),
      ),
    );
  }
  return masker.unmask(lines.join('\n'));
}
