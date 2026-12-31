import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';
import 'app_sizes.dart';
import 'app_text.dart';
import 'reading_row.dart';

/// One line of a [ChoiceDialog].
typedef Choice<T> = ({T value, IconData icon, String title, String subtitle});

/// Lets the user choose one action among two or three ("Boîte de choix" in
/// DESIGN.md, section 7). Closes with the value of the choice, or null.
class ChoiceDialog<T> extends StatelessWidget {
  const ChoiceDialog({
    super.key,
    required this.title,
    required this.choices,
    this.detail,
    this.selected,
  });

  final String title;

  /// A short text under the title.
  final String? detail;

  final List<Choice<T>> choices;

  /// The present value, shown with a check mark. null: there is none.
  final T? selected;

  @override
  Widget build(BuildContext context) {
    final detail = this.detail;
    return Dialog(
      constraints: const BoxConstraints(maxWidth: AppSizes.maxReadingWidth),
      // Large text on a small phone: everything scrolls.
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: EdgeInsets.fromLTRB(
                AppSizes.pageMargin,
                AppSizes.dialogPadding,
                AppSizes.pageMargin,
                detail == null ? AppSizes.spaceM : AppSizes.spaceS,
              ),
              child: Text(
                title,
                style: Theme.of(context).dialogTheme.titleTextStyle,
              ),
            ),
            if (detail != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSizes.pageMargin,
                  AppSizes.spaceNone,
                  AppSizes.pageMargin,
                  AppSizes.spaceS,
                ),
                child: Text(
                  detail,
                  style: AppText.small.copyWith(
                    color: AppColors.of(context).inkSoft,
                  ),
                ),
              ),
            for (final (index, choice) in choices.indexed)
              MergeSemantics(
                child: Semantics(
                  selected: selected == null ? null : choice.value == selected,
                  child: ReadingRow(
                    leading: Icon(choice.icon),
                    title: choice.title,
                    subtitle: choice.subtitle,
                    trailing: selected != null && choice.value == selected
                        ? Icon(
                            Icons.check,
                            size: AppSizes.iconSize,
                            color: AppColors.of(context).ink,
                          )
                        : null,
                    onTap: () => Navigator.pop(context, choice.value),
                    showBottomHairline: index < choices.length - 1,
                  ),
                ),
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
