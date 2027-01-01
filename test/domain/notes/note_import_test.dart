import 'package:big_brain/domain/models/course_summary.dart';
import 'package:big_brain/domain/models/document_kind.dart';
import 'package:big_brain/domain/models/subject.dart';
import 'package:big_brain/domain/models/subject_tree.dart';
import 'package:big_brain/domain/notes/note_import.dart';
import 'package:flutter_test/flutter_test.dart';

/// "Folder/Title", or "Folder/Title < key".
ImportedNote note(String path) {
  final [name, ...key] = path.split(' < ');
  final parts = name.split('/');
  final title = parts.removeLast();
  return ImportedNote(
    folders: parts,
    title: title,
    content: '# $title',
    courseKey: key.firstOrNull,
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

  test('copyWith changes the folders, and keeps all the rest', () {
    const note = ImportedNote(
      folders: ['Analyse'],
      title: 'Suites',
      content: '# Suites',
      missingImages: ['a.png'],
      courseKey: '1-2',
      kind: DocumentKind.exam,
    );
    List<Object?> rest(ImportedNote note) => [
      note.title,
      note.content,
      note.missingImages,
      note.courseKey,
      note.kind,
    ];
    final copy = note.copyWith(folders: ['S1', 'Analyse']);
    expect(copy.folders, ['S1', 'Analyse']);
    expect(rest(copy), rest(note));
    expect(note.copyWith().folders, ['Analyse']);
  });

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

  group('a folder whose name was adapted by an export', () {
    ImportPlan into(List<String> names, String note) => ImportPlan.of(
      [
        ImportedNote(folders: [note], title: 'A', content: '# A'),
      ],
      destinationId: null,
      tree: SubjectTree([
        for (final (index, name) in names.indexed)
          Subject(id: index + 1, name: name),
      ]),
      courses: const [],
    );

    test('is found again', () {
      final folder = into([
        'Maths / Info',
        'Autre',
      ], 'maths - info').mergedFolders.single;
      expect((folder.id, folder.name), (1, 'Maths / Info'));
    });

    test('a folder that really has this name comes first', () {
      final result = into(['Maths / Info', 'Maths - Info'], 'Maths - Info');
      expect(result.mergedFolders.single.id, 2);
    });

    test('in doubt, a folder is added', () {
      final result = into(['Maths / Info', 'Maths : Info'], 'Maths - Info');
      expect(result.newFolders.single.name, 'Maths - Info');
      // The number depends on the other folders: it proves nothing.
      expect(
        into(['Maths / Info'], 'Maths - Info (2)').newFolders,
        hasLength(1),
      );
    });
  });

  group('several courses of the same title', () {
    CourseSummary course(int id, String title) => CourseSummary(
      id: id,
      subjectId: 2,
      title: title,
      createdAt: DateTime.fromMillisecondsSinceEpoch(id * 1000, isUtc: true),
    );
    final courses = [
      course(12, 'X (2)'),
      course(11, 'X'),
      course(10, 'X'),
      course(5, 'suites'),
      course(20, 'Suites'),
    ];

    List<(String, int?)> planned(
      List<String> notes, {
      List<CourseSummary>? among,
    }) => [
      for (final course in plan(
        notes,
        to: 2,
        courses: among ?? courses,
      ).courses)
        (course.title, course.existing?.id),
    ];

    test('the key of the note says which one it is', () {
      expect(planned(['X < 10-10000', 'X < 11-11000', 'X (2)']), [
        ('X', 10),
        ('X', 11),
        ('X (2)', 12),
      ]);
      expect(planned(['X < 11-11000']), [('X', 11)]);
    });

    test('capitals tell them apart', () {
      expect(planned(['Suites', 'suites']), [('Suites', 20), ('suites', 5)]);
      expect(planned(['suites']), [('suites', 5)]);
    });

    test('in doubt, no course is replaced', () {
      expect(planned(['X', 'X', 'SUITES']), [
        ('X (3)', null),
        ('X (4)', null),
        ('SUITES (2)', null),
      ]);
    });

    test('the key of a deleted course, even with one course left', () {
      expect(
        planned(['X < 9-9000', 'X < 11-11000'], among: [course(11, 'X')]),
        [('X (2)', null), ('X', 11)],
      );
      expect(planned(['X < 9-9000'], among: [course(11, 'X')]), [
        ('X (2)', null),
      ]);
    });

    test('the key of another phone, with the same id', () {
      expect(planned(['X < 10-777']), [('X (3)', null)]);
    });

    test('a note copied in Obsidian, with its key', () {
      expect(planned(['X < 10-10000', 'X < 10-10000']), [
        ('X (3)', null),
        ('X (4)', null),
      ]);
    });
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
