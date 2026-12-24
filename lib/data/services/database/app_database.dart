import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import '../../../domain/models/card_flag.dart';
import '../../../domain/models/card_type.dart';
import 'tables.dart';

// "part" glues the generated file to this one: they form a single library,
// so the generated class _$AppDatabase can be used below.
// The generated file needs the enums, hence the two imports above.
part 'app_database.g.dart';

/// The local SQLite database of the app.
@DriftDatabase(tables: [Subjects, Courses, Cards, Reviews])
class AppDatabase extends _$AppDatabase {
  /// In the app: AppDatabase() opens the file on the phone.
  /// In tests: AppDatabase(NativeDatabase.memory()) uses a database in RAM,
  /// empty at each test and deleted at the end.
  AppDatabase([QueryExecutor? executor])
    : super(executor ?? driftDatabase(name: 'big_brain'));

  /// Version of the table structure. Each change of the tables will increase
  /// it and add a migration (first one: the generations table in step 3.3).
  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    // Runs only once, when the database file does not exist yet.
    onCreate: (m) => m.createAll(),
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
