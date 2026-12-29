import 'package:flutter/foundation.dart';

import '../../data/repositories/note_export_repository.dart';
import '../../domain/notes/note_export.dart';
import 'export_messages.dart';

enum NoteExportStage {
  loading,

  /// What would be written cannot be read, or no longer exists.
  failed,

  /// Everything is ready, nothing is written yet.
  summary,
  writing,

  /// Stopped by the user: what was written is being deleted.
  cancelling,
  done,
}

/// ViewModel of the export of folders to Obsidian.
class NoteExportViewModel extends ChangeNotifier {
  /// [subjectId]: the folder to export; null: all of them.
  NoteExportViewModel(this._repository, {this.subjectId}) {
    load();
  }

  final NoteExportRepository _repository;
  final int? subjectId;

  NoteExportStage _stage = NoteExportStage.loading;
  ExportPlan? _plan;
  String? _error;
  int _doneCount = 0;
  ExportResult? _result;
  bool _isPicking = false;
  bool _isDisposed = false;

  NoteExportStage get stage => _stage;

  /// What to say in the stage [NoteExportStage.failed].
  String? get error => _error;

  /// True if trying again can help. Not for a folder that no longer exists.
  bool get canRetry => _canRetry;
  bool _canRetry = false;

  /// null until it is loaded.
  ExportPlan? get plan => _plan;

  /// The name of the exported folder; null: all of them.
  String? get folderTitle =>
      subjectId == null ? null : _plan?.folders.first.title;

  /// The folder that the export creates.
  String get newFolderName => _repository.newFolderName;

  bool get canExport =>
      _stage == NoteExportStage.summary && _plan!.notes.isNotEmpty;

  /// Notes already written.
  int get doneCount => _doneCount;

  ExportResult? get result => _result;

  /// Prepares the summary. Again after an error, see [canRetry].
  Future<void> load() async {
    if (_stage == NoteExportStage.failed) {
      _stage = NoteExportStage.loading;
      _notify();
    }
    try {
      _plan = await _repository.plan(subjectId: subjectId);
      _stage = NoteExportStage.summary;
    } on ExportSourceGoneException {
      _fail('Ce dossier n’existe pas.');
    } catch (error) {
      debugPrint('NoteExportViewModel: ${error.runtimeType}');
      _fail('Impossible de lire les cours.', canRetry: true);
    }
    _notify();
  }

  void _fail(String message, {bool canRetry = false}) {
    _error = message;
    _canRetry = canRetry;
    _stage = NoteExportStage.failed;
  }

  /// Lets the user choose where to write, then writes everything, or nothing.
  /// Returns the message to show, or null.
  Future<String?> export() async {
    // Double tap: the first one is enough.
    if (_isPicking || !canExport) return null;
    _isPicking = true;
    try {
      final destination = await _repository.chooseFolder();
      if (destination == null || _isDisposed) return null;
      _doneCount = 0;
      _stage = NoteExportStage.writing;
      _notify();
      // Again: a course may have been finished by the AI since the summary.
      final plan = _plan = await _repository.plan(subjectId: subjectId);
      _result = await _repository.write(
        plan,
        destination,
        isCancelled: () => _isDisposed || _stage == NoteExportStage.cancelling,
        onProgress: (done) {
          _doneCount = done;
          _notify();
        },
      );
      _stage = NoteExportStage.done;
      return null;
    } on NotesCancelledException {
      return null;
    } on ExportSourceGoneException {
      _fail('Ce dossier n’existe plus.');
      return null;
    } catch (error) {
      debugPrint('NoteExportViewModel.export: ${error.runtimeType}');
      return exportErrorMessage(error);
    } finally {
      _isPicking = false;
      if (_stage == NoteExportStage.writing ||
          _stage == NoteExportStage.cancelling) {
        _stage = NoteExportStage.summary;
      }
      _notify();
    }
  }

  /// Stops the writing. What is already written is deleted.
  void cancel() {
    if (_stage != NoteExportStage.writing) return;
    _stage = NoteExportStage.cancelling;
    _notify();
  }

  void _notify() {
    if (!_isDisposed) notifyListeners();
  }

  @override
  void dispose() {
    // Also stops the writing, if there is one.
    _isDisposed = true;
    super.dispose();
  }
}
