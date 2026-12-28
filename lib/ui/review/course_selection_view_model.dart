import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../data/repositories/card_repository.dart';
import '../../data/repositories/course_repository.dart';
import '../../data/repositories/settings_repository.dart';
import '../../data/repositories/subject_repository.dart';
import '../../domain/models/course_summary.dart';
import '../../domain/models/review_counts.dart';
import '../../domain/models/subject_tree.dart';
import '../../domain/scheduling/review_day.dart';

/// ViewModel of the screen where the user picks several courses of one folder,
/// or of the folders inside it, to review together.
///
/// The counts are live: they are up to date again after a review session.
class CourseSelectionViewModel extends ChangeNotifier {
  CourseSelectionViewModel(
    this.subjectId,
    CourseRepository courseRepository,
    this._cardRepository,
    SettingsRepository settings,
    SubjectRepository subjects, {
    this.clock = DateTime.now,
  }) {
    _currentDay = ReviewDay.of(clock());
    _coursesSubscription = courseRepository
        .watchCoursesInSubtree(subjectId)
        .listen(_onCourses, onError: _onError);
    _treeSubscription = subjects.watchTree().listen((tree) {
      _tree = tree;
      notifyListeners();
    }, onError: _onError);
    _limitSubscription = settings.watchNewCardsPerDay().listen((limit) {
      _newCardsPerDay = limit;
      notifyListeners();
    }, onError: _onError);
    _watchCounts();
  }

  final int subjectId;
  final CardRepository _cardRepository;

  /// Clock used to compute "today" (overridden in tests).
  final DateTime Function() clock;

  late final StreamSubscription<List<CourseSummary>> _coursesSubscription;
  late final StreamSubscription<SubjectTree> _treeSubscription;
  late final StreamSubscription<int> _limitSubscription;
  StreamSubscription<SubjectReviewCounts>? _countsSubscription;
  late ReviewDay _currentDay;

  // Null until the first value has arrived.
  List<CourseSummary>? _courses;
  SubjectTree? _tree;
  SubjectReviewCounts? _counts;
  int? _newCardsPerDay;

  final Set<int> _selectedIds = {};
  bool _hasError = false;

  /// The courses of the folder and of the folders inside it, sorted by title.
  List<CourseSummary> get courses => _courses ?? const [];

  /// The same courses, folder by folder (subfolders first), each with the path
  /// of its folder. The folders without any course are left out.
  List<({String path, List<CourseSummary> courses})> get groups {
    final tree = _tree;
    if (tree == null) return const [];
    final byFolder = <int, List<CourseSummary>>{};
    for (final course in courses) {
      byFolder.putIfAbsent(course.subjectId, () => []).add(course);
    }
    return [
      for (final subject in tree.inCourseOrder)
        if (byFolder[subject.id] case final courses?)
          (path: tree.pathLabel(subject.id), courses: courses),
    ];
  }

  /// True if some of the courses are in a folder inside this one: the screen
  /// then shows where each course is.
  bool get hasSubfolders =>
      courses.any((course) => course.subjectId != subjectId);

  bool get isLoading =>
      !_hasError &&
      (_courses == null ||
          _tree == null ||
          _counts == null ||
          _newCardsPerDay == null);

  bool get hasError => _hasError;

  bool isSelected(int courseId) => _selectedIds.contains(courseId);

  /// Ids of the chosen courses, in the order of the list.
  List<int> get selectedCourseIds => [
    for (final course in courses)
      if (isSelected(course.id)) course.id,
  ];

  /// What a course has to review, before the daily limit of new cards.
  CourseReviewCounts countsOf(int courseId) =>
      _counts?.ofCourse(courseId) ?? (due: 0, newCards: 0);

  /// Exact number of cards in the session of the chosen courses.
  int get sessionSize => isLoading || _hasError
      ? 0
      : _counts!.sessionSize(_selectedIds, newCardsPerDay: _newCardsPerDay!);

  /// True if courses have new cards but none can be shown before tomorrow.
  bool get isNewCardLimitReached =>
      !isLoading &&
      !_hasError &&
      _counts!.remainingNewCards(_newCardsPerDay!) == 0 &&
      courses.any((course) => countsOf(course.id).newCards > 0);

  void setSelected(int courseId, bool selected) {
    final changed = selected
        ? _selectedIds.add(courseId)
        : _selectedIds.remove(courseId);
    if (changed) notifyListeners();
  }

  /// To call when the app comes back: the day may have changed meanwhile.
  void refreshIfDayChanged() {
    final today = ReviewDay.of(clock());
    if (today == _currentDay) return;
    _currentDay = today;
    _watchCounts();
  }

  void _watchCounts() {
    _countsSubscription?.cancel();
    _countsSubscription = _cardRepository
        .watchSubjectReviewCounts(
          subjectId: subjectId,
          startOfToday: _currentDay.start,
          endOfToday: _currentDay.end,
        )
        .listen((counts) {
          _counts = counts;
          notifyListeners();
        }, onError: _onError);
  }

  void _onCourses(List<CourseSummary> courses) {
    _courses = courses;
    // A course deleted meanwhile is no longer chosen.
    _selectedIds.retainAll({for (final course in courses) course.id});
    notifyListeners();
  }

  void _onError(Object error) {
    debugPrint('CourseSelectionViewModel: $error');
    _hasError = true;
    notifyListeners();
  }

  @override
  void dispose() {
    _coursesSubscription.cancel();
    _treeSubscription.cancel();
    _limitSubscription.cancel();
    _countsSubscription?.cancel();
    super.dispose();
  }
}
