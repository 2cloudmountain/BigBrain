/// A subject, e.g. "Structures algébriques".
///
/// Immutable: all fields are final. To change a subject, the app asks the
/// repository to update the database, then receives a new Subject.
class Subject {
  const Subject({required this.id, required this.name});

  final int id;
  final String name;
}
