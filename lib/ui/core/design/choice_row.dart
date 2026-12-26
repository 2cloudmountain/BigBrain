import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';
import 'app_sizes.dart';
import 'app_text.dart';

/// A single item inside a [ChoiceRow].
class ChoiceItem {
  const ChoiceItem({
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final VoidCallback? onPressed;
}

/// Row of equal, edge-to-edge choice blocks on [AppColors.page] separated by
/// 1 dp vertical hairlines (DESIGN.md sections 6 and 7).
///
/// Stacks vertically if the available width cannot fit the labels on one line
/// (for instance at 320 dp width with 200 % system text scale).
class ChoiceRow extends StatelessWidget {
  const ChoiceRow({super.key, required this.items});

  final List<ChoiceItem> items;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);

    return ColoredBox(
      color: colors.page,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final count = items.length;
          if (count == 0) return const SizedBox.shrink();

          final horizontalTileWidth =
              (constraints.maxWidth - (count - 1) * AppSizes.hairline) / count;
          final availableLabelWidth =
              horizontalTileWidth - AppSizes.spaceM * 2;
          final fitsHorizontally = _labelsFit(
            context,
            items,
            availableLabelWidth,
          );

          if (!fitsHorizontally) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < count; i++) ...[
                  if (i > 0)
                    ColoredBox(
                      color: colors.line,
                      child: const SizedBox(
                        height: AppSizes.hairline,
                        width: double.infinity,
                      ),
                    ),
                  _ChoiceTile(item: items[i]),
                ],
              ],
            );
          }

          return IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < count; i++) ...[
                  if (i > 0)
                    ColoredBox(
                      color: colors.line,
                      child: const SizedBox(width: AppSizes.hairline),
                    ),
                  Expanded(child: _ChoiceTile(item: items[i])),
                ],
              ],
            ),
          );
        },
      ),
    );
  }

  bool _labelsFit(
    BuildContext context,
    List<ChoiceItem> items,
    double maxWidth,
  ) {
    if (maxWidth <= 0) return false;
    final textScaler = MediaQuery.textScalerOf(context);
    final textDirection = Directionality.of(context);
    for (final item in items) {
      final painter = TextPainter(
        text: TextSpan(text: item.label, style: AppText.strong),
        maxLines: 1,
        textDirection: textDirection,
        textScaler: textScaler,
      )..layout();
      if (painter.width > maxWidth) return false;
    }
    return true;
  }
}

class _ChoiceTile extends StatelessWidget {
  const _ChoiceTile({required this.item});

  final ChoiceItem item;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);

    return TextButton(
      onPressed: item.onPressed,
      style: ButtonStyle(
        elevation: const WidgetStatePropertyAll(0),
        shape: const WidgetStatePropertyAll(
          RoundedRectangleBorder(borderRadius: BorderRadius.zero),
        ),
        minimumSize: const WidgetStatePropertyAll(
          Size(AppSizes.minTouchTarget, AppSizes.choiceMinHeight),
        ),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        alignment: Alignment.topLeft,
        padding: const WidgetStatePropertyAll(EdgeInsets.all(AppSizes.spaceM)),
        backgroundColor: WidgetStatePropertyAll(colors.page),
        foregroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) {
            return colors.disabledContent;
          }
          return colors.ink;
        }),
        overlayColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.pressed)) {
            return colors.pressedVeil;
          }
          return Colors.transparent;
        }),
        side: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.focused)) {
            return BorderSide(
              color: colors.ink,
              width: AppSizes.focusOutline,
            );
          }
          return BorderSide.none;
        }),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.max,
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Icon(item.icon, size: AppSizes.choiceIconSize),
          const SizedBox(height: AppSizes.spaceM),
          Text(item.label, style: AppText.strong),
        ],
      ),
    );
  }
}
