import 'package:drift/drift.dart';

import '../../../domain/models/card_flag.dart';
import '../../../domain/models/card_type.dart';

// Each class below describes one SQL table. Drift reads these classes and
// generates the real code (rows, queries, CREATE TABLE) in app_database.g.dart.
//
// @DataClassName sets the name of the generated class for ONE row of the
// table. We add "Row" so these names never clash with the domain models of
// step 1.2 (Subject, Course, Card...) or with Flutter's Card widget.

/// One subject, e.g. "Analyse".
@DataClassName('SubjectRow')
class Subjects extends Table {
  IntColumn get id => integer().autoIncrement()();
  TextColumn get name => text().unique()();
}

/// One course: the Markdown text written by the AI for one subject.
@DataClassName('CourseRow')
class Courses extends Table {
  /// Primary key: SQLite picks the next free number at each insertion.
  IntColumn get id => integer().autoIncrement()();

  /// Foreign key to Subjects. onDelete cascade: deleting a subject also
  /// deletes its courses (and, through Cards, their cards).
  IntColumn get subjectId =>
      integer().references(Subjects, #id, onDelete: KeyAction.cascade)();

  TextColumn get title => text()();

  /// Full course in Markdown with Obsidian callouts and LaTeX.
  TextColumn get content => text()();

  /// Creation date, always given in UTC.
  DateTimeColumn get createdAt => dateTime()();
}

/// One card, with its current review state (used by the scheduler).
@DataClassName('CardRow')
class Cards extends Table {
  IntColumn get id => integer().autoIncrement()();

  /// Foreign key to Courses, cascade: deleting a course deletes its cards.
  IntColumn get courseId =>
      integer().references(Courses, #id, onDelete: KeyAction.cascade)();

  /// textEnum stores the enum name as text ("memorize" or "understand").
  TextColumn get type => textEnum<CardType>()();

  /// Short location in the course, e.g. "Suites – convergence".
  TextColumn get context => text()();

  /// Question side, Markdown + LaTeX.
  TextColumn get front => text()();

  /// Answer side, Markdown + LaTeX.
  TextColumn get back => text()();

  TextColumn get flag =>
      textEnum<CardFlag>().withDefault(Constant(CardFlag.none.name))();

  /// A suspended card stays in the database but is never reviewed.
  BoolColumn get suspended => boolean().withDefault(const Constant(false))();

  // --- Review state: only the CURRENT state, the history is in Reviews. ---

  /// Number of successful reviews in a row (0 for a new card).
  IntColumn get repetitions => integer().withDefault(const Constant(0))();

  /// Days to wait before the next review.
  IntColumn get intervalDays => integer().withDefault(const Constant(0))();

  /// SM-2 ease factor: the bigger, the faster the intervals grow.
  RealColumn get easeFactor => real().withDefault(const Constant(2.5))();

  /// Date (UTC) from which the card must be reviewed again.
  DateTimeColumn get dueAt => dateTime()();
}

/// History: one row each time a card is reviewed. Never modified afterwards.
@DataClassName('ReviewRow')
class Reviews extends Table {
  IntColumn get id => integer().autoIncrement()();

  /// Foreign key to Cards, cascade: deleting a card deletes its history.
  IntColumn get cardId =>
      integer().references(Cards, #id, onDelete: KeyAction.cascade)();

  /// When the review happened (UTC).
  DateTimeColumn get reviewedAt => dateTime()();

  /// SM-2 quality score of the grade chosen by the user (1, 3, 4 or 5;
  /// see ReviewGrade.quality).
  IntColumn get grade => integer()();

  IntColumn get intervalBeforeDays => integer()();
  IntColumn get intervalAfterDays => integer()();
}
