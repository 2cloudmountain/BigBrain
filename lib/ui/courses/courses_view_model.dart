import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../data/repositories/course_repository.dart';
import '../../data/repositories/subject_repository.dart';
import '../../domain/models/course_summary.dart';
import '../../domain/models/subject.dart';

/// ViewModel of the screen showing the courses of one subject.
///
/// It holds the list of courses, the subject's name (for the title) and the
/// loading and error states. Like SubjectsViewModel, it knows no widget.
class CoursesViewModel extends ChangeNotifier {
  /// Starts listening to the courses and loading the subject's name right
  /// away. Both answers arrive a moment later.
  CoursesViewModel(
    this.subjectId,
    this._courseRepository,
    this._subjectRepository,
  ) {
    _subscription = _courseRepository
        .watchCoursesOfSubject(subjectId)
        .listen(_onCourses, onError: _onError);
    // No await: a constructor cannot be async. The name arrives later and
    // _loadSubjectName calls notifyListeners itself.
    _loadSubjectName();
  }

  /// Id of the subject whose courses are shown.
  final int subjectId;
  final CourseRepository _courseRepository;
  final SubjectRepository _subjectRepository;

  /// The link to the Stream of courses. Kept so that dispose can cancel it.
  late final StreamSubscription<List<CourseSummary>> _subscription;

  // The state. Private: only this class can change it.
  List<CourseSummary> _courses = const [];
  bool _isLoading = true;
  Object? _error;
  String? _subjectName;
  bool _isDisposed = false;

  /// The courses of the subject, sorted by title.
  List<CourseSummary> get courses => _courses;

  /// True until the first list has arrived.
  bool get isLoading => _isLoading;

  /// True if reading the courses failed.
  bool get hasError => _error != null;

  /// The subject's name, or null while it has not arrived yet.
  String? get subjectName => _subjectName;

  /// Called by the Stream each time the courses table changes, with the new
  /// list. Clears a previous error: if a list arrives, everything is fine.
  void _onCourses(List<CourseSummary> courses) {
    _courses = courses;
    _isLoading = false;
    _error = null;
    notifyListeners();
  }

  /// Called by the Stream if reading the database fails.
  void _onError(Object error) {
    debugPrint('CoursesViewModel: $error');
    _error = error;
    _isLoading = false;
    notifyListeners();
  }

  /// Reads the subject's name once (a Future, not a Stream: the name does
  /// not change while this screen is open).
  Future<void> _loadSubjectName() async {
    final Subject subject;
    try {
      subject = await _subjectRepository.getSubject(subjectId);
    } catch (error) {
      // Subject not found (or database problem): the title stays "Cours".
      // Without this try, the error would be lost with no one to catch it,
      // since the constructor does not wait for this method.
      debugPrint('CoursesViewModel: $error');
      return;
    }
    // A Future cannot be cancelled: if the screen was closed during the
    // await, ignore the answer (notifyListeners after dispose would fail).
    if (_isDisposed) return;
    _subjectName = subject.name;
    notifyListeners();
  }

  /// Changes the title of [course], also at the top of its text.
  /// Returns null if it worked, otherwise the message to show. The Stream then
  /// brings the list with the new title.
  Future<String?> renameCourse(CourseSummary course, String title) async {
    final cleanTitle = title.trim();
    if (cleanTitle.isEmpty) return 'Le titre ne peut pas être vide.';
    if (cleanTitle == course.title) return null;
    try {
      await _courseRepository.renameCourse(course.id, cleanTitle);
      return null;
    } catch (error) {
      debugPrint('CoursesViewModel.renameCourse: $error');
      return 'Impossible d’enregistrer le titre.';
    }
  }

  /// Deletes a course, with its cards and their history (cascade).
  /// The screen asks for confirmation BEFORE calling this method.
  /// Returns null if it worked, otherwise the message to show. The Stream then
  /// brings the list without this course.
  Future<String?> deleteCourse(CourseSummary course) async {
    try {
      await _courseRepository.deleteCourse(course.id);
      return null;
    } catch (error) {
      debugPrint('CoursesViewModel.deleteCourse: $error');
      return 'Impossible de supprimer le cours.';
    }
  }

  /// Called when the screen disappears for good. Cancels the subscription,
  /// otherwise the Stream would keep calling _onCourses on a disposed
  /// ViewModel.
  @override
  void dispose() {
    _subscription.cancel();
    _isDisposed = true;
    super.dispose();
  }
}
