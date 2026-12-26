import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';
import 'app_sizes.dart';
import 'app_text.dart';

/// Geometric poster composition drawn with [CustomPainter] (DESIGN.md section 5).
///
/// Each composition (0..7) is defined on a 200 x 200 canvas, cropped with
/// [BoxFit.cover] semantics (never stretched), and excluded from screen
/// readers. Colors stay unchanged in dark mode.
class ArtPanel extends StatelessWidget {
  const ArtPanel({super.key, required this.index, this.enforceMinSize = true});

  /// Composition index (mapped with modulo 8).
  final int index;

  /// Section 5 enforces an 84 dp minimum side for standalone panels; disabled
  /// inside [GiantWord] where height is 0.72 x fontSize (section 6 A).
  final bool enforceMinSize;

  /// Order used when two adjacent bands in a list share the same flat color.
  static const List<Color> flatOrder = [
    AppColors.coral,
    AppColors.blue,
    AppColors.apricot,
    AppColors.cream,
  ];

  /// Background flat color paired with [index] (DESIGN.md section 5).
  static Color flatColorFor(int index) {
    return switch (index % 8) {
      0 || 5 => AppColors.coral,
      1 || 7 => AppColors.blue,
      2 || 6 => AppColors.apricot,
      _ => AppColors.cream,
    };
  }

  /// Assigns flat band colors for an ordered list of subject IDs so that two
  /// adjacent bands never share the same color (DESIGN.md section 5).
  static List<Color> bandColorsFor(Iterable<int> subjectIds) {
    final result = <Color>[];
    Color? previous;
    for (final id in subjectIds) {
      var color = flatColorFor(id);
      if (color == previous) {
        final next = (flatOrder.indexOf(color) + 1) % flatOrder.length;
        color = flatOrder[next];
      }
      result.add(color);
      previous = color;
    }
    return result;
  }

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: CustomPaint(
        painter: _ArtPanelPainter(
          index: index % 8,
          minSize: enforceMinSize ? AppSizes.artMinSize : 0,
        ),
        size: Size.zero,
      ),
    );
  }
}

/// Two or three [ArtPanel]s placed side by side with zero gap (DESIGN.md
/// sections 5 and 6).
class ArtFrieze extends StatelessWidget {
  const ArtFrieze({
    super.key,
    required this.indices,
    this.enforceMinSize = true,
  });

  final List<int> indices;
  final bool enforceMinSize;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final index in indices)
            Expanded(
              child: ArtPanel(index: index, enforceMinSize: enforceMinSize),
            ),
        ],
      ),
    );
  }
}

/// Tab-screen giant split word with an embedded art panel or frieze
/// (DESIGN.md section 6 A).
///
/// The two word halves never wrap onto two lines; if space is tight, the font
/// size shrinks so the embedded art stays at least as wide as it is tall.
/// Exposed to screen readers as a single header word ([leftPart] + [rightPart]).
class GiantWord extends StatelessWidget {
  const GiantWord({
    super.key,
    required this.leftPart,
    required this.rightPart,
    this.artIndices = const [0, 1, 2],
    this.baseStyle = AppText.giant,
    this.horizontalMargin = AppSizes.pageMargin,
    this.topPadding = AppSizes.giantWordTop,
    this.bottomPadding = AppSizes.giantWordBottom,
  });

  final String leftPart;
  final String rightPart;
  final List<int> artIndices;
  final TextStyle baseStyle;
  final double horizontalMargin;
  final double topPadding;
  final double bottomPadding;

  String get fullWord => '$leftPart$rightPart';

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final textDirection = Directionality.of(context);
    final clampedScale = MediaQuery.textScalerOf(context)
        .clamp(maxScaleFactor: AppSizes.maxDisplayTextScale);

    return Semantics(
      label: fullWord,
      header: true,
      child: ExcludeSemantics(
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            horizontalMargin,
            topPadding,
            horizontalMargin,
            bottomPadding,
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              final maxWidth = constraints.maxWidth;
              if (maxWidth <= 0) return const SizedBox.shrink();

              final baseFontSize = baseStyle.fontSize!;
              final baseLetterSpacing = baseStyle.letterSpacing ?? 0;
              var fontSize = clampedScale.scale(baseFontSize);

              double measure(String text, double size) {
                final ratio = size / baseFontSize;
                final painter = TextPainter(
                  text: TextSpan(
                    text: text,
                    style: baseStyle.copyWith(
                      fontSize: size,
                      letterSpacing: baseLetterSpacing * ratio,
                    ),
                  ),
                  maxLines: 1,
                  textDirection: textDirection,
                  textScaler: TextScaler.noScaling,
                )..layout();
                return painter.width;
              }

              // Ensure left + right + 2 gaps + square art fit on one line.
              double totalNeeded(double size) {
                final artHeight = size * AppSizes.giantWordArtRatio;
                final gap = size * 0.14;
                return measure(leftPart, size) +
                    measure(rightPart, size) +
                    gap * 2 +
                    artHeight;
              }

              final needed = totalNeeded(fontSize);
              if (needed > maxWidth) {
                fontSize = fontSize * (maxWidth / needed) * 0.98;
              }
              // Re-check once after scaling to guarantee zero rounding overflow.
              final recheck = totalNeeded(fontSize);
              if (recheck > maxWidth) {
                fontSize = fontSize * (maxWidth / recheck) * 0.98;
              }

              final ratio = fontSize / baseFontSize;
              final style = baseStyle.copyWith(
                fontSize: fontSize,
                letterSpacing: baseLetterSpacing * ratio,
                color: colors.ink,
              );
              final leftWidth = measure(leftPart, fontSize);
              final rightWidth = measure(rightPart, fontSize);
              final gap = fontSize * 0.14;
              final artHeight = fontSize * AppSizes.giantWordArtRatio;
              final artWidth = math.max(
                artHeight,
                maxWidth - leftWidth - rightWidth - gap * 2,
              );

              final panelCount = artWidth >= artHeight * 2.4
                  ? math.min(3, artIndices.length)
                  : artWidth >= artHeight * 1.5
                  ? math.min(2, artIndices.length)
                  : 1;
              final shownIndices = artIndices.take(panelCount).toList();

              return Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Text(
                    leftPart,
                    maxLines: 1,
                    softWrap: false,
                    textScaler: TextScaler.noScaling,
                    style: style,
                  ),
                  SizedBox(width: gap),
                  Expanded(
                    child: Padding(
                      // Align the 0.72 x fontSize art band with Outfit's
                      // cap-height and baseline instead of the full em-box.
                      padding: EdgeInsets.only(top: fontSize * 0.05),
                      child: SizedBox(
                        height: artHeight,
                        child: ArtFrieze(
                          indices: shownIndices,
                          enforceMinSize: false,
                        ),
                      ),
                    ),
                  ),
                  SizedBox(width: gap),
                  Text(
                    rightPart,
                    maxLines: 1,
                    softWrap: false,
                    textScaler: TextScaler.noScaling,
                    style: style,
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _ArtPanelPainter extends CustomPainter {
  const _ArtPanelPainter({required this.index, required this.minSize});

  final int index;
  final double minSize;

  static const double _canvasSize = 200;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width < minSize || size.height < minSize) {
      return;
    }
    if (size.width <= 0 || size.height <= 0) {
      return;
    }

    canvas.save();
    canvas.clipRect(Offset.zero & size);

    // BoxFit.cover projection of the 200 x 200 composition without distortion.
    final scale = math.max(size.width, size.height) / _canvasSize;
    final dx = (size.width - _canvasSize * scale) / 2;
    final dy = (size.height - _canvasSize * scale) / 2;
    canvas.translate(dx, dy);
    canvas.scale(scale);

    // Keep fine lines at 1.6 dp on screen regardless of panel size (section 5).
    final stroke = Paint()
      ..color = AppColors.onFlat
      ..style = PaintingStyle.stroke
      ..strokeWidth = AppSizes.artStroke / scale;

    switch (index) {
      case 0:
        _paintComposition0(canvas, stroke);
      case 1:
        _paintComposition1(canvas, stroke);
      case 2:
        _paintComposition2(canvas, stroke);
      case 3:
        _paintComposition3(canvas, stroke);
      case 4:
        _paintComposition4(canvas, stroke);
      case 5:
        _paintComposition5(canvas);
      case 6:
        _paintComposition6(canvas, stroke);
      case 7:
        _paintComposition7(canvas);
    }

    canvas.restore();
  }

  void _paintComposition0(Canvas canvas, Paint stroke) {
    _bg(canvas, AppColors.coral);
    _rect(canvas, 100, 0, 100, 200, AppColors.apricot);
    _part(canvas, 200, 0, 78, 90, 90, AppColors.blue);
    _disk(canvas, 100, 112, 60, AppColors.onFlat);
    _part(canvas, 100, 112, 60, -90, 180, AppColors.cream);
    canvas.drawArc(
      Rect.fromCircle(center: const Offset(100, 112), radius: 84),
      _deg(90),
      _deg(180),
      false,
      stroke,
    );
    _line(canvas, 100, 0, 100, 200, stroke);
    _line(canvas, 0, 112, 40, 112, stroke);
  }

  void _paintComposition1(Canvas canvas, Paint stroke) {
    _bg(canvas, AppColors.blue);
    _part(canvas, 50, 100, 50, 180, 180, AppColors.coral);
    _part(canvas, 150, 100, 50, 0, 180, AppColors.onFlat);
    _part(canvas, 50, 200, 50, 180, 180, AppColors.onFlat);
    _rect(canvas, 0, 100, 100, 18, AppColors.cream);
    _disk(canvas, 150, 52, 30, AppColors.apricot);
    _rect(canvas, 150, 150, 50, 50, AppColors.coral);
    _line(canvas, 0, 100, 200, 100, stroke);
    for (final x in const [108.0, 116.0, 124.0, 132.0, 140.0]) {
      _line(canvas, x, 160, x, 200, stroke);
    }
    for (final x in const [108.0, 116.0, 124.0]) {
      _line(canvas, x, 8, x, 28, stroke);
    }
  }

  void _paintComposition2(Canvas canvas, Paint stroke) {
    _bg(canvas, AppColors.apricot);
    _rect(canvas, 0, 0, 100, 100, AppColors.blue);
    _part(canvas, 100, 100, 100, 180, 90, AppColors.cream);
    _part(canvas, 100, 100, 100, 270, 90, AppColors.onFlat);
    _rect(canvas, 0, 100, 50, 100, AppColors.coral);
    _disk(canvas, 75, 150, 25, AppColors.onFlat);
    _part(canvas, 150, 200, 50, 180, 180, AppColors.blue);
    _rect(canvas, 100, 100, 100, 26, AppColors.coral);
    _line(canvas, 100, 0, 100, 200, stroke);
    _line(canvas, 50, 100, 50, 200, stroke);
    _line(canvas, 0, 150, 50, 150, stroke);
  }

  void _paintComposition3(Canvas canvas, Paint stroke) {
    _bg(canvas, AppColors.cream);
    _disk(canvas, 100, 100, 92, AppColors.blue);
    _part(canvas, 100, 100, 92, 270, 180, AppColors.coral);
    _disk(canvas, 100, 100, 62, AppColors.onFlat);
    _part(canvas, 100, 100, 62, 90, 180, AppColors.apricot);
    _disk(canvas, 100, 100, 28, AppColors.cream);
    _line(canvas, 100, 0, 100, 200, stroke);
    _line(canvas, 0, 100, 72, 100, stroke);
    _line(canvas, 128, 100, 200, 100, stroke);
  }

  void _paintComposition4(Canvas canvas, Paint stroke) {
    _bg(canvas, AppColors.cream);
    _triangle(
      canvas,
      const Offset(0, 200),
      const Offset(100, 24),
      const Offset(100, 200),
      AppColors.onFlat,
    );
    _triangle(
      canvas,
      const Offset(100, 24),
      const Offset(200, 200),
      const Offset(100, 200),
      AppColors.coral,
    );
    _disk(canvas, 160, 48, 32, AppColors.blue);
    _rect(canvas, 0, 0, 50, 50, AppColors.apricot);
    _line(canvas, 0, 0, 200, 200, stroke);
    _line(canvas, 100, 0, 100, 24, stroke);
  }

  void _paintComposition5(Canvas canvas) {
    _bg(canvas, AppColors.coral);
    for (final (x, y) in const [
      (0.0, 0.0),
      (100.0, 50.0),
      (50.0, 100.0),
      (150.0, 150.0),
    ]) {
      _rect(canvas, x, y, 50, 50, AppColors.onFlat);
    }
    for (final (x, y) in const [(50.0, 50.0), (150.0, 0.0), (0.0, 150.0)]) {
      _rect(canvas, x, y, 50, 50, AppColors.cream);
    }
    for (final (x, y) in const [(100.0, 0.0), (150.0, 100.0), (100.0, 150.0)]) {
      _rect(canvas, x, y, 50, 50, AppColors.apricot);
    }
    _rect(canvas, 0, 100, 50, 50, AppColors.blue);
  }

  void _paintComposition6(Canvas canvas, Paint stroke) {
    _bg(canvas, AppColors.apricot);
    _disk(canvas, 72, 100, 66, AppColors.blue);
    _disk(canvas, 128, 100, 66, AppColors.cream);
    final leftCircle = Path()
      ..addOval(Rect.fromCircle(center: const Offset(72, 100), radius: 66));
    final rightCircle = Path()
      ..addOval(Rect.fromCircle(center: const Offset(128, 100), radius: 66));
    final intersection = Path.combine(
      PathOperation.intersect,
      leftCircle,
      rightCircle,
    );
    canvas.drawPath(intersection, _fill(AppColors.onFlat));
    _line(canvas, 0, 100, 200, 100, stroke);
  }

  void _paintComposition7(Canvas canvas) {
    _bg(canvas, AppColors.blue);
    for (final (x, y) in const [(36.0, 36.0), (100.0, 100.0), (164.0, 164.0)]) {
      _disk(canvas, x, y, 24, AppColors.cream);
    }
    for (final (x, y) in const [(100.0, 36.0), (36.0, 164.0), (164.0, 100.0)]) {
      _disk(canvas, x, y, 24, AppColors.onFlat);
    }
    for (final (x, y) in const [(164.0, 36.0), (36.0, 100.0), (100.0, 164.0)]) {
      _disk(canvas, x, y, 24, AppColors.coral);
    }
  }

  void _bg(Canvas canvas, Color color) => canvas.drawRect(
    const Rect.fromLTWH(0, 0, _canvasSize, _canvasSize),
    _fill(color),
  );

  void _rect(
    Canvas canvas,
    double x,
    double y,
    double w,
    double h,
    Color color,
  ) => canvas.drawRect(Rect.fromLTWH(x, y, w, h), _fill(color));

  void _disk(Canvas canvas, double cx, double cy, double r, Color color) =>
      canvas.drawCircle(Offset(cx, cy), r, _fill(color));

  void _part(
    Canvas canvas,
    double cx,
    double cy,
    double r,
    double startDeg,
    double sweepDeg,
    Color color,
  ) => canvas.drawArc(
    Rect.fromCircle(center: Offset(cx, cy), radius: r),
    _deg(startDeg),
    _deg(sweepDeg),
    true,
    _fill(color),
  );

  void _triangle(Canvas canvas, Offset a, Offset b, Offset c, Color color) {
    final path = Path()
      ..moveTo(a.dx, a.dy)
      ..lineTo(b.dx, b.dy)
      ..lineTo(c.dx, c.dy)
      ..close();
    canvas.drawPath(path, _fill(color));
  }

  void _line(
    Canvas canvas,
    double x1,
    double y1,
    double x2,
    double y2,
    Paint stroke,
  ) => canvas.drawLine(Offset(x1, y1), Offset(x2, y2), stroke);

  Paint _fill(Color color) => Paint()
    ..color = color
    ..style = PaintingStyle.fill;

  double _deg(double degrees) => degrees * math.pi / 180;

  @override
  bool shouldRepaint(_ArtPanelPainter oldDelegate) =>
      oldDelegate.index != index || oldDelegate.minSize != minSize;
}
