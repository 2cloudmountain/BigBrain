import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';
import 'app_sizes.dart';
import 'app_text.dart';

/// Reading row on [AppColors.paper] or [AppColors.page] (DESIGN.md section 7,
/// "Ligne de lecture").
///
/// Minimum height 66 dp, title in [AppText.strong], optional subtitle in
/// [AppText.small], 1 dp bottom hairline when [showBottomHairline] is true.
/// Automatically moves [leading] and [trailing] to a top row if any single word
/// in [title] or [subtitle] would otherwise break mid-word (for instance at
/// 320 dp width with 200 % system text scale).
class ReadingRow extends StatelessWidget {
  const ReadingRow({
    super.key,
    required this.title,
    this.overline,
    this.subtitle,
    this.leading,
    this.trailing,
    this.onTap,
    this.enabled = true,
    this.backgroundColor,
    this.subtitleColor,
    this.showBottomHairline = false,
  });

  final String title;

  /// Short text above the title, in [AppText.small].
  final String? overline;
  final String? subtitle;
  final Widget? leading;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool enabled;
  final Color? backgroundColor;
  final Color? subtitleColor;
  final bool showBottomHairline;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final titleColor = enabled ? colors.ink : colors.disabledContent;
    final effectiveSubtitleColor = enabled
        ? (subtitleColor ?? colors.inkSoft)
        : colors.disabledContent;
    final titleStyle = AppText.strong.copyWith(color: titleColor);
    final subtitleStyle = AppText.small.copyWith(color: effectiveSubtitleColor);
    final iconColor = enabled ? colors.ink : colors.disabledContent;

    final Widget? styledLeading = leading == null
        ? null
        : SizedBox(
            width: AppSizes.statusIndicatorSize,
            child: Center(
              child: IconTheme.merge(
                data: IconThemeData(color: iconColor, size: AppSizes.iconSize),
                child: leading!,
              ),
            ),
          );

    final textColumn = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (overline != null) ...[
          Text(overline!, style: subtitleStyle),
          const SizedBox(height: AppSizes.spaceXs),
        ],
        Text(title, style: titleStyle),
        if (subtitle != null) ...[
          const SizedBox(height: AppSizes.spaceXs),
          Text(subtitle!, style: subtitleStyle),
        ],
      ],
    );

    Widget content = LayoutBuilder(
      builder: (context, constraints) {
        final leadingReserve = leading != null
            ? AppSizes.statusIndicatorSize + AppSizes.spaceM
            : 0.0;
        final trailingReserve = trailing != null
            ? AppSizes.minTouchTarget + AppSizes.spaceS
            : 0.0;
        final inlineTextWidth =
            constraints.maxWidth -
            AppSizes.pageMargin * 2 -
            leadingReserve -
            trailingReserve;
        final shouldStack =
            (leading != null || trailing != null) &&
            (!_wordsFit(context, title, titleStyle, inlineTextWidth) ||
                (overline != null &&
                    !_wordsFit(
                      context,
                      overline!,
                      subtitleStyle,
                      inlineTextWidth,
                    )) ||
                (subtitle != null &&
                    !_wordsFit(
                      context,
                      subtitle!,
                      subtitleStyle,
                      inlineTextWidth,
                    )));

        return ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppSizes.rowMinHeight),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSizes.pageMargin,
              vertical: AppSizes.spaceM,
            ),
            child: shouldStack
                ? Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [?styledLeading, const Spacer(), ?trailing],
                      ),
                      const SizedBox(height: AppSizes.spaceS),
                      textColumn,
                    ],
                  )
                : Row(
                    children: [
                      if (styledLeading != null) ...[
                        styledLeading,
                        const SizedBox(width: AppSizes.spaceM),
                      ],
                      Expanded(child: textColumn),
                      if (trailing != null) ...[
                        const SizedBox(width: AppSizes.spaceS),
                        trailing!,
                      ],
                    ],
                  ),
          ),
        );
      },
    );

    if (onTap != null && enabled) {
      content = Material(
        color: backgroundColor ?? Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.zero,
          overlayColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.pressed)) return colors.pressedVeil;
            return Colors.transparent;
          }),
          child: content,
        ),
      );
    } else if (backgroundColor != null) {
      content = ColoredBox(color: backgroundColor!, child: content);
    }

    if (!showBottomHairline) return content;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        content,
        ColoredBox(
          color: colors.line,
          child: const SizedBox(
            height: AppSizes.hairline,
            width: double.infinity,
          ),
        ),
      ],
    );
  }

  bool _wordsFit(
    BuildContext context,
    String text,
    TextStyle style,
    double maxWidth,
  ) {
    if (maxWidth <= 0) return false;
    final textScaler = MediaQuery.textScalerOf(context);
    final textDirection = Directionality.of(context);
    for (final word in text.split(RegExp(r'\s+'))) {
      if (word.isEmpty) continue;
      final painter = TextPainter(
        text: TextSpan(text: word, style: style),
        maxLines: 1,
        textDirection: textDirection,
        textScaler: textScaler,
      )..layout();
      if (painter.width > maxWidth) return false;
    }
    return true;
  }
}

/// 40 dp solid [AppColors.ink] disk with a checkmark (DESIGN.md section 7,
/// "Faite : disque ink avec une coche").
class StatusDoneBadge extends StatelessWidget {
  const StatusDoneBadge({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: AppSizes.statusIndicatorSize,
        child: DecoratedBox(
          decoration: BoxDecoration(color: colors.ink, shape: BoxShape.circle),
          child: Center(
            child: Icon(
              Icons.check,
              size: AppSizes.iconSize,
              color: colors.onAction,
            ),
          ),
        ),
      ),
    );
  }
}
