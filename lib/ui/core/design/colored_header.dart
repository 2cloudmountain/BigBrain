import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';
import 'app_sizes.dart';
import 'app_text.dart';
import 'art_panel.dart';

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
    this.isWideColumn = false,
  });

  final String title;
  final Color flatColor;
  final int artIndex;
  final List<Widget> actions;
  final bool isWideColumn;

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

  Widget _buildTopRow(bool canPop) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: AppSizes.headerTopBarHeight),
      child: Row(
        children: [
          if (canPop)
            const BackButton(color: AppColors.onFlat)
          else
            const SizedBox(height: AppSizes.headerTopBarHeight),
          const Spacer(),
          ...actions,
        ],
      ),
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
            final titleMaxWidth =
                width -
                (showArt ? artWidth : 0) -
                AppSizes.pageMargin -
                AppSizes.spaceM;
            final titleStyle = _fitTitleStyle(
              context,
              base: AppText.poster.copyWith(color: AppColors.onFlat),
              maxWidth: titleMaxWidth,
              textScaler: titleScaler,
            );

            return Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildTopRow(canPop),
                ConstrainedBox(
                  constraints: const BoxConstraints(
                    minHeight: AppSizes.headerBodyMinHeight,
                  ),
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
                                AppSizes.pageMargin,
                              ),
                              child: Semantics(
                                header: true,
                                child: Text(
                                  title,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  textScaler: titleScaler,
                                  style: titleStyle,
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
    return SizedBox(
      width: AppSizes.wideHeaderWidth,
      child: ColoredBox(
        color: flatColor,
        child: SafeArea(
          right: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildTopRow(canPop),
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
                            style: _fitTitleStyle(
                              context,
                              base: AppText.posterWide.copyWith(
                                color: AppColors.onFlat,
                              ),
                              maxWidth:
                                  AppSizes.wideHeaderWidth -
                                  AppSizes.pageMargin * 2,
                              textScaler: titleScaler,
                            ),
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

  TextStyle _fitTitleStyle(
    BuildContext context, {
    required TextStyle base,
    required double maxWidth,
    required TextScaler textScaler,
  }) {
    if (maxWidth <= 0) return base;
    final textDirection = Directionality.of(context);
    final baseSize = base.fontSize!;
    final baseSpacing = base.letterSpacing ?? 0;
    var maxWordWidth = 0.0;

    for (final word in title.split(RegExp(r'\s+'))) {
      if (word.isEmpty) continue;
      final painter = TextPainter(
        text: TextSpan(text: word, style: base),
        maxLines: 1,
        textDirection: textDirection,
        textScaler: textScaler,
      )..layout();
      maxWordWidth = math.max(maxWordWidth, painter.width);
    }

    if (maxWordWidth <= maxWidth) return base;

    final ratio = (maxWidth / maxWordWidth) * 0.98;
    final scaledSize = (baseSize * ratio).clamp(
      AppSizes.minBlueFlatTextSize,
      baseSize,
    );
    final effectiveRatio = scaledSize / baseSize;
    return base.copyWith(
      fontSize: scaledSize,
      letterSpacing: baseSpacing * effectiveRatio,
    );
  }
}
