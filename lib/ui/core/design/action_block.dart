import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';
import 'app_sizes.dart';
import 'app_text.dart';

/// Full-width primary action block (DESIGN.md section 7).
///
/// Built on top of Material [FilledButton] to preserve keyboard focus, screen
/// reader semantics, disabled behavior, and widget test finders.
class PrimaryActionBlock extends StatelessWidget {
  const PrimaryActionBlock({
    super.key,
    required this.label,
    required this.trailing,
    required this.onPressed,
    this.isBottomOfScreen = false,
  });

  final String label;

  /// Icon (30-34 dp) or progress indicator displayed on the right.
  final Widget trailing;

  final VoidCallback? onPressed;

  /// True when anchored to the very bottom of a screen without bottom
  /// navigation (92 dp minimum height, 14 dp margin below text, includes bottom
  /// safe-area inset inside the action background).
  final bool isBottomOfScreen;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final bottomInset = isBottomOfScreen
        ? MediaQuery.paddingOf(context).bottom
        : 0.0;
    final minHeight =
        (isBottomOfScreen
            ? AppSizes.actionBottomMinHeight
            : AppSizes.actionMinHeight) +
        bottomInset;

    return SizedBox(
      width: double.infinity,
      child: FilledButton(
        onPressed: onPressed,
        style: _actionButtonStyle(
          colors: colors,
          minimumSize: Size(double.infinity, minHeight),
          alignment: isBottomOfScreen
              ? Alignment.bottomCenter
              : Alignment.center,
          padding: EdgeInsets.fromLTRB(
            AppSizes.pageMargin,
            AppSizes.spaceM,
            AppSizes.pageMargin,
            AppSizes.spaceM + bottomInset,
          ),
        ),
        child: Row(
          children: [
            Expanded(child: Text(label, style: AppText.band)),
            const SizedBox(width: AppSizes.spaceM),
            IconTheme.merge(
              data: const IconThemeData(size: AppSizes.actionIconSize),
              child: trailing,
            ),
          ],
        ),
      ),
    );
  }
}

/// Large primary action block anchored in the bottom-right corner on wide
/// screens >= 1000 dp (DESIGN.md section 6: "texte 50").
class WideActionBlock extends StatelessWidget {
  const WideActionBlock({
    super.key,
    required this.label,
    required this.icon,
    required this.onPressed,
  });

  final String label;
  final IconData icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final labelScaler = MediaQuery.textScalerOf(context)
        .clamp(maxScaleFactor: AppSizes.maxDisplayTextScale);

    return ConstrainedBox(
      constraints: const BoxConstraints(
        minWidth: AppSizes.wideActionMinWidth,
        maxWidth: AppSizes.wideHeaderWidth,
        minHeight: AppSizes.wideActionMinHeight,
      ),
      child: FilledButton(
        onPressed: onPressed,
        style: _actionButtonStyle(
          colors: colors,
          minimumSize: const Size(
            AppSizes.wideActionMinWidth,
            AppSizes.wideActionMinHeight,
          ),
          alignment: Alignment.bottomLeft,
          padding: const EdgeInsets.all(AppSizes.pageMargin),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Align(
              alignment: Alignment.topRight,
              child: Icon(icon, size: AppSizes.actionIconSize),
            ),
            const SizedBox(height: AppSizes.spaceL),
            Text(label, textScaler: labelScaler, style: AppText.wideAction),
          ],
        ),
      ),
    );
  }
}

/// Square primary action block: 64 x 64 in the collapsed scroll bar (DESIGN.md
/// section 6 A), 66 x 66 in the message bar of a conversation.
class CompactActionSquare extends StatelessWidget {
  const CompactActionSquare({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.dimension = AppSizes.collapsedBarHeight,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final double dimension;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);

    // One single element: otherwise the screen reader only said "button".
    return MergeSemantics(
      child: Tooltip(
        message: tooltip,
        child: SizedBox.square(
          dimension: dimension,
          child: FilledButton(
            onPressed: onPressed,
            style: _actionButtonStyle(
              colors: colors,
              minimumSize: Size.square(dimension),
              alignment: Alignment.center,
              padding: EdgeInsets.zero,
            ),
            child: Icon(icon, size: AppSizes.actionIconSize),
          ),
        ),
      ),
    );
  }
}

ButtonStyle _actionButtonStyle({
  required AppColors colors,
  required Size minimumSize,
  required AlignmentGeometry alignment,
  required EdgeInsetsGeometry padding,
}) {
  return ButtonStyle(
    elevation: const WidgetStatePropertyAll(0),
    shadowColor: const WidgetStatePropertyAll(Colors.transparent),
    surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
    shape: const WidgetStatePropertyAll(
      RoundedRectangleBorder(borderRadius: BorderRadius.zero),
    ),
    minimumSize: WidgetStatePropertyAll(minimumSize),
    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    alignment: alignment,
    padding: WidgetStatePropertyAll(padding),
    backgroundColor: WidgetStateProperty.resolveWith((states) {
      if (states.contains(WidgetState.disabled)) {
        return colors.actionDisabledBackground;
      }
      if (states.contains(WidgetState.pressed)) {
        return colors.actionPressed;
      }
      return colors.action;
    }),
    foregroundColor: WidgetStateProperty.resolveWith((states) {
      if (states.contains(WidgetState.disabled)) {
        return colors.actionDisabledForeground;
      }
      return colors.onAction;
    }),
    overlayColor: const WidgetStatePropertyAll(Colors.transparent),
    side: WidgetStateProperty.resolveWith((states) {
      if (states.contains(WidgetState.focused)) {
        return BorderSide(color: colors.onAction, width: AppSizes.focusOutline);
      }
      return BorderSide.none;
    }),
  );
}
