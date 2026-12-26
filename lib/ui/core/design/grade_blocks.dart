import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'app_sizes.dart';
import 'app_text.dart';
import 'word_fit.dart';

/// One answer block of [GradeBlocks].
typedef GradeBlock = ({
  String label,

  /// Second line, for example "6 j".
  String detail,
  Color background,
  Color foreground,
  VoidCallback? onPressed,
});

/// The rating blocks of a review session, glued together and to the edges of
/// the screen (DESIGN.md section 7, "Boutons de note").
///
/// Four in a row, or two rows of two when a label does not fit (large text).
/// Their place and size depend only on the labels and the window, never on the
/// details: they do not move from one card to the next.
class GradeBlocks extends StatelessWidget {
  const GradeBlocks({super.key, required this.blocks});

  final List<GradeBlock> blocks;

  static const TextStyle _labelStyle = AppText.gradeLabel;
  static const TextStyle _detailStyle = AppText.small;

  @override
  Widget build(BuildContext context) {
    final textScaler = MediaQuery.textScalerOf(context);
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    return LayoutBuilder(
      builder: (context, constraints) {
        final widestLabel = blocks
            .map((b) => singleLineWidth(b.label, _labelStyle, textScaler))
            .reduce(math.max)
            .ceilToDouble();

        // The usual margin first, then smaller ones, then two rows.
        var columns = blocks.length;
        var margin = AppSizes.spaceM;
        for (final (candidateColumns, candidateMargin) in [
          (blocks.length, AppSizes.spaceM),
          (blocks.length, AppSizes.spaceS),
          (blocks.length, AppSizes.spaceXs),
          (2, AppSizes.spaceM),
          (2, AppSizes.spaceS),
        ]) {
          columns = candidateColumns;
          margin = candidateMargin;
          final width = constraints.maxWidth / columns - 2 * margin;
          if (widestLabel <= width) break;
        }

        final labelHeight = _lineHeight(_labelStyle, textScaler);
        final detailHeight = _lineHeight(_detailStyle, textScaler);
        final height = math.max(
          AppSizes.gradeMinHeight,
          labelHeight + AppSizes.spaceXs + detailHeight + 2 * AppSizes.spaceM,
        );

        return Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var start = 0; start < blocks.length; start += columns)
              Row(
                children: [
                  for (final block in blocks.skip(start).take(columns))
                    Expanded(
                      child: _GradeButton(
                        block: block,
                        margin: margin,
                        labelHeight: labelHeight,
                        detailHeight: detailHeight,
                        height: height,
                        // The last row goes down behind the system bar.
                        bottomInset: start + columns >= blocks.length
                            ? bottomInset
                            : 0,
                      ),
                    ),
                ],
              ),
          ],
        );
      },
    );
  }

  static double _lineHeight(TextStyle style, TextScaler textScaler) =>
      (textScaler.scale(style.fontSize!) * style.height!).ceilToDouble();
}

class _GradeButton extends StatelessWidget {
  const _GradeButton({
    required this.block,
    required this.margin,
    required this.labelHeight,
    required this.detailHeight,
    required this.height,
    required this.bottomInset,
  });

  final GradeBlock block;
  final double margin;
  final double labelHeight;
  final double detailHeight;
  final double height;
  final double bottomInset;

  @override
  Widget build(BuildContext context) {
    final foreground = block.foreground;

    return SizedBox(
      height: height + bottomInset,
      child: FilledButton(
        onPressed: block.onPressed,
        style: ButtonStyle(
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          // Pressing or disabling a block keeps its color: only what is on it
          // changes, so the row does not flash while an answer is saved.
          backgroundColor: WidgetStatePropertyAll(block.background),
          foregroundColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.disabled)
                ? foreground.withValues(alpha: 0.55)
                : foreground,
          ),
          overlayColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.pressed)
                ? foreground.withValues(alpha: 0.15)
                : Colors.transparent,
          ),
          side: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.focused)
                ? BorderSide(color: foreground, width: AppSizes.focusOutline)
                : BorderSide.none,
          ),
          alignment: Alignment.centerLeft,
          padding: WidgetStatePropertyAll(
            EdgeInsets.only(left: margin, right: margin, bottom: bottomInset),
          ),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _line(block.label, GradeBlocks._labelStyle, labelHeight),
            const SizedBox(height: AppSizes.spaceXs),
            _line(block.detail, GradeBlocks._detailStyle, detailHeight),
          ],
        ),
      ),
    );
  }

  /// One line of fixed height, made smaller rather than cut if it is too wide.
  Widget _line(String text, TextStyle style, double height) {
    return SizedBox(
      height: height,
      child: FittedBox(
        fit: BoxFit.scaleDown,
        alignment: Alignment.centerLeft,
        child: Text(text, maxLines: 1, style: style),
      ),
    );
  }
}
