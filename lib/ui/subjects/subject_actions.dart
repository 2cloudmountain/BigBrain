import 'package:flutter/foundation.dart';

import '../../data/repositories/subject_repository.dart';
import '../../domain/models/subject.dart';
import '../../domain/models/subject_contents.dart';

const _saveFailedMessage = 'Impossible d’enregistrer le dossier.';

String _nameTakenMessage(String name) =>
    'Un dossier s’appelle déjà « $name » ici.';

/// Returns a message if the name cannot be used, null if it is fine.
String? _checkName(String cleanName) =>
    cleanName.isEmpty ? 'Le nom ne peut pas être vide.' : null;

/// What the user can do with a folder, shared by the ViewModels of the screens
/// that show folders.
///
/// A mixin adds its methods to the classes that write "with SubjectActions".
/// The actions return null if all went well, otherwise the message to show.
/// They do not call notifyListeners: the repository changes the database, and
/// the Stream of the ViewModel brings the new tree.
mixin SubjectActions {
  SubjectRepository get subjectRepository;

  /// Creates a folder inside [parentId] (null: at the root).
  Future<String?> addSubject(String name, {int? parentId}) async =>
      (await createSubject(name, parentId: parentId)).error;

  /// Same as [addSubject], and also gives the id of the new folder.
  Future<({int? id, String? error})> createSubject(
    String name, {
    int? parentId,
  }) async {
    final cleanName = name.trim();
    final problem = _checkName(cleanName);
    if (problem != null) return (id: null, error: problem);
    try {
      final id = await subjectRepository.addSubject(
        cleanName,
        parentId: parentId,
      );
      return (id: id, error: null);
    } on SubjectNameTakenException {
      return (id: null, error: _nameTakenMessage(cleanName));
    } catch (error) {
      // Any other problem of the database: a message instead of a crash.
      debugPrint('createSubject: $error');
      return (id: null, error: _saveFailedMessage);
    }
  }

  Future<String?> renameSubject(Subject subject, String newName) async {
    final cleanName = newName.trim();
    final problem = _checkName(cleanName);
    if (problem != null) return problem;
    try {
      await subjectRepository.renameSubject(subject.id, cleanName);
      return null;
    } on SubjectNameTakenException {
      return _nameTakenMessage(cleanName);
    } catch (error) {
      debugPrint('renameSubject: $error');
      return _saveFailedMessage;
    }
  }

  /// Moves a folder and all it contains into [parentId] (null: to the root).
  Future<String?> moveSubject(Subject subject, int? parentId) async {
    try {
      await subjectRepository.moveSubject(subject.id, parentId: parentId);
      return null;
    } on SubjectNameTakenException {
      return _nameTakenMessage(subject.name);
    } catch (error) {
      debugPrint('moveSubject: $error');
      return 'Impossible de déplacer le dossier.';
    }
  }

  /// What would be lost by deleting [subject]; null if it cannot be read.
  Future<SubjectContents?> contentsOf(Subject subject) async {
    try {
      return await subjectRepository.getContents(subject.id);
    } catch (error) {
      debugPrint('contentsOf: $error');
      return null;
    }
  }

  /// Deletes a folder and all it contains (cascade).
  /// The screen asks for confirmation BEFORE calling this method.
  Future<String?> deleteSubject(Subject subject) async {
    try {
      await subjectRepository.deleteSubject(subject.id);
      return null;
    } catch (error) {
      debugPrint('deleteSubject: $error');
      return 'Impossible de supprimer le dossier.';
    }
  }
}
