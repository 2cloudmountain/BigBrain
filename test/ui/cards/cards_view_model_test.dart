import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:big_brain/data/repositories/course_repository.dart';
import 'package:big_brain/data/repositories/subject_repository.dart';
import 'package:big_brain/data/services/database/app_database.dart';
import 'package:big_brain/ui/cards/cards_view_model.dart';

import '../courses/courses_view_model_test.dart' show changeUntil;

void main() {
  late AppDatabase db;
  late SubjectRepository subjects;
  late CourseRepository courses;
  late int algebra;
  late int analysis;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    subjects = SubjectRepository(db);
    courses = CourseRepository(db);
    analysis = await subjects.addSubject('Analyse');
    algebra = await subjects.addSubject('Algèbre');
    await courses.addCourse(subjectId: algebra, title: 'Groupes', content: '');
    await courses.addCourse(subjectId: algebra, title: 'Anneaux', content: '');
  });

  tearDown(() async {
    await db.close();
  });

  test('loads subjects sorted by name and groups courses by subject', () async {
    final viewModel = CardsViewModel(subjects, courses);
    expect(viewModel.isLoading, isTrue);

    await changeUntil(viewModel, () => !viewModel.isLoading);

    expect(viewModel.hasError, isFalse);
    expect(viewModel.subjects.map((s) => s.name), ['Algèbre', 'Analyse']);
    expect(viewModel.coursesOf(algebra).map((c) => c.title), [
      'Anneaux',
      'Groupes',
    ]);
    expect(viewModel.coursesOf(analysis), isEmpty);
    viewModel.dispose();
  });

  test('updates when a new course is added', () async {
    final viewModel = CardsViewModel(subjects, courses);
    await changeUntil(viewModel, () => !viewModel.isLoading);

    final change = changeUntil(
      viewModel,
      () => viewModel.coursesOf(analysis).length == 1,
    );
    await courses.addCourse(subjectId: analysis, title: 'Suites', content: '');
    await change;

    expect(viewModel.coursesOf(analysis).map((c) => c.title), ['Suites']);
    viewModel.dispose();
  });
}
