import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../data/repositories/note_export_repository.dart';
import '../core/design/choice_dialog.dart';
import '../core/snack_bars.dart';
import 'export_messages.dart';

enum _Destination { phone, otherApp }

/// Asks where to put the .md file of the course [courseId], then writes it.
/// Used by the menu of a course and by its reader.
Future<void> exportCourse(BuildContext context, {required int courseId}) async {
  final messenger = ScaffoldMessenger.of(context);
  final repository = context.read<NoteExportRepository>();
  final destination = await showDialog<_Destination>(
    context: context,
    builder: (context) => const ChoiceDialog<_Destination>(
      title: 'Où mettre le fichier\u00A0?',
      choices: [
        (
          value: _Destination.phone,
          icon: Icons.folder_outlined,
          title: 'Enregistrer sur le téléphone',
          subtitle:
              'Dans un dossier de votre choix, comme votre coffre Obsidian.',
        ),
        (
          value: _Destination.otherApp,
          icon: Icons.share_outlined,
          title: 'Partager',
          subtitle: 'Vers une autre app\u00A0: Obsidian, cloud, mail...',
        ),
      ],
    ),
  );
  if (destination == null) return;
  try {
    switch (destination) {
      case _Destination.phone:
        if (await repository.saveCourse(courseId)) {
          showMessage(messenger, 'Cours enregistré.');
        }
      case _Destination.otherApp:
        await repository.shareCourse(courseId);
    }
  } catch (error) {
    // Only the type: the text could quote the course.
    debugPrint('exportCourse: ${error.runtimeType}');
    showMessage(
      messenger,
      courseExportErrorMessage(
        error,
        isShared: destination == _Destination.otherApp,
      ),
    );
  }
}
