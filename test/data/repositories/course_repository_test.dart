import 'package:drift/native.dart';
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

  test('deleteCourse removes the course', () async {
    final id = await repository.addCourse(
      subjectId: algebra,
      title: 'Groupes',
      content: '',
    );
    await repository.deleteCourse(id);
    expect(await repository.watchCoursesOfSubject(algebra).first, isEmpty);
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
