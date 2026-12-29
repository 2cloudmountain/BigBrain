import 'package:big_brain/domain/models/course_summary.dart';
import 'package:big_brain/domain/models/subject.dart';
import 'package:big_brain/domain/models/subject_tree.dart';
import 'package:big_brain/domain/notes/note_import.dart';
import 'package:flutter_test/flutter_test.dart';

/// "Folder/Title", or "Folder/Title < File.md".
ImportedNote note(String path) {
  final [name, ...file] = path.split(' < ');
  final parts = name.split('/');
  final title = parts.removeLast();
  return ImportedNote(
    folders: parts,
    title: title,
    content: '# $title',
    fileName: file.firstOrNull,
  );
}

void main() {
  final tree = SubjectTree(const [
    Subject(id: 1, name: 'Semestre 1'),
    Subject(id: 2, name: 'Analyse', parentId: 1),
    Subject(id: 3, name: 'Analyse'),
  ]);

  ImportPlan plan(
    List<String> notes, {
    int? to,
    List<CourseSummary> courses = const [],
  }) => ImportPlan.of(
    notes.map(note).toList(),
    destinationId: to,
    tree: tree,
    courses: courses,
  );

  test('folders of the same name are merged, capitals ignored', () {
    final result = plan([
      'SEMESTRE 1/analyse/Suites',
      'Semestre 1/Algèbre/Groupes',
      'semestre 1/ALGÈBRE/Anneaux',
    ]);
    expect(result.mergedFolders.map((f) => (f.id, f.label)), [
      (1, 'Semestre 1'),
      (2, 'Semestre 1 / Analyse'),
    ]);
    expect(result.newFolders.map((f) => f.label), ['Semestre 1 / Algèbre']);
    expect(result.courses.map((c) => c.folder.label), [
      'Semestre 1 / Analyse',
      'Semestre 1 / Algèbre',
      'Semestre 1 / Algèbre',
    ]);
  });

  test('inside a destination, only its own folders are merged', () {
    final result = plan(['Analyse/A', 'Semestre 1/B', 'C'], to: 1);
    expect(result.mergedFolders.map((f) => f.id), [2]);
    expect(result.newFolders.map((f) => f.label), ['Semestre 1']);
    expect(result.courses.last.folder.id, 1);
  });

  test('a course cannot be at the root, nor in a deleted folder', () {
    expect(() => plan(['A']), throwsArgumentError);
    expect(() => plan(['A'], to: 9), throwsA(isA<DestinationGoneException>()));
  });

  test('conflicts: same folder, same title', () {
    final result = plan(
      ['SUITES', 'Limites'],
      to: 2,
      courses: const [
        CourseSummary(id: 8, subjectId: 2, title: 'Suites'),
        CourseSummary(id: 6, subjectId: 3, title: 'Limites'),
      ],
    );
    expect(result.conflicts.single.existing!.id, 8);
  });

  group('several courses of the same title', () {
    const courses = [
      CourseSummary(id: 12, subjectId: 2, title: 'X (2)'),
      CourseSummary(id: 11, subjectId: 2, title: 'X'),
      CourseSummary(id: 10, subjectId: 2, title: 'X'),
      CourseSummary(id: 5, subjectId: 2, title: 'suites'),
      CourseSummary(id: 20, subjectId: 2, title: 'Suites'),
    ];

    List<(String, int?)> planned(List<String> notes) => [
      for (final course in plan(notes, to: 2, courses: courses).courses)
        (course.title, course.existing?.id),
    ];

    test('the name of the file says which one it is', () {
      expect(planned(['X < X.md', 'X < X (3).md', 'X (2) < X (2).md']), [
        ('X', 10),
        ('X', 11),
        ('X (2)', 12),
      ]);
      expect(planned(['X < X (3).md']), [('X', 11)]);
    });

    test('capitals tell them apart', () {
      expect(planned(['Suites', 'suites']), [('Suites', 20), ('suites', 5)]);
      expect(planned(['suites < autre.md']), [('suites', 5)]);
    });

    test('in doubt, no course is replaced', () {
      expect(planned(['X', 'X < X perso.md', 'SUITES']), [
        ('X (3)', null),
        ('X (4)', null),
        ('SUITES (2)', null),
      ]);
    });
  });

  test('two notes with the same title get different ones, always the same', () {
    final result = plan(['A', 'a', 'A (2)'], to: 2);
    expect(result.courses.map((c) => c.title), ['A', 'a (3)', 'A (2)']);
  });
}
