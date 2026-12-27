import 'package:material_ui/material_ui.dart';

/// Choices of [CardOptionsMenu].
enum CardMenuAction { edit, toggleSuspended, delete }

/// Shared three-dot menu shown in the top-right corner of a [FlashCard].
///
/// Used by both Browse and Review screens so card actions always look and
/// behave the same.
class CardOptionsMenu extends StatelessWidget {
  const CardOptionsMenu({
    super.key,
    required this.isSuspended,
    required this.onEdit,
    required this.onToggleSuspended,
    required this.onDelete,
    this.enabled = true,
  });

  /// Current suspension state of the card (switches between "Suspendre" and
  /// "Réactiver").
  final bool isSuspended;

  /// Called when the user selects "Modifier".
  final VoidCallback onEdit;

  /// Called when the user selects "Suspendre" or "Réactiver".
  final VoidCallback onToggleSuspended;

  /// Called when the user selects "Supprimer".
  final VoidCallback onDelete;

  /// When false (for example while a save is running), the menu cannot open.
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<CardMenuAction>(
      tooltip: 'Options',
      enabled: enabled,
      onSelected: (action) {
        switch (action) {
          case CardMenuAction.edit:
            onEdit();
          case CardMenuAction.toggleSuspended:
            onToggleSuspended();
          case CardMenuAction.delete:
            onDelete();
        }
      },
      itemBuilder: (context) => [
        const PopupMenuItem(
          value: CardMenuAction.edit,
          child: Text('Modifier'),
        ),
        PopupMenuItem(
          value: CardMenuAction.toggleSuspended,
          child: Text(isSuspended ? 'Réactiver' : 'Suspendre'),
        ),
        const PopupMenuItem(
          value: CardMenuAction.delete,
          child: Text('Supprimer'),
        ),
      ],
    );
  }
}

/// Asks for confirmation before deleting a card and its review history.
///
/// Returns true only when the user taps "Supprimer" (false on "Annuler" or
/// tapping outside the dialog).
Future<bool> confirmDeleteCard(BuildContext context) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      // Large text on a small phone: the text scrolls, the buttons stay.
      scrollable: true,
      // \u00A0: a space that never goes to the next line, so that "?" does
      // not end up alone there.
      title: const Text('Supprimer cette fiche\u00A0?'),
      content: const Text('Son historique de révision sera supprimé aussi.'),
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
  return confirmed == true;
}
