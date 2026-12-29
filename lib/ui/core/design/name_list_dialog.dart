import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';
import 'app_sizes.dart';
import 'app_text.dart';

/// Shows a list of names, which can be very long ("Boîte de liste" in
/// DESIGN.md, section 7).
class NameListDialog extends StatelessWidget {
  const NameListDialog({super.key, required this.title, required this.names});

  final String title;
  final List<String> names;

  @override
  Widget build(BuildContext context) {
    const margin = EdgeInsets.symmetric(horizontal: AppSizes.dialogPadding);
    return Dialog(
      constraints: const BoxConstraints(maxWidth: AppSizes.maxReadingWidth),
      // One scrolling list: the title and the button scroll too, so they never
      // fill a small screen with a large text. Lazy: only the visible names
      // are drawn.
      child: ListView.builder(
        shrinkWrap: names.length < 50,
        padding: const EdgeInsets.symmetric(vertical: AppSizes.dialogPadding),
        itemCount: names.length + 2,
        itemBuilder: (context, index) {
          if (index == 0) {
            return Padding(
              padding: margin.copyWith(bottom: AppSizes.spaceM),
              child: Text(
                title,
                style: Theme.of(context).dialogTheme.titleTextStyle,
              ),
            );
          }
          if (index == names.length + 1) {
            return Align(
              alignment: Alignment.centerRight,
              child: Padding(
                padding: margin.copyWith(top: AppSizes.spaceM),
                child: TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Fermer'),
                ),
              ),
            );
          }
          return Padding(
            padding: margin.copyWith(bottom: AppSizes.spaceS),
            child: Text(
              names[index - 1],
              style: AppText.small.copyWith(color: AppColors.of(context).ink),
            ),
          );
        },
      ),
    );
  }
}
