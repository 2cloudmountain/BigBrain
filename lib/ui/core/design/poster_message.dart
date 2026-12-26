import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';
import 'app_sizes.dart';
import 'app_text.dart';
import 'art_panel.dart';
import 'word_fit.dart';

/// Full-screen message or summary: a frieze, then one huge text, then an
/// optional [child] (DESIGN.md section 6 F). It scrolls. The screen places its
/// action block under it.
class PosterMessage extends StatelessWidget {
  const PosterMessage({
    super.key,
    required this.message,
    this.artIndices = const [0, 1],
    this.style = AppText.poster,
    this.child,
    this.topTrailing,
    this.includeTopInset = true,
    this.shrinksInLowWindow = false,
  });

  final String message;

  /// Two arts, chosen once and for all for each screen.
  final List<int> artIndices;

  /// [AppText.poster], or [AppText.verdict] for a very short text.
  final TextStyle style;

  /// Shown under the message, aligned on the left.
  final Widget? child;

  /// A button above the frieze, on the right.
  final Widget? topTrailing;

  /// False when a widget above already keeps clear of the status bar.
  final bool includeTopInset;

  /// True to lower the frieze when the window is low (phone held sideways), so
  /// that the message is visible without scrolling.
  final bool shrinksInLowWindow;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final titleScaler = MediaQuery.textScalerOf(context)
        .clamp(maxScaleFactor: AppSizes.maxDisplayTextScale);

    final isLow =
        shrinksInLowWindow &&
        MediaQuery.sizeOf(context).height < AppSizes.lowWindowHeight;

    return SingleChildScrollView(
      child: SafeArea(
        top: includeTopInset,
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (topTrailing != null)
              Align(
                alignment: Alignment.centerRight,
                child: Padding(
                  padding: const EdgeInsets.only(right: AppSizes.spaceS),
                  child: topTrailing,
                ),
              ),
            SizedBox(
              height: isLow ? AppSizes.artMinSize : AppSizes.friezeHeight,
              width: double.infinity,
              child: ArtFrieze(indices: artIndices),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSizes.pageMargin,
                vertical: AppSizes.spaceXl,
              ),
              child: Align(
                alignment: Alignment.centerLeft,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: AppSizes.maxReadingWidth,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      LayoutBuilder(
                        builder: (context, constraints) => Text(
                          message,
                          textScaler: titleScaler,
                          style: fitLongestWord(
                            message,
                            style: style,
                            maxWidth: constraints.maxWidth,
                            textScaler: titleScaler,
                          ).copyWith(color: colors.ink),
                        ),
                      ),
                      if (child != null) ...[
                        const SizedBox(height: AppSizes.spaceL),
                        child!,
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
