import 'package:drift/drift.dart';

import '../../domain/models/course.dart';
import '../services/database/app_database.dart';

/// The only way for the rest of the app to read and change courses.
/// Same structure as subject_repository.dart.
class CourseRepository {
  CourseRepository(this._db);

  final AppDatabase _db;

  /// All courses of every subject, sorted by title. Emits a new list each
  /// time the courses table changes.
  Stream<List<Course>> watchAllCourses() {
    final query = _db.select(_db.courses)
      ..orderBy([(c) => OrderingTerm.asc(c.title)]);
    return query.watch().map((rows) => rows.map(_toCourse).toList());
  }

  /// Courses of one subject, sorted by title. Emits a new list each time
  /// the courses table changes.
  Stream<List<Course>> watchCoursesOfSubject(int subjectId) {
    return _db
        .watchCoursesOfSubject(subjectId)
        .map((rows) => rows.map(_toCourse).toList());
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

  /// Deletes a course. Its cards and reviews are deleted too (cascade).
  Future<void> deleteCourse(int id) async {
    await (_db.delete(_db.courses)..where((c) => c.id.equals(id))).go();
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
