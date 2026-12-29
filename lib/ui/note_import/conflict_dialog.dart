import 'package:material_ui/material_ui.dart';

import '../../domain/notes/note_import.dart';
import '../core/design/choice_dialog.dart';

/// Asks what to do with the courses that already exist, once for all of them.
/// Closes with a [ConflictChoice], or null.
class ConflictDialog extends StatelessWidget {
  const ConflictDialog({super.key, required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final isOne = count == 1;
    return ChoiceDialog<ConflictChoice>(
      title: isOne ? '1 cours existe déjà' : '$count cours existent déjà',
      detail: isOne ? null : 'Votre choix vaut pour tous.',
      choices: [
        (
          value: ConflictChoice.skip,
          icon: Icons.skip_next_outlined,
          title: isOne ? 'L’ignorer' : 'Les ignorer',
          subtitle: isOne
              ? 'Rien ne change pour lui.'
              : 'Rien ne change pour eux.',
        ),
        (
          value: ConflictChoice.replaceText,
          icon: Icons.sync,
          title: isOne ? 'Remplacer son texte' : 'Remplacer leur texte',
          subtitle: isOne
              ? 'Ses fiches et ses révisions sont gardées.'
              : 'Leurs fiches et leurs révisions sont gardées.',
        ),
        (
          value: ConflictChoice.keepBoth,
          icon: Icons.content_copy_outlined,
          title: 'Garder les deux',
          subtitle: isOne
              ? 'Le nouveau s’appellera «\u00A0Titre (2)\u00A0».'
              : 'Les nouveaux s’appelleront «\u00A0Titre (2)\u00A0».',
        ),
      ],
    );
  }
}
