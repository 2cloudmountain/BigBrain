import 'dart:convert';

/// Turns the name of a folder of the app into the name of a real folder, that
/// Android, Windows, macOS and Obsidian accept.
String safeFolderName(String name) => _safeName(name, fallback: 'Dossier');

/// Same as [safeFolderName], for the .md file of a course. The full title stays
/// in the note.
String safeNoteName(String title) => _safeName(
  // Obsidian cannot make a link to a file that has these signs in its name.
  title.replaceAll(RegExp(r'[#^\[\]]'), ' '),
  fallback: 'Cours sans titre',
);

/// The limit is 255 bytes on most phones, and Windows limits the whole path.
/// Room is left for " (2)" and ".md".
const _maxLetters = 100;
const _maxBytes = 200;

String _safeName(String name, {required String fallback}) {
  var safe = name
      // A lone half of a character (emoji...) cannot be written in UTF-8.
      .replaceAll(_brokenCharacter, '')
      // "$\mathbb{Z}$": without its signs, a formula can still be read.
      .replaceAllMapped(
        RegExp(r'\$([^$]*)\$'),
        (formula) => formula[1]!.replaceAll(RegExp(r'[\\{}]'), ''),
      )
      .replaceAll(RegExp(r'\s+'), ' ')
      .replaceAll(_invisible, '')
      .replaceAll(RegExp(r'[/\\:|]'), '-')
      .replaceAll('"', "'")
      .replaceAll(RegExp('[*?<>]'), '')
      .replaceAll(RegExp(' +'), ' ');
  // Windows keeps some names for itself, even followed by ".something".
  safe = _trim(safe).replaceFirstMapped(_reserved, (match) => '${match[0]}_');
  safe = _trim(_shorten(safe));
  return safe.isEmpty ? fallback : safe;
}

final _brokenCharacter = RegExp(
  '[\uD800-\uDBFF](?![\uDC00-\uDFFF])|(?<![\uD800-\uDBFF])[\uDC00-\uDFFF]',
);

/// Control characters, and those that change the direction of the text: they
/// could hide the real name.
final _invisible = RegExp(
  '[\u0000-\u001F\u007F-\u009F\u00AD\u061C\u200B\u200E\u200F\u202A-\u202E'
  '\u2060-\u206F\uFEFF\uFFF0-\uFFFF]',
);

final _reserved = RegExp(
  r'^(?:con|prn|aux|nul|com[0-9¹²³]|lpt[0-9¹²³])(?= *(?:\.|$))',
  caseSensitive: false,
);

/// Without the spaces around, the dots at the start (a hidden file) and those
/// at the end (Windows removes them). So never "." nor "..".
String _trim(String name) =>
    name.replaceFirst(RegExp(r'^[\s.]+'), '').replaceFirst(_end, '');

final _end = RegExp(r'[\s.]+$');

String _shorten(String name) {
  final short = StringBuffer();
  var letters = 0;
  var bytes = 0;
  // runes: a character is never cut in two.
  for (final rune in name.runes) {
    final letter = String.fromCharCode(rune);
    bytes += utf8.encode(letter).length;
    if (++letters > _maxLetters || bytes > _maxBytes) break;
    short.write(letter);
  }
  return short.toString();
}
