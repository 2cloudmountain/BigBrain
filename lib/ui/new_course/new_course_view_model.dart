import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart' show XFile;

import '../../data/repositories/page_repository.dart';
import '../../data/repositories/subject_repository.dart';
import '../../domain/models/ai_request.dart';
import '../../domain/models/document_kind.dart';
import '../../domain/models/generation_output.dart';
import '../../domain/models/subject.dart';
import '../../domain/models/subject_tree.dart';
import '../../domain/use_cases/course_generator.dart';
import '../core/photo_adding.dart';
import '../core/photo_turns.dart';

/// ViewModel of the new course screen: the subject, the kind of document and
/// the pages to send.
///
/// The actions return null if all went well, otherwise the message to show.
class NewCourseViewModel extends ChangeNotifier {
  /// [subjectId]: the folder selected at first, if any.
  NewCourseViewModel(
    SubjectRepository subjectRepository,
    this._pages,
    this._generator, {
    this._subjectId,
  }) {
    _subscription = subjectRepository.watchTree().listen(
      _onTree,
      onError: (Object error) {
        debugPrint('NewCourseViewModel: $error');
        _hasSubjectsError = true;
        notifyListeners();
      },
    );
  }

  final PageRepository _pages;
  final CourseGenerator _generator;
  late final StreamSubscription<SubjectTree> _subscription;

  SubjectTree? _tree;
  bool _hasSubjectsError = false;
  int? _subjectId;
  DocumentKind _kind = DocumentKind.course;
  GenerationOutput? _chosenOutput;
  List<AiFile> _files = const [];
  late final _turns = PhotoTurns(
    turnPhoto: _pages.turnPhoto,
    photos: () => _files,
    onTurned: (turned) => _files = replacePhoto(_files, turned),
    onChanged: _notify,
  );
  String? _pdfName;
  int _toPrepare = 0;
  bool _isPicking = false;
  bool _isSending = false;
  bool _isDisposed = false;

  /// What to do when no subject is chosen, null while they are being read.
  String? get subjectHint => switch (_tree?.inOrder) {
    _ when _hasSubjectsError => 'Impossible de lire les dossiers.',
    null => null,
    [] => 'Créez d’abord un dossier.',
    _ => 'Choisissez un dossier.',
  };

  /// From the root to the chosen folder. Empty if there is none, or while a
  /// folder just created has not arrived yet.
  List<Subject> get _path => switch (_subjectId) {
    null => const [],
    final id => _tree?.pathTo(id) ?? const [],
  };

  int? get subjectId => _path.lastOrNull?.id;
  String? get subjectName => _path.lastOrNull?.name;

  /// Where the chosen folder is, e.g. "Semestre 1 / Analyse". Null at the root.
  String? get parentPath => switch (_path.lastOrNull?.parentId) {
    null => null,
    final id => _tree?.pathLabel(id),
  };

  /// What the pages are.
  DocumentKind get kind => _kind;

  /// What to make from the pages. Until the user chooses: an exam or exercises
  /// are mostly used to practise, so without cards.
  GenerationOutput get output =>
      _chosenOutput ??
      (_kind.isCorrection
          ? GenerationOutput.textOnly
          : GenerationOutput.textAndCards);

  /// The photos in order, or a single PDF.
  List<AiFile> get files => _files;

  /// The name of the PDF, null if there is none.
  String? get pdfName => _pdfName;

  /// How many photos are still being shrunk.
  int get toPrepare => _toPrepare;

  bool get isSending => _isSending;

  bool get _isBusy => _isPicking || _isSending;

  /// Photos or one PDF, never both.
  bool get canAddPhotos => !_isBusy && _pdfName == null;
  bool get canAddPdf => !_isBusy && _files.isEmpty;
  bool get canChooseKind => !_isSending;
  bool get canSend =>
      !_isBusy && !_turns.isTurning && _files.isNotEmpty && subjectId != null;

  void _onTree(SubjectTree tree) {
    _tree = tree;
    _hasSubjectsError = false;
    // Only one possible choice: no need to ask.
    if (tree.inOrder.length == 1) _subjectId ??= tree.inOrder.single.id;
    notifyListeners();
  }

  void selectSubject(int? id) {
    _subjectId = id;
    notifyListeners();
  }

  void selectKind(DocumentKind kind) {
    if (!canChooseKind) return;
    _kind = kind;
    notifyListeners();
  }

  void selectOutput(GenerationOutput output) {
    if (!canChooseKind) return;
    _chosenOutput = output;
    notifyListeners();
  }

  /// See PagePicker.
  static const photoAsker = 'new-course';

  /// To call once, when the screen opens: see PagePicker.recoverPhotos.
  Future<String?> recoverPhotos() =>
      _addPhotos(() => _pages.recoverPhotos(photoAsker));

  Future<String?> takePhoto() => _addPhotos(() => _pages.takePhoto(photoAsker));

  Future<String?> choosePhotos() =>
      _addPhotos(() => _pages.choosePhotos(photoAsker));

  Future<String?> _addPhotos(Future<List<XFile>> Function() pick) async {
    if (!canAddPhotos) return null;
    _isPicking = true;
    _notify();
    final error = await addPhotos(
      pick: pick,
      prepare: _pages.preparePhoto,
      onToPrepare: (count) {
        _toPrepare = count;
        _notify();
      },
      onReady: (file) => _files = [..._files, file],
      isClosed: () => _isDisposed,
    );
    _isPicking = false;
    _toPrepare = 0;
    _notify();
    return error;
  }

  Future<String?> choosePdf() async {
    if (!canAddPdf) return null;
    _isPicking = true;
    _notify();
    try {
      final pdf = await _pages.choosePdf();
      if (pdf != null) {
        _files = [pdf.file];
        _pdfName = pdf.name;
      }
      return null;
    } on UnusablePdfException catch (error) {
      return error.isTooLarge
          ? 'Ce PDF est trop lourd '
                '(${PageRepository.maxPdfMegabytes} Mo au maximum).'
          : 'Ce fichier n’est pas un PDF lisible.';
    } catch (error) {
      debugPrint('NewCourseViewModel: $error');
      return 'Impossible d’ouvrir ce PDF.';
    } finally {
      _isPicking = false;
      _notify();
    }
  }

  /// Moves a photo. [to] is its final place in the list.
  void moveFile(int from, int to) {
    final files = [..._files];
    files.insert(to, files.removeAt(from));
    _files = files;
    notifyListeners();
  }

  /// How to draw the original of a photo. See PhotoTurns.shownTurns.
  int shownTurns(AiFile photo) => _turns.shownTurns(photo);

  /// Turns a photo a quarter turn clockwise.
  Future<String?> turnPhoto(AiFile photo) async =>
      _isSending || _pdfName != null ? null : _turns.turn(photo);

  void removeFile(AiFile file) {
    _turns.forget(file);
    _files = _files.where((other) => other.original != file.original).toList();
    _pdfName = null;
    notifyListeners();
  }

  /// Saves the pages and starts the generation. Returns its id, or the
  /// message to show.
  Future<({int? id, String? error})> send() async {
    final subjectId = this.subjectId;
    if (!canSend || subjectId == null) return (id: null, error: null);
    _isSending = true;
    _notify();
    try {
      final id = await _generator.start(
        subjectId: subjectId,
        files: _files,
        kind: _kind,
        output: output,
      );
      // Still "sending": the screen is about to be replaced.
      return (id: id, error: null);
    } catch (error) {
      debugPrint('NewCourseViewModel.send: $error');
      _isSending = false;
      _notify();
      return (
        id: null,
        error: 'Impossible d’enregistrer les pages sur le téléphone.',
      );
    }
  }

  void _notify() {
    if (!_isDisposed) notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;
    _turns.close();
    _subscription.cancel();
    super.dispose();
  }
}
