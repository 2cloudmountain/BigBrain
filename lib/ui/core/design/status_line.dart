import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';
import 'app_sizes.dart';
import 'app_text.dart';

/// Visual kind of a [StatusLine] (DESIGN.md sections 7 and 8).
enum StatusKind { inProgress, error }

/// App-wide progress ring (DESIGN.md section 7).
///
/// 40 dp circle by default, 4 dp stroke, track at 15 % ink, active quarter in
/// full ink, rotating in 1.2 s. Stops animating when system animations are
/// disabled (section 11).
class StatusRing extends StatefulWidget {
  const StatusRing({
    super.key,
    this.size = AppSizes.statusIndicatorSize,
    this.strokeWidth = AppSizes.statusRingStroke,
    this.color,
  });

  final double size;
  final double strokeWidth;
  final Color? color;

  @override
  State<StatusRing> createState() => _StatusRingState();
}

class _StatusRingState extends State<StatusRing>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: AppSizes.ringSpinDuration,
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final activeColor = widget.color ?? colors.ink;
    final trackColor = widget.color != null
        ? activeColor.withValues(alpha: 0.15)
        : colors.ringTrack;

    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: widget.size,
        child: AnimatedBuilder(
          animation: _controller,
          builder: (context, _) => CustomPaint(
            painter: _StatusRingPainter(
              progress: _controller.value,
              strokeWidth: widget.strokeWidth,
              activeColor: activeColor,
              trackColor: trackColor,
            ),
          ),
        ),
      ),
    );
  }
}

class _StatusRingPainter extends CustomPainter {
  const _StatusRingPainter({
    required this.progress,
    required this.strokeWidth,
    required this.activeColor,
    required this.trackColor,
  });

  final double progress;
  final double strokeWidth;
  final Color activeColor;
  final Color trackColor;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = (math.min(size.width, size.height) - strokeWidth) / 2;
    if (radius <= 0) return;

    final trackPaint = Paint()
      ..color = trackColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    canvas.drawCircle(center, radius, trackPaint);

    final activePaint = Paint()
      ..color = activeColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.butt;
    final startAngle = -math.pi / 2 + progress * 2 * math.pi;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      startAngle,
      math.pi / 2,
      false,
      activePaint,
    );
  }

  @override
  bool shouldRepaint(_StatusRingPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.strokeWidth != strokeWidth ||
      oldDelegate.activeColor != activeColor ||
      oldDelegate.trackColor != trackColor;
}

/// 40 dp solid [AppColors.ink] disk with exclamation mark (DESIGN.md section 7).
class StatusErrorBadge extends StatelessWidget {
  const StatusErrorBadge({super.key});

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: AppSizes.statusIndicatorSize,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: colors.ink,
            shape: BoxShape.circle,
          ),
          child: Center(
            child: Icon(
              Icons.priority_high,
              size: AppSizes.iconSize,
              color: colors.onAction,
            ),
          ),
        ),
      ),
    );
  }
}

/// Status line for in-progress work or inline errors (DESIGN.md sections 7 & 8).
///
/// Moves the indicator and optional chevron onto their own top row when a
/// single word of [label] or [subtitle] would otherwise break mid-word (such as
/// on a 320 dp screen at 200 % system text scale).
class StatusLine extends StatelessWidget {
  const StatusLine({
    super.key,
    required this.label,
    this.subtitle,
    this.kind = StatusKind.inProgress,
    this.onTap,
    this.backgroundColor,
    this.showBottomHairline = false,
  });

  final String label;
  final String? subtitle;
  final StatusKind kind;
  final VoidCallback? onTap;
  final Color? backgroundColor;
  final bool showBottomHairline;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final isError = kind == StatusKind.error;
    final labelStyle = AppText.strong.copyWith(
      color: isError ? colors.error : colors.ink,
    );
    final subtitleStyle = AppText.small.copyWith(color: colors.inkSoft);
    final indicator = isError ? const StatusErrorBadge() : const StatusRing();

    Widget textColumn = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: labelStyle),
        if (subtitle != null) ...[
          const SizedBox(height: AppSizes.spaceXs),
          Text(subtitle!, style: subtitleStyle),
        ],
      ],
    );

    Widget content = LayoutBuilder(
      builder: (context, constraints) {
        final chevronChrome = onTap != null
            ? AppSizes.spaceS + AppSizes.iconSize
            : 0.0;
        final inlineTextWidth =
            constraints.maxWidth -
            AppSizes.pageMargin * 2 -
            AppSizes.statusIndicatorSize -
            AppSizes.spaceM -
            chevronChrome;
        final stackHeader =
            !_wordsFit(context, label, labelStyle, inlineTextWidth) ||
            (subtitle != null &&
                !_wordsFit(context, subtitle!, subtitleStyle, inlineTextWidth));

        return ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppSizes.rowMinHeight),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSizes.pageMargin,
              vertical: AppSizes.spaceM,
            ),
            child: stackHeader
                ? Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          indicator,
                          const Spacer(),
                          if (onTap != null)
                            Icon(
                              Icons.chevron_right,
                              size: AppSizes.iconSize,
                              color: colors.ink,
                            ),
                        ],
                      ),
                      const SizedBox(height: AppSizes.spaceS),
                      textColumn,
                    ],
                  )
                : Row(
                    children: [
                      indicator,
                      const SizedBox(width: AppSizes.spaceM),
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
          ),
        );
      },
    );

    if (onTap != null) {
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

    return DecoratedBox(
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
