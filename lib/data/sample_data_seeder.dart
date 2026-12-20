import '../domain/models/card_draft.dart';
import 'repositories/card_repository.dart';
import 'repositories/course_repository.dart';
import 'repositories/subject_repository.dart';
import 'services/database/app_database.dart';

/// Fills an empty database with one subject, the sample course and its cards,
/// so the screens have something to show during development.
///
/// main() calls it only in debug mode. The texts are passed as parameters
/// (main reads them from the assets): the tests can then give their own.
class SampleDataSeeder {
  /// The callers write `database:`, `subjects:`, `courses:` and `cards:`
  /// (without the _).
  SampleDataSeeder({
    required this._database,
    required this._subjects,
    required this._courses,
    required this._cards,
  });

  /// Only used for the transaction (see seedIfEmpty).
  final AppDatabase _database;
  final SubjectRepository _subjects;
  final CourseRepository _courses;
  final CardRepository _cards;

  static const subjectName = 'Structures algébriques';
  static const courseTitle = 'Chapitre 2 – Morphismes de groupes';
  static const latexCourseTitle = 'Test LaTeX';

  /// Does nothing if there is already a subject. Otherwise inserts the sample
  /// data and returns true.
  ///
  /// [latexMarkdown], if given, is added as a second course (without cards):
  /// the test file of the reader (assets/examples/latex.md).
  Future<bool> seedIfEmpty({
    required String courseMarkdown,
    required String cardsJson,
    String? latexMarkdown,
  }) {
    // One transaction: all the insertions are saved together, or none.
    // Without it, a failure after addSubject would leave an empty subject,
    // and hasSubjects() would then block the sample data for good.
    // Drift sends every query made inside the callback (here, through the
    // repositories) to the transaction.
    return _database.transaction(() async {
      if (await _subjects.hasSubjects()) return false;

      // Read the JSON first: if it is invalid, nothing is inserted.
      final drafts = CardDraft.listFromJson(cardsJson);

      final subjectId = await _subjects.addSubject(subjectName);
      final courseId = await _courses.addCourse(
        subjectId: subjectId,
        title: courseTitle,
        content: courseMarkdown,
      );
      await _cards.addCards(courseId, drafts);
      if (latexMarkdown != null) {
        await _courses.addCourse(
          subjectId: subjectId,
          title: latexCourseTitle,
          content: latexMarkdown,
        );
      }
      return true;
    });
  }
}
