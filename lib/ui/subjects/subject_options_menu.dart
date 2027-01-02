import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/models/subject.dart';
import '../../domain/models/subject_contents.dart';
import '../../routing/router.dart';
import '../core/snack_bars.dart';
import 'subject_actions.dart';
import 'subject_name_dialog.dart';
import 'subject_picker_screen.dart';

enum _SubjectAction {
  newCourse,
  newFolder,
  importNotes,
  review,
  exportNotes,
  rename,
  move,
  delete,
}

/// Menu of a folder: on its band or its row, and in the header of its screen.
class SubjectOptionsMenu extends StatelessWidget {
  const SubjectOptionsMenu({
    super.key,
    required this.subject,
    required this.actions,
    this.tooltip = 'Options',
    this.iconColor,
    this.onDeleted,
    this.canAdd = true,
    this.onFolderAdded,
  });

  final Subject subject;

  /// The ViewModel of the screen.
  final SubjectActions actions;
  final String tooltip;
  final Color? iconColor;

  /// Called once the folder is deleted.
  final VoidCallback? onDeleted;

  /// False for the menu of the open folder: its screen already has the buttons
  /// that add a course or a folder.
  final bool canAdd;

  /// Called once a folder is added inside this one.
  final VoidCallback? onFolderAdded;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<_SubjectAction>(
      tooltip: tooltip,
      icon: Icon(Icons.more_vert, color: iconColor),
      onSelected: (action) {
        switch (action) {
          case _SubjectAction.newCourse:
            context.push(Routes.newCourseIn(subject.id));
          case _SubjectAction.newFolder:
            _addFolder(context);
          case _SubjectAction.review:
            // push: closing the session returns here.
            context.push(Routes.reviewSubject(subject.id));
          case _SubjectAction.importNotes:
            context.push(Routes.importNotesIn(subject.id));
          case _SubjectAction.exportNotes:
            context.push(Routes.exportNotesOf(subject.id));
          case _SubjectAction.rename:
            _rename(context);
          case _SubjectAction.move:
            _move(context);
          case _SubjectAction.delete:
            _delete(context);
        }
      },
      itemBuilder: (context) => [
        if (canAdd) ...[
          const PopupMenuItem(
            value: _SubjectAction.newCourse,
            child: Text('Nouveau cours ici'),
          ),
          const PopupMenuItem(
            value: _SubjectAction.newFolder,
            child: Text('Nouveau dossier'),
          ),
        ],
        const PopupMenuItem(
          value: _SubjectAction.importNotes,
          child: Text('Importer des notes'),
        ),
        const PopupMenuItem(
          value: _SubjectAction.review,
          child: Text('Réviser'),
        ),
        const PopupMenuItem(
          value: _SubjectAction.exportNotes,
          child: Text('Exporter vers Obsidian'),
        ),
        const PopupMenuItem(
          value: _SubjectAction.rename,
          child: Text('Renommer'),
        ),
        const PopupMenuItem(
          value: _SubjectAction.move,
          child: Text('Déplacer'),
        ),
        const PopupMenuItem(
          value: _SubjectAction.delete,
          child: Text('Supprimer'),
        ),
      ],
    );
  }

  Future<void> _addFolder(BuildContext context) => showDialog<void>(
    context: context,
    builder: (context) => SubjectNameDialog(
      title: 'Nouveau dossier',
      confirmLabel: 'Créer',
      onConfirm: (name) async {
        final error = await actions.addSubject(name, parentId: subject.id);
        if (error == null) onFolderAdded?.call();
        return error;
      },
    ),
  );

  /// Asks for the new name (the field starts with the current one). The dialog
  /// shows the message of the ViewModel if the name is refused.
  Future<void> _rename(BuildContext context) => showDialog<void>(
    context: context,
    builder: (context) => SubjectNameDialog(
      title: 'Renommer le dossier',
      confirmLabel: 'Renommer',
      initialName: subject.name,
      onConfirm: (name) => actions.renameSubject(subject, name),
    ),
  );

  Future<void> _move(BuildContext context) => SubjectPickerScreen.open(
    context,
    SubjectPickerScreen(
      title: 'Déplacer',
      confirmLabel: 'Déplacer ici',
      confirmIcon: Icons.drive_file_move_outlined,
      artIndex: subject.id,
      initialId: subject.parentId,
      movedId: subject.id,
      allowsRoot: true,
      mustChange: true,
      onConfirm: (parentId) => actions.moveSubject(subject, parentId),
    ),
  );

  /// Says what would be lost, asks for confirmation, then deletes.
  Future<void> _delete(BuildContext context) async {
    // Before the awaits: the menu disappears with its folder.
    final messenger = ScaffoldMessenger.of(context);
    final contents = await actions.contentsOf(subject);
    if (contents == null) {
      showMessage(messenger, 'Impossible de lire le dossier.');
      return;
    }
    if (!context.mounted) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        // The title contains the name, which can be long.
        scrollable: true,
        // \u00A0: a space that never goes to the next line, so that "?" does
        // not end up alone there.
        title: Text('Supprimer «\u00A0${subject.name}\u00A0»\u00A0?'),
        content: Text(deletionWarning(contents)),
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
    final error = await actions.deleteSubject(subject);
    if (error != null) {
      showMessage(messenger, error);
    } else {
      onDeleted?.call();
    }
  }
}

/// "2 dossiers, 7 cours, 84 fiches et 1 cours en préparation seront supprimés
/// aussi. Cette action est définitive." Only what exists is mentioned.
String deletionWarning(SubjectContents contents) {
  const isFinal = 'Cette action est définitive.';
  final (:subfolders, :courses, :cards, :unfinishedCourses) = contents;
  final parts = [
    if (subfolders > 0) subfolders == 1 ? '1 dossier' : '$subfolders dossiers',
    if (courses > 0) '$courses cours',
    if (cards > 0) cards == 1 ? '1 fiche' : '$cards fiches',
    if (unfinishedCourses > 0) '$unfinishedCourses cours en préparation',
  ];
  if (parts.isEmpty) return isFinal;
  final last = parts.removeLast();
  final list = parts.isEmpty ? last : '${parts.join(', ')} et $last';
  final verb = subfolders + courses + cards + unfinishedCourses == 1
      ? 'sera supprimé'
      : 'seront supprimés';
  return '$list $verb aussi. $isFinal';
}
