import 'package:material_ui/material_ui.dart';

/// Shows [message] at the bottom of the screen, instead of the previous one.
///
/// Takes the messenger and not a BuildContext: the caller gets it BEFORE an
/// await (ScaffoldMessenger.of(context)), so the message can still be shown
/// if the screen was closed in the meantime.
void showMessage(ScaffoldMessengerState messenger, String message) {
  if (!messenger.mounted) return;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(content: Text(message)));
}

/// Same as [showMessage], with an "Annuler" button that calls [onUndo].
///
/// [onUndo] returns null if it worked, otherwise the message to show.
void showUndoMessage(
  ScaffoldMessengerState messenger,
  String message, {
  required Future<String?> Function() onUndo,
}) {
  if (!messenger.mounted) return;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(message),
        // Recent Flutter keeps SnackBars with an action on screen forever
        // unless persist is set to false.
        persist: false,
        action: SnackBarAction(
          label: 'Annuler',
          onPressed: () async {
            final error = await onUndo();
            if (error != null) showMessage(messenger, error);
          },
        ),
      ),
    );
}
