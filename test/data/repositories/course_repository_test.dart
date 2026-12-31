import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:big_brain/domain/models/document_kind.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:big_brain/data/repositories/course_repository.dart';
import 'package:big_brain/data/repositories/subject_repository.dart';
import 'package:big_brain/data/services/database/app_database.dart';

// These tests describe what CourseRepository must do.
void main() {
  late AppDatabase db;
  late CourseRepository repository;
  late int algebra;
  late int analysis;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    repository = CourseRepository(db);
    final subjects = SubjectRepository(db);
    algebra = await subjects.addSubject('Algèbre');
    analysis = await subjects.addSubject('Analyse');
  });

  tearDown(() async {
    await db.close();
  });

  test(
    'addCourse then getCourse gives back the course, created in UTC',
    () async {
      final before = DateTime.now().toUtc();
      final id = await repository.addCourse(
        subjectId: algebra,
        title: 'Groupes',
        content: '# Groupes',
      );

      final course = await repository.getCourse(id);

      expect(course.id, id);
      expect(course.subjectId, algebra);
      expect(course.title, 'Groupes');
      expect(course.content, '# Groupes');
      expect(course.createdAt.isUtc, isTrue);
      expect(course.createdAt.isBefore(before), isFalse);
    },
  );

  test('watchCoursesOfSubject: only that subject, sorted by title', () async {
    await repository.addCourse(
      subjectId: algebra,
      title: 'Groupes',
      content: '',
    );
    await repository.addCourse(
      subjectId: algebra,
      title: 'Anneaux',
      content: '',
    );
    await repository.addCourse(
      subjectId: analysis,
      title: 'Suites',
      content: '',
    );

    final courses = await repository.watchCoursesOfSubject(algebra).first;

    expect(courses.map((c) => c.title), ['Anneaux', 'Groupes']);
  });

  test(
    'watchCoursesOfSubject emits a new list when a course is added',
    () async {
      final check = expectLater(
        repository.watchCoursesOfSubject(algebra).map((list) => list.length),
        emitsInOrder([0, 1]),
      );
      await repository.addCourse(
        subjectId: algebra,
        title: 'Groupes',
        content: '',
      );
      await check;
    },
  );

  test('findCoursesByTitle: capitals and the way an accent is stored do not '
      'matter', () async {
    Future<int> add(int subjectId, String title) =>
        repository.addCourse(subjectId: subjectId, title: title, content: '');
    final typed = await add(algebra, 'Théorème de Bézout');
    final imported = await add(algebra, 'The\u0301ore\u0300me de Be\u0301zout');
    await add(algebra, 'Theoreme de Bezout');
    await add(analysis, 'Théorème de Bézout');

    final found = await repository.findCoursesByTitle(
      algebra,
      'THÉORÈME DE BÉZOUT',
    );
    expect(found.map((c) => c.id), [typed, imported]);
  });

  test('deleteCourse removes the course', () async {
    final id = await repository.addCourse(
      subjectId: algebra,
      title: 'Groupes',
      content: '',
    );
    await repository.deleteCourse(id);
    expect(await repository.watchCoursesOfSubject(algebra).first, isEmpty);
  });

  test('watchCoursesInSubtree: also the folders inside, at any depth, and '
      'follows a moved folder', () async {
    final subjects = SubjectRepository(db);
    final chapter = await subjects.addSubject('Chapitre', parentId: algebra);
    final part = await subjects.addSubject('Partie', parentId: chapter);
    for (final (subjectId, title) in [
      (algebra, 'C'),
      (chapter, 'B'),
      (part, 'A'),
      (analysis, 'D'),
    ]) {
      await repository.addCourse(
        subjectId: subjectId,
        title: title,
        content: '',
      );
    }
    Stream<String> titlesIn(int id) => repository
        .watchCoursesInSubtree(id)
        .map((list) => list.map((c) => c.title).join());

    expect(await titlesIn(algebra).first, 'ABC');
    expect(await titlesIn(part).first, 'A');
    expect(
      (await repository.watchCoursesOfSubject(algebra).first),
      hasLength(1),
    );

    // The courses do not change here, only the folders.
    final check = expectLater(titlesIn(analysis), emitsInOrder(['D', 'ABD']));
    await pumpEventQueue();
    await subjects.moveSubject(chapter, parentId: analysis);
    await check;
  });

  test('moveCourse: its generation follows, so deleting the old folder keeps '
      'both', () async {
    final id = await repository.addCourse(
      subjectId: algebra,
      title: 'Groupes',
      content: 'x',
    );
    await db
        .into(db.generations)
        .insert(
          GenerationsCompanion.insert(
            subjectId: algebra,
            files: const ['a.jpg'],
            createdAt: DateTime.utc(2026, 12, 28),
            courseId: Value(id),
          ),
        );

    await repository.moveCourse(id, analysis);
    await SubjectRepository(db).deleteSubject(algebra);

    final course = await repository.getCourse(id);
    expect((course.subjectId, course.content), (analysis, 'x'));
    expect((await db.select(db.generations).getSingle()).subjectId, analysis);
  });

  test('setCourseKind changes only the kind, and the lists know it', () async {
    final id = await repository.addCourse(
      subjectId: algebra,
      title: 'Examen',
      content: '# Examen',
    );
    final before = await repository.getCourse(id);
    expect(before.kind, DocumentKind.course);
    final seen = expectLater(
      repository.watchCoursesOfSubject(algebra).map((list) => list.single.kind),
      emitsInOrder([DocumentKind.course, DocumentKind.exam]),
    );
    await pumpEventQueue();
    await repository.setCourseKind(id, DocumentKind.exam);
    await seen;
    final after = await repository.getCourse(id);
    expect(after.kind, DocumentKind.exam);
    expect(
      (after.title, after.content, after.createdAt),
      (before.title, before.content, before.createdAt),
    );
  });

  test('findCoursesByTitle: only this folder, without capitals', () async {
    Future<int> add(int subjectId, String title) =>
        repository.addCourse(subjectId: subjectId, title: title, content: '');
    final first = await add(algebra, 'Éléments');
    await add(algebra, 'Éléments 2');
    await add(analysis, 'Éléments');
    final second = await add(algebra, 'éléments');

    final found = await repository.findCoursesByTitle(algebra, 'ÉLÉMENTS');
    expect(found.map((c) => c.id), [first, second]);
    expect(await repository.findCoursesByTitle(analysis, 'x'), isEmpty);
  });

  test('watchAllCourses returns every course, sorted by title', () async {
    await repository.addCourse(
      subjectId: analysis,
      title: 'Suites',
      content: '',
    );
    await repository.addCourse(
      subjectId: algebra,
      title: 'Groupes',
      content: '',
    );
    await repository.addCourse(
      subjectId: algebra,
      title: 'Anneaux',
      content: '',
    );

    final courses = await repository.watchAllCourses().first;

    expect(courses.map((c) => c.title), ['Anneaux', 'Groupes', 'Suites']);
  });

  test('watchAllCourses emits a new list when a course is added', () async {
    final check = expectLater(
      repository.watchAllCourses().map((list) => list.length),
      emitsInOrder([0, 1]),
    );
    await repository.addCourse(
      subjectId: analysis,
      title: 'Suites',
      content: '',
    );
    await check;
  });

  test('renameCourse changes the title and the first line, and is seen by '
      'watchCourseTitle', () async {
    final id = await repository.addCourse(
      subjectId: algebra,
      title: 'Ancien',
      content: '# Ancien\n\nTexte',
    );
    final titles = expectLater(
      repository.watchCourseTitle(id),
      emitsInOrder(['Ancien', 'Neuf']),
    );
    await Future<void>.delayed(const Duration(milliseconds: 20));

    await repository.renameCourse(id, 'Neuf');

    await titles;
    final course = await repository.getCourse(id);
    expect((course.title, course.content), ('Neuf', '# Neuf\n\nTexte'));
    expect(await repository.watchCourseTitle(999).first, isNull);
  });
}
