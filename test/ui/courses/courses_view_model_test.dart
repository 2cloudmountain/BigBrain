import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:big_brain/data/repositories/course_repository.dart';
import 'package:big_brain/data/repositories/subject_repository.dart';
import 'package:big_brain/data/services/database/app_database.dart';
import 'package:big_brain/ui/courses/courses_view_model.dart';

/// Completes when the ViewModel calls notifyListeners and [isDone] is true.
/// Must be called BEFORE the action that causes the change.
Future<void> changeUntil(ChangeNotifier notifier, bool Function() isDone) {
  final completer = Completer<void>();
  void listener() {
    if (!isDone()) return;
    notifier.removeListener(listener);
    completer.complete();
  }

  notifier.addListener(listener);
  return completer.future;
}

void main() {
  late AppDatabase db;
  late SubjectRepository subjects;
  late CourseRepository courses;
  late int algebra;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    subjects = SubjectRepository(db);
    courses = CourseRepository(db);
    algebra = await subjects.addSubject('Algèbre');
    final analysis = await subjects.addSubject('Analyse');
    await courses.addCourse(subjectId: algebra, title: 'Groupes', content: '');
    await courses.addCourse(subjectId: analysis, title: 'Suites', content: '');
  });

  tearDown(() async {
    await db.close();
  });

  test('shows the courses of its subject only, and its name', () async {
    final viewModel = CoursesViewModel(algebra, courses, subjects);
    expect(viewModel.isLoading, isTrue);
    expect(viewModel.subjectName, isNull);

    // The list and the name arrive separately, in any order.
    await changeUntil(
      viewModel,
      () => !viewModel.isLoading && viewModel.subjectName != null,
    );

    expect(viewModel.hasError, isFalse);
    expect(viewModel.courses.map((c) => c.title), ['Groupes']);
    expect(viewModel.subjectName, 'Algèbre');
    viewModel.dispose();
  });

  test('a new course arrives through the Stream', () async {
    final viewModel = CoursesViewModel(algebra, courses, subjects);
    await changeUntil(viewModel, () => !viewModel.isLoading);

    final change = changeUntil(viewModel, () => viewModel.courses.length == 2);
    await courses.addCourse(subjectId: algebra, title: 'Anneaux', content: '');
    await change;

    expect(viewModel.courses.map((c) => c.title), ['Anneaux', 'Groupes']);
    viewModel.dispose();
  });

  test('disposed before the name arrives: no error', () async {
    final viewModel = CoursesViewModel(algebra, courses, subjects);
    // Disposed right away, before getSubject has answered: without
    // _isDisposed, notifyListeners would fail when the name arrives.
    viewModel.dispose();
    await pumpEventQueue();
  });

  test('unknown subject: empty list, no name, no uncaught error', () async {
    // Without the try in _loadSubjectName, getSubject's error would be
    // uncaught, and the test framework would make this test fail.
    final viewModel = CoursesViewModel(999, courses, subjects);
    await changeUntil(viewModel, () => !viewModel.isLoading);
    await pumpEventQueue();

    expect(viewModel.courses, isEmpty);
    expect(viewModel.subjectName, isNull);
    viewModel.dispose();
  });

  test(
    'renameCourse trims, refuses an empty title and reports errors',
    () async {
      final viewModel = CoursesViewModel(algebra, courses, subjects);
      await changeUntil(viewModel, () => !viewModel.isLoading);
      final course = viewModel.courses.single;

      expect(
        await viewModel.renameCourse(course, '  '),
        'Le titre ne peut pas être vide.',
      );

      final change = changeUntil(
        viewModel,
        () => viewModel.courses.single.title == 'Anneaux',
      );
      expect(await viewModel.renameCourse(course, ' Anneaux '), isNull);
      await change;

      await courses.deleteCourse(course.id);
      expect(
        await viewModel.renameCourse(course, 'Corps'),
        'Impossible d’enregistrer le titre.',
      );
      viewModel.dispose();
    },
  );
}
