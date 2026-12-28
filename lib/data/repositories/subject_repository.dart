import 'package:drift/drift.dart';

import '../../domain/models/subject.dart';
import '../../domain/models/subject_contents.dart';
import '../../domain/models/subject_tree.dart';
import '../../domain/text/french_order.dart';
import '../services/database/app_database.dart';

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

  /// All subjects of every folder, sorted by name. Emits a new list each time the subjects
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

  /// The whole tree of folders, again each time one of them changes.
  Stream<SubjectTree> watchTree() => _db
      .select(_db.subjects)
      .watch()
      .map((rows) => SubjectTree(rows.map(_toSubject)));

  Future<SubjectTree> _getTree() async =>
      SubjectTree((await _db.select(_db.subjects).get()).map(_toSubject));

  /// The folders directly inside [parentId] (null: the roots), in the French
  /// order.
  Stream<List<Subject>> watchChildren(int? parentId) =>
      watchTree().map((tree) => tree.childrenOf(parentId));

  /// From the root to the folder [id], both included, for the path shown above
  /// a screen. Empty once the folder is deleted.
  Stream<List<Subject>> watchPath(int id) =>
      watchTree().map((tree) => tree.pathTo(id));

  /// What each folder contains, by id. Emits again when a folder, a course or
  /// a card is added, moved or deleted.
  Stream<Map<int, SubjectContents>> watchContents() =>
      _contents().watch().map((rows) => Map.fromEntries(rows.map(_toContents)));

  /// What would be lost by deleting the folder [id], for the confirmation.
  /// Throws a [StateError] if it does not exist.
  Future<SubjectContents> getContents(int id) async =>
      _toContents(await _contents(id).getSingle()).value;

  /// One row per folder, or only the folder [id].
  ///
  /// "inside" lists every pair (folder, folder that it contains at any depth),
  /// itself included: hence the -1. Only the ids are read, never the texts.
  Selectable<QueryRow> _contents([int? id]) => _db.customSelect(
    '''
      WITH RECURSIVE inside(root, id) AS (
        SELECT id, id FROM subjects ${id == null ? '' : 'WHERE id = ?'}
        UNION
        SELECT inside.root, s.id
        FROM subjects s JOIN inside ON s.parent_id = inside.id
      )
      SELECT inside.root AS root,
          COUNT(DISTINCT inside.id) - 1 AS subfolders,
          COUNT(DISTINCT courses.id) AS courses,
          COUNT(cards.id) AS cards
      FROM inside
      LEFT JOIN courses ON courses.subject_id = inside.id
      LEFT JOIN cards ON cards.course_id = courses.id
      GROUP BY inside.root
    ''',
    variables: [if (id != null) Variable.withInt(id)],
    readsFrom: {_db.subjects, _db.courses, _db.cards},
  );

  static MapEntry<int, SubjectContents> _toContents(QueryRow row) =>
      MapEntry(row.read<int>('root'), (
        subfolders: row.read<int>('subfolders'),
        courses: row.read<int>('courses'),
        cards: row.read<int>('cards'),
      ));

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

  /// Adds a subject inside [parentId] (null: at the root) and returns its id.
  /// Throws SubjectNameTakenException if the name is already used there.
  Future<int> addSubject(String name, {int? parentId}) =>
      // In a transaction, here and below: nothing can take the name between
      // the check and the change.
      _db.transaction(() async {
        _checkNameIsFree(await _getTree(), name, parentId: parentId);
        return _insert(name, parentId);
      });

  /// Returns the id of the subject called [name] inside [parentId] (null: at
  /// the root), and creates it if there is none. Capitals are ignored.
  Future<int> findOrAddSubject(String name, {int? parentId}) =>
      _db.transaction(() async {
        final existing = _childNamed(await _getTree(), name, parentId);
        return existing?.id ?? await _insert(name, parentId);
      });

  Future<int> _insert(String name, int? parentId) => _db
      .into(_db.subjects)
      .insert(SubjectsCompanion.insert(name: name, parentId: Value(parentId)));

  /// Renames a subject.
  /// Throws SubjectNameTakenException if another subject of the same folder
  /// has this name.
  Future<void> renameSubject(int id, String newName) =>
      _db.transaction(() async {
        final subject = await getSubject(id);
        _checkNameIsFree(
          await _getTree(),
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
        final tree = await _getTree();
        if (parentId != null && tree.isInside(parentId, id)) {
          throw const SubjectMovedIntoItselfException();
        }
        _checkNameIsFree(tree, subject.name, parentId: parentId, exceptId: id);
        await _update(id, SubjectsCompanion(parentId: Value(parentId)));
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
  /// Capitals are ignored: "analyse" is refused if "Analyse" exists. The
  /// comparison is done in Dart, because SQLite's lower() only knows the
  /// letters without accents ("È" would stay "È").
  static Subject? _childNamed(
    SubjectTree tree,
    String name,
    int? parentId, {
    int? exceptId,
  }) {
    final lowerName = name.toLowerCase();
    return tree
        .childrenOf(parentId)
        .where((s) => s.id != exceptId && s.name.toLowerCase() == lowerName)
        .firstOrNull;
  }

  /// Converts one database row into a domain model.
  static Subject _toSubject(SubjectRow row) {
    return Subject(id: row.id, name: row.name, parentId: row.parentId);
  }
}
