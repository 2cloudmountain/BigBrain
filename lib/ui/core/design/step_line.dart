import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';
import 'app_sizes.dart';
import 'app_text.dart';
import 'status_line.dart';

/// Visual state of a processing step (DESIGN.md section 7: "Étapes d'un
/// traitement").
enum StepLineState { waiting, running, done, failed }

/// One step of a multi-step process (DESIGN.md section 7: "Étapes d'un
/// traitement").
///
/// Renders a 40 dp status indicator (empty 2 dp circle at 30 % ink for
/// [StepLineState.waiting], [StatusRing] for [StepLineState.running], solid
/// ink disk with check mark for [StepLineState.done], [StatusErrorBadge] with
/// error text for [StepLineState.failed]), the step label and status text, and
/// optional usage details (duration and cost). Adapts smoothly on narrow
/// viewports and 200 % system text scale so no word breaks mid-word.
class StepLine extends StatelessWidget {
  const StepLine({
    super.key,
    required this.label,
    required this.statusLabel,
    required this.state,
    this.durationLabel,
    this.costLabel,
    this.showBottomHairline = true,
  });

  final String label;
  final String statusLabel;
  final StepLineState state;
  final String? durationLabel;
  final String? costLabel;
  final bool showBottomHairline;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final isFailed = state == StepLineState.failed;
    final isWaiting = state == StepLineState.waiting;

    final labelStyle = AppText.strong.copyWith(
      color: isFailed
          ? colors.error
          : isWaiting
          ? colors.inkSoft
          : colors.ink,
    );
    final statusStyle = AppText.small.copyWith(
      color: isFailed ? colors.error : colors.inkSoft,
    );
    final usageStyle = AppText.small.copyWith(color: colors.inkSoft);
    final hasUsage = durationLabel != null && costLabel != null;

    final indicator = _StepIndicator(state: state);

    Widget content = Align(
      alignment: Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          maxWidth: AppSizes.maxReadingWidth,
          minHeight: AppSizes.rowMinHeight,
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            final innerWidth = constraints.maxWidth - AppSizes.pageMargin * 2;
            const indicatorChrome =
                AppSizes.statusIndicatorSize + AppSizes.spaceM;
            final inlineTextWidth = innerWidth - indicatorChrome;

            var placeUsageTrailing = false;
            if (hasUsage) {
              final trailingWidth = math.max(
                _measureLine(context, durationLabel!, usageStyle),
                _measureLine(context, costLabel!, usageStyle),
              );
              final textWidthWithTrailing =
                  inlineTextWidth - AppSizes.spaceM - trailingWidth;
              placeUsageTrailing =
                  trailingWidth <= innerWidth * 0.42 &&
                  _wordsFit(
                    context,
                    label,
                    labelStyle,
                    textWidthWithTrailing,
                  ) &&
                  _wordsFit(
                    context,
                    statusLabel,
                    statusStyle,
                    textWidthWithTrailing,
                  );
            }

            final stackedUsageText = hasUsage
                ? '$durationLabel · $costLabel'
                : null;
            final stackIndicator =
                !placeUsageTrailing &&
                (!_wordsFit(context, label, labelStyle, inlineTextWidth) ||
                    !_wordsFit(
                      context,
                      statusLabel,
                      statusStyle,
                      inlineTextWidth,
                    ) ||
                    (stackedUsageText != null &&
                        !_wordsFit(
                          context,
                          stackedUsageText,
                          usageStyle,
                          inlineTextWidth,
                        )));

            final textColumn = Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: labelStyle),
                const SizedBox(height: AppSizes.spaceXs),
                Text(statusLabel, style: statusStyle),
                if (hasUsage && !placeUsageTrailing) ...[
                  const SizedBox(height: AppSizes.spaceXs),
                  Text(stackedUsageText!, style: usageStyle),
                ],
              ],
            );

            return Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSizes.pageMargin,
                vertical: AppSizes.spaceM,
              ),
              child: stackIndicator
                  ? Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        indicator,
                        const SizedBox(height: AppSizes.spaceS),
                        textColumn,
                      ],
                    )
                  : Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        indicator,
                        const SizedBox(width: AppSizes.spaceM),
                        Expanded(child: textColumn),
                        if (placeUsageTrailing) ...[
                          const SizedBox(width: AppSizes.spaceM),
                          Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                durationLabel!,
                                textAlign: TextAlign.end,
                                style: usageStyle,
                              ),
                              const SizedBox(height: AppSizes.spaceXs),
                              Text(
                                costLabel!,
                                textAlign: TextAlign.end,
                                style: usageStyle,
                              ),
                            ],
                          ),
                        ],
                      ],
                    ),
            );
          },
        ),
      ),
    );

    if (!showBottomHairline) return content;

    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(color: colors.line, width: AppSizes.hairline),
        ),
      ),
      child: content,
    );
  }

  double _measureLine(BuildContext context, String text, TextStyle style) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: style),
      maxLines: 1,
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    return painter.width;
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

class _StepIndicator extends StatelessWidget {
  const _StepIndicator({required this.state});

  final StepLineState state;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return switch (state) {
      StepLineState.running => const StatusRing(),
      StepLineState.failed => const StatusErrorBadge(),
      StepLineState.done => ExcludeSemantics(
        child: SizedBox.square(
          dimension: AppSizes.statusIndicatorSize,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: colors.ink,
              shape: BoxShape.circle,
            ),
            child: Center(
              child: Icon(
                Icons.check,
                size: AppSizes.iconSize,
                color: colors.onAction,
              ),
            ),
          ),
        ),
      ),
      StepLineState.waiting => ExcludeSemantics(
        child: SizedBox.square(
          dimension: AppSizes.statusIndicatorSize,
          child: DecoratedBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(
                color: colors.ink.withValues(alpha: 0.30),
                width: AppSizes.fieldUnderline,
              ),
            ),
          ),
        ),
      ),
    };
  }
}
