import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';
import 'app_sizes.dart';
import 'app_text.dart';

/// 64 dp bar that replaces the giant word or the colored header once it has
/// completely scrolled off screen (DESIGN.md sections 6 A and 6 E).
///
/// On a tab, keep the default background. On an opened screen, give the flat
/// color of its header as [flatColor], and a [leading] back button.
class CollapsedBar extends StatelessWidget {
  const CollapsedBar({
    super.key,
    required this.title,
    this.leading,
    this.actions = const [],
    this.flatColor,
  });

  final String title;
  final Widget? leading;
  final List<Widget> actions;

  /// Null on a tab: the bar has the color of the page.
  final Color? flatColor;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final flat = flatColor;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: flat ?? colors.page,
        border: flat != null
            ? null
            : Border(
                bottom: BorderSide(
                  color: colors.line,
                  width: AppSizes.hairline,
                ),
              ),
      ),
      child: SafeArea(
        bottom: false,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: AppSizes.collapsedBarHeight,
          ),
          child: Row(
            children: [
              ?leading,
              Expanded(
                child: Padding(
                  padding: EdgeInsets.only(
                    left: leading == null
                        ? AppSizes.pageMargin
                        : AppSizes.spaceS,
                    right: AppSizes.spaceS,
                  ),
                  child: Semantics(
                    header: true,
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textHeightBehavior: AppText.wholeLetters,
                      style: AppText.bar.copyWith(
                        color: flat != null ? AppColors.onFlat : colors.ink,
                      ),
                    ),
                  ),
                ),
              ),
              ...actions,
            ],
          ),
        ),
      ),
    );
  }
}
