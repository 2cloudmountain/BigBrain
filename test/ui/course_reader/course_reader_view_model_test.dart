import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:big_brain/data/repositories/course_repository.dart';
import 'package:big_brain/data/repositories/subject_repository.dart';
import 'package:big_brain/data/services/database/app_database.dart';
import 'package:big_brain/ui/course_reader/course_reader_view_model.dart';

import '../courses/courses_view_model_test.dart' show changeUntil;

void main() {
  late AppDatabase db;
  late CourseRepository courses;
  late int courseId;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    courses = CourseRepository(db);
    final algebra = await SubjectRepository(db).addSubject('Algèbre');
    courseId = await courses.addCourse(
      subjectId: algebra,
      title: 'Groupes',
      content: '# Groupes\n\nSoit \$G\$ un groupe.',
    );
  });

  tearDown(() async {
    await db.close();
  });

  test('loads the course', () async {
    final viewModel = CourseReaderViewModel(courseId, courses);
    expect(viewModel.isLoading, isTrue);
    expect(viewModel.course, isNull);

    await changeUntil(viewModel, () => !viewModel.isLoading);

    expect(viewModel.hasError, isFalse);
    expect(viewModel.course!.title, 'Groupes');
    expect(viewModel.course!.content, contains(r'$G$'));
    viewModel.dispose();
  });

  test('a course that does not exist gives an error', () async {
    final viewModel = CourseReaderViewModel(courseId + 1, courses);

    await changeUntil(viewModel, () => !viewModel.isLoading);

    expect(viewModel.hasError, isTrue);
    expect(viewModel.course, isNull);
    viewModel.dispose();
  });

  test('closed before the course arrives: no crash', () async {
    final viewModel = CourseReaderViewModel(courseId, courses);
    viewModel.dispose();
    // Lets the database answer: notifyListeners must not be called.
    await courses.getCourse(courseId);
  });
}
