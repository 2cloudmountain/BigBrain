import 'package:material_ui/material_ui.dart';

import '../../data/services/background/generation_background.dart';

/// Explains the notifications, then lets Android ask for the permission.
///
/// Shows something only the first time, on the phones that need it. Ends when
/// the user has answered, whatever the answer.
Future<void> askForNotifications(
  BuildContext context,
  GenerationBackground background, {
  bool isCorrection = false,
}) async {
  if (!await background.takePermissionQuestion() || !context.mounted) return;
  final accepted = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      scrollable: true,
      title: const Text('Suivre la préparation'),
      content: Text(
        'BigBrain peut vous prévenir quand le '
        '${isCorrection ? 'corrigé' : 'cours'} est prêt, même si vous '
        'quittez l’app.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Plus tard'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: const Text('Continuer'),
        ),
      ],
    ),
  );
  if (accepted == true) await background.requestPermission();
}
