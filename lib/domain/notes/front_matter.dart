import '../models/document_kind.dart';

/// Separates the properties that Obsidian writes at the top of a note (YAML,
/// between two lines "---") from its text. [title] is the property "title",
/// [courseKey] the one of [courseKeyLine] and [kind] the one of [kindLine]; null
/// if there is none.
///
/// Two "---" can also be lines drawn around a text: this one is kept, unless
/// it looks like properties.
({String? title, String? courseKey, DocumentKind? kind, String body})
splitFrontMatter(String note) {
  final lines = note.split('\n');
  final noProperties = (title: null, courseKey: null, kind: null, body: note);
  if (lines.first.trimRight() != '---') return noProperties;
  final end = lines.indexWhere(
    (line) => line.trimRight() == '---' || line.trimRight() == '...',
    1,
  );
  if (end == -1) return noProperties;
  final properties = lines.sublist(1, end);
  if (!properties.every(_property.hasMatch)) return noProperties;
  return (
    title: _titleIn(properties),
    courseKey: properties
        .map((line) => _courseKey.firstMatch(line)?[1])
        .nonNulls
        .firstOrNull,
    kind: properties
        .map(
          (line) => DocumentKind.values.asNameMap()[_kind.firstMatch(line)?[1]],
        )
        .nonNulls
        .firstOrNull,
    body: lines.sublist(end + 1).join('\n'),
  );
}

/// The property that says which course a note comes from. Only written when
/// its title is not enough: see ExportedNote.
String courseKeyLine(String key) => 'bigbrain-course: "$key"';

final _courseKey = RegExp(r'''^bigbrain-course:\s*["']?(\d+-\d+)["']?\s*$''');

/// The property that says that a note is an exam or an exercise sheet. Not
/// written for a course.
String kindLine(DocumentKind kind) => 'bigbrain-kind: ${kind.name}';

final _kind = RegExp(r'''^bigbrain-kind:\s*["']?(\w+)["']?\s*$''');

/// A line of YAML: empty, a comment, "key: value", the element of a list, or
/// the rest of the value above (indented). A key can contain a ":" too.
final _property = RegExp(r'^(?:\s*$|\s*#|[^\s:#-].*?:(?:\s|$)|\s*-\s|\s+\S)');

final _title = RegExp(r'^title\s*:\s*(.*)$', caseSensitive: false);

String? _titleIn(List<String> properties) {
  for (final (index, line) in properties.indexed) {
    var value = _title.firstMatch(line)?[1]?.trim();
    if (value == null) continue;
    if (RegExp(r'^[|>][+-]?$').hasMatch(value)) {
      // The value is on the next lines, indented.
      value = properties
          .skip(index + 1)
          .takeWhile((line) => line.startsWith(RegExp(r'\s')))
          .map((line) => line.trim())
          .join(' ')
          .replaceAll(RegExp(r'\s+'), ' ');
    } else if (value.startsWith('"')) {
      value = RegExp(r'^"((?:\\.|[^"\\])*)"').firstMatch(value)?[1] ?? value;
      value = value.replaceAllMapped(RegExp(r'\\(["\\/])'), (m) => m[1]!);
    } else if (value.startsWith("'")) {
      value = RegExp("^'((?:''|[^'])*)'").firstMatch(value)?[1] ?? value;
      value = value.replaceAll("''", "'");
    } else {
      // A comment, after a space.
      value = value
          .replaceFirst(RegExp(r'(?:^|\s+)#.*$'), '')
          .replaceAll(RegExp(r'\s+'), ' ');
    }
    final title = value.trim();
    return title.isEmpty || title == 'null' || title == '~' ? null : title;
  }
  return null;
}
