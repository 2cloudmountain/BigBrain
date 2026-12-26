import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart' show XFile;

import '../../data/repositories/page_repository.dart';
import '../../data/repositories/subject_repository.dart';
import '../../domain/models/ai_request.dart';
import '../../domain/models/subject.dart';
import '../../domain/use_cases/course_generator.dart';
import '../subjects/create_subject.dart';

/// ViewModel of the new course screen: the subject and the pages to send.
///
/// The actions return null if all went well, otherwise the message to show.
class NewCourseViewModel extends ChangeNotifier {
  NewCourseViewModel(this._subjectRepository, this._pages, this._generator) {
    _subscription = _subjectRepository.watchSubjects().listen(
      _onSubjects,
      onError: (Object error) {
        debugPrint('NewCourseViewModel: $error');
        _hasSubjectsError = true;
        notifyListeners();
      },
    );
  }

  final SubjectRepository _subjectRepository;
  final PageRepository _pages;
  final CourseGenerator _generator;
  late final StreamSubscription<List<Subject>> _subscription;

  List<Subject>? _subjects;
  bool _hasSubjectsError = false;
  int? _subjectId;
  List<AiFile> _files = const [];
  String? _pdfName;
  int _toPrepare = 0;
  bool _isPicking = false;
  bool _isSending = false;
  bool _isDisposed = false;

  List<Subject> get subjects => _subjects ?? const [];

  /// What to do when no subject is chosen, null while they are being read.
  String? get subjectHint => switch (_subjects) {
    _ when _hasSubjectsError => 'Impossible de lire les matières.',
    null => null,
    [] => 'Créez d’abord une matière.',
    _ => 'Choisissez une matière.',
  };

  /// The chosen subject. null if there is none, or while a subject just
  /// created is not in [subjects] yet.
  int? get subjectId =>
      subjects.any((subject) => subject.id == _subjectId) ? _subjectId : null;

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
  bool get canSend => !_isBusy && _files.isNotEmpty && subjectId != null;

  void _onSubjects(List<Subject> subjects) {
    _subjects = subjects;
    _hasSubjectsError = false;
    // Only one possible choice: no need to ask.
    if (subjects.length == 1) _subjectId ??= subjects.single.id;
    notifyListeners();
  }

  void selectSubject(int? id) {
    _subjectId = id;
    notifyListeners();
  }

  /// Creates a subject and selects it.
  Future<String?> addSubject(String name) async {
    final (:id, :error) = await createSubject(_subjectRepository, name);
    if (id != null && !_isDisposed) selectSubject(id);
    return error;
  }

  /// To call once, when the screen opens: see PagePicker.recoverPhotos.
  Future<String?> recoverPhotos() => _addPhotos(_pages.recoverPhotos);

  Future<String?> takePhoto() => _addPhotos(_pages.takePhoto);

  Future<String?> choosePhotos() => _addPhotos(_pages.choosePhotos);

  Future<String?> _addPhotos(Future<List<XFile>> Function() pick) async {
    if (!canAddPhotos) return null;
    _isPicking = true;
    _notify();
    var unreadable = 0;
    try {
      final photos = await pick();
      _toPrepare = photos.length;
      _notify();
      // One at a time: a full-size photo takes a lot of memory.
      for (final photo in photos) {
        try {
          final file = await _pages.preparePhoto(photo);
          _files = [..._files, file];
        } catch (error) {
          debugPrint('NewCourseViewModel: $error');
          unreadable++;
        }
        if (_isDisposed) return null;
        _toPrepare--;
        _notify();
      }
    } catch (error) {
      debugPrint('NewCourseViewModel: $error');
      return 'Impossible d’ajouter des photos.';
    } finally {
      _isPicking = false;
      _toPrepare = 0;
      _notify();
    }
    return switch (unreadable) {
      0 => null,
      1 => 'Une photo est illisible : elle n’a pas été ajoutée.',
      _ => '$unreadable photos sont illisibles : elles n’ont pas été ajoutées.',
    };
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

  void removeFile(AiFile file) {
    _files = _files.where((other) => other != file).toList();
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
      final id = await _generator.start(subjectId: subjectId, files: _files);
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
    _subscription.cancel();
    super.dispose();
  }
}
