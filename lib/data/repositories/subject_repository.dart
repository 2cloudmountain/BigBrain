import 'package:drift/drift.dart';

import '../../domain/models/subject.dart';
import '../../domain/models/subject_contents.dart';
import '../../domain/models/subject_tree.dart';
import '../../domain/text/name_key.dart';
import '../services/database/app_database.dart';
import '../services/database/subject_subtree.dart';

/// Thrown when a subject would get the name of another subject of the same
/// folder.
class SubjectNameTakenException implements Exception {
  const SubjectNameTakenException(this.name);

  final String name;

  @override
  String toString() => 'SubjectNameTakenException: "$name" already exists.';
}

/// Thrown when a folder would be moved into itself, or into a folder that it
/// contains.
class SubjectMovedIntoItselfException implements Exception {
  const SubjectMovedIntoItselfException();
}

/// The only way for the rest of the app to read and change subjects, which are
/// the folders of the courses (see [Subject]).
///
/// It hides Drift: it receives and returns Subject models, never SubjectRow.
class SubjectRepository {
  SubjectRepository(this._db);

  final AppDatabase _db;

  /// The whole tree of folders, again each time one of them changes.
  Stream<SubjectTree> watchTree() =>
      _db.select(_db.subjects).watch().map(subjectTreeOf);

  /// The whole tree of folders, once.
  Future<SubjectTree> getTree() async =>
      subjectTreeOf(await _db.select(_db.subjects).get());

  /// What would be lost by deleting the folder [id], for the confirmation.
  /// Throws a [StateError] if it does not exist.
  ///
  /// "inside" lists the folder and those that it contains, at any depth: hence
  /// the -1. A generation has no course until its end, even if an error
  /// stopped it. Only the ids are read, never the texts.
  Future<SubjectContents> getContents(int id) async {
    final row = await _db
        .customSelect(
          '''
            WITH RECURSIVE inside(id) AS (
              SELECT ?1
              UNION
              SELECT s.id FROM subjects s JOIN inside ON s.parent_id = inside.id
            )
            SELECT
                (SELECT COUNT(*) - 1 FROM inside) AS subfolders,
                (SELECT COUNT(*) FROM courses
                  WHERE subject_id IN inside) AS courses,
                (SELECT COUNT(*) FROM cards
                  JOIN courses ON courses.id = cards.course_id
                  WHERE courses.subject_id IN inside) AS cards,
                (SELECT COUNT(*) FROM generations
                  WHERE subject_id IN inside
                  AND course_id IS NULL
                  AND cards_for_course_id IS NULL) AS unfinished_courses
            FROM subjects WHERE id = ?1
          ''',
          variables: [Variable.withInt(id)],
        )
        .getSingle();
    return (
      subfolders: row.read<int>('subfolders'),
      courses: row.read<int>('courses'),
      cards: row.read<int>('cards'),
      unfinishedCourses: row.read<int>('unfinished_courses'),
    );
  }

  /// One subject, again each time it changes (renaming), or null once it is
  /// deleted.
  Stream<Subject?> watchSubject(int id) {
    final query = _db.select(_db.subjects)..where((s) => s.id.equals(id));
    return query.watchSingleOrNull().map(
      (row) => row == null ? null : toSubject(row),
    );
  }

  /// One subject (e.g. for the title of the screen of its courses).
  Future<Subject> getSubject(int id) {
    final query = _db.select(_db.subjects)..where((s) => s.id.equals(id));
    return query.getSingle().then(toSubject);
  }

  /// True if at least one subject exists (used for the sample data).
  Future<bool> hasSubjects() async {
    final query = _db.select(_db.subjects)..limit(1);
    final rows = await query.get();
    return rows.isNotEmpty;
  }

  /// Adds a subject inside [parentId] (null: at the root) and returns its id.
  /// Throws SubjectNameTakenException if the name is already used there.
  Future<int> addSubject(String name, {int? parentId}) =>
      // In a transaction, here and below: nothing can take the name between
      // the check and the change.
      _db.transaction(() async {
        _checkNameIsFree(await getTree(), name, parentId: parentId);
        return _insert(name, parentId);
      });

  /// Returns the id of the subject called [name] inside [parentId] (null: at
  /// the root), and creates it if there is none. Names are compared with
  /// [nameKey].
  Future<int> findOrAddSubject(String name, {int? parentId}) =>
      _db.transaction(() async {
        final existing = _childNamed(await getTree(), name, parentId);
        return existing?.id ?? await _insert(name, parentId);
      });

  Future<int> _insert(String name, int? parentId) async {
    final id = await _db
        .into(_db.subjects)
        .insert(
          SubjectsCompanion.insert(name: name, parentId: Value(parentId)),
        );
    if (parentId == null) await fillBandColors(_db);
    return id;
  }

  /// Renames a subject.
  /// Throws SubjectNameTakenException if another subject of the same folder
  /// has this name.
  Future<void> renameSubject(int id, String newName) =>
      _db.transaction(() async {
        final subject = await getSubject(id);
        // Nothing to change. Without this, one of two folders already called
        // the same (see _childNamed) would be refused its own name.
        if (newName == subject.name) return;
        _checkNameIsFree(
          await getTree(),
          newName,
          parentId: subject.parentId,
          exceptId: id,
        );
        // A Companion with only "name": Drift updates this column and keeps
        // the others. Value(...) means "set this column to this value".
        await _update(id, SubjectsCompanion(name: Value(newName)));
      });

  /// Moves a subject, with everything it contains, into [parentId] (null: to
  /// the root).
  ///
  /// Throws SubjectMovedIntoItselfException if [parentId] is this subject or is
  /// inside it: they would no longer be linked to the root. Throws
  /// SubjectNameTakenException if the name is already used there.
  Future<void> moveSubject(int id, {required int? parentId}) =>
      _db.transaction(() async {
        final subject = await getSubject(id);
        if (parentId == subject.parentId) return; // As in renameSubject.
        final tree = await getTree();
        if (parentId != null && tree.isInside(parentId, id)) {
          throw const SubjectMovedIntoItselfException();
        }
        _checkNameIsFree(tree, subject.name, parentId: parentId, exceptId: id);
        // Its neighbors change: at the root, it gets a new color.
        await _update(
          id,
          SubjectsCompanion(
            parentId: Value(parentId),
            bandColor: const Value(null),
          ),
        );
        if (parentId == null) await fillBandColors(_db);
      });

  Future<void> _update(int id, SubjectsCompanion changes) =>
      (_db.update(_db.subjects)..where((s) => s.id.equals(id))).write(changes);

  /// Deletes a subject. Everything inside is deleted too: folders, courses,
  /// cards, reviews and generations (cascade, see tables.dart). The photos of
  /// the generations are deleted at the next launch (see
  /// GenerationRepository.deleteUnusedFiles).
  Future<void> deleteSubject(int id) async {
    await (_db.delete(_db.subjects)..where((s) => s.id.equals(id))).go();
  }

  static void _checkNameIsFree(
    SubjectTree tree,
    String name, {
    required int? parentId,
    int? exceptId,
  }) {
    final existing = _childNamed(tree, name, parentId, exceptId: exceptId);
    if (existing != null) throw SubjectNameTakenException(name);
  }

  /// The subject called [name] inside [parentId], or null.
  ///
  /// "analyse" is refused if "Analyse" exists: see [nameKey]. The comparison is
  /// done in Dart, because SQLite's lower() only knows the letters without
  /// accents ("È" would stay "È").
  ///
  /// An older version of the app could make two folders whose names only differ
  /// by the way an accent is stored. The one written exactly like [name] is
  /// then returned, else the first in the French order.
  static Subject? _childNamed(
    SubjectTree tree,
    String name,
    int? parentId, {
    int? exceptId,
  }) {
    final key = nameKey(name);
    final same = tree
        .childrenOf(parentId)
        .where((s) => s.id != exceptId && nameKey(s.name) == key);
    return same.where((s) => s.name == name).firstOrNull ?? same.firstOrNull;
  }
}
