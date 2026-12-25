import 'package:drift/drift.dart';

import '../../domain/generation/ai_answers.dart';
import '../../domain/models/course.dart';
import '../../domain/text/french_order.dart';
import '../services/database/app_database.dart';

/// The only way for the rest of the app to read and change courses.
/// Same structure as subject_repository.dart.
class CourseRepository {
  CourseRepository(this._db);

  final AppDatabase _db;

  /// All courses of every subject, sorted by title. Emits a new list each
  /// time the courses table changes.
  Stream<List<Course>> watchAllCourses() {
    return _db.select(_db.courses).watch().map(_toSortedCourses);
  }

  /// Courses of one subject, sorted by title. Emits a new list each time
  /// the courses table changes.
  Stream<List<Course>> watchCoursesOfSubject(int subjectId) {
    return _db.watchCoursesOfSubject(subjectId).map(_toSortedCourses);
  }

  /// One course with its full content (for the reader of step 1.4).
  Future<Course> getCourse(int id) {
    return (_db.select(
      _db.courses,
    )..where((c) => c.id.equals(id))).getSingle().then(_toCourse);
  }

  /// Adds a course to a subject and returns its id.
  /// createdAt is the current moment, in UTC.
  Future<int> addCourse({
    required int subjectId,
    required String title,
    required String content,
  }) {
    return _db
        .into(_db.courses)
        .insert(
          CoursesCompanion.insert(
            subjectId: subjectId,
            title: title,
            content: content,
            createdAt: DateTime.now().toUtc(),
          ),
        );
  }

  /// Changes the title of a course, also at the top of its text.
  Future<void> renameCourse(int id, String title) => _db.transaction(() async {
    final course = await getCourse(id);
    await (_db.update(_db.courses)..where((c) => c.id.equals(id))).write(
      CoursesCompanion(
        title: Value(title),
        content: Value(withTitle(course.content, title)),
      ),
    );
  });

  /// Deletes a course. Its cards and reviews are deleted too (cascade).
  Future<void> deleteCourse(int id) async {
    await (_db.delete(_db.courses)..where((c) => c.id.equals(id))).go();
  }

  /// Sorted in Dart: SQLite would put "Chapitre 10" before "Chapitre 2".
  static List<Course> _toSortedCourses(List<CourseRow> rows) {
    return rows.map(_toCourse).toList()
      ..sort((a, b) => compareFrench(a.title, b.title));
  }

  static Course _toCourse(CourseRow row) {
    return Course(
      id: row.id,
      subjectId: row.subjectId,
      title: row.title,
      content: row.content,
      createdAt: row.createdAt,
    );
  }
}
