import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../data/repositories/subject_repository.dart';
import '../../domain/models/subject.dart';

/// ViewModel of the subjects screen.
///
/// It holds what the screen shows (the list, loading, error) and the actions
/// the screen can ask for (add, rename, delete). It knows no widget: the
/// screen listens to it and redraws itself each time notifyListeners is
/// called.
class SubjectsViewModel extends ChangeNotifier {
  /// Starts listening to the subjects right away. The first list arrives a
  /// moment later: until then, isLoading is true.
  SubjectsViewModel(this._repository) {
    _subscription = _repository.watchSubjects().listen(
      _onSubjects,
      onError: _onError,
    );
  }

  final SubjectRepository _repository;

  /// The link between this ViewModel and the Stream of subjects.
  /// Kept so that dispose can cancel it.
  late final StreamSubscription<List<Subject>> _subscription;

  // The state. Private (_): only this class can change it, the screen can
  // only read it through the getters below.
  List<Subject> _subjects = const [];
  bool _isLoading = true;
  Object? _error;

  /// The subjects to show, sorted by name.
  List<Subject> get subjects => _subjects;

  /// True until the first list has arrived.
  bool get isLoading => _isLoading;

  /// True if reading the subjects failed.
  bool get hasError => _error != null;

  /// Called by the Stream each time the subjects table changes, with the
  /// whole new list. Updates the state, then tells the screen to redraw.
  void _onSubjects(List<Subject> subjects) {
    _subjects = subjects;
    _isLoading = false;
    _error = null;
    notifyListeners();
  }

  /// Called by the Stream if reading the database fails.
  void _onError(Object error) {
    debugPrint('SubjectsViewModel: $error');
    _error = error;
    _isLoading = false;
    notifyListeners();
  }

  /// Adds a subject. Returns null if it worked, otherwise the message to
  /// show to the user.
  ///
  /// No notifyListeners here: the repository changes the database, the
  /// Stream sees it and calls _onSubjects with the new list.
  Future<String?> addSubject(String name) async {
    final cleanName = name.trim();
    final problem = _checkName(cleanName);
    if (problem != null) return problem;
    try {
      await _repository.addSubject(cleanName);
      return null;
    } on SubjectNameTakenException {
      return _nameTakenMessage(cleanName);
    } catch (error) {
      // Any other problem of the database: a message instead of a crash.
      debugPrint('SubjectsViewModel.addSubject: $error');
      return _saveFailedMessage;
    }
  }

  /// Renames a subject. Returns null if it worked, otherwise the message to
  /// show to the user. Same as addSubject: the Stream brings the new list.
  Future<String?> renameSubject(Subject subject, String newName) async {
    final cleanName = newName.trim();
    final problem = _checkName(cleanName);
    if (problem != null) return problem;
    try {
      await _repository.renameSubject(subject.id, cleanName);
      return null;
    } on SubjectNameTakenException {
      return _nameTakenMessage(cleanName);
    } catch (error) {
      debugPrint('SubjectsViewModel.renameSubject: $error');
      return _saveFailedMessage;
    }
  }

  /// Deletes a subject, with its courses and cards (cascade).
  /// The screen asks for confirmation BEFORE calling this method.
  /// Returns null if it worked, otherwise the message to show.
  Future<String?> deleteSubject(Subject subject) async {
    try {
      await _repository.deleteSubject(subject.id);
      return null;
    } catch (error) {
      debugPrint('SubjectsViewModel.deleteSubject: $error');
      return 'Impossible de supprimer la matière.';
    }
  }

  /// Returns a message if the name cannot be used, null if it is fine.
  String? _checkName(String cleanName) {
    if (cleanName.isEmpty) return 'Le nom ne peut pas être vide.';
    return null;
  }

  String _nameTakenMessage(String name) =>
      'Une matière s’appelle déjà « $name ».';

  static const _saveFailedMessage = 'Impossible d’enregistrer la matière.';

  /// Called when the screen disappears for good. Cancels the subscription:
  /// otherwise the Stream would keep calling _onSubjects on a ViewModel that
  /// nobody uses any more (and notifyListeners would fail after dispose).
  @override
  void dispose() {
    _subscription.cancel();
    super.dispose();
  }
}
