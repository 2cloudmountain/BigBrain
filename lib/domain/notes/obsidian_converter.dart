import '../generation/ai_answers.dart';
import '../models/document_kind.dart';
import '../text/name_key.dart';
import 'front_matter.dart';
import 'note_masker.dart';
import 'obsidian_callouts.dart';
import 'obsidian_formulas.dart';

/// A note of Obsidian, ready to become a course.
class ConvertedNote {
  const ConvertedNote({
    required this.title,
    required this.content,
    required this.missingImages,
    this.courseKey,
    this.kind = DocumentKind.course,
  });

  final String title;

  /// Markdown that the reader of the app understands. Its first line is
  /// "# [title]", as in the courses written by the AI.
  final String content;

  /// The names of the images of the note, which are not imported.
  final List<String> missingImages;

  /// The course that this note was exported from, if the note says it.
  final String? courseKey;

  /// What the note says it is. A course if it says nothing.
  final DocumentKind kind;
}

/// Converts the text of an Obsidian note. [fileName] gives the title if the
/// note has none. Returns null if there is nothing to read in the note.
///
/// Only what the reader of the app would show badly is changed. The code and
/// the formulas are kept as they are, except what the reader cannot show: blank
/// lines in $$...$$, | in a formula in a table, and what [adaptFormula]
/// rewrites.
ConvertedNote? convertObsidianNote(String text, {required String fileName}) {
  // Some Windows editors start the file with an invisible character.
  if (text.startsWith('\uFEFF')) text = text.substring(1);
  text = text.replaceAll('\r\n', '\n').replaceAll('\r', '\n');

  final (:title, :courseKey, :kind, :body) = splitFrontMatter(text);
  final masker = NoteMasker();
  final images = <String>[];
  var note = masker.mask(_unindentFootnotes(body));
  if (note.trim().isEmpty) return null;
  note = _convertFootnotes(note);
  note = _convertLinks(note, onImage: (name) => images.add(name));
  note = _convertLines(note, masker);
  note = _convertHighlights(note);
  // Not trim: spaces at the start of the first line can make it a code.
  note = _unmask(
    note,
    masker,
  ).replaceFirst(RegExp(r'^(?:[ \t]*\n)+'), '').trimRight();

  return _withTitle(
    note,
    title: title,
    fileName: fileName,
    images: [for (final image in images) masker.unmask(image)],
    courseKey: courseKey,
    kind: kind ?? DocumentKind.course,
  );
}

/// The \ of "\#".
final _escapeSign = RegExp(r'\\(?=[!-/:-@\[-`{-~])');

/// Finds the title: the one of the properties, else the heading at the top of
/// the note, else the name of the file.
ConvertedNote _withTitle(
  String note, {
  required String? title,
  required String fileName,
  required List<String> images,
  required String? courseKey,
  required DocumentKind kind,
}) {
  // "# Title #" is another way to write "# Title".
  final heading = RegExp(r'^# +(.*?)(?: +#+)? *(?=\n|$)').firstMatch(note);
  final headingTitle = heading == null ? '' : courseTitle('# ${heading[1]}');
  final hasHeading = heading != null && heading[1]!.trim().isNotEmpty;

  final fileTitle = fileName
      .replaceFirst(RegExp(r'\.md$', caseSensitive: false), '')
      .trim();
  final chosen =
      title ??
      (hasHeading ? headingTitle : null) ??
      (fileTitle.isEmpty ? 'Cours sans titre' : fileTitle);

  // The heading is replaced only if it says the same thing: another one is a
  // part of the text.
  final isSame =
      hasHeading &&
      (nameKey(headingTitle) == nameKey(chosen) ||
          // A title with signs: "# C \#".
          nameKey(headingTitle.replaceAll(_escapeSign, '')) == nameKey(chosen));
  return ConvertedNote(
    title: chosen,
    content: isSame ? withTitle(note, chosen) : '# $chosen\n\n$note',
    missingImages: images,
    courseKey: courseKey,
    kind: kind,
  );
}

// ---------------------------------------------------------------------------
// Links and images
// ---------------------------------------------------------------------------

/// "[[target|label]]", with an optional "!" before. In a table, the | is
/// written "\|".
final wikiLinkPattern = RegExp(
  r'(!?)\[\[([^\[\]\n|]*?)(?:\\?\|([^\[\]\n]*))?\]\]',
);

/// "[text](address)", with an optional "!" before. The address can be between
/// < >, contain (one level of) parentheses, and be followed by a "title".
final _link = RegExp('(!?)$_linkText');
final _image = RegExp('(!)$_linkText');

const _linkText =
    r'\[((?:\[[^\[\]\n]*\]|[^\[\]\n])*)\]'
    r'\(\s*(?:<([^<>\n]*)>|((?:\([^()\s]*\)|[^()\s])*))'
    r'''(?:\s+(?:"[^"\n]*"|'[^'\n]*'))?\s*\)''';

final _imageName = RegExp(
  r'\.(?:png|jpe?g|gif|svg|webp|bmp|avif|heic|tiff?)$',
  caseSensitive: false,
);

/// An address that leads outside the notes: "https:", "mailto:"...
final _outside = RegExp(r'^(?!obsidian:|file:|app:)[a-zA-Z][a-zA-Z0-9+.-]*:');

/// The size of an image in Obsidian: "300" or "300x200".
final _imageSize = RegExp(r'^\s*\d+(?:x\d+)?\s*$');

String _convertLinks(String note, {required void Function(String) onImage}) {
  String image(String path, String? caption) {
    final name = _lastPart(path);
    onImage(name);
    // "photo|300": only the size follows the |.
    final text = caption?.split('|').first.trim() ?? '';
    final isUseful =
        text.isNotEmpty && text != name && !_imageSize.hasMatch(text);
    return 'Image non importée : $name${isUseful ? ' ($text)' : ''}';
  }

  note = note.replaceAllMapped(wikiLinkPattern, (match) {
    final target = match[2]!.trim();
    final label = match[3]?.trim() ?? '';
    if (target.isEmpty && label.isEmpty) return match[0]!;
    final path = target.split('#').first.trim();
    if (match[1]!.isEmpty) {
      return label.isEmpty ? _targetText(target) : label;
    }
    if (_imageName.hasMatch(path)) return image(path, label);
    // Obsidian shows here the content of another note or file.
    final isFile = RegExp(r'\.[a-zA-Z0-9]{2,4}$').hasMatch(path);
    return isFile && !path.toLowerCase().endsWith('.md')
        ? 'Fichier non importé : ${_lastPart(path)}'
        : 'Voir la note : ${_targetText(target)}';
  });

  String convert(Match match) {
    final text = match[2]!;
    final address = (match[3] ?? match[4]!).trim();
    if (address.isEmpty || _outside.hasMatch(address)) return match[0]!;
    if (match[1]!.isNotEmpty) return image(_decode(address), text);
    // A link to another note: only its text means something in the app.
    return text.trim().isEmpty ? _targetText(_decode(address)) : text;
  }

  // The images first: one can be the text of a link.
  return note
      .replaceAllMapped(_image, convert)
      .replaceAllMapped(_link, convert);
}

/// "folder/Note#Heading" -> "Note > Heading", as Obsidian shows it.
String _targetText(String target) {
  final parts = target.split('#');
  final note = _lastPart(parts.first)
      .replaceFirst(RegExp(r'\.md$', caseSensitive: false), '');
  final headings = parts
      .skip(1)
      .map((part) => part.trim())
      // "^4f2a" is the number of a block: it means nothing alone.
      .where((part) => part.isNotEmpty && !part.startsWith('^'));
  final text = [if (note.isNotEmpty) note, ...headings].join(' > ');
  return text.isEmpty ? target : text;
}

String _lastPart(String path) => path.trim().split('/').last.trim();

/// Only the codes are read: Uri.decodeComponent refuses an address that also
/// has accents, and Obsidian writes "schéma%201.png".
String _decode(String address) =>
    address.replaceAllMapped(RegExp('(?:%[0-9a-fA-F]{2})+'), (match) {
      try {
        return Uri.decodeComponent(match[0]!);
      } on FormatException {
        // Not UTF-8. The spaces at least can be read.
        return match[0]!.replaceAll('%20', ' ');
      }
    });

// ---------------------------------------------------------------------------
// Footnotes
// ---------------------------------------------------------------------------

/// The first line of a footnote, maybe in a quote or a list. Group 1: the ">";
/// group 2: the spaces.
final _footnoteLine = RegExp(
  r'^((?:[ \t]*>)*)( {0,3})\[\^[^\]\s]+\]:',
  multiLine: true,
);

/// Removes the indent of the next lines of the footnotes: at the start of the
/// line, it would be taken for the one of a code. To do before the code is
/// hidden.
String _unindentFootnotes(String note) {
  if (!_footnoteLine.hasMatch(note)) return note;
  final out = <String>[];
  // What comes before the indent in the lines of the footnote, and a line of
  // it without text. null outside a footnote.
  ({String before, RegExp blank})? footnote;
  for (var start = 0; start <= note.length;) {
    final fenceEnd = NoteMasker.endOfFenceAt(note, start);
    var end = fenceEnd ?? note.indexOf('\n', start);
    if (end == -1) end = note.length;
    // A line, or all those of a code block.
    final lines = note.substring(start, end).split('\n');
    start = end + 1;

    if (footnote != null && !footnote.blank.hasMatch(lines.first)) {
      final before = footnote.before;
      final indent = RegExp('^$before( {2,4}|\\t)').firstMatch(lines.first)?[1];
      if (indent == null) {
        footnote = null;
      } else {
        // The same for a whole code, to keep the spaces that are a part of it.
        final width = indent == '\t' ? 4 : indent.length;
        final margin = RegExp('^($before)(?:\\t| {0,$width})');
        for (var i = 0; i < lines.length; i++) {
          lines[i] = lines[i].replaceFirstMapped(margin, (match) => match[1]!);
        }
      }
    }
    final first = fenceEnd == null && footnote == null
        ? _footnoteLine.matchAsPrefix(lines.first)
        : null;
    if (first != null) {
      final quotes = '(?:[ \\t]*>){${'>'.allMatches(first[1]!).length}}';
      footnote = (
        before: '$quotes {${first[2]!.length}}',
        blank: RegExp('^$quotes[ \\t]*\$'),
      );
    }
    out.addAll(lines);
  }
  return out.join('\n');
}

/// Group 1: what comes before (the ">" of a quote, spaces); group 2: the name.
final _footnoteStart = RegExp(r'^((?:[ \t]*>)*[ \t]*)\[\^([^\]\s]+)\]:[ \t]*');

/// Writes the footnotes as normal text: the reader does not show them well.
String _convertFootnotes(String note) {
  final lines = note.split('\n');
  final names = <String>{};
  for (var i = 0; i < lines.length; i++) {
    final match = _footnoteStart.firstMatch(lines[i]);
    if (match == null) continue;
    names.add(match[2]!);
    lines[i] = '${match[1]}Note ${match[2]} : ${lines[i].substring(match.end)}'
        .trimRight();
  }
  return lines
      .join('\n')
      // "^[text]": a footnote written in the middle of the text.
      .replaceAllMapped(
        RegExp(r' ?\^\[((?:\[\[[^\[\]\n]*\]\]|\[[^\[\]\n]*\]|[^\[\]\n])+)\]'),
        (match) => ' (${match[1]})',
      )
      .replaceAllMapped(
        RegExp(r' ?\[\^([^\]\s]+)\]'),
        (match) => names.contains(match[1]) ? ' (note ${match[1]})' : match[0]!,
      );
}

// ---------------------------------------------------------------------------
// Callouts, quotes and block numbers: line by line
// ---------------------------------------------------------------------------

/// Start of a quoted line. Group 1: what comes before (spaces, or the sign of
/// a list); group 2: the ">".
final quoteStartPattern = RegExp(
  r'^([ \t]*(?:(?:[-*+]|\d{1,9}[.)])[ \t]+)?)((?:>[ \t]*(?=>)|>[ \t]?)+)',
);

/// A line that starts something new, so not the rest of the paragraph above.
final _blockStart = RegExp(
  r'^[ \t]*(?:#{1,6}(?:[ \t]|$)|>|[-*+][ \t]|\d{1,9}[.)][ \t]'
  r'|(?:[-*_][ \t]*){3,}$|\|)',
);

/// "^4f2a" at the end of a line: the number that Obsidian gives to a block. At
/// least one letter: "x ^2" is a text.
final blockNumberPattern = RegExp(
  r'(?:^|(?<![ \t])[ \t]+)\^(?=[a-zA-Z0-9-]*[a-zA-Z])[a-zA-Z0-9-]+[ \t]*$',
);

/// True if [line], where [masker] has hidden the code, goes on with the
/// paragraph above it.
bool continuesParagraph(String line, NoteMasker masker) =>
    line.trim().isNotEmpty &&
    !_blockStart.hasMatch(line) &&
    masker.kindOfLine(line) != MaskKind.codeBlock &&
    masker.kindOfLine(line) != MaskKind.mathBlock;

String _convertLines(String note, NoteMasker masker) {
  final lines = note.split('\n');
  var depth = 0;
  var indent = '';
  // True if the line above is a quoted text, that this one can continue.
  var isQuotedText = false;
  for (var i = 0; i < lines.length; i++) {
    var line = lines[i].replaceFirst(blockNumberPattern, '');
    final quote = quoteStartPattern.firstMatch(line);
    if (quote == null) {
      // Obsidian accepts to forget the ">" in the middle of a paragraph. The
      // reader of the app would end the callout there.
      if (isQuotedText && continuesParagraph(line, masker)) {
        final signs = '$indent${'> ' * depth}';
        line = '$signs${line.trimLeft()}';
        masker.quoteHiddenLines(line, signs);
      } else {
        isQuotedText = false;
        depth = 0;
      }
      lines[i] = line;
      continue;
    }

    final signs = quote[2]!;
    // "- > text": a new element of a list, so a new quote.
    if (quote[1]!.trim().isNotEmpty) depth = 0;
    var content = line.substring(quote.end);
    final newDepth = '>'.allMatches(signs).length;
    // Only the first line of a quote can be the one of a callout.
    if (newDepth > depth) {
      final header = convertCalloutHeader(content);
      if (header != null) {
        content = header;
        line = '${quote[1]}${'> ' * newDepth}$content';
      }
    }
    depth = newDepth;
    // Under "- > text", the next lines have spaces in place of the "-".
    indent = ' ' * quote[1]!.length;
    final kind = masker.kindOfLine(content);
    isQuotedText =
        content.trim().isNotEmpty &&
        kind != MaskKind.codeBlock &&
        kind != MaskKind.mathBlock &&
        !RegExp(r'^[ \t]*(?:#{1,6}[ \t]|\|)').hasMatch(content);
    lines[i] = line;
  }
  return lines.join('\n');
}

// ---------------------------------------------------------------------------
// Highlights
// ---------------------------------------------------------------------------

/// Group 1: the text of "==text==", in one paragraph. More than two "=" are
/// something else. Without a group 1, it is an address, to leave as it is:
/// "https://a.fr/?b==c==".
final highlightPattern = RegExp(
  r'://[^\s)>,]*|(?<!=)==(?![=\s])((?:(?!==)[^\n]|\n(?![ \t>]*(?:\n|$|[-*+#|]|\d+[.)])))+?)'
  r'(?<![\s=])==(?!=)',
);

/// Bold replaces the highlighting, which Markdown does not have.
String _convertHighlights(String note) =>
    note.split(RegExp(r'(?<=\n[ \t>]*\n)')).map((paragraph) {
      final out = StringBuffer();
      var isBold = false;
      var last = 0;
      void copy(String text) {
        if ('**'.allMatches(text).length.isOdd) isBold = !isBold;
        out.write(text);
      }

      for (final match in highlightPattern.allMatches(paragraph)) {
        final text = match[1];
        if (text == null) continue;
        copy(paragraph.substring(last, match.start));
        last = match.end;
        final hasBold = '**'.allMatches(text).length;
        if (isBold || hasBold.isOdd) {
          // Already in a bold text, or crossing one: ** would close it.
          copy(text);
        } else {
          out.write('**${text.replaceAll('**', '')}**');
        }
      }
      copy(paragraph.substring(last));
      return out.toString();
    }).join();

// ---------------------------------------------------------------------------
// End
// ---------------------------------------------------------------------------

/// The line under the titles of a table: "|---|:--:|".
final _tableRule = RegExp(
  r'^[ \t>]*(?=[^\n]*\|)\|?[ \t]*:?-+:?[ \t]*(?:\|[ \t]*:?-+:?[ \t]*)*\|?[ \t]*$',
);

/// What ends a table without a blank line, as in the reader: a heading, an
/// element of a list or a rule. Only the number 1 starts a list there.
final _endsTable = RegExp(
  r'^[ \t]*(?:#{1,6}(?:[ \t]|$)|(?:[-*+]|1[.)])[ \t]+\S|(?:[-*_][ \t]*){3,}$)',
);

/// Ends a table, or is its last row: the next element of a list around it, or
/// an HTML tag. Without a | to cut it into cells, both are shown the same way.
final _mayEndTable = RegExp(r'^[ \t]*(?:\d{1,9}[.)][ \t]|<[a-zA-Z/!?])[^|]*$');

/// True if [line], where [masker] has hidden the code, is under the last row of
/// a table whose lines start with [depth] ">".
bool _isUnderTable(String line, int depth, NoteMasker masker) {
  final quote = quoteStartPattern.firstMatch(line);
  if (_quoteDepth(quote) != depth) return true;
  final content = line.substring(quote?.end ?? 0);
  final kind = masker.kindOfLine(
    NoteMasker.mark.matchAsPrefix(content.trimLeft())?[0] ?? '',
  );
  return _endsTable.hasMatch(line) ||
      _endsTable.hasMatch(content) ||
      _mayEndTable.hasMatch(content) ||
      kind == MaskKind.codeBlock ||
      kind == MaskKind.mathBlock;
}

int _quoteDepth(Match? quote) =>
    quote == null ? 0 : '>'.allMatches(quote[2]!).length;

/// Puts the code and the formulas back, those of the tables in their own way.
String _unmask(String note, NoteMasker masker) {
  final lines = note.split('\n');
  var isInTable = false;
  // The line under the titles, and the number of ">" before them.
  var rule = 0;
  var depth = 0;
  for (var i = 0; i < lines.length; i++) {
    final line = lines[i];
    if (line.replaceAll(RegExp(r'[ \t>]'), '').isEmpty ||
        isInTable && i > rule && _isUnderTable(line, depth, masker)) {
      isInTable = false;
    }
    if (!isInTable && i + 1 < lines.length && line.contains('|')) {
      isInTable = _tableRule.hasMatch(lines[i + 1]);
      rule = i + 1;
      depth = _quoteDepth(quoteStartPattern.firstMatch(line));
    }
    lines[i] = isInTable ? masker.unmaskInTable(line) : masker.unmask(line);
  }
  return lines.join('\n');
}
