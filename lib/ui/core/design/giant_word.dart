import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'app_sizes.dart';
import 'shape_letters.dart';

/// Giant word of a tab, whole, with letters built from the shapes of the art
/// panels (DESIGN.md section 6 A).
///
/// The letters have the same size in every tab: the longest of [tabWords]
/// decides. The word never wraps, and is never cut. Screen readers read it as
/// a header.
class GiantWord extends StatelessWidget {
  const GiantWord(
    this.word, {
    super.key,
    this.isWide = false,
    this.topPadding = AppSizes.giantWordTop,
  });

  /// The titles of the tabs.
  static const List<String> tabWords = [
    'Dossiers',
    'Tchat',
    'Fiches',
    'Réglages',
  ];

  final String word;
  final bool isWide;
  final double topPadding;

  @override
  Widget build(BuildContext context) {
    assert(
      ShapeLetters.canDraw(word),
      'Draw the missing letters of "$word" in ShapeLetters.',
    );
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textScale = MediaQuery.textScalerOf(context)
        .clamp(maxScaleFactor: AppSizes.maxDisplayTextScale)
        .scale(1);
    final capHeight = isWide
        ? AppSizes.giantWordCapHeightWide
        : AppSizes.giantWordCapHeight;

    return Semantics(
      label: word,
      header: true,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          AppSizes.pageMargin,
          topPadding,
          AppSizes.pageMargin,
          isWide ? AppSizes.spaceS : AppSizes.giantWordBottom,
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final longest = [
              ...tabWords,
              word,
            ].map(ShapeLetters.widthOf).reduce(math.max);
            final scale = math.min(
              capHeight * textScale / ShapeLetters.capHeight,
              constraints.maxWidth / longest,
            );
            if (scale <= 0) return const SizedBox.shrink();
            return Align(
              alignment: Alignment.centerLeft,
              heightFactor: 1,
              child: CustomPaint(
                size: Size(
                  ShapeLetters.widthOf(word) * scale,
                  ShapeLetters.bottomOf(word) * scale,
                ),
                painter: _GiantWordPainter(
                  word: word,
                  scale: scale,
                  isDark: isDark,
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _GiantWordPainter extends CustomPainter {
  const _GiantWordPainter({
    required this.word,
    required this.scale,
    required this.isDark,
  });

  final String word;
  final double scale;
  final bool isDark;

  @override
  void paint(Canvas canvas, Size size) =>
      ShapeLetters.paint(canvas, word, scale: scale, isDark: isDark);

  @override
  bool shouldRepaint(_GiantWordPainter oldDelegate) =>
      oldDelegate.word != word ||
      oldDelegate.scale != scale ||
      oldDelegate.isDark != isDark;
}
