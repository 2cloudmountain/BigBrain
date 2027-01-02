import '../text/search_words.dart';

/// A part of a document, from one heading to the next.
class DocumentSection {
  const DocumentSection({
    required this.level,
    required this.title,
    required this.path,
    required this.start,
    required this.ownEnd,
    required this.end,
  });

  /// The number of # of its heading. 0 for what comes before the first one.
  final int level;
  final String title;

  /// Its title after those of the sections that contain it, e.g.
  /// "Noyau > Démonstration", without the title of the document. Two sections
  /// never have the same one, even for a search: see [_distinct].
  final String path;

  /// Lines of the document: from its heading, to its first subsection
  /// ([ownEnd]) or to the end of its last one ([end]), not included.
  final int start;
  final int ownEnd;
  final int end;
}

/// The sections of a document in Markdown, given line by line, in order. The
/// headings inside a code block or a quote are not sections.
List<DocumentSection> sectionsOf(List<String> lines) {
  final headings = <({int level, String title, int line})>[];
  String? fence;
  for (final (index, line) in lines.indexed) {
    final text = line.trim();
    if (!text.startsWith('#') &&
        !text.startsWith('```') &&
        !text.startsWith('~~~')) {
      continue;
    }
    final mark = _fence.firstMatch(text)?[0];
    if (fence != null) {
      if (mark != null && text == mark && mark.startsWith(fence)) fence = null;
      continue;
    }
    if (mark != null) {
      fence = mark;
      continue;
    }
    if (_heading.firstMatch(text) case final heading?) {
      headings.add((
        level: heading[1]!.length,
        title: heading[2]!.replaceAll('**', '').trim(),
        line: index,
      ));
    }
  }

  final sections = <DocumentSection>[];
  final firstLine = headings.firstOrNull?.line ?? lines.length;
  if (lines.take(firstLine).any((line) => line.trim().isNotEmpty)) {
    sections.add(
      DocumentSection(
        level: 0,
        title: '',
        path: '',
        start: 0,
        ownEnd: firstLine,
        end: firstLine,
      ),
    );
  }
  // A single # is the title of the document; several are its chapters.
  final topLevel = headings.where((h) => h.level == 1).length > 1 ? 1 : 2;
  final parents = <({int level, String title, int line})>[];
  final paths = <String>[];
  for (final heading in headings) {
    parents.removeWhere((parent) => parent.level >= heading.level);
    paths.add(
      [
        for (final parent in parents)
          if (parent.level >= topLevel) parent.title,
        heading.title,
      ].join(' > '),
    );
    parents.add(heading);
  }
  final distinctPaths = _distinct(paths);
  for (final (index, heading) in headings.indexed) {
    final next = headings.skip(index + 1);
    sections.add(
      DocumentSection(
        level: heading.level,
        title: heading.title,
        path: distinctPaths[index],
        start: heading.line,
        ownEnd: next.firstOrNull?.line ?? lines.length,
        end:
            next
                .where((other) => other.level <= heading.level)
                .firstOrNull
                ?.line ??
            lines.length,
      ),
    );
  }
  return sections;
}

/// [paths], with a number after those that a search could not tell apart:
/// "Définition (1)", "Définition (2)". A number that would give the path of
/// another section is skipped.
List<String> _distinct(List<String> paths) {
  String key(String path) => searchWords(path).join(' ');
  final counts = <String, int>{};
  for (final path in paths) {
    counts.update(key(path), (count) => count + 1, ifAbsent: () => 1);
  }
  final used = counts.keys.toSet();
  final numbers = <String, int>{};
  String numbered(String path) {
    String result;
    do {
      final number = numbers.update(key(path), (n) => n + 1, ifAbsent: () => 1);
      result = '$path ($number)';
    } while (!used.add(key(result)));
    return result;
  }

  return [
    for (final path in paths) counts[key(path)] == 1 ? path : numbered(path),
  ];
}

final _fence = RegExp(r'^(?:`{3,}|~{3,})');
final _heading = RegExp(r'^(#{1,6})\s+(.+?)\s*#*$');
