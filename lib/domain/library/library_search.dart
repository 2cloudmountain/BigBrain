import 'dart:math';

import '../models/document_kind.dart';
import '../text/search_words.dart';
import 'document_sections.dart';

/// A course, an exam or an exercise sheet, with its place in the folders.
class LibraryDocument {
  const LibraryDocument({
    required this.id,
    required this.title,
    required this.kind,
    required this.folder,
    required this.content,
  });

  final int id;
  final String title;
  final DocumentKind kind;

  /// Its path, e.g. "Semestre 1 / Analyse".
  final String folder;

  /// Markdown.
  final String content;
}

/// For the AI.
String kindLabel(DocumentKind kind) => switch (kind) {
  DocumentKind.course => 'cours',
  DocumentKind.exam => 'annale',
  DocumentKind.exercises => 'TD',
};

/// [index], or just before if it would cut an emoji in two halves: they are
/// not valid text.
int safeCut(String text, int index) =>
    index > 0 &&
        index < text.length &&
        text.codeUnitAt(index) & 0xFC00 == 0xDC00
    ? index - 1
    : index;

class LibraryQuery {
  const LibraryQuery(this.words, {this.kind, this.folder});

  /// As typed.
  final String words;
  final DocumentKind? kind;

  /// Part of the path of a folder. What it contains is searched too.
  final String? folder;
}

/// One document found, with its best passages.
class LibraryMatch {
  const LibraryMatch({required this.document, required this.passages});

  final LibraryDocument document;
  final List<({String section, String excerpt})> passages;
}

/// The best [matches], best first, among [total] documents that have at least
/// one of the words. [searched]: how many documents passed the filters.
typedef LibraryResults = ({
  List<LibraryMatch> matches,
  int total,
  int searched,
});

/// Enough to choose what to read. All together, about 2,000 tokens at most.
const maxMatches = 8;
const _maxPassages = 2;
const _maxExcerptLength = 240;

/// Searches words in the titles, the folders, the headings and the text of
/// [documents], whatever their case and their accents.
///
/// A document that has all the words comes before one that repeats a single
/// word. A rare word counts more than a common one, and a title more than a
/// heading, which counts more than the text.
LibraryResults searchLibrary(
  List<LibraryDocument> documents,
  LibraryQuery query,
) {
  final folder = _key(query.folder ?? '');
  final searched = [
    for (final document in documents)
      if ((query.kind == null || document.kind == query.kind) &&
          _key(document.folder).contains(folder))
        document,
  ];
  final wanted = _wantedWords(query.words);
  if (wanted.isEmpty) {
    return (matches: const [], total: 0, searched: searched.length);
  }

  final found = [for (final document in searched) ?_Found.of(document, wanted)];
  final weights = [
    for (final index in Iterable<int>.generate(wanted.length))
      log(
        1 + searched.length / max(1, found.where((f) => f.has(index)).length),
      ),
  ];
  final scores = {for (final f in found) f: f.score(weights)};
  // The id: the same question always gives the same answer.
  found.sort((a, b) {
    final order = scores[b]!.compareTo(scores[a]!);
    return order != 0 ? order : a.document.id.compareTo(b.document.id);
  });
  return (
    matches: [
      for (final f in found.take(maxMatches))
        LibraryMatch(document: f.document, passages: f.passages(weights)),
    ],
    total: found.length,
    searched: searched.length,
  );
}

/// Spaces around: "alg" is not "Algèbre", but "Analyse" is in "S1 / Analyse".
String _key(String text) {
  final words = searchWords(text);
  return words.isEmpty ? '' : ' ${words.join(' ')} ';
}

/// A word of the query, with its other forms.
typedef _Wanted = List<String>;

List<_Wanted> _wantedWords(String query) {
  final words = searchWords(query).toSet();
  final useful = words.difference(_emptyWords);
  return [
    for (final word in useful.isEmpty ? words : useful)
      if (word.length > 3 && word.endsWith('aux'))
        // "noyaux" -> "noyau", "normaux" -> "normal".
        [
          word.substring(0, word.length - 1),
          '${word.substring(0, word.length - 2)}l',
        ]
      else if (word.length > 3 && (word.endsWith('s') || word.endsWith('x')))
        [word.substring(0, word.length - 1)]
      else
        [word],
  ];
}

const _emptyWords = {
  'a', 'ai', 'au', 'aux', 'avec', 'c', 'ce', 'ces', 'cette', 'comment', 'd', //
  'dans', 'de', 'des', 'du', 'elle', 'en', 'est', 'et', 'il', 'j', 'je', 'l',
  'la', 'le', 'les', 'leur', 'ma', 'me', 'mes', 'mon', 'ne', 'nous', 'on',
  'ou', 'par', 'pas', 'pour', 'pourquoi', 'qu', 'que', 'quel', 'quelle',
  'quelles', 'quels', 'qui', 'quoi', 's', 'sa', 'se', 'ses', 'son', 'sont',
  'sur', 'un', 'une', 'vos', 'votre', 'y',
};

/// "groupe" finds "groupes". A very short word must be the same: "n" would
/// find half of the text.
bool _matches(String word, _Wanted wanted) => wanted.any(
  (form) => form.length < 3 ? word == form : word.startsWith(form),
);

/// A document that has at least one of the words.
class _Found {
  _Found._(this.document, this._lines, this._title, this._folder);

  final LibraryDocument document;
  final List<String> _lines;

  /// By word of the query: is it in the title, in the path of the folder?
  final List<bool> _title;
  final List<bool> _folder;
  final _sections = <_FoundSection>[];

  static _Found? of(LibraryDocument document, List<_Wanted> wanted) {
    List<bool> isIn(String text) {
      final words = searchWords(text);
      return [for (final w in wanted) words.any((word) => _matches(word, w))];
    }

    final lines = document.content.split('\n');
    final found = _Found._(
      document,
      lines,
      isIn(document.title),
      isIn(document.folder),
    );
    for (final section in sectionsOf(lines)) {
      final result = _FoundSection(section, wanted.length);
      for (var i = section.start; i < section.ownEnd; i++) {
        result.addLine(i, searchWords(lines[i]), wanted);
      }
      if (result.hasWords) found._sections.add(result);
    }
    return Iterable<int>.generate(wanted.length).any(found.has) ? found : null;
  }

  bool has(int word) =>
      _title[word] ||
      _folder[word] ||
      _sections.any((s) => s.inHeading[word] || s.counts[word] > 0);

  double score(List<double> weights) {
    var total = 0.0;
    var present = 0;
    for (final (word, weight) in weights.indexed) {
      if (!has(word)) continue;
      present++;
      final count = _sections.fold(0, (sum, s) => sum + s.counts[word]);
      total +=
          weight *
          ((_title[word] ? 6 : 0) +
              (_folder[word] ? 1 : 0) +
              (_sections.any((s) => s.inHeading[word]) ? 3 : 0) +
              log(1 + count));
    }
    // Words that are together in one section are more likely to be about the
    // same thing.
    final best = _sections.fold(0.0, (m, s) => max(m, s.score(weights)));
    return (total + best) * pow(present / weights.length, 2);
  }

  List<({String section, String excerpt})> passages(List<double> weights) {
    final scores = {for (final s in _sections) s: s.score(weights)};
    final best = [..._sections]
      ..sort((a, b) {
        final order = scores[b]!.compareTo(scores[a]!);
        return order != 0 ? order : a.section.start.compareTo(b.section.start);
      });
    return [
      for (final s in best.take(_maxPassages))
        (section: s.section.path, excerpt: s.excerpt(_lines)),
    ];
  }
}

class _FoundSection {
  _FoundSection(this.section, int words)
    : counts = List.filled(words, 0),
      inHeading = List.filled(words, false);

  final DocumentSection section;

  /// By word of the query, in the text without the heading.
  final List<int> counts;
  final List<bool> inHeading;

  /// The line with the most different words, and what was searched in it.
  int? _bestLine;
  int _bestCount = 0;
  List<_Wanted> _wanted = const [];

  bool get hasWords => inHeading.contains(true) || counts.any((c) => c > 0);

  void addLine(int index, List<String> words, List<_Wanted> wanted) {
    _wanted = wanted;
    final isHeading = section.level > 0 && index == section.start;
    var different = 0;
    for (final (i, w) in wanted.indexed) {
      var count = 0;
      for (final word in words) {
        if (_matches(word, w)) count++;
      }
      if (count == 0) continue;
      different++;
      if (isHeading) {
        inHeading[i] = true;
      } else {
        counts[i] += count;
      }
    }
    if (!isHeading && different > _bestCount) {
      _bestCount = different;
      _bestLine = index;
    }
  }

  double score(List<double> weights) {
    var total = 0.0;
    var present = 0;
    for (final (i, weight) in weights.indexed) {
      if (!inHeading[i] && counts[i] == 0) continue;
      present++;
      total += weight * ((inHeading[i] ? 3 : 0) + log(1 + counts[i]));
    }
    return total * pow(present / weights.length, 2);
  }

  /// The best line, or the first ones if only the heading has the words.
  String excerpt(List<String> lines) {
    final line = _bestLine;
    if (line != null) return _shorten(_clean(lines[line]));
    return _shorten(
      lines
          .getRange(section.start + 1, section.ownEnd)
          .map(_clean)
          .where((text) => text.isNotEmpty)
          .take(3)
          .join(' '),
    );
  }

  static String _clean(String line) => line
      .replaceFirst(_quote, '')
      .replaceAll('**', '')
      .replaceAll(_spaces, ' ')
      .trim();

  /// Keeps the part around the first word found.
  String _shorten(String text) {
    if (text.length <= _maxExcerptLength) return text;
    var start = 0;
    for (final match in _notSpaces.allMatches(text)) {
      final words = searchWords(match[0]!);
      if (words.any((word) => _wanted.any((w) => _matches(word, w)))) {
        start = max(0, match.start - _maxExcerptLength ~/ 3);
        break;
      }
    }
    start = min(start, text.length - _maxExcerptLength);
    // Between two words if possible.
    if (start > 0) {
      final space = text.indexOf(' ', start);
      if (space != -1 && space < start + 60) start = space + 1;
    }
    var end = min(start + _maxExcerptLength, text.length);
    if (end < text.length) {
      final space = text.lastIndexOf(' ', end);
      if (space > start) end = space;
    }
    start = safeCut(text, start);
    end = safeCut(text, end);
    return '${start > 0 ? '… ' : ''}${text.substring(start, end)}'
        '${end < text.length ? ' …' : ''}';
  }
}

final _quote = RegExp(r'^\s*(?:>\s?)+');
final _spaces = RegExp(r'\s+');
final _notSpaces = RegExp(r'\S+');
