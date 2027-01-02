import '../../domain/models/course_summary.dart';
import '../../domain/models/subject.dart';
import 'library_view_model.dart';

/// ViewModel of the screen of one folder: its path, the folders and the
/// courses directly inside, and all they contain.
class CoursesViewModel extends LibraryViewModel {
  CoursesViewModel(
    this.subjectId,
    super.subjectRepository,
    super.courseRepository,
    super.memory,
  );

  /// Id of the folder shown.
  final int subjectId;

  /// The courses directly in the folder, sorted by title.
  List<CourseSummary> get courses => coursesOf(subjectId);

  /// The folders directly in the folder, sorted by name.
  List<Subject> get children => childrenOf(subjectId);

  /// The folder shown. Null while it has not arrived yet, or if it does not
  /// exist (any more).
  Subject? get subject => _path.lastOrNull;

  String? get subjectName => subject?.name;

  /// The folders that contain this one, from the root.
  List<Subject> get ancestors =>
      _path.isEmpty ? const [] : _path.sublist(0, _path.length - 1);

  List<Subject> get _path => tree?.pathTo(subjectId) ?? const [];

  /// Where "back" leads: the closest folder around this one that has its own
  /// screen. Null: the root.
  Subject? get backFolder => closestWithScreen(subject?.parentId);
}
