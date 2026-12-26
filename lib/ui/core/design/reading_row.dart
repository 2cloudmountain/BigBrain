import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';
import 'app_sizes.dart';
import 'app_text.dart';

/// Reading-list row on [AppColors.paper] or [AppColors.page] (DESIGN.md
/// section 7: "Ligne de lecture").
///
/// Minimum height is 66 dp, title in [AppText.strong], optional subtitle in
/// [AppText.small], separated by a 1 dp [AppColors.line] hairline. Moves the
/// trailing chevron above the text if a single word would otherwise break
/// mid-word at large system text scales.
class ReadingRow extends StatelessWidget {
  const ReadingRow({
    super.key,
    required this.title,
    this.subtitle,
    this.onTap,
    this.backgroundColor,
    this.showBottomHairline = true,
  });

  final String title;
  final String? subtitle;
  final VoidCallback? onTap;
  final Color? backgroundColor;
  final bool showBottomHairline;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final titleStyle = AppText.strong.copyWith(color: colors.ink);
    final subtitleStyle = AppText.small.copyWith(color: colors.inkSoft);

    final textColumn = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: titleStyle),
        if (subtitle != null) ...[
          const SizedBox(height: AppSizes.spaceXs),
          Text(subtitle!, style: subtitleStyle),
        ],
      ],
    );

    Widget content = Align(
      alignment: Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          maxWidth: AppSizes.maxReadingWidth,
          minHeight: AppSizes.rowMinHeight,
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final chevronChrome = onTap != null
                ? AppSizes.spaceS + AppSizes.iconSize
                : 0.0;
            final inlineTextWidth =
                constraints.maxWidth -
                AppSizes.pageMargin * 2 -
                chevronChrome;
            final stackChevron =
                onTap != null &&
                (!_wordsFit(context, title, titleStyle, inlineTextWidth) ||
                    (subtitle != null &&
                        !_wordsFit(
                          context,
                          subtitle!,
                          subtitleStyle,
                          inlineTextWidth,
                        )));

            return Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSizes.pageMargin,
                vertical: AppSizes.spaceM,
              ),
              child: stackChevron
                  ? Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Align(
                          alignment: Alignment.centerRight,
                          child: Icon(
                            Icons.chevron_right,
                            size: AppSizes.iconSize,
                            color: colors.ink,
                          ),
                        ),
                        const SizedBox(height: AppSizes.spaceXs),
                        textColumn,
                      ],
                    )
                  : Row(
                      children: [
                        Expanded(child: textColumn),
                        if (onTap != null) ...[
                          const SizedBox(width: AppSizes.spaceS),
                          Icon(
                            Icons.chevron_right,
                            size: AppSizes.iconSize,
                            color: colors.ink,
                          ),
                        ],
                      ],
                    ),
            );
          },
        ),
      ),
    );

    if (onTap != null) {
      content = Material(
        color: backgroundColor ?? colors.paper,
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

    return DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: colors.line, width: AppSizes.hairline),
        ),
      ),
      child: content,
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
