import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../data/repositories/note_import_repository.dart';
import '../../data/repositories/subject_repository.dart';
import '../../domain/models/subject_tree.dart';
import '../../domain/notes/note_import.dart';

enum NoteImportStage {
  /// Choice of the folder and of the notes.
  choosing,

  /// Exploring the chosen folder, then reading the notes.
  reading,

  /// Everything is ready, nothing is saved yet.
  summary,
  saving,
  done,
}

/// ViewModel of the import of Obsidian notes.
class NoteImportViewModel extends ChangeNotifier {
  NoteImportViewModel(
    this._repository,
    SubjectRepository subjects, {
    this._destinationId,
  }) {
    _subscription = subjects.watchTree().listen((tree) {
      _tree = tree;
      _notify();
    }, onError: (Object error) => debugPrint('NoteImportViewModel: $error'));
  }

  final NoteImportRepository _repository;
  late final StreamSubscription<SubjectTree> _subscription;

  SubjectTree _tree = SubjectTree(const []);
  int? _destinationId;
  NoteImportStage _stage = NoteImportStage.choosing;
  bool _isPicking = false;
  bool _isDisposed = false;

  /// Changes with each reading: an old one must not come back after a cancel.
  int _reading = 0;
  int _doneCount = 0;
  int? _totalCount;

  String? _folderName;
  ReadNotes _read = (notes: const [], skipped: const []);
  bool _includesFolder = false;
  ImportPlan? _plan;
  ImportResult? _result;

  NoteImportStage get stage => _stage;

  /// The folder that receives everything; null: the root of the app.
  int? get destinationId => _destinationId;

  String get destinationName =>
      _tree.pathTo(_destinationId ?? -1).lastOrNull?.name ?? 'Tout en haut';

  String get destinationDetail => _destinationId == null
      ? 'Avec les dossiers principaux'
      : 'Dossiers / ${_tree.pathLabel(_destinationId!)}';

  /// Files done, and their number once the folder is explored.
  int get doneCount => _doneCount;
  int? get totalCount => _totalCount;

  /// The chosen folder; null if the user chose files.
  String? get folderName => _folderName;

  /// True to create the chosen folder too, and not only what it contains.
  bool get includesFolder => _folderName != null && (_includesFolder || _must);

  /// A course needs a folder. Notes placed directly in the chosen folder
  /// cannot go to the root of the app without it.
  bool get _must => _destinationId == null && _hasNotesAtTop;
  bool get _hasNotesAtTop => _read.notes.any((note) => note.folders.isEmpty);

  /// False if there is only one possibility.
  bool get canExcludeFolder => !_must;

  /// null while it is being computed.
  ImportPlan? get plan => _plan;

  List<SkippedFile> get skipped => _read.skipped;

  List<String> get missingImages => [
    for (final note in _read.notes) ...note.missingImages,
  ];

  bool get canSave =>
      _stage == NoteImportStage.summary && (_plan?.courses.isNotEmpty ?? false);

  ImportResult? get result => _result;

  /// True if files can be chosen: they do not bring a folder with them.
  bool get canReceiveFiles => _destinationId != null;

  /// True if leaving would stop something, or forget what was read.
  bool get hasWorkToLose =>
      _stage != NoteImportStage.choosing && _stage != NoteImportStage.done;

  Future<void> selectDestination(int? id) async {
    _destinationId = id;
    if (_stage == NoteImportStage.summary) await _makePlan();
    _notify();
  }

  Future<void> setIncludesFolder(bool value) async {
    _includesFolder = value;
    await _makePlan();
  }

  /// Lets the user choose files, then reads them. Returns the message to show,
  /// or null.
  Future<String?> chooseFiles() => _choose(() async {
    final files = await _repository.chooseFiles();
    if (files.isEmpty) return null;
    return (
      name: null,
      list: () async => (files: files, unreadable: const <String>[]),
    );
  });

  /// Same as [chooseFiles], for a folder and all it contains.
  Future<String?> chooseFolder() => _choose(() async {
    final folder = await _repository.chooseFolder();
    return folder == null ? null : (name: folder.name, list: folder.list);
  });

  Future<String?> _choose(
    Future<
      ({
        String? name,
        Future<({List<NoteFile> files, List<String> unreadable})> Function()
        list,
      })?
    >
    Function()
    pick,
  ) async {
    // Double tap: the first one is enough.
    if (_isPicking || _stage != NoteImportStage.choosing) return null;
    _isPicking = true;
    final reading = ++_reading;
    bool isCancelled() => _isDisposed || reading != _reading;
    String? message;
    try {
      _repository.start(this);
      final chosen = await pick();
      if (chosen == null || isCancelled()) return null;
      _stage = NoteImportStage.reading;
      _doneCount = 0;
      _totalCount = null;
      _notify();

      final (:files, :unreadable) = await chosen.list();
      if (isCancelled()) return null;
      if (files.isEmpty && unreadable.isEmpty) {
        return message = 'Aucune note .md dans ce dossier.';
      }
      _totalCount = files.length;
      _notify();
      final read = await _repository.read(
        files,
        isCancelled: isCancelled,
        onProgress: (done) {
          _doneCount = done;
          _notify();
        },
      );
      if (isCancelled()) return null;
      _folderName = chosen.name;
      _read = (
        notes: read.notes,
        skipped: [
          ...read.skipped,
          for (final path in unreadable)
            (path: path, problem: NoteProblem.unreadable),
        ],
      );
      // A folder that only contains folders is most likely a whole vault: its
      // name means nothing in the app.
      _includesFolder = _hasNotesAtTop;
      _stage = NoteImportStage.summary;
      await _makePlan();
      return null;
    } on NotesCancelledException {
      return null;
    } on ImportInProgressException {
      return message =
          'Une sauvegarde est en cours d’import. Réessayez dans un instant.';
    } on TooManyNotesException {
      return message =
          'Il y a trop de notes à la fois. Choisissez un sous-dossier.';
    } catch (error) {
      debugPrint('NoteImportViewModel: ${error.runtimeType}');
      message = 'Impossible de lire ces notes. Rien n’a été changé.';
      // Stopped by the user: the error no longer matters.
      return isCancelled() ? null : message;
    } finally {
      // After a cancel, another choice may already have started.
      if (!isCancelled()) {
        _isPicking = false;
        if (message != null) _stage = NoteImportStage.choosing;
        // Nothing was read: a backup can be imported again.
        if (_stage == NoteImportStage.choosing) _repository.stop(this);
        _notify();
      }
    }
  }

  /// Stops the reading, and goes back to the choice.
  void cancelReading() {
    if (_stage != NoteImportStage.reading) return;
    _reading++;
    _isPicking = false;
    _stage = NoteImportStage.choosing;
    _repository.stop(this);
    unawaited(_repository.cancelListing().catchError((Object _) {}));
    _notify();
  }

  List<ImportedNote> get _notes {
    final folder = includesFolder ? _folderName : null;
    if (folder == null) return _read.notes;
    return [
      for (final note in _read.notes)
        ImportedNote(
          folders: [folder, ...note.folders],
          title: note.title,
          content: note.content,
          missingImages: note.missingImages,
        ),
    ];
  }

  Future<void> _makePlan() async {
    _plan = null;
    _notify();
    final destinationId = _destinationId;
    final includesFolder = this.includesFolder;
    try {
      final plan = await _repository.plan(_notes, destinationId: destinationId);
      // Another choice was made meanwhile: its own plan is coming.
      if (destinationId != _destinationId ||
          includesFolder != this.includesFolder) {
        return;
      }
      _plan = plan;
    } on DestinationGoneException {
      _destinationId = null;
      // Files alone have nowhere to go any more: a folder must be chosen.
      if (_folderName != null) return _makePlan();
    }
    _notify();
  }

  /// Saves everything, or nothing. [needsChoice]: courses already exist, and
  /// [choice] does not say what to do with them.
  Future<({bool needsChoice, String? error})> save([
    ConflictChoice? choice,
  ]) async {
    if (!canSave) return (needsChoice: false, error: null);
    _stage = NoteImportStage.saving;
    _notify();
    try {
      _result = await _repository.save(
        _notes,
        destinationId: _destinationId,
        choice: choice,
      );
      _stage = NoteImportStage.done;
      _repository.stop(this);
      return (needsChoice: false, error: null);
    } on UnansweredConflictsException {
      _stage = NoteImportStage.summary;
      await _makePlan();
      return (needsChoice: true, error: null);
    } on DestinationGoneException {
      _stage = NoteImportStage.summary;
      await _makePlan();
      return (
        needsChoice: false,
        error: 'Le dossier choisi n’existe plus. Rien n’a été importé.',
      );
    } catch (error) {
      debugPrint('NoteImportViewModel.save: ${error.runtimeType}');
      _stage = NoteImportStage.summary;
      return (
        needsChoice: false,
        error: 'L’import a échoué. Rien n’a été changé.',
      );
    } finally {
      _notify();
    }
  }

  void _notify() {
    if (!_isDisposed) notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;
    cancelReading();
    _repository.stop(this);
    _subscription.cancel();
    super.dispose();
  }
}
