import 'package:material_ui/material_ui.dart';

import '../../domain/models/course_summary.dart';
import '../../domain/models/subject.dart';
import '../core/design/unfolded_entries.dart';
import '../core/document_kind_name.dart';
import '../subjects/subject_options_menu.dart';
import 'course_options_menu.dart';
import 'library_view_model.dart';

/// Most documents are courses: only the others say what they are.
String? courseDetail(CourseSummary course) =>
    course.kind.isCorrection ? documentKindName(course.kind) : null;

/// What [folder] shows once unfolded: the folders, then the courses, each with
/// its menu. [openFolder] is for the folders that have their own screen.
List<BandEntry> folderEntries(
  LibraryViewModel viewModel,
  Subject folder, {
  required void Function(Subject folder) openFolder,
  required void Function(CourseSummary course) openCourse,
  Color? iconColor,
}) {
  final children = viewModel.childrenOf(folder.id);
  final courses = viewModel.coursesOf(folder.id);
  if (children.isEmpty && courses.isEmpty) {
    return const [BandNote('Ce dossier est vide.')];
  }

  BandFolder entryOf(Subject child) {
    final hasOwnScreen = viewModel.hasOwnScreen(child);
    final isOpen = !hasOwnScreen && viewModel.isOpen(child);
    return BandFolder(
      id: child.id,
      name: child.name,
      onOpen: hasOwnScreen ? () => openFolder(child) : null,
      fold: (isOpen: isOpen, onToggle: () => viewModel.toggle(child)),
      // Only built once visible.
      entries: isOpen
          ? folderEntries(
              viewModel,
              child,
              openFolder: openFolder,
              openCourse: openCourse,
              iconColor: iconColor,
            )
          : const [],
      action: SubjectOptionsMenu(
        subject: child,
        actions: viewModel,
        iconColor: iconColor,
        onFolderAdded: () => viewModel.reveal(child),
      ),
    );
  }

  return [
    for (final child in children) entryOf(child),
    for (final course in courses)
      BandChoice(
        icon: Icons.article_outlined,
        label: course.title,
        detail: courseDetail(course),
        onTap: () => openCourse(course),
        action: CourseOptionsMenu(
          course: course,
          actions: viewModel,
          hasNoCards: viewModel.hasNoCards(course),
          iconColor: iconColor,
        ),
      ),
  ];
}
