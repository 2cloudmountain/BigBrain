import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';
import 'app_sizes.dart';
import 'app_text.dart';
import 'art_panel.dart';

/// A single choice shown inside an unfolded [ExpandableSubjectBand]
/// (DESIGN.md section 7, "Bande dépliée").
class BandChoice {
  const BandChoice({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;
}

/// Subject band that unfolds vertically on tap to reveal its choices on the
/// same flat color (DESIGN.md section 7, "Bande dépliée").
///
/// Persists open/closed state in [PageStorage] using [key] (typically a
/// [PageStorageKey]) so scrolling or switching tabs preserves expansion.
class ExpandableSubjectBand extends StatefulWidget {
  const ExpandableSubjectBand({
    super.key,
    required this.name,
    required this.flatColor,
    required this.artIndex,
    required this.choices,
    this.compact = false,
  });

  final String name;
  final Color flatColor;
  final int artIndex;
  final List<BandChoice> choices;
  final bool compact;

  @override
  State<ExpandableSubjectBand> createState() => _ExpandableSubjectBandState();
}

class _ExpandableSubjectBandState extends State<ExpandableSubjectBand> {
  static const double _choiceMinHeight = 50;
  static const double _choiceIconSize = 22;

  bool _expanded = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final stored = PageStorage.maybeOf(context)?.readState(context);
    if (stored is bool) _expanded = stored;
  }

  void _toggle() {
    setState(() => _expanded = !_expanded);
    PageStorage.maybeOf(context)?.writeState(context, _expanded);
  }

  @override
  Widget build(BuildContext context) {
    final minHeight = widget.compact
        ? AppSizes.bandCompactHeight
        : AppSizes.bandHeight;
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : AppSizes.motionDuration;
    final dividerColor = AppColors.onFlat.withValues(alpha: 0.20);

    return Material(
      color: widget.flatColor,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            expanded: _expanded,
            button: true,
            child: InkWell(
              onTap: _toggle,
              borderRadius: BorderRadius.zero,
              overlayColor: WidgetStateProperty.resolveWith((states) {
                if (states.contains(WidgetState.pressed)) {
                  return AppColors.onFlat.withValues(alpha: 0.08);
                }
                return Colors.transparent;
              }),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final availableTextWidth =
                      constraints.maxWidth -
                      AppSizes.pageMargin -
                      AppSizes.spaceS -
                      AppSizes.minTouchTarget -
                      minHeight;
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
                                  widget.name,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: _fitNameStyle(
                                    context,
                                    availableTextWidth,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          SizedBox(
                            width: AppSizes.minTouchTarget,
                            child: Center(
                              child: AnimatedRotation(
                                turns: _expanded ? 0.5 : 0,
                                duration: duration,
                                curve: AppSizes.motionCurve,
                                child: const Icon(
                                  Icons.expand_more,
                                  size: AppSizes.iconSize,
                                  color: AppColors.onFlat,
                                ),
                              ),
                            ),
                          ),
                          SizedBox(
                            width: minHeight,
                            child: ArtPanel(index: widget.artIndex),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
          AnimatedSize(
            duration: duration,
            curve: AppSizes.motionCurve,
            alignment: Alignment.topCenter,
            child: _expanded
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (var i = 0; i < widget.choices.length; i++)
                        _UnfoldedChoiceRow(
                          choice: widget.choices[i],
                          isFirst: i == 0,
                          dividerColor: dividerColor,
                          minHeight: _choiceMinHeight,
                          iconSize: _choiceIconSize,
                        ),
                    ],
                  )
                : const SizedBox.shrink(),
          ),
        ],
      ),
    );
  }

  TextStyle _fitNameStyle(BuildContext context, double maxWidth) {
    final base = AppText.band.copyWith(color: AppColors.onFlat);
    if (maxWidth <= 0) return base;

    final textScaler = MediaQuery.textScalerOf(context);
    final textDirection = Directionality.of(context);
    final baseSize = base.fontSize!;
    var maxWordWidth = 0.0;

    for (final word in widget.name.split(RegExp(r'\s+'))) {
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

    final scaledSize = (baseSize * (maxWidth / maxWordWidth) * 0.98).clamp(
      AppSizes.minBlueFlatTextSize,
      baseSize,
    );
    return base.copyWith(fontSize: scaledSize);
  }
}

class _UnfoldedChoiceRow extends StatelessWidget {
  const _UnfoldedChoiceRow({
    required this.choice,
    required this.isFirst,
    required this.dividerColor,
    required this.minHeight,
    required this.iconSize,
  });

  final BandChoice choice;
  final bool isFirst;
  final Color dividerColor;
  final double minHeight;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    final textStyle = AppText.body.copyWith(
      height: 1.3,
      fontWeight: isFirst ? FontWeight.w600 : FontWeight.w500,
      color: AppColors.onFlat,
    );

    return DecoratedBox(
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(color: dividerColor, width: AppSizes.hairline),
        ),
      ),
      child: InkWell(
        onTap: choice.onTap,
        borderRadius: BorderRadius.zero,
        overlayColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.pressed)) {
            return AppColors.onFlat.withValues(alpha: 0.08);
          }
          return Colors.transparent;
        }),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: minHeight),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSizes.pageMargin,
              vertical: AppSizes.spaceM,
            ),
            child: Row(
              children: [
                Icon(choice.icon, size: iconSize, color: AppColors.onFlat),
                const SizedBox(width: AppSizes.spaceM),
                Expanded(child: Text(choice.label, style: textStyle)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
