import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../data/repositories/browsing_memory_repository.dart';
import '../../data/repositories/course_repository.dart';
import '../../data/repositories/subject_repository.dart';
import '../../domain/library/period_folder.dart';
import '../../domain/models/browsing_memory.dart';
import '../../domain/models/course_summary.dart';
import '../../domain/models/subject.dart';
import '../../domain/models/subject_tree.dart';
import '../subjects/subject_actions.dart';
import 'course_actions.dart';

/// What the two screens of the Courses tab share: all the folders and courses,
/// since a folder can unfold down to its last level, and what is remembered
/// (unfolded folders, last course).
///
/// It knows no widget.
abstract class LibraryViewModel extends ChangeNotifier
    with SubjectActions, CourseActions {
  /// Starts listening right away. The answers arrive a moment later.
  LibraryViewModel(this.subjectRepository, this.courseRepository, this._memory)
    : _shownMemory = _memory.current.value {
    _treeSubscription = subjectRepository.watchTree().listen((tree) {
      _tree = tree;
      _treeError = null;
      notifyListeners();
    }, onError: (Object error) => _onError(() => _treeError = error));
    _coursesSubscription = courseRepository.watchAllCourses().listen((courses) {
      _courses = {for (final course in courses) course.id: course};
      _coursesBySubject = {};
      for (final course in courses) {
        // putIfAbsent creates the list on the first course of this folder.
        _coursesBySubject.putIfAbsent(course.subjectId, () => []).add(course);
      }
      _coursesError = null;
      notifyListeners();
    }, onError: (Object error) => _onError(() => _coursesError = error));
    _cardsSubscription = courseRepository.watchCoursesWithCards().listen(
      (ids) {
        _withCards = ids;
        notifyListeners();
      },
      // Only a choice of a menu depends on it: the screen still works.
      onError: (Object error) => debugPrint('LibraryViewModel: $error'),
    );
    _memory.current.addListener(_onMemory);
  }

  @override
  final SubjectRepository subjectRepository;
  @override
  final CourseRepository courseRepository;
  final BrowsingMemoryRepository _memory;

  /// The links to the Streams. Kept so that dispose can cancel them.
  late final StreamSubscription<SubjectTree> _treeSubscription;
  late final StreamSubscription<List<CourseSummary>> _coursesSubscription;
  late final StreamSubscription<Set<int>> _cardsSubscription;

  // The state. Null until the first answer has arrived.
  SubjectTree? _tree;
  Map<int, CourseSummary>? _courses;
  Map<int, List<CourseSummary>> _coursesBySubject = {};
  Set<int>? _withCards;
  BrowsingMemory _shownMemory;

  // One error per Stream: an answer only clears its own error.
  Object? _treeError;
  Object? _coursesError;

  @protected
  SubjectTree? get tree => _tree;

  /// True until the first lists have arrived.
  bool get isLoading => !hasError && (_courses == null || _tree == null);

  /// True if reading the courses or the folders failed.
  bool get hasError => _coursesError != null || _treeError != null;

  /// The folders directly in [folderId] (null: the root), sorted by name.
  List<Subject> childrenOf(int? folderId) =>
      _tree?.childrenOf(folderId) ?? const [];

  /// The courses directly in [folderId], sorted by title.
  List<CourseSummary> coursesOf(int folderId) =>
      _coursesBySubject[folderId] ?? const [];

  /// True if [course] certainly has no card: some can be created.
  bool hasNoCards(CourseSummary course) =>
      !(_withCards?.contains(course.id) ?? true);

  /// True if [folder] opens its own screen, false if it unfolds in place.
  bool hasOwnScreen(Subject folder) => _tree?.hasOwnScreen(folder) ?? false;

  /// See [FolderScreens.closestWithScreen].
  Subject? closestWithScreen(int? id) => _tree?.closestWithScreen(id);

  bool isOpen(Subject folder) => _shownMemory.openFolders.contains(folder.id);

  void toggle(Subject folder) =>
      _memory.setFolderOpen(folder.id, isOpen: !isOpen(folder));

  /// Unfolds [folder] and the folders around it, to show what is inside.
  void reveal(Subject folder) {
    for (final each in _tree?.pathTo(folder.id) ?? const <Subject>[]) {
      _memory.setFolderOpen(each.id, isOpen: true);
    }
  }

  /// The last course opened in the reader. Null if there is none, or if it was
  /// deleted.
  CourseSummary? get lastCourse => _courses?[_shownMemory.courseId];

  void _onMemory() {
    final memory = _memory.current.value;
    final isSame =
        memory.courseId == _shownMemory.courseId &&
        setEquals(memory.openFolders, _shownMemory.openFolders);
    _shownMemory = memory;
    if (!isSame) notifyListeners();
  }

  void _onError(void Function() saveError) {
    saveError();
    debugPrint('LibraryViewModel: ${_coursesError ?? _treeError}');
    notifyListeners();
  }

  /// Called when the screen disappears for good. Cancels the subscriptions,
  /// otherwise the Streams would keep calling a disposed ViewModel.
  @override
  void dispose() {
    _treeSubscription.cancel();
    _coursesSubscription.cancel();
    _cardsSubscription.cancel();
    _memory.current.removeListener(_onMemory);
    super.dispose();
  }
}
