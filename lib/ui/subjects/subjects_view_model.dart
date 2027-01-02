import '../../domain/models/subject.dart';
import '../courses/library_view_model.dart';

/// ViewModel of the first screen of the Courses tab: the folders at the root,
/// and all they contain.
///
/// The screen listens to it and redraws itself each time notifyListeners is
/// called. What the user can do is in SubjectActions and CourseActions.
class SubjectsViewModel extends LibraryViewModel {
  SubjectsViewModel(
    super.subjectRepository,
    super.courseRepository,
    super.memory,
  );

  /// The folders to show, sorted by name.
  List<Subject> get subjects => childrenOf(null);

  /// The folders of every level: a course in preparation can be in any of them.
  List<Subject> get allSubjects => tree?.inOrder ?? const [];
}
