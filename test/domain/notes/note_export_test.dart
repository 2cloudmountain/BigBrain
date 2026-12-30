import 'dart:math';

import 'package:big_brain/domain/models/course_summary.dart';
import 'package:big_brain/domain/models/subject.dart';
import 'package:big_brain/domain/models/subject_tree.dart';
import 'package:big_brain/domain/notes/note_export.dart';
import 'package:flutter_test/flutter_test.dart';

CourseSummary course(int id, int subjectId, String title) =>
    CourseSummary(id: id, subjectId: subjectId, title: title);

ExportPlan planOf(
  List<Subject> subjects, [
  List<CourseSummary> courses = const [],
  int? rootId,
]) => ExportPlan.of(
  tree: SubjectTree(subjects),
  courses: courses,
  rootId: rootId,
);

/// "Semestre 1/Analyse", with the names of the real folders.
String pathOf(ExportedFolder folder) =>
    [for (ExportedFolder? f = folder; f != null; f = f.parent) f.name].reversed
        .join('/');

List<String> foldersOf(ExportPlan plan) => plan.folders.map(pathOf).toList();

List<String> notesOf(ExportPlan plan) => [
  for (final note in plan.notes) '${pathOf(note.folder)}/${note.fileName}',
];

/// Folders, all at the root.
List<Subject> roots(List<String> names) => [
  for (final (index, name) in names.indexed) Subject(id: index + 1, name: name),
];

void main() {
  const library = [
    Subject(id: 1, name: 'Semestre 1'),
    Subject(id: 2, name: 'Analyse', parentId: 1),
    Subject(id: 3, name: 'Algèbre', parentId: 1),
    Subject(id: 4, name: 'Vide', parentId: 2),
    Subject(id: 5, name: 'Projets'),
  ];
  final courses = [
    course(10, 2, 'Suites'),
    course(11, 2, 'Limites'),
    course(12, 3, 'Groupes'),
    course(13, 1, 'Programme'),
    course(14, 5, 'Suites'),
  ];

  group('what is exported', () {
    test('everything, with the empty folders', () {
      final plan = planOf(library, courses);
      expect(foldersOf(plan).toSet(), {
        'Semestre 1',
        'Semestre 1/Analyse',
        'Semestre 1/Algèbre',
        'Semestre 1/Analyse/Vide',
        'Projets',
      });
      expect(plan.folders, hasLength(5));
      expect(notesOf(plan).toSet(), {
        'Semestre 1/Programme.md',
        'Semestre 1/Analyse/Suites.md',
        'Semestre 1/Analyse/Limites.md',
        'Semestre 1/Algèbre/Groupes.md',
        'Projets/Suites.md',
      });
      expect(plan.notes, hasLength(5));
      expect(plan.adaptedFolders, isEmpty);
      expect(plan.adaptedNotes, isEmpty);
    });

    test('one folder and what it contains, without those above', () {
      final plan = planOf(library, courses, 2);
      expect(foldersOf(plan), ['Analyse', 'Analyse/Vide']);
      expect(plan.folders.first.parent, isNull);
      expect(plan.notes.map((note) => note.courseId), [11, 10]);
    });

    test('one folder with only courses', () {
      final plan = planOf(library, courses, 5);
      expect(notesOf(plan), ['Projets/Suites.md']);
      expect(plan.notes.single, (
        courseId: 14,
        courseKey: null,
        title: 'Suites',
        fileName: 'Suites.md',
        folder: plan.folders.single,
      ));
    });

    test('an empty folder', () {
      final plan = planOf(library, courses, 4);
      expect(foldersOf(plan), ['Vide']);
      expect(plan.notes, isEmpty);
    });

    test('an empty library', () {
      final plan = planOf([]);
      expect(plan.folders, isEmpty);
      expect(plan.notes, isEmpty);
    });

    test('a folder that no longer exists', () {
      final isGone = throwsA(isA<ExportSourceGoneException>());
      expect(() => planOf(library, courses, 99), isGone);
      expect(() => planOf([], [], 1), isGone);
    });

    test('the courses are in the order of the app, the oldest first', () {
      final given = [
        course(5, 1, 'Suites'),
        course(4, 1, 'Chapitre 10'),
        course(2, 1, 'Suites'),
        course(3, 1, 'Chapitre 2'),
        course(1, 1, 'Zêta'),
        course(6, 1, 'Évaluation'),
      ];
      for (final courses in [given, given.reversed.toList()]) {
        final plan = planOf(roots(['A']), courses);
        expect(plan.notes.map((note) => (note.courseId, note.fileName)), [
          (3, 'Chapitre 2.md'),
          (4, 'Chapitre 10.md'),
          (6, 'Évaluation.md'),
          (2, 'Suites.md'),
          (5, 'Suites (2).md'),
          (1, 'Zêta.md'),
        ]);
      }
    });
  });

  test('a very deep tree', () {
    final plan = planOf(
      [
        for (var i = 1; i <= 300; i++)
          Subject(id: i, name: 'N$i', parentId: i == 1 ? null : i - 1),
      ],
      [course(1, 300, 'Fond')],
    );
    expect(plan.folders.map((folder) => folder.id), [
      for (var i = 1; i <= 300; i++) i,
    ]);
    final path = [for (var i = 1; i <= 300; i++) 'N$i'];
    expect(plan.notes.single.folder.label, path.join(' / '));
    expect(notesOf(plan), ['${path.join('/')}/Fond.md']);
  });

  test('the labels have the names of the app', () {
    final plan = planOf(const [
      Subject(id: 1, name: 'Maths : L1'),
      Subject(id: 2, name: 'Analyse ?', parentId: 1),
    ]);
    expect(plan.folders.map((folder) => folder.label), [
      'Maths : L1',
      'Maths : L1 / Analyse ?',
    ]);
    expect(foldersOf(plan), ['Maths - L1', 'Maths - L1/Analyse']);
  });

  group('names already taken', () {
    /// The name of the file of each course. They are all in one folder.
    List<String> filesOf(List<String> titles) {
      final plan = planOf(roots(['A']), [
        for (final (index, title) in titles.indexed) course(index, 1, title),
      ]);
      final names = {
        for (final note in plan.notes) note.courseId: note.fileName,
      };
      return [for (var id = 0; id < titles.length; id++) names[id]!];
    }

    test('courses of the same title', () {
      expect(filesOf(['Suites', 'Suites', 'Suites']), [
        'Suites.md',
        'Suites (2).md',
        'Suites (3).md',
      ]);
    });

    test('only the courses of the same title get a key', () {
      CourseSummary course(int id, String title) => CourseSummary(
        id: id,
        subjectId: 1,
        title: title,
        createdAt: DateTime.utc(1970, 1, 1, 0, 0, id),
      );
      final plan = ExportPlan.of(
        tree: SubjectTree(const [Subject(id: 1, name: 'A')]),
        courses: [course(1, 'X'), course(2, 'x'), course(3, 'Y')],
      );
      expect(
        {for (final note in plan.notes) note.courseId: note.courseKey},
        {1: '1-1000', 2: '2-2000', 3: null},
      );
    });

    test('titles that differ only by their capitals', () {
      expect(filesOf(['Suites', 'SUITES', 'Été', 'été']), [
        'Suites (2).md',
        'SUITES.md',
        'Été.md',
        'été (2).md',
      ]);
    });

    test('titles that differ only by forbidden signs', () {
      expect(filesOf(['A/B', 'A:B', 'A?', 'A*']), [
        'A-B.md',
        'A-B (2).md',
        'A (2).md',
        'A.md',
      ]);
    });

    test('a title that does not have to change is served first', () {
      expect(filesOf(['A/B', 'A-B', 'A?B', 'AB']), [
        'A-B (2).md',
        'A-B.md',
        'AB (2).md',
        'AB.md',
      ]);
    });

    test('a number already in a title is not used again', () {
      expect(filesOf(['A', 'A', 'A (2)']), ['A.md', 'A (3).md', 'A (2).md']);
      expect(filesOf(['A', 'A', 'a (2)']), ['A.md', 'A (3).md', 'a (2).md']);
      expect(filesOf(['A?', 'A*', 'A (2)?']), ['A (3).md', 'A.md', 'A (2).md']);
    });

    test('titles cut at the same place', () {
      final names = filesOf(['${'é' * 200}1', '${'é' * 200}2']);
      expect(names, ['${'é' * 100}.md', '${'é' * 100} (2).md']);
    });

    test('folders too', () {
      final plan = planOf(roots(['A/B', 'A:B', 'a-b', '??', '**']));
      expect(
        {for (final folder in plan.folders) folder.title: folder.name},
        {
          'A/B': 'A-B (2)',
          'A:B': 'A-B (3)',
          'a-b': 'a-b',
          '??': 'Dossier (2)',
          '**': 'Dossier',
        },
      );
    });

    test('a folder "Suites.md" next to a course "Suites"', () {
      final plan = planOf(
        const [
          Subject(id: 1, name: 'A'),
          Subject(id: 2, name: 'Suites.md', parentId: 1),
        ],
        [course(1, 1, 'Suites'), course(2, 2, 'Suites')],
      );
      expect(foldersOf(plan), ['A', 'A/Suites.md']);
      expect(notesOf(plan), ['A/Suites (2).md', 'A/Suites.md/Suites.md']);
    });

    test('a folder "Suites" does not change a course "Suites"', () {
      final plan = planOf(
        const [
          Subject(id: 1, name: 'A'),
          Subject(id: 2, name: 'Suites', parentId: 1),
        ],
        [course(1, 1, 'Suites')],
      );
      expect(notesOf(plan), ['A/Suites.md']);
    });

    test('the same name in two folders does not change', () {
      final plan = planOf(roots(['A', 'B']), [
        course(1, 1, 'Suites'),
        course(2, 2, 'Suites'),
      ]);
      expect(notesOf(plan), ['A/Suites.md', 'B/Suites.md']);
    });

    test('many courses of the same title', () {
      final names = filesOf(List.filled(2000, 'Cours'));
      expect(names.toSet(), hasLength(2000));
      expect(names.last, 'Cours (2000).md');
    });
  });

  test('the names that had to change', () {
    final plan = planOf(roots(['Maths', 'Maths : L1']), [
      course(1, 1, 'Suites'),
      course(2, 1, 'Suites'),
      course(3, 1, 'C#'),
      course(4, 2, 'Limites'),
    ]);
    expect(plan.adaptedFolders, [(title: 'Maths : L1', name: 'Maths - L1')]);
    expect(plan.adaptedNotes, [
      (title: 'C#', name: 'C.md'),
      (title: 'Suites', name: 'Suites (2).md'),
    ]);
  });

  test('any tree: every course once, in its folder, under a safe path', () {
    final random = Random(20261229);
    const names = [
      'A', 'a', 'A (2)', 'a (2)', 'A (3)', 'A/B', 'A:B', 'A-B', 'a-b', '..', //
      '.', '', '?', 'con', 'CON', 'con_', 'Suites', 'suites', 'Suites.md',
      'suites (2).md', 'É', 'é', '#A', '[A]', 'A.', ' A', '../A', 'A\u0000',
      'Dossier', 'Cours sans titre', r'$A$', '😀',
    ];
    String name() => names[random.nextInt(names.length)];
    final unsafe = RegExp(r'[/\\:*?"<>|\u0000-\u001F]|^[\s.]|[\s.]$|^$');

    for (var i = 0; i < 1500; i++) {
      final subjectCount = random.nextInt(15);
      final courseCount = random.nextInt(25);
      final subjects = [
        for (var id = 1; id <= subjectCount; id++)
          Subject(
            id: id,
            name: name(),
            // Often the root or the folder 1, to have many neighbours.
            parentId: id == 1 || random.nextInt(3) == 0
                ? null
                : 1 + random.nextInt(random.nextBool() ? 1 : id - 1),
          ),
      ];
      final courses = [
        if (subjects.isNotEmpty)
          for (var id = 0; id < courseCount; id++)
            course(id, 1 + random.nextInt(subjects.length), name()),
      ];
      final tree = SubjectTree(subjects);
      final rootId = subjects.isEmpty || random.nextBool()
          ? null
          : 1 + random.nextInt(subjects.length);
      final plan = ExportPlan.of(tree: tree, courses: courses, rootId: rootId);
      final reason = 'tree $i';
      bool isExported(int id) => rootId == null || tree.isInside(id, rootId);

      // Every folder once, after its parent, which is the one of the app.
      final seen = <ExportedFolder>{};
      for (final folder in plan.folders) {
        final parent = folder.parent;
        if (parent != null) expect(seen, contains(parent), reason: reason);
        final subject = tree.pathTo(folder.id).last;
        expect(
          parent?.id,
          folder.id == rootId ? null : subject.parentId,
          reason: reason,
        );
        expect(folder.title, subject.name, reason: reason);
        expect(seen.add(folder), isTrue, reason: reason);
      }
      expect(
        plan.folders.map((folder) => folder.id),
        unorderedEquals([
          for (final subject in subjects)
            if (isExported(subject.id)) subject.id,
        ]),
        reason: reason,
      );

      // Every course once, in the folder of its subject.
      expect(
        plan.notes.map((note) => (note.courseId, note.folder.id, note.title)),
        unorderedEquals([
          for (final course in courses)
            if (isExported(course.subjectId))
              (course.id, course.subjectId, course.title),
        ]),
        reason: reason,
      );

      final paths = [...foldersOf(plan), ...notesOf(plan)];
      expect(
        paths.map((path) => path.toLowerCase()).toSet(),
        hasLength(paths.length),
        reason: '$reason: $paths',
      );
      for (final name in [
        ...plan.folders.map((folder) => folder.name),
        ...plan.notes.map((note) => note.fileName),
      ]) {
        expect(name, isNot(matches(unsafe)), reason: reason);
      }
      expect(plan.notes.every((n) => n.fileName.endsWith('.md')), isTrue);
    }
  });
}
