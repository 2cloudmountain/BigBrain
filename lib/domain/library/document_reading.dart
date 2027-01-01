import 'dart:math';

import '../text/search_words.dart';
import 'document_sections.dart';
import 'library_search.dart';

/// The longest text given at once, in characters: about 7,000 tokens.
///
/// Most documents are shorter (median of a real library: 12,800), so they are
/// read in one go. A long correction would cost several times that at each
/// reading, for one useful exercise.
const maxReadingLength = 20000;

const _maxPlanLength = 6000;

/// What the AI receives when it opens a document.
class DocumentReading {
  const DocumentReading(this.text, {this.hasContent = false});

  final String text;

  /// False for a plan or an error: nothing of the document was really read.
  final bool hasContent;
}

/// Thrown with a message for the AI when what it asks for does not exist.
class ReadingException implements Exception {
  const ReadingException(this.message);

  final String message;
}

/// The whole [document], or one [section] with everything it contains.
///
/// Longer than [maxReadingLength], the plan is given instead, so that the AI
/// asks for a section. A long text without sections is cut in parts: [part] is
/// the number of the one to read, from 1.
DocumentReading readDocument(
  LibraryDocument document, {
  String? section,
  int? part,
}) {
  final lines = document.content.split('\n');
  final sections = sectionsOf(lines);
  final chosen = section == null ? null : _find(sections, section, document);
  final text = chosen == null
      ? document.content
      : lines.getRange(chosen.start, chosen.end).join('\n');

  // What can be asked for to read less.
  final inside = [
    for (final s in sections)
      if (s.level > 0 &&
          (chosen == null
              ? s.start > 0 || s.end < lines.length
              : s.start > chosen.start && s.end <= chosen.end))
        s,
  ];
  if (text.length > maxReadingLength && part == null && inside.length > 1) {
    return DocumentReading(_plan(document, chosen, inside, lines, text.length));
  }

  final parts = _split(text);
  final number = part ?? 1;
  if (number < 1 || number > parts.length) {
    throw ReadingException(
      'Partie $number introuvable : ce texte a ${parts.length} partie(s).',
    );
  }
  final attributes = [
    'id="${document.id}"',
    'titre="${_attribute(document.title)}"',
    'type="${kindLabel(document.kind)}"',
    'dossier="${_attribute(document.folder)}"',
    if (chosen != null) 'section="${_attribute(chosen.path)}"',
    if (parts.length > 1) 'partie="$number sur ${parts.length}"',
  ].join(' ');
  return DocumentReading(
    '<document $attributes>\n${asData(parts[number - 1].trim())}\n</document>',
    hasContent: true,
  );
}

DocumentSection _find(
  List<DocumentSection> sections,
  String wanted,
  LibraryDocument document,
) {
  String key(String text) => searchWords(text).join(' ');
  final wantedKey = key(wanted);
  final named = sections.where((s) => s.level > 0);
  if (wantedKey.isNotEmpty) {
    for (final test in <bool Function(DocumentSection)>[
      (s) => key(s.path) == wantedKey,
      (s) => key(s.title) == wantedKey,
      (s) => ' ${key(s.path)} '.contains(' $wantedKey '),
    ]) {
      final found = named.where(test).toList();
      // A section and those inside it: the largest one has it all.
      found.removeWhere(
        (s) => found.any((o) => o.start < s.start && s.end <= o.end),
      );
      if (found.length == 1) return found.single;
      if (found.length > 1) {
        throw ReadingException(
          'Plusieurs sections correspondent. Redemande avec l’un de ces '
          'titres complets :\n${_list(found.map((s) => s.path))}',
        );
      }
    }
  }
  if (named.isEmpty) {
    throw const ReadingException(
      'Ce document n’a pas de sections : lis-le sans « section ».',
    );
  }
  throw ReadingException(
    'Section introuvable dans « ${asData(document.title)} ». Ses sections :\n'
    '${_list(named.where((s) => s.level <= 3).map((s) => s.path))}',
  );
}

String _list(Iterable<String> titles) {
  final text = StringBuffer();
  for (final title in titles) {
    if (text.length + title.length > _maxPlanLength) {
      text.writeln('- …');
      break;
    }
    text.writeln('- ${asData(title)}');
  }
  return '$text'.trimRight();
}

String _plan(
  LibraryDocument document,
  DocumentSection? chosen,
  List<DocumentSection> inside,
  List<String> lines,
  int length,
) {
  int lengthOf(DocumentSection s) =>
      lines.getRange(s.start, s.end).fold(0, (sum, l) => sum + l.length + 1);
  String planTo(int level) => [
    for (final s in inside)
      if (s.level <= level)
        '${'  ' * max(0, s.level - 2)}- ${asData(s.title)} '
            '(${lengthOf(s)} caractères)',
  ].join('\n');
  // As deep as possible, without being too long itself. Not above the largest
  // sections: nothing would be left.
  final largest = inside.fold(6, (level, s) => min(level, s.level));
  var plan = '';
  for (var level = 6; level >= largest; level--) {
    plan = planTo(level);
    if (plan.length <= _maxPlanLength) break;
  }
  if (plan.length > _maxPlanLength) {
    plan = '${plan.substring(0, safeCut(plan, _maxPlanLength))}\n…';
  }
  final parts = (length / maxReadingLength).ceil();
  return '« ${asData(document.title)} » (id ${document.id})'
      '${chosen == null ? '' : ', section « ${asData(chosen.path)} »,'} est '
      'long ($length caractères). Rien n’a été lu : redemande avec le titre de '
      'la section utile ou, à défaut, avec « part » (1 à $parts environ).\n'
      '<plan>\n$plan\n</plan>';
}

/// Cuts [text] between two lines.
List<String> _split(String text) {
  if (text.length <= maxReadingLength) return [text];
  final parts = <String>[];
  final part = StringBuffer();
  void endPart() {
    if (part.isEmpty) return;
    parts.add('$part');
    part.clear();
  }

  for (var line in text.split('\n')) {
    if (part.length + line.length > maxReadingLength) endPart();
    while (line.length > maxReadingLength) {
      final cut = safeCut(line, maxReadingLength);
      parts.add(line.substring(0, cut));
      line = line.substring(cut);
    }
    part.writeln(line);
  }
  endPart();
  return parts;
}

/// A text of the library, unable to close the tag that contains it or to pass
/// for a word from the app.
String asData(String text) => text.replaceAll(_reservedTag, '&lt;');

final _reservedTag = RegExp(
  r'<(?=\s*/?\s*(?:document|plan|resultats|note_app|fiche_jointe|'
  r'reponse_partielle|resume|question|reponse)\b)',
  caseSensitive: false,
);

String _attribute(String text) => asData(text).replaceAll('"', '”');
