import 'package:drift/drift.dart';

import '../../domain/models/subject.dart';
import '../../domain/text/french_order.dart';
import '../services/database/app_database.dart';

/// Thrown when a subject would get a name that another subject already has.
class SubjectNameTakenException implements Exception {
  const SubjectNameTakenException(this.name);

  final String name;

  @override
  String toString() => 'SubjectNameTakenException: "$name" already exists.';
}

/// The only way for the rest of the app to read and change subjects.
///
/// It hides Drift: it receives and returns Subject models, never SubjectRow.
class SubjectRepository {
  SubjectRepository(this._db);

  final AppDatabase _db;

  /// All subjects sorted by name. Emits a new list each time the subjects
  /// table changes (insertion, renaming, deletion).
  ///
  /// Sorted in Dart: SQLite does not know the French order (see
  /// [compareFrench]).
  Stream<List<Subject>> watchSubjects() {
    // The first map works on the Stream (one list per change), the second on
    // the list (one Subject per row).
    return _db
        .select(_db.subjects)
        .watch()
        .map(
          (rows) =>
              rows.map(_toSubject).toList()
                ..sort((a, b) => compareFrench(a.name, b.name)),
        );
  }

  /// One subject, again each time it changes (renaming), or null once it is
  /// deleted.
  Stream<Subject?> watchSubject(int id) {
    final query = _db.select(_db.subjects)..where((s) => s.id.equals(id));
    return query.watchSingleOrNull().map(
      (row) => row == null ? null : _toSubject(row),
    );
  }

  /// One subject (e.g. for the title of the screen of its courses).
  Future<Subject> getSubject(int id) {
    final query = _db.select(_db.subjects)..where((s) => s.id.equals(id));
    return query.getSingle().then(_toSubject);
  }

  /// True if at least one subject exists (used for the sample data).
  Future<bool> hasSubjects() async {
    final query = _db.select(_db.subjects)..limit(1);
    final rows = await query.get();
    return rows.isNotEmpty;
  }

  /// Adds a subject and returns its id.
  /// Throws SubjectNameTakenException if the name is already used.
  Future<int> addSubject(String name) async {
    await _checkNameIsFree(name);
    return _db.into(_db.subjects).insert(SubjectsCompanion.insert(name: name));
  }

  /// Renames a subject.
  /// Throws SubjectNameTakenException if another subject has this name.
  Future<void> renameSubject(int id, String newName) async {
    await _checkNameIsFree(newName, exceptId: id);
    // A Companion with only "name": Drift updates this column and keeps the
    // others. Value(...) means "set this column to this value".
    await (_db.update(_db.subjects)..where((s) => s.id.equals(id))).write(
      SubjectsCompanion(name: Value(newName)),
    );
  }

  /// Deletes a subject. Its courses, cards and reviews are deleted too
  /// (cascade, see tables.dart).
  Future<void> deleteSubject(int id) async {
    await (_db.delete(_db.subjects)..where((s) => s.id.equals(id))).go();
  }

  /// The database also refuses a duplicate name (unique), but checking first
  /// gives a clear error that the screen can show, without knowing SQLite.
  ///
  /// Capitals are ignored: "analyse" is refused if "Analyse" exists. The
  /// comparison is done in Dart, because SQLite's lower() only knows the
  /// letters without accents ("È" would stay "È"). Reading all the subjects
  /// is fine: there are only a few dozen.
  Future<void> _checkNameIsFree(String name, {int? exceptId}) async {
    final lowerName = name.toLowerCase();
    final rows = await _db.select(_db.subjects).get();
    final taken = rows.any(
      (row) => row.id != exceptId && row.name.toLowerCase() == lowerName,
    );
    if (taken) throw SubjectNameTakenException(name);
  }

  /// Converts one database row into a domain model.
  static Subject _toSubject(SubjectRow row) {
    return Subject(id: row.id, name: row.name);
  }
}
