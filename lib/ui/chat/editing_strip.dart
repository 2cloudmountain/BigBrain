import 'package:material_ui/material_ui.dart';

import '../core/design/app_colors.dart';
import '../core/design/app_sizes.dart';
import '../core/design/app_text.dart';

/// Above the message bar while a question is corrected: what sending it will
/// delete, and how to give up (DESIGN.md section 7, "Modification d'une
/// question").
class EditingStrip extends StatelessWidget {
  const EditingStrip({
    super.key,
    required this.deletesMore,
    required this.onCancel,
  });

  /// True if other questions come after this one.
  final bool deletesMore;
  final VoidCallback? onCancel;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: colors.line, width: AppSizes.hairline),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.only(left: AppSizes.pageMargin),
        child: Row(
          children: [
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: AppSizes.spaceS),
                child: Semantics(
                  liveRegion: true,
                  child: Text(
                    deletesMore
                        ? 'Modification : la suite de la conversation sera '
                              'supprimée.'
                        : 'Modification : la réponse sera remplacée.',
                    style: AppText.small.copyWith(color: colors.ink),
                  ),
                ),
              ),
            ),
            IconButton(
              onPressed: onCancel,
              icon: const Icon(Icons.close),
              tooltip: 'Annuler la modification',
            ),
          ],
        ),
      ),
    );
  }
}
