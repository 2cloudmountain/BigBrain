import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';
import 'app_sizes.dart';
import 'app_text.dart';
import 'art_panel.dart';
import 'path_bar.dart';
import 'word_fit.dart';

/// Colored header for template B/C screens (DESIGN.md section 6).
///
/// Renders either:
/// - Compact layout (< 1000 dp): full-bleed colored block with a 48 dp top row
///   for navigation/actions, [AppText.poster] title aligned bottom-left, and
///   [ArtPanel] flush to the right and bottom edges.
/// - Wide layout (>= 1000 dp): full-height 380 dp left column with top bar,
///   380 x 380 [ArtPanel], and 88 dp title underneath.
class ColoredHeader extends StatelessWidget {
  const ColoredHeader({
    super.key,
    required this.title,
    required this.flatColor,
    required this.artIndex,
    this.actions = const [],
    this.path = const [],
    this.isWideColumn = false,
    this.bodyMinHeight = AppSizes.headerBodyMinHeight,
  });

  final String title;
  final Color flatColor;
  final int artIndex;
  final List<Widget> actions;

  /// The folders that contain the open one, shown next to the back button, or
  /// under it if there is not enough room. Empty: no path.
  final List<PathStep> path;
  final bool isWideColumn;

  /// Height under the top row in the compact layout. Lower on a review
  /// session (section 6 D), never below [AppSizes.artMinSize].
  final double bodyMinHeight;

  @override
  Widget build(BuildContext context) {
    final canPop = ModalRoute.of(context)?.impliesAppBarDismissal ?? false;
    final titleScaler = MediaQuery.textScalerOf(context)
        .clamp(maxScaleFactor: AppSizes.maxDisplayTextScale);

    if (isWideColumn) {
      return _buildWideColumn(context, canPop, titleScaler);
    }
    return _buildCompactHeader(context, canPop, titleScaler);
  }

  Widget _buildTopRow(BuildContext context, bool canPop, double width) {
    final pathWidth =
        width - AppSizes.minTouchTarget * ((canPop ? 1 : 0) + actions.length);
    final textScale = MediaQuery.textScalerOf(context).scale(1);
    final isInline =
        pathWidth >= AppSizes.pathMinWidth &&
        textScale <= AppSizes.pathMaxInlineTextScale;
    final row = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: AppSizes.headerTopBarHeight),
      child: Row(
        children: [
          if (canPop)
            const BackButton(color: AppColors.onFlat)
          else
            const SizedBox(height: AppSizes.headerTopBarHeight),
          if (path.isNotEmpty && isInline)
            Expanded(child: PathBar(steps: path))
          else
            const Spacer(),
          ...actions,
        ],
      ),
    );
    if (path.isEmpty || isInline) return row;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        row,
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSizes.pageMargin - AppSizes.spaceXs,
          ),
          child: PathBar(steps: path),
        ),
      ],
    );
  }

  Widget _buildCompactHeader(
    BuildContext context,
    bool canPop,
    TextScaler titleScaler,
  ) {
    return ColoredBox(
      color: flatColor,
      child: SafeArea(
        bottom: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            // Section 6: art occupies 35% to 50% of the width (minimum 84 dp).
            final fraction = width < AppSizes.mediumBreakpoint
                ? AppSizes.headerArtMinFraction
                : AppSizes.headerArtDefaultFraction;
            final artWidth = (width * fraction).clamp(
              AppSizes.artMinSize,
              width * AppSizes.headerArtMaxFraction,
            );
            final showArt = width >= AppSizes.artMinSize * 2;
            final titleStyle = fitLongestWord(
              title,
              style: AppText.poster,
              maxWidth:
                  width -
                  (showArt ? artWidth : 0) -
                  AppSizes.pageMargin -
                  AppSizes.spaceM,
              textScaler: titleScaler,
            );

            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildTopRow(context, canPop, width),
                ConstrainedBox(
                  constraints: BoxConstraints(minHeight: bodyMinHeight),
                  child: IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(
                          child: Align(
                            alignment: Alignment.bottomLeft,
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(
                                AppSizes.pageMargin,
                                AppSizes.spaceS,
                                AppSizes.spaceM,
                                // The box of the title goes 6 dp under its
                                // line (wholeLetters): 20 dp in all.
                                AppSizes.spaceM,
                              ),
                              child: Semantics(
                                header: true,
                                child: Text(
                                  title,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  textHeightBehavior: AppText.wholeLetters,
                                  textScaler: titleScaler,
                                  style: titleStyle.copyWith(
                                    color: AppColors.onFlat,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                        if (showArt)
                          SizedBox(
                            width: artWidth,
                            child: ArtPanel(index: artIndex),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildWideColumn(
    BuildContext context,
    bool canPop,
    TextScaler titleScaler,
  ) {
    final titleStyle = fitLongestWord(
      title,
      style: AppText.posterWide,
      maxWidth: AppSizes.wideHeaderWidth - 2 * AppSizes.pageMargin,
      textScaler: titleScaler,
    );
    return SizedBox(
      width: AppSizes.wideHeaderWidth,
      child: ColoredBox(
        color: flatColor,
        child: SafeArea(
          right: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildTopRow(context, canPop, AppSizes.wideHeaderWidth),
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SizedBox(
                        width: AppSizes.wideHeaderWidth,
                        height: AppSizes.wideHeaderWidth,
                        child: ArtPanel(index: artIndex),
                      ),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(
                          AppSizes.pageMargin,
                          AppSizes.spaceXl,
                          AppSizes.pageMargin,
                          AppSizes.spaceXl,
                        ),
                        child: Semantics(
                          header: true,
                          child: Text(
                            title,
                            textScaler: titleScaler,
                            style: titleStyle.copyWith(color: AppColors.onFlat),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
