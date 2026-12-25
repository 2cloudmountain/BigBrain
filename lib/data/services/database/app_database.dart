import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import '../../../domain/models/ai_call.dart';
import '../../../domain/models/ai_exception.dart';
import '../../../domain/models/card_flag.dart';
import '../../../domain/models/card_type.dart';
import 'tables.dart';

// "part" glues the generated file to this one: they form a single library,
// so the generated class _$AppDatabase can be used below.
// The generated file needs the enums, and AiCall, hence the imports above.
part 'app_database.g.dart';

/// The local SQLite database of the app.
@DriftDatabase(tables: [Subjects, Courses, Cards, Reviews, Generations])
class AppDatabase extends _$AppDatabase {
  /// In the app: AppDatabase() opens the file on the phone.
  /// In tests: AppDatabase(NativeDatabase.memory()) uses a database in RAM,
  /// empty at each test and deleted at the end.
  AppDatabase([QueryExecutor? executor])
    : super(executor ?? driftDatabase(name: 'big_brain'));

  /// Version of the table structure. Each change of the tables increases
  /// it, adds a migration below and a file in drift_schemas/ (see README).
  @override
  int get schemaVersion => 3;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    // Runs only once, when the database file does not exist yet.
    onCreate: (m) => m.createAll(),
    // Runs once on a phone whose database has an older version.
    // In a transaction: if the app is stopped in the middle, nothing is
    // changed and the migration starts again at the next opening.
    onUpgrade: (m, from, to) => transaction(() async {
      if (from < 2) {
        await m.createTable(generations);
        await m.createIndex(coursesSubjectId);
        await m.createIndex(cardsCourseId);
        await m.createIndex(reviewsCardId);
        await m.createIndex(generationsSubjectId);
        await m.createIndex(generationsCourseId);
      } else if (from < 3) {
        // "else": createTable above already creates the current columns.
        await m.addColumn(generations, generations.calls);
      }
      // Drift also writes the version, but after the transaction: stopped just
      // between the two, the app would try to create the same table again.
      await customStatement('PRAGMA user_version = $to');
    }),
    // Runs at each opening. SQLite ignores foreign keys (and so the cascade
    // deletions) unless we switch them on for each connection.
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );

  /// In no particular order: CourseRepository sorts them by title.
  Stream<List<CourseRow>> watchCoursesOfSubject(int subjectId) {
    return (select(
      courses,
    )..where((c) => c.subjectId.equals(subjectId))).watch();
  }
}
