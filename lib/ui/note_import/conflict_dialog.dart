import 'package:material_ui/material_ui.dart';

import '../../domain/notes/note_import.dart';
import '../core/design/app_colors.dart';
import '../core/design/app_sizes.dart';
import '../core/design/app_text.dart';
import '../core/design/reading_row.dart';

/// Asks what to do with the courses that already exist, once for all of them.
/// "Boîte de choix" of DESIGN.md: closes with a [ConflictChoice], or null.
class ConflictDialog extends StatelessWidget {
  const ConflictDialog({super.key, required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    final isOne = count == 1;
    ReadingRow choice(
      ConflictChoice value,
      IconData icon,
      String title,
      String subtitle, {
      bool isLast = false,
    }) => ReadingRow(
      leading: Icon(icon),
      title: title,
      subtitle: subtitle,
      onTap: () => Navigator.pop(context, value),
      showBottomHairline: !isLast,
    );

    return Dialog(
      // Large text on a small phone: everything scrolls.
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSizes.pageMargin,
                AppSizes.dialogPadding,
                AppSizes.pageMargin,
                AppSizes.spaceS,
              ),
              child: Text(
                isOne ? '1 cours existe déjà' : '$count cours existent déjà',
                style: Theme.of(context).dialogTheme.titleTextStyle,
              ),
            ),
            if (!isOne)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSizes.pageMargin,
                  AppSizes.spaceNone,
                  AppSizes.pageMargin,
                  AppSizes.spaceS,
                ),
                child: Text(
                  'Votre choix vaut pour tous.',
                  style: AppText.small.copyWith(
                    color: AppColors.of(context).inkSoft,
                  ),
                ),
              ),
            choice(
              ConflictChoice.skip,
              Icons.skip_next_outlined,
              isOne ? 'L’ignorer' : 'Les ignorer',
              isOne ? 'Rien ne change pour lui.' : 'Rien ne change pour eux.',
            ),
            choice(
              ConflictChoice.replaceText,
              Icons.sync,
              isOne ? 'Remplacer son texte' : 'Remplacer leur texte',
              isOne
                  ? 'Ses fiches et ses révisions sont gardées.'
                  : 'Leurs fiches et leurs révisions sont gardées.',
            ),
            choice(
              ConflictChoice.keepBoth,
              Icons.content_copy_outlined,
              'Garder les deux',
              isOne
                  ? 'Le nouveau s’appellera «\u00A0Titre (2)\u00A0».'
                  : 'Les nouveaux s’appelleront «\u00A0Titre (2)\u00A0».',
              isLast: true,
            ),
            Align(
              alignment: Alignment.centerRight,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSizes.pageMargin,
                  AppSizes.spaceS,
                  AppSizes.pageMargin,
                  AppSizes.pageMargin,
                ),
                child: TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Annuler'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
