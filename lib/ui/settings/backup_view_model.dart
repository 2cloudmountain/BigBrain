import 'package:flutter/foundation.dart';

import '../../data/repositories/backup_repository.dart';

enum BackupTask { exporting, importing }

/// ViewModel of the backup rows of the settings screen.
class BackupViewModel extends ChangeNotifier {
  BackupViewModel(this._repository);

  final BackupRepository _repository;

  BackupTask? _task;
  Backup? _chosen;
  bool _isDisposed = false;

  /// What is being done, null if nothing.
  BackupTask? get task => _task;

  /// The backup waiting for the confirmation of the user.
  Backup? get chosen => _chosen;

  /// Returns the message to show, null if there is nothing to say.
  Future<String?> export(BackupDestination destination) async {
    var saved = false;
    final error = await _run(
      BackupTask.exporting,
      () async => saved = await _repository.export(destination),
    );
    return error ?? (saved ? 'Sauvegarde enregistrée.' : null);
  }

  /// Lets the user choose a file: it is then in [chosen], unless they gave up.
  /// Returns null if there was no problem, otherwise the message to show.
  Future<String?> chooseFile() {
    _chosen = null;
    return _run(
      BackupTask.importing,
      () async => _chosen = await _repository.choose(),
    );
  }

  /// Replaces all the data by [chosen]. Returns null if it worked, otherwise
  /// the message to show.
  Future<String?> restore() {
    final backup = _chosen!;
    forgetChosen();
    return _run(BackupTask.importing, () => _repository.restore(backup));
  }

  /// To call when the user gives up. The settings screen stays alive behind
  /// the other tabs: it would keep the whole backup in memory.
  void forgetChosen() => _chosen = null;

  Future<String?> _run(BackupTask task, Future<void> Function() action) async {
    if (_task != null) return null;
    _task = task;
    _notify();
    try {
      await action();
      return null;
    } on ImportInProgressException {
      return 'Des notes sont en cours d’import. Terminez ou annulez cet '
          'import, puis recommencez.';
    } on CourseInPreparationException catch (error) {
      if (error.cardsOnly) {
        return 'Des fiches sont en préparation. Attendez la fin ou '
            'abandonnez-les, puis recommencez.';
      }
      return 'Un cours est en préparation. Attendez la fin ou abandonnez-le, '
          'puis recommencez.';
    } on AnswerArrivingException {
      return 'L’IA est en train de répondre dans le Tchat. Attendez la fin ou '
          'arrêtez-la, puis recommencez.';
    } on BackupException catch (error) {
      debugPrint('BackupViewModel: $error');
      return switch (error.problem) {
        BackupProblem.unreadable =>
          'Ce fichier n’est pas une sauvegarde BigBrain, ou il est incomplet. '
              'Rien n’a été changé.',
        BackupProblem.tooRecent =>
          'Cette sauvegarde vient d’une version plus récente de l’app. '
              'Mettez l’app à jour, puis recommencez.',
        BackupProblem.tooLarge =>
          'Cette sauvegarde est trop grosse pour être importée. '
              'Rien n’a été changé.',
        BackupProblem.damaged =>
          'Cette sauvegarde est abîmée. Rien n’a été changé : essayez avec un '
              'autre fichier.',
      };
    } on InterruptedSaveException {
      return 'La sauvegarde n’a pas pu être écrite jusqu’au bout. Si elle '
          'remplaçait une ancienne sauvegarde, celle-ci est peut-être '
          'inutilisable. Libérez de l’espace, puis recommencez.';
    } catch (error) {
      // Only the type: the text could quote the content of a card.
      debugPrint('BackupViewModel.${task.name}: ${error.runtimeType}');
      return switch (task) {
        BackupTask.exporting => 'Impossible de créer la sauvegarde. Réessayez.',
        BackupTask.importing =>
          'Impossible d’importer ce fichier. Rien n’a été changé.',
      };
    } finally {
      _task = null;
      _notify();
    }
  }

  void _notify() {
    if (!_isDisposed) notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }
}
