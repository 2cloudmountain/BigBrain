/// A folder of the tree, e.g. "Semestre 1" or "Structures algébriques". It
/// contains courses and other folders.
///
/// Immutable: all fields are final. To change a subject, the app asks the
/// repository to update the database, then receives a new Subject.
class Subject {
  const Subject({required this.id, required this.name, this.parentId});

  final int id;
  final String name;

  /// Id of the folder that contains this one; null at the root.
  final int? parentId;
}
