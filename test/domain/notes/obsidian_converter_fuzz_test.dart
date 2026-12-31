import 'dart:convert';
import 'dart:math';

import 'package:big_brain/domain/models/course_summary.dart';
import 'package:big_brain/domain/models/subject.dart';
import 'package:big_brain/domain/models/subject_tree.dart';
import 'package:big_brain/domain/notes/note_import.dart';
import 'package:big_brain/domain/notes/obsidian_converter.dart';
import 'package:big_brain/domain/notes/safe_file_name.dart';
import 'package:big_brain/domain/text/name_key.dart';
import 'package:big_brain/ui/core/markdown/callout_syntax.dart';
import 'package:big_brain/ui/core/markdown/markdown_blocks.dart';
import 'package:big_brain/ui/core/markdown/math_syntax.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:markdown/markdown.dart' as md;

const _documentSeed = 20261228;
const _mutationSeed = 20261229;
const _randomTextSeed = 20261230;
const _planSeed = 20261231;

/// A piece of a note, and what it must become.
typedef _Piece = ({String source, String expected});

_Piece _same(String text) => (source: text, expected: text);

String _failure(int seed, int iteration, Object? input) =>
    'seed=$seed, iteration=$iteration, input=${jsonEncode(input)}';

/// Builds notes whose conversion is known, because each piece is.
class _NoteBuilder {
  _NoteBuilder(this._rng);

  final Random _rng;

  /// What the reader must find, in the order of the note.
  final codes = <String>[];
  final formulas = <String>[];
  final images = <String>[];

  T _one<T>(List<T> choices) => choices[_rng.nextInt(choices.length)];

  String _word() =>
      _one(['mot', 'été', 'e\u0301te\u0301', 'œuvre', '数学', '🔥', 'l’aire']);

  /// Looks like Obsidian marks, but is in a code or a formula.
  String _traps() => [
    for (var i = 0, last = _rng.nextInt(3); i <= last; i++)
      _one(['[[a|b]]', '![[c.png]]', '==d==', '%%e%%', '[^1]', '^f1', 'x']),
  ].join(' ');

  _Piece _code() {
    final text = _traps();
    codes.add(text);
    return _same(_one(['`$text`', '``$text``']));
  }

  _Piece _formula() {
    final text = _one([
      'x_1',
      r'\frac{a}{b}',
      'a==b==c',
      r'\text{[[a]]}',
      r'5\$ + a',
      '%%y%%',
      r'x^{**}',
    ]);
    formulas.add(text);
    return _same(_one(['\$$text\$', '\$\$$text\$\$']));
  }

  _Piece _image() {
    final name = _one(['a.png', 'été 2.JPG', 'e\u0301.webp', 'x (1).svg']);
    images.add(name);
    final folder = _one(['', 'img/', 'Pièces jointes/']);
    final (source, caption) = _one([
      ('![[$folder$name]]', ''),
      ('![[$folder$name|300]]', ''),
      ('![[$folder$name|300x200]]', ''),
      ('![[$folder$name|Un schéma]]', ' (Un schéma)'),
      ('![](<$folder$name>)', ''),
      (
        '![Un schéma](${'$folder$name'.replaceAll(' ', '%20')})',
        ' (Un schéma)',
      ),
      ('![x](${Uri.encodeFull('$folder$name')} "Titre")', ' (x)'),
    ]);
    return (source: source, expected: 'Image non importée : $name$caption');
  }

  /// A few words, links, codes, formulas...
  _Piece _text({bool isInTable = false}) {
    final source = StringBuffer();
    final expected = StringBuffer();
    // Starts and ends with a word: the marks are then in the middle.
    final first = _word();
    source.write(first);
    expected.write(first);
    for (var i = 0, last = _rng.nextInt(6); i < last; i++) {
      final word = _word();
      final piece = switch (_rng.nextInt(14)) {
        // A code with a | cannot be in a table.
        0 || 1 when !isInTable => _code(),
        2 || 3 => _formula(),
        4 => _image(),
        5 => (source: '[[$word]]', expected: word),
        6 => (source: '[[Dossier/$word#Partie]]', expected: '$word > Partie'),
        7 => (source: '[[x#^4a|$word]]', expected: word),
        8 => (source: '![[$word]]', expected: 'Voir la note : $word'),
        9 => (source: '==$word $word==', expected: '**$word $word**'),
        10 => (source: '%%$word [[x]]%%', expected: ''),
        11 => (source: '[$word](Une%20note.md)', expected: word),
        12 => _same('[$word](https://a.fr/b_(c)?d=e%20f)'),
        _ => _same(_one(['a == b', r'\[[a]]', r'\$5', '#tag', '2 ^2', '12 €'])),
      };
      source.write(' ${piece.source} $word');
      expected.write(' ${piece.expected} $word');
    }
    return (
      source: isInTable ? '$source'.replaceAll('|', r'\|') : '$source',
      expected: '$expected',
    );
  }

  _Piece _codeBlock() {
    final sign = _one(['```', '````', '~~~']);
    final lines = [
      for (var i = 0, last = _rng.nextInt(4); i <= last; i++)
        _one([
          _traps(),
          '',
          '# a',
          '> a',
          '> $sign',
          '    a',
          r'$$',
          '---',
          '``',
          '| a |',
        ]),
    ];
    codes.add(lines.join('\n'));
    return _same('$sign${_one(['', 'dart'])}\n${lines.join('\n')}\n$sign');
  }

  _Piece _formulaBlock() {
    final lines = [
      for (var i = 0, last = _rng.nextInt(3); i <= last; i++)
        _one([r'a \\', 'b==c==', r'\text{![[a.png]]}', '+ d', r'\alpha']),
    ];
    formulas.add(lines.join('\n'));
    final expected = '\$\$\n${lines.join('\n')}\n\$\$';
    // The reader needs a formula without blank lines.
    return _rng.nextInt(3) == 0
        ? (source: expected.replaceFirst('\n', '\n\n'), expected: expected)
        : _same(expected);
  }

  _Piece _table() {
    // In a table, Obsidian needs a \ before the | of a link.
    final (:source, :expected) = _text(isInTable: true);
    formulas.add('|x|');
    return (
      source: '| a | b |\n|---|:-:|\n| $source | \$|x|\$ |',
      expected: '| a | b |\n|---|:-:|\n| $expected | \$\\|x\\|\$ |',
    );
  }

  _Piece _callout(int depth) {
    final (type, known, title) = _one([
      ('info', 'info', ''),
      ('TIP', 'tip', ''),
      ('faq', 'question', 'Questions fréquentes'),
      ('théorème', 'important', 'Théorème'),
      ('Ma règle', 'note', 'Ma règle'),
      ('bug|left', 'warning', 'Bug'),
    ]);
    final fold = _one(['', '+', '-']);
    final ownTitle = _rng.nextBool() ? ' Un titre' : '';
    final shown = ownTitle.isEmpty && title.isNotEmpty ? ' $title' : ownTitle;
    final inside = _blocks(1 + _rng.nextInt(3), depth + 1);
    String quoted(String text) => text
        .split('\n')
        .map((line) => line.isEmpty ? '>' : '> $line')
        .join('\n');
    return (
      source: '> [!$type]$fold$ownTitle\n${quoted(inside.source)}',
      expected: '> [!$known]$fold$shown\n${quoted(inside.expected)}',
    );
  }

  _Piece _block(int depth) {
    switch (_rng.nextInt(depth < 3 ? 10 : 8)) {
      case 0 || 1:
        return _codeBlock();
      case 2:
        return _formulaBlock();
      case 3:
        final text = _text();
        return (source: '## ${text.source}', expected: '## ${text.expected}');
      case 4:
        final (:source, :expected) = _text();
        final (source: last, expected: lastExpected) = _text();
        return (
          source: '- $source\n    - $last',
          expected: '- $expected\n    - $lastExpected',
        );
      case 5:
        final text = _text();
        return (source: '${text.source} ^4f2a', expected: text.expected);
      case 6 || 7:
        return _text();
      default:
        return _callout(depth);
    }
  }

  _Piece _blocks(int count, int depth) {
    final blocks = [
      for (var i = 0; i < count; i++)
        depth == 0 && _rng.nextInt(10) == 0 ? _table() : _block(depth),
    ];
    return (
      source: blocks.map((b) => b.source).join('\n\n'),
      expected: blocks.map((b) => b.expected).join('\n\n'),
    );
  }

  _Piece note() {
    final (:source, :expected) = _blocks(1 + _rng.nextInt(6), 0);
    final top = _one([
      '',
      '',
      '---\ntags: [a]\n---\n',
      '---\na:\n  - b\n---\n',
    ]);
    var note = '$top$source';
    if (_rng.nextInt(4) == 0) note = note.replaceAll('\n', '\r\n');
    if (_rng.nextInt(4) == 0) note = '\uFEFF$note';
    return (source: note, expected: '# Nom\n\n$expected');
  }
}

/// What the reader of the app shows, the callouts included.
class _Shown {
  _Shown(String text) {
    _read(text);
  }

  final codes = <String>[];
  final formulas = <String>[];
  final text = StringBuffer();

  void _read(String markdown) {
    final document = md.Document(
      blockSyntaxes: appBlockSyntaxes,
      inlineSyntaxes: [MathInlineSyntax()],
      extensionSet: md.ExtensionSet.gitHubFlavored,
      encodeHtml: false,
    );
    _visit(document.parseLines(const LineSplitter().convert(markdown)));
  }

  void _visit(List<md.Node> nodes) {
    for (final node in nodes) {
      if (node is! md.Element) {
        text.write('${node.textContent} ');
      } else if (node.tag == 'code') {
        codes.add(node.textContent.trimRight());
      } else if (node.tag == mathTag) {
        formulas.add(node.textContent);
      } else if (node.tag == calloutTag) {
        _read(node.attributes[calloutBodyAttribute]!);
      } else {
        _visit(node.children ?? const []);
      }
    }
  }
}

String _mutate(Random rng, String text) {
  const marks = [
    '`', '```', r'$', r'$$', '%%', '[[', ']]', '![', '](', '==', '**', '>',
    '> [!', '> [! ]', '[^1]:', '^[', '|', '\n', '\n\n', '---\n', '\r', '\t',
    '    ', r'\', '%E9', '%20', '\u0301', '\uFDD0', '\uFDD1', '\uD83D',
    '\u0000', '<!--', '# ', //
  ];
  var result = text;
  for (var i = 0, last = rng.nextInt(6); i <= last; i++) {
    final a = rng.nextInt(result.length + 1);
    final b = min(result.length, a + rng.nextInt(30));
    result = switch (rng.nextInt(4)) {
      0 => result.substring(0, a) + result.substring(b),
      1 => result.substring(0, b) + result.substring(a),
      2 => result.substring(0, a),
      _ =>
        result.substring(0, a) +
            marks[rng.nextInt(marks.length)] +
            result.substring(a),
    };
  }
  return result;
}

/// What is true for any text at all.
void _checkAnyText(String text, String fileName, String reason) {
  final ConvertedNote? note;
  final watch = Stopwatch()..start();
  try {
    note = convertObsidianNote(text, fileName: fileName);
  } catch (error) {
    fail('$reason\n  unexpected error (${error.runtimeType}): $error');
  }
  expect(watch.elapsed, lessThan(const Duration(seconds: 5)), reason: reason);
  if (note == null) return;
  expect(note.title.trim(), isNotEmpty, reason: reason);
  expect(note.title, isNot(contains('\n')), reason: reason);
  expect(
    note.content.split('\n').first.trimRight(),
    '# ${note.title}'.trimRight(),
    reason: reason,
  );
  // The marks that hide the codes must all be replaced.
  expect(
    note.content,
    isNot(contains(RegExp('[\uFDD0\uFDD1\r]'))),
    reason: reason,
  );
  expect(
    note.missingImages.where((name) => name.contains(RegExp('[\uFDD0\uFDD1]'))),
    isEmpty,
    reason: reason,
  );
  // The reader accepts it, whole and block by block.
  try {
    _Shown(note.content);
    splitMarkdownBlocks(note.content);
  } catch (error) {
    fail('$reason\n  the reader refuses it (${error.runtimeType}): $error');
  }
}

void main() {
  test('800 built notes: each piece becomes what it must', () {
    final rng = Random(_documentSeed);
    for (var i = 0; i < 800; i++) {
      final builder = _NoteBuilder(rng);
      final (:source, :expected) = builder.note();
      final reason = _failure(_documentSeed, i, source);
      final note = convertObsidianNote(source, fileName: 'Nom.md')!;
      expect(note.content, expected, reason: reason);
      expect(
        note.missingImages,
        unorderedEquals(builder.images),
        reason: reason,
      );

      // The reader finds every code and every formula, and no mark outside.
      final shown = _Shown(note.content);
      expect(
        shown.codes,
        unorderedEquals(builder.codes.map((code) => code.trimRight())),
        reason: reason,
      );
      expect(
        shown.formulas.map((f) => f.replaceAll(r'\|', '|')),
        unorderedEquals(builder.formulas),
        reason: reason,
      );
      expect('${shown.text}', isNot(contains('![[')), reason: reason);
      expect('${shown.text}', isNot(contains('%%')), reason: reason);
    }
  });

  test('1500 damaged notes: no crash, a title, no hidden mark left', () {
    final rng = Random(_mutationSeed);
    const names = [
      'Nom.md', 'NOM.MD', '.md', ' .md', '..md', 'a.md.md', 'e\u0301.md',
      'C#.md', '🔥 ==x==.md', r'5 $ et 6 $.md', //
    ];
    for (var i = 0; i < 1500; i++) {
      final text = _mutate(rng, _NoteBuilder(rng).note().source);
      _checkAnyText(
        text,
        names[rng.nextInt(names.length)],
        _failure(_mutationSeed, i, text),
      );
    }
  });

  test('60 long texts made of a few repeated marks: never slow', () {
    final rng = Random(_randomTextSeed);
    const marks = [
      '`', '``', r'$', r'$$', '%%', '[[', ']]', '![', '[', '](', ')', '==',
      '**', '>', '> [!faq] ', '[^1]: ', '^[', '|', '|---|', '\n', '\n\n', '- ',
      ' ', '    ', 'a', 'mot ', '# ', '---', '```\n', //
    ];
    for (var i = 0; i < 60; i++) {
      final unit = [
        for (var j = 0, last = rng.nextInt(5); j <= last; j++)
          marks[rng.nextInt(marks.length)],
        ' ',
      ].join();
      final reason = _failure(_randomTextSeed, i, unit);
      final watch = Stopwatch()..start();
      convertObsidianNote(unit * (20000 ~/ unit.length), fileName: 'a.md');
      expect(
        watch.elapsed,
        lessThan(const Duration(seconds: 3)),
        reason: reason,
      );
    }
  });

  test('1500 plans: no name twice in a folder, nothing lost', () {
    final rng = Random(_planSeed);
    const names = [
      'A',
      'a',
      'A (2)',
      'a (2)',
      'A (2) (2)',
      '\u00C9t\u00E9',
      'E\u0301te\u0301',
      '..', ' ', 'A ', 'ß', 'İ', '🔥', 'a/b', //
    ];
    String name() =>
        rng.nextInt(12) == 0 ? 'x' * 400 : names[rng.nextInt(names.length)];
    for (var i = 0; i < 1500; i++) {
      final subjects = <Subject>[];
      for (var id = 1, last = rng.nextInt(6); id <= last; id++) {
        subjects.add(
          Subject(
            id: id,
            name: name(),
            parentId: id == 1 || rng.nextBool()
                ? null
                : 1 + rng.nextInt(id - 1),
          ),
        );
      }
      final courses = [
        if (subjects.isNotEmpty)
          for (var id = 1, last = rng.nextInt(6); id <= last; id++)
            CourseSummary(
              id: id,
              subjectId: 1 + rng.nextInt(subjects.length),
              title: name(),
            ),
      ];
      final destination = subjects.isEmpty || rng.nextBool()
          ? null
          : 1 + rng.nextInt(subjects.length);
      final notes = [
        for (var j = 0, last = rng.nextInt(10); j < last; j++)
          ImportedNote(
            folders: [
              if (destination == null) name(),
              for (var k = 0, last = rng.nextInt(3); k < last; k++) name(),
            ],
            title: name(),
            content: '$j',
          ),
      ];
      final reason = _failure(_planSeed, i, [
        for (final s in subjects) [s.id, s.parentId, s.name],
        for (final c in courses) [c.id, c.subjectId, c.title],
        destination,
        for (final note in notes) [...note.folders, note.title],
      ]);
      final tree = SubjectTree(subjects);
      final plan = ImportPlan.of(
        notes,
        destinationId: destination,
        tree: tree,
        courses: courses,
      );

      // Every note is there once, in the folder that has its path.
      expect(
        plan.courses.map((c) => c.note),
        unorderedEquals(notes),
        reason: reason,
      );
      for (final course in plan.courses) {
        final path = <PlannedFolder>[];
        for (
          PlannedFolder? folder = course.folder;
          folder != null && folder.name.isNotEmpty;
          folder = folder.parent
        ) {
          path.insert(0, folder);
        }
        expect(path, hasLength(course.note.folders.length), reason: reason);
        for (var j = 0; j < path.length; j++) {
          final folder = path[j];
          final wanted = nameKey(course.note.folders[j]);
          final matches =
              nameKey(folder.name) == wanted ||
              (folder.id != null &&
                  nameKey(safeFolderName(folder.name)) == wanted);
          expect(matches, isTrue, reason: reason);
        }
        final existing = course.existing;
        if (existing != null) {
          expect(existing.subjectId, course.folder.id, reason: reason);
          expect(
            nameKey(existing.title),
            nameKey(course.title),
            reason: reason,
          );
        } else if (course.folder.id case final id?) {
          expect(
            courses
                .where((c) => c.subjectId == id)
                .map((c) => nameKey(c.title)),
            isNot(contains(nameKey(course.title))),
            reason: reason,
          );
        }
      }
      final titles = {
        for (final c in plan.courses) (c.folder, nameKey(c.title)),
      };
      expect(titles, hasLength(notes.length), reason: reason);

      // A new folder never has the name of another one of the same parent,
      // and comes after its parent.
      final created = <PlannedFolder?>{};
      final newNames = <(PlannedFolder?, String)>{};
      for (final folder in plan.newFolders) {
        final parent = folder.parent;
        expect(
          parent == null || parent.id != null || created.contains(parent),
          isTrue,
          reason: reason,
        );
        created.add(folder);
        expect(
          newNames.add((parent, nameKey(folder.name))),
          isTrue,
          reason: reason,
        );
        if (parent == null || parent.id != null) {
          expect(
            tree.childrenOf(parent?.id).map((s) => nameKey(s.name)),
            isNot(contains(nameKey(folder.name))),
            reason: reason,
          );
        }
      }
    }
  });
}
