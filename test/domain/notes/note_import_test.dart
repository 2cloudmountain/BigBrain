import 'package:big_brain/domain/models/course_summary.dart';
import 'package:big_brain/domain/models/subject.dart';
import 'package:big_brain/domain/models/subject_tree.dart';
import 'package:big_brain/domain/notes/note_import.dart';
import 'package:flutter_test/flutter_test.dart';

ImportedNote note(String path) {
  final parts = path.split('/');
  final title = parts.removeLast();
  return ImportedNote(folders: parts, title: title, content: '# $title');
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

  test('conflicts: same folder, same title, the oldest course', () {
    final result = plan(
      ['SUITES', 'Limites'],
      to: 2,
      courses: const [
        CourseSummary(id: 8, subjectId: 2, title: 'Suites'),
        CourseSummary(id: 7, subjectId: 2, title: 'suites'),
        CourseSummary(id: 6, subjectId: 3, title: 'Limites'),
      ],
    );
    expect(result.conflicts.single.existing!.id, 7);
  });

  test('two notes with the same title get different ones, always the same', () {
    final result = plan(['A', 'a', 'A (2)'], to: 2);
    expect(result.courses.map((c) => c.title), ['A', 'a (3)', 'A (2)']);
  });

  group('accents stored in two characters, as in the names of a Mac', () {
    // "Algèbre" typed on the phone, and in an archive made on a Mac.
    const typed = 'Alg\u00E8bre';
    const fromMac = 'Alge\u0300bre';

    ImportPlan planIn(List<Subject> subjects, List<String> notes) =>
        ImportPlan.of(
          notes.map(note).toList(),
          destinationId: null,
          tree: SubjectTree(subjects),
          courses: const [
            CourseSummary(id: 5, subjectId: 1, title: 'Th\u00E9or\u00E8me'),
          ],
        );

    test('the folder and the course of the app are found', () {
      final result = planIn(
        const [Subject(id: 1, name: typed)],
        ['$fromMac/The\u0301ore\u0300me'],
      );
      expect(result.newFolders, isEmpty);
      expect(result.mergedFolders.map((f) => f.id), [1]);
      expect(result.conflicts.single.existing!.id, 5);
    });

    test('two notes of the same title get different ones', () {
      final result = planIn(const [], ['x/$typed', 'x/$fromMac']);
      expect(result.courses.map((c) => c.title), [typed, '$fromMac (2)']);
    });

    test('of two folders that look the same, the exact name wins', () {
      const both = [Subject(id: 1, name: fromMac), Subject(id: 2, name: typed)];
      expect(planIn(both, ['$typed/A']).folders.single.id, 2);
      expect(planIn(both, ['$fromMac/A']).folders.single.id, 1);
    });
  });
}
