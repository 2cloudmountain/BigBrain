import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../data/repositories/course_repository.dart';
import '../../data/repositories/subject_repository.dart';
import '../../domain/models/course_summary.dart';
import '../../domain/models/document_kind.dart';
import '../../domain/models/subject.dart';
import '../../domain/models/subject_tree.dart';
import '../subjects/subject_actions.dart';

/// ViewModel of the screen of one folder: its path, the folders and the
/// courses directly inside.
///
/// Like SubjectsViewModel, it knows no widget.
class CoursesViewModel extends ChangeNotifier with SubjectActions {
  /// Starts listening to the courses and to the folders right away. Both
  /// answers arrive a moment later.
  CoursesViewModel(
    this.subjectId,
    this._courseRepository,
    this.subjectRepository,
  ) {
    _coursesSubscription = _courseRepository
        .watchCoursesOfSubject(subjectId)
        .listen((courses) {
          _courses = courses;
          _coursesError = null;
          notifyListeners();
        }, onError: (Object error) => _onError(() => _coursesError = error));
    _cardsSubscription = _courseRepository
        .watchCoursesWithCards(subjectId)
        .listen(
          (ids) {
            _withCards = ids;
            notifyListeners();
          },
          // Only a choice of a menu depends on it: the screen still works.
          onError: (Object error) => debugPrint('CoursesViewModel: $error'),
        );
    _treeSubscription = subjectRepository.watchTree().listen((tree) {
      _tree = tree;
      _treeError = null;
      notifyListeners();
    }, onError: (Object error) => _onError(() => _treeError = error));
  }

  /// Id of the folder shown.
  final int subjectId;
  final CourseRepository _courseRepository;
  @override
  final SubjectRepository subjectRepository;

  /// The links to the Streams. Kept so that dispose can cancel them.
  late final StreamSubscription<List<CourseSummary>> _coursesSubscription;
  late final StreamSubscription<Set<int>> _cardsSubscription;
  late final StreamSubscription<SubjectTree> _treeSubscription;

  // The state. Private: only this class can change it. Null until the first
  // answer has arrived.
  List<CourseSummary>? _courses;
  Set<int>? _withCards;
  SubjectTree? _tree;

  // One error per Stream: an answer only clears its own error.
  Object? _coursesError;
  Object? _treeError;

  /// The courses directly in the folder, sorted by title.
  List<CourseSummary> get courses => _courses ?? const [];

  /// True if [course] certainly has no card: some can be created.
  bool hasNoCards(CourseSummary course) =>
      !(_withCards?.contains(course.id) ?? true);

  /// The folders directly in the folder, sorted by name.
  List<Subject> get children => _tree?.childrenOf(subjectId) ?? const [];

  /// The folder shown. Null while it has not arrived yet, or if it does not
  /// exist (any more).
  Subject? get subject => _path.lastOrNull;

  String? get subjectName => subject?.name;

  /// The folders that contain this one, from the root.
  List<Subject> get ancestors =>
      _path.isEmpty ? const [] : _path.sublist(0, _path.length - 1);

  List<Subject> get _path => _tree?.pathTo(subjectId) ?? const [];

  /// True until the first lists have arrived.
  bool get isLoading => !hasError && (_courses == null || _tree == null);

  /// True if reading the courses or the folders failed.
  bool get hasError => _coursesError != null || _treeError != null;

  void _onError(void Function() saveError) {
    saveError();
    debugPrint('CoursesViewModel: ${_coursesError ?? _treeError}');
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

  /// Moves a course, with its cards, to the folder [newSubjectId].
  /// Returns null if it worked, otherwise the message to show.
  Future<String?> moveCourse(CourseSummary course, int newSubjectId) async {
    try {
      await _courseRepository.moveCourse(course.id, newSubjectId);
      return null;
    } catch (error) {
      debugPrint('CoursesViewModel.moveCourse: $error');
      return 'Impossible de déplacer le cours.';
    }
  }

  /// Changes what [course] is said to be.
  /// Returns null if it worked, otherwise the message to show.
  Future<String?> changeKind(CourseSummary course, DocumentKind kind) async {
    if (kind == course.kind) return null;
    try {
      await _courseRepository.setCourseKind(course.id, kind);
      return null;
    } catch (error) {
      debugPrint('CoursesViewModel.changeKind: $error');
      return 'Impossible de changer le type.';
    }
  }

  /// Called when the screen disappears for good. Cancels the subscriptions,
  /// otherwise the Streams would keep calling a disposed ViewModel.
  @override
  void dispose() {
    _coursesSubscription.cancel();
    _cardsSubscription.cancel();
    _treeSubscription.cancel();
    super.dispose();
  }
}
