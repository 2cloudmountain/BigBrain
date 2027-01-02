import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';
import 'app_sizes.dart';
import 'app_text.dart';
import 'art_panel.dart';
import 'fold_arrow.dart';
import 'word_fit.dart';

/// Full-width subject band for phone and tablet lists (DESIGN.md section 7).
///
/// Height is 92 dp (84 dp in long lists), growing cleanly if the subject name
/// wraps or scales to 200 %. No margins, no hairlines, no gaps between bands.
class SubjectBand extends StatelessWidget {
  const SubjectBand({
    super.key,
    required this.name,
    required this.flatColor,
    required this.artIndex,
    required this.onTap,
    this.trailing,
    this.arrow,
    this.compact = false,
  });

  final String name;
  final Color flatColor;
  final int artIndex;
  final VoidCallback onTap;

  /// Options menu.
  final Widget? trailing;
  final FoldArrow? arrow;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final minHeight = compact
        ? AppSizes.bandCompactHeight
        : AppSizes.bandHeight;

    return Material(
      color: flatColor,
      child: Semantics(
        button: true,
        expanded: arrow?.isOpen,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.zero,
          overlayColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.pressed)) {
              return AppColors.onFlat.withValues(alpha: 0.08);
            }
            return Colors.transparent;
          }),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final width =
                  constraints.maxWidth -
                  AppSizes.pageMargin -
                  AppSizes.spaceS -
                  minHeight;
              final isStacked =
                  trailing != null &&
                  arrow != null &&
                  FolderEnd.mustStack(
                    context,
                    name,
                    smallestStyle: AppText.band.copyWith(
                      fontSize: AppSizes.minBlueFlatTextSize,
                    ),
                    maxWidth: width,
                  );
              final columns = isStacked || trailing == null || arrow == null
                  ? 1
                  : 2;
              return ConstrainedBox(
                constraints: BoxConstraints(minHeight: minHeight),
                child: IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(
                              AppSizes.pageMargin,
                              AppSizes.spaceM,
                              AppSizes.spaceS,
                              AppSizes.spaceM,
                            ),
                            child: Text(
                              name,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              textHeightBehavior: AppText.wholeLetters,
                              style: fitSubjectName(
                                context,
                                name,
                                width - AppSizes.minTouchTarget * columns,
                              ),
                            ),
                          ),
                        ),
                      ),
                      Center(
                        child: IconTheme.merge(
                          data: const IconThemeData(
                            color: AppColors.onFlat,
                            size: AppSizes.iconSize,
                          ),
                          child: FolderEnd(
                            menu: trailing,
                            arrow: arrow,
                            isStacked: isStacked,
                          ),
                        ),
                      ),
                      SizedBox(
                        width: minHeight,
                        child: ArtPanel(index: artIndex),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Vertical subject poster for wide screens >= 1000 dp (DESIGN.md section 6).
///
/// Touches adjacent posters and the bottom edge of the screen. Art panel on
/// top (square by default, shortened with [BoxFit.cover] if vertical height is
/// tight), options menu top-left below the art (so it stays reachable even when
/// a poster peeks at the right edge), and subject name at the bottom with
/// automatic word-fit sizing so single words never break mid-word.
class SubjectPoster extends StatelessWidget {
  const SubjectPoster({
    super.key,
    required this.name,
    required this.flatColor,
    required this.artIndex,
    required this.minHeight,
    required this.onTap,
    required this.trailing,
    this.width = AppSizes.widePosterWidth,
    this.artHeight,
  });

  final String name;
  final Color flatColor;
  final int artIndex;
  final double minHeight;
  final VoidCallback onTap;
  final Widget trailing;
  final double width;
  final double? artHeight;

  @override
  Widget build(BuildContext context) {
    final effectiveArtHeight = (artHeight ?? width).clamp(
      AppSizes.artMinSize,
      width,
    );
    final availableTextWidth = width - AppSizes.spaceM * 2;
    final nameStyle = fitSubjectName(context, name, availableTextWidth);

    return Material(
      color: flatColor,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.zero,
        overlayColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.pressed)) {
            return AppColors.onFlat.withValues(alpha: 0.08);
          }
          return Colors.transparent;
        }),
        child: SizedBox(
          width: width,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: minHeight),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                      width: width,
                      height: effectiveArtHeight,
                      child: ArtPanel(index: artIndex),
                    ),
                    // Top-left under the art keeps the options button reachable
                    // even when a poster is partially visible at the right edge
                    // of a horizontally scrollable row.
                    Align(
                      alignment: Alignment.topLeft,
                      child: Padding(
                        padding: const EdgeInsets.only(left: AppSizes.spaceXs),
                        child: IconTheme.merge(
                          data: const IconThemeData(
                            color: AppColors.onFlat,
                            size: AppSizes.iconSize,
                          ),
                          child: trailing,
                        ),
                      ),
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSizes.spaceM,
                    AppSizes.spaceNone,
                    AppSizes.spaceM,
                    AppSizes.spaceM,
                  ),
                  child: Text(
                    name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    textHeightBehavior: AppText.wholeLetters,
                    style: nameStyle,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
