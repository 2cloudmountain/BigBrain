import 'package:drift/drift.dart';

import '../../../domain/models/band_color.dart';
import '../../../domain/models/subject.dart';
import '../../../domain/models/subject_tree.dart';
import 'app_database.dart';

/// Converts one database row into a domain model.
Subject toSubject(SubjectRow row) => Subject(
  id: row.id,
  name: row.name,
  parentId: row.parentId,
  bandColor: row.bandColor,
);

/// The tree made of all the [rows] of the subjects table.
SubjectTree subjectTreeOf(List<SubjectRow> rows) =>
    SubjectTree(rows.map(toSubject));

/// Gives a color to the main folders that have none (see [missingBandColors]).
/// To call in the transaction that added them.
Future<void> fillBandColors(AppDatabase db) async {
  final tree = subjectTreeOf(await db.select(db.subjects).get());
  for (final MapEntry(key: id, value: color) in missingBandColors(
    tree.childrenOf(null),
  ).entries) {
    await (db.update(db.subjects)..where((s) => s.id.equals(id))).write(
      SubjectsCompanion(bandColor: Value(color)),
    );
  }
}

/// True if [subjectId] is the folder [rootId] or a folder inside it, at any
/// depth. Used to filter the courses and cards of a whole folder.
///
/// Drift has no Dart code for a recursive query, so this part is in SQL. It
/// starts with the folder itself, then adds the children of the folders
/// already found, until there are no more. SQLite does it once per query, not
/// once per row.
///
/// watchedTables: the Streams also emit again when a folder is moved.
Expression<bool> isInSubtree(
  AppDatabase db,
  Expression<int> subjectId,
  int rootId,
) => subjectId.isInExp([
  CustomExpression(
    'WITH RECURSIVE subtree(id) AS ('
    'SELECT $rootId '
    'UNION '
    'SELECT s.id FROM subjects s JOIN subtree ON s.parent_id = subtree.id'
    ') SELECT id FROM subtree',
    watchedTables: [db.subjects],
  ),
]);
