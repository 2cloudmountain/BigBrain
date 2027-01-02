import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/models/course_summary.dart';
import '../../domain/models/document_kind.dart';
import '../../routing/router.dart';
import '../core/snack_bars.dart';
import '../generation/create_cards.dart';
import '../note_export/course_export.dart';
import '../subjects/subject_name_dialog.dart';
import '../subjects/subject_picker_screen.dart';
import 'course_actions.dart';
import 'course_kind_dialog.dart';

enum _CourseAction {
  review,
  createCards,
  export,
  rename,
  move,
  changeKind,
  delete,
}

/// Menu of a course, on its row.
class CourseOptionsMenu extends StatelessWidget {
  const CourseOptionsMenu({
    super.key,
    required this.course,
    required this.actions,
    required this.hasNoCards,
    this.iconColor,
  });

  final CourseSummary course;

  /// The ViewModel of the screen.
  final CourseActions actions;

  /// True if cards can be created for this course.
  final bool hasNoCards;
  final Color? iconColor;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<_CourseAction>(
      tooltip: 'Options',
      icon: Icon(Icons.more_vert, color: iconColor),
      onSelected: (action) {
        switch (action) {
          case _CourseAction.review:
            // push: closing the session returns to this list.
            context.push(Routes.reviewCourses(course.subjectId, [course.id]));
          case _CourseAction.createCards:
            createCards(context, courseId: course.id, title: course.title);
          case _CourseAction.export:
            exportCourse(context, courseId: course.id);
          case _CourseAction.rename:
            _rename(context);
          case _CourseAction.move:
            _move(context);
          case _CourseAction.changeKind:
            _changeKind(context);
          case _CourseAction.delete:
            _delete(context);
        }
      },
      itemBuilder: (context) => [
        const PopupMenuItem(
          value: _CourseAction.review,
          child: Text('Réviser'),
        ),
        if (hasNoCards)
          const PopupMenuItem(
            value: _CourseAction.createCards,
            child: Text('Créer les fiches'),
          ),
        const PopupMenuItem(
          value: _CourseAction.export,
          child: Text('Exporter en Markdown'),
        ),
        const PopupMenuItem(
          value: _CourseAction.rename,
          child: Text('Renommer'),
        ),
        const PopupMenuItem(value: _CourseAction.move, child: Text('Déplacer')),
        const PopupMenuItem(
          value: _CourseAction.changeKind,
          child: Text('Changer le type'),
        ),
        const PopupMenuItem(
          value: _CourseAction.delete,
          child: Text('Supprimer'),
        ),
      ],
    );
  }

  /// Asks for the new title (the field starts with the current one).
  Future<void> _rename(BuildContext context) => showDialog<void>(
    context: context,
    builder: (context) => SubjectNameDialog(
      title: 'Renommer le cours',
      fieldLabel: 'Titre du cours',
      confirmLabel: 'Renommer',
      initialName: course.title,
      onConfirm: (title) => actions.renameCourse(course, title),
    ),
  );

  Future<void> _move(BuildContext context) => SubjectPickerScreen.open(
    context,
    SubjectPickerScreen(
      title: 'Déplacer',
      confirmLabel: 'Déplacer ici',
      confirmIcon: Icons.drive_file_move_outlined,
      artIndex: course.subjectId,
      initialId: course.subjectId,
      mustChange: true,
      // Never null: the root is not proposed.
      onConfirm: (id) => actions.moveCourse(course, id!),
    ),
  );

  Future<void> _changeKind(BuildContext context) async {
    // Before the awaits, here and below: the menu can disappear with its course.
    final messenger = ScaffoldMessenger.of(context);
    final kind = await showDialog<DocumentKind>(
      context: context,
      builder: (context) => CourseKindDialog(course),
    );
    if (kind == null) return;
    final error = await actions.changeKind(course, kind);
    if (error != null) showMessage(messenger, error);
  }

  /// Asks for confirmation, then deletes.
  Future<void> _delete(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        // The title contains the one of the course, which can be long.
        scrollable: true,
        title: Text('Supprimer «\u00A0${course.title}\u00A0»\u00A0?'),
        content: const Text(
          'Ses fiches et leur historique de révision seront supprimés aussi. '
          'Cette action est définitive.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );
    // null when the dialog is closed by tapping outside it.
    if (confirmed != true) return;
    final error = await actions.deleteCourse(course);
    if (error != null) showMessage(messenger, error);
  }
}
