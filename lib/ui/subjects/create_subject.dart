import 'package:flutter/foundation.dart';

import '../../data/repositories/subject_repository.dart';

const subjectSaveFailedMessage = 'Impossible d’enregistrer la matière.';

String subjectNameTakenMessage(String name) =>
    'Une matière s’appelle déjà « $name ».';

/// Returns a message if the name cannot be used, null if it is fine.
String? checkSubjectName(String cleanName) =>
    cleanName.isEmpty ? 'Le nom ne peut pas être vide.' : null;

/// Creates a subject. Returns its id, or the message to show to the user.
/// Shared by the subjects screen and the new course screen.
Future<({int? id, String? error})> createSubject(
  SubjectRepository repository,
  String name,
) async {
  final cleanName = name.trim();
  final problem = checkSubjectName(cleanName);
  if (problem != null) return (id: null, error: problem);
  try {
    return (id: await repository.addSubject(cleanName), error: null);
  } on SubjectNameTakenException {
    return (id: null, error: subjectNameTakenMessage(cleanName));
  } catch (error) {
    // Any other problem of the database: a message instead of a crash.
    debugPrint('createSubject: $error');
    return (id: null, error: subjectSaveFailedMessage);
  }
}
