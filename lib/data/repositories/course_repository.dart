import 'package:drift/drift.dart';

import '../../domain/generation/ai_answers.dart';
import '../../domain/models/course.dart';
import '../../domain/models/course_summary.dart';
import '../../domain/models/document_kind.dart';
import '../../domain/text/french_order.dart';
import '../../domain/text/name_key.dart';
import '../services/database/app_database.dart';
import '../services/database/subject_subtree.dart';

/// The only way for the rest of the app to read and change courses.
/// Same structure as subject_repository.dart.
class CourseRepository {
  CourseRepository(this._db);

  final AppDatabase _db;

  /// All courses of every subject, sorted by title, without their text. Emits
  /// a new list each time the courses table changes.
  Stream<List<CourseSummary>> watchAllCourses() => _watchSummaries();

  /// Courses directly in one subject, sorted by title, without their text.
  /// Emits a new list each time the courses table changes.
  Stream<List<CourseSummary>> watchCoursesOfSubject(int subjectId) =>
      _watchSummaries(where: _db.courses.subjectId.equals(subjectId));

  /// The courses directly in one subject that have at least one card. Emits
  /// again when a course or a card changes.
  Stream<Set<int>> watchCoursesWithCards(int subjectId) {
    final query = _db.selectOnly(_db.courses)
      ..addColumns([_db.courses.id])
      ..where(
        _db.courses.subjectId.equals(subjectId) &
            existsQuery(
              _db.select(_db.cards)
                ..where((c) => c.courseId.equalsExp(_db.courses.id)),
            ),
      );
    return query
        .map((row) => row.read(_db.courses.id)!)
        .watch()
        .map((ids) => ids.toSet());
  }

  /// Courses of one subject and of all the folders inside it, sorted by title,
  /// without their text. Emits again when a course or a folder changes.
  Stream<List<CourseSummary>> watchCoursesInSubtree(int subjectId) =>
      _watchSummaries(
        where: isInSubtree(_db, _db.courses.subjectId, subjectId),
      );

  /// selectOnly reads only the columns named here: the text of the courses
  /// stays in the database.
  Stream<List<CourseSummary>> _watchSummaries({Expression<bool>? where}) =>
      _summaries(where: where).watch().map(
        // Sorted in Dart: SQLite would put "Chapitre 10" before "Chapitre 2".
        (list) => list..sort((a, b) => compareFrench(a.title, b.title)),
      );

  Selectable<CourseSummary> _summaries({Expression<bool>? where}) {
    final courses = _db.courses;
    final query = _db.selectOnly(
      courses,
    )..addColumns([courses.id, courses.subjectId, courses.title, courses.kind]);
    if (where != null) query.where(where);
    return query.map(
      (row) => CourseSummary(
        id: row.read(courses.id)!,
        subjectId: row.read(courses.subjectId)!,
        title: row.read(courses.title)!,
        kind: row.readWithConverter(courses.kind)!,
      ),
    );
  }

  /// Courses called [title] directly in one subject, oldest first. Titles are
  /// compared with [nameKey], as the names of the subjects.
  Future<List<CourseSummary>> findCoursesByTitle(
    int subjectId,
    String title,
  ) async {
    final key = nameKey(title);
    final courses = await _summaries(
      where: _db.courses.subjectId.equals(subjectId),
    ).get();
    return courses.where((c) => nameKey(c.title) == key).toList()
      ..sort((a, b) => a.id.compareTo(b.id));
  }

  /// Title of one course, or null if it does not exist. Emits again when the
  /// course is renamed.
  Stream<String?> watchCourseTitle(int id) {
    final query = _db.selectOnly(_db.courses)
      ..addColumns([_db.courses.title])
      ..where(_db.courses.id.equals(id));
    return query.watchSingleOrNull().map((row) => row?.read(_db.courses.title));
  }

  /// One course with its full content (for the reader of step 1.4).
  Future<Course> getCourse(int id) {
    return (_db.select(
      _db.courses,
    )..where((c) => c.id.equals(id))).getSingle().then(_toCourse);
  }

  /// null if the course does not exist (any more).
  Future<Course?> findCourse(int id) async {
    final row = await (_db.select(
      _db.courses,
    )..where((c) => c.id.equals(id))).getSingleOrNull();
    return row == null ? null : _toCourse(row);
  }

  /// All the courses with their text: only to search in it.
  Future<List<Course>> getAllCourses() async => [
    for (final row in await _db.select(_db.courses).get()) _toCourse(row),
  ];

  /// Adds a course to a subject and returns its id.
  /// createdAt is the current moment, in UTC.
  Future<int> addCourse({
    required int subjectId,
    required String title,
    required String content,
    DocumentKind kind = DocumentKind.course,
  }) {
    return _db
        .into(_db.courses)
        .insert(
          CoursesCompanion.insert(
            subjectId: subjectId,
            title: title,
            content: content,
            kind: Value(kind),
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

  /// Changes what a course is said to be. Its text and its cards stay.
  ///
  /// If its cards are being made, or wait after an error, the next attempt
  /// follows: it asks for the cards that suit the new kind.
  Future<void> setCourseKind(int id, DocumentKind kind) => _db.transaction(
    () async {
      await (_db.update(_db.courses)..where((c) => c.id.equals(id))).write(
        CoursesCompanion(kind: Value(kind)),
      );
      await (_db.update(_db.generations)
            ..where((g) => g.cardsForCourseId.equals(id) & g.courseId.isNull()))
          .write(GenerationsCompanion(kind: Value(kind)));
    },
  );

  /// Moves a course, with its cards, to another subject.
  ///
  /// The generation that wrote it, or that is making its cards, follows:
  /// otherwise, deleting the old folder would delete it too.
  Future<void> moveCourse(int id, int subjectId) => _db.transaction(() async {
    await (_db.update(_db.courses)..where((c) => c.id.equals(id))).write(
      CoursesCompanion(subjectId: Value(subjectId)),
    );
    await (_db.update(_db.generations)
          ..where((g) => g.courseId.equals(id) | g.cardsForCourseId.equals(id)))
        .write(GenerationsCompanion(subjectId: Value(subjectId)));
  });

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
      kind: row.kind,
    );
  }
}
