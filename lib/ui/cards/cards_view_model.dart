import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../data/repositories/course_repository.dart';
import '../../data/repositories/subject_repository.dart';
import '../../domain/models/course_summary.dart';
import '../../domain/models/subject.dart';
import '../../domain/models/subject_tree.dart';

/// ViewModel of the Cards tab: the tree of folders and their courses, so
/// that the user can choose which cards to browse or review.
class CardsViewModel extends ChangeNotifier {
  /// Starts listening to both subjects and courses right away.
  CardsViewModel(this._subjectRepository, this._courseRepository) {
    _subjectsSubscription = _subjectRepository.watchTree().listen(
      _onTree,
      onError: (Object error) {
        debugPrint('CardsViewModel (subjects): $error');
        _subjectsError = error;
        notifyListeners();
      },
    );
    _coursesSubscription = _courseRepository.watchAllCourses().listen(
      _onCourses,
      onError: (Object error) {
        debugPrint('CardsViewModel (courses): $error');
        _coursesError = error;
        notifyListeners();
      },
    );
  }

  final SubjectRepository _subjectRepository;
  final CourseRepository _courseRepository;

  late final StreamSubscription<SubjectTree> _subjectsSubscription;
  late final StreamSubscription<List<CourseSummary>> _coursesSubscription;

  SubjectTree _tree = SubjectTree(const []);
  Map<int, List<CourseSummary>> _coursesBySubject = const {};
  bool _subjectsLoaded = false;
  bool _coursesLoaded = false;

  // One error per Stream: a list that arrives only clears its own error.
  Object? _subjectsError;
  Object? _coursesError;

  /// The folders at the root, sorted by name.
  List<Subject> get subjects => _tree.childrenOf(null);

  /// The folders directly inside [subjectId], sorted by name.
  List<Subject> childrenOf(int subjectId) => _tree.childrenOf(subjectId);

  /// Number of courses of [subjectId] and of all the folders inside it.
  int courseCountInside(int subjectId) => childrenOf(subjectId).fold(
    coursesOf(subjectId).length,
    (count, child) => count + courseCountInside(child.id),
  );

  /// Courses directly in [subjectId], sorted by title (empty list if none).
  List<CourseSummary> coursesOf(int subjectId) =>
      _coursesBySubject[subjectId] ?? const [];

  /// True until both initial lists have arrived (or an error happened).
  bool get isLoading => !hasError && (!_subjectsLoaded || !_coursesLoaded);

  /// True if reading the subjects or courses failed.
  bool get hasError => _subjectsError != null || _coursesError != null;

  void _onTree(SubjectTree tree) {
    _tree = tree;
    _subjectsLoaded = true;
    _subjectsError = null;
    notifyListeners();
  }

  void _onCourses(List<CourseSummary> courses) {
    final grouped = <int, List<CourseSummary>>{};
    for (final course in courses) {
      // putIfAbsent creates the list on the first course of this subject.
      grouped.putIfAbsent(course.subjectId, () => []).add(course);
    }
    _coursesBySubject = grouped;
    _coursesLoaded = true;
    _coursesError = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _subjectsSubscription.cancel();
    _coursesSubscription.cancel();
    super.dispose();
  }
}
