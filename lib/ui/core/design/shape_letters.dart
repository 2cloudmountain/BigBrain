import 'dart:math' as math;
import 'dart:ui';

import 'app_colors.dart';
import 'app_sizes.dart';

/// Letters built from the shapes of the art panels (DESIGN.md section 5,
/// "Les lettres de formes"), without any font.
///
/// Every letter is drawn on the same grid: top of capitals at 0, top of small
/// letters at 50, baseline at [capHeight], bottom of a "g" at [descenderBottom].
abstract final class ShapeLetters {
  static const double capHeight = 150;
  static const double descenderBottom = 207;

  /// Space between two letters.
  static const double letterGap = 9;

  /// Whether every letter of [word] has been drawn.
  static bool canDraw(String word) =>
      word.isNotEmpty && word.split('').every(_letters.containsKey);

  static double widthOf(String word) {
    var width = -letterGap;
    for (final letter in word.split('')) {
      width += _letters[letter]!.width + letterGap;
    }
    return width;
  }

  static double bottomOf(String word) =>
      word.contains('g') ? descenderBottom : capHeight;

  /// Draws [word] from the origin of [canvas], [scale] dp per grid unit.
  static void paint(
    Canvas canvas,
    String word, {
    required double scale,
    required bool isDark,
  }) {
    final seen = <String, int>{};
    canvas.save();
    canvas.scale(scale);
    for (final character in word.split('')) {
      final letter = _letters[character]!;
      final count = seen.update(character, (n) => n + 1, ifAbsent: () => 0);
      // The same letter twice in a word alternates its colors.
      letter.draw(_Pen(canvas, scale, isDark: isDark), count.isOdd);
      canvas.translate(letter.width + letterGap, 0);
    }
    canvas.restore();
  }

  static final Map<String, _Letter> _letters = {
    'D': _Letter(116, _capitalD),
    'F': _Letter(104, _capitalF),
    'R': _Letter(110, _capitalR),
    'T': _Letter(112, _capitalT),
    'a': _Letter(106, _a),
    'c': _Letter(88, _c),
    'e': _Letter(100, _e),
    'é': _Letter(100, _eAcute),
    'g': _Letter(106, _g),
    'h': _Letter(98, _h),
    'i': _Letter(40, _i),
    'l': _Letter(38, _l),
    'o': _Letter(100, _o),
    'r': _Letter(78, _r),
    's': _Letter(80, _s),
    't': _Letter(86, _t),
  };

  // Panel 0: the disc cut in two, with its thin arc.
  static void _capitalD(_Pen p, bool _) {
    p.rect(0, 0, 41, 150, _coral);
    p.pie(41, 75, 75, -90, 180, _blue);
    p.pie(41, 75, 41, 90, 180, p.dark);
    p.pie(41, 75, 41, -90, 180, _apricot);
    p.arc(41, 75, 58, -90, 180);
    p.line(41, 0, 41, 34);
    p.line(41, 116, 41, 150);
  }

  // Panel 1: half discs, bar and thin lines.
  static void _capitalF(_Pen p, bool _) {
    p.rect(0, 0, 41, 150, _blue);
    p.pie(20.5, 62, 20.5, 180, 180, _coral);
    p.rect(0, 62, 41, 11, _apricot);
    p.line(0, 62, 41, 62);
    p.pie(20.5, 150, 20.5, 180, 180, _black);
    for (final x in const [8.0, 16.0, 24.0, 32.0]) {
      p.line(x, 8, x, 28);
    }
    p.rect(41, 0, 32, 40, p.dark);
    p.rect(73, 0, 31, 40, _apricot);
    p.pie(73, 0, 31, 0, 90, _blue);
    p.polygon(const [(41, 58), (92, 79), (41, 100)], p.dark);
  }

  // Panel 2: small disc in its square, quarters.
  static void _capitalR(_Pen p, bool _) {
    _stemWithDisc(p, 0, 150);
    p.pie(38, 47, 47, -90, 90, p.dark);
    p.pie(38, 47, 47, 0, 90, _blue);
    p.pie(38, 47, 18, -90, 180, _apricot);
    p.polygon(const [
      (38, 94),
      (62, 94),
      (110, 150),
      (60, 150),
      (38, 126),
    ], p.dark);
    p.line(50, 94, 85, 150, p.light);
  }

  // Panel 5: the checkerboard.
  static void _capitalT(_Pen p, bool _) {
    p.pie(37, 0, 37, 90, 90, p.dark);
    p.rect(37, 0, 75, 37, _blue);
    for (final x in const [84.0, 91.0, 98.0, 105.0]) {
      p.line(x, 6, x, 31);
    }
    final squares = [
      (_apricot, p.dark),
      (p.dark, _coral),
      (_blue, _apricot),
      (_apricot, p.dark),
      (p.dark, _coral),
      (_blue, _apricot),
    ];
    const height = (capHeight - 37) / 6;
    for (final (row, (left, right)) in squares.indexed) {
      p.rect(37, 37 + row * height, 19, height, left);
      p.rect(56, 37 + row * height, 19, height, right);
    }
  }

  // Panel 6: two shapes crossing in black.
  static void _a(_Pen p, bool _) {
    p.disc(50, 100, 50, _blue);
    p.rect(69, 50, 37, 100, _apricot);
    _bowlDetails(p, p.light);
    p.line(100, 100, 106, 100);
  }

  // Panel 3: the target, open on the right.
  static void _c(_Pen p, bool _) {
    p.ring(50, 100, 50, 33, 180, 132, _blue);
    p.ring(50, 100, 50, 33, 48, 132, _coral);
    p.ring(50, 100, 34, 18, 180, 132, p.dark);
    p.ring(50, 100, 34, 18, 48, 132, _apricot);
    p.line(0, 100, 17, 100);
    p.line(50, 118, 50, 150);
  }

  // Panel 2: quarters side by side.
  static void _e(_Pen p, bool isRepeated) {
    final first = isRepeated ? _coral : _blue;
    final second = isRepeated ? _blue : _apricot;
    p.pie(50, 100, 50, 180, 90, first);
    p.pie(50, 100, 50, 270, 90, p.dark);
    p.pie(50, 92, 20, 180, 180, p.light);
    p.pie(50, 100, 50, 90, 90, second);
    p.pie(50, 100, 50, 38, 52, first);
    p.line(50, 100, 50, 150);
    p.arc(50, 100, 34, 90, 90);
  }

  static void _eAcute(_Pen p, bool isRepeated) {
    _e(p, isRepeated);
    p.polygon(const [(36, 40), (58, 2), (92, 2)], p.dark);
  }

  // Panel 6, like the "a".
  static void _g(_Pen p, bool _) {
    p.disc(50, 100, 50, _coral);
    p.rect(69, 50, 37, 106, _blue);
    _bowlDetails(p, _apricot);
    p.ring(56, 156, 50, 18, 0, 90, _blue);
    p.ring(56, 156, 50, 18, 90, 52, p.dark);
    p.arc(56, 156, 34, 0, 90);
  }

  // Panel 4: big triangle and diagonal.
  static void _h(_Pen p, bool _) {
    p.rect(0, 0, 38, 150, _coral);
    p.polygon(const [(0, 150), (38, 40), (38, 150)], p.dark);
    p.rect(0, 0, 38, 38, _apricot);
    p.line(0, 0, 38, 38);
    p.ring(38, 110, 60, 22, -90, 90, _blue);
    p.arc(38, 110, 41, -90, 90);
    p.rect(60, 110, 38, 40, _apricot);
    p.line(60, 110, 98, 110);
  }

  // Panel 1.
  static void _i(_Pen p, bool _) {
    p.pie(20, 22, 21, 90, 180, p.dark);
    p.pie(20, 22, 21, -90, 180, _coral);
    p.rect(1, 52, 38, 98, _blue);
    p.pie(20, 92, 19, 180, 180, _coral);
    p.rect(1, 92, 38, 58, _apricot);
    p.line(1, 92, 39, 92);
    for (final x in const [8.0, 16.0, 24.0, 32.0]) {
      p.line(x, 118, x, 150);
    }
  }

  // Panel 7: the dots.
  static void _l(_Pen p, bool _) {
    p.rect(0, 0, 38, 150, _blue);
    p.disc(19, 19, 13, _apricot);
    p.disc(19, 56, 13, p.dark);
    p.disc(19, 94, 13, _coral);
    p.disc(19, 131, 13, _apricot);
  }

  // Panel 3: the target.
  static void _o(_Pen p, bool _) {
    p.pie(50, 100, 50, 90, 180, _blue);
    p.pie(50, 100, 50, -90, 180, _coral);
    p.pie(50, 100, 34, 90, 180, _apricot);
    p.pie(50, 100, 34, -90, 180, p.dark);
    p.disc(50, 100, 16, p.light);
    p.line(50, 50, 50, 84);
    p.line(50, 116, 50, 150);
    p.line(0, 100, 34, 100);
  }

  // Panel 2.
  static void _r(_Pen p, bool _) {
    _stemWithDisc(p, 50, 100);
    p.pie(38, 50, 40, 0, 90, p.dark);
  }

  // Panel 1.
  static void _s(_Pen p, bool isRepeated) {
    final top = isRepeated ? p.dark : _blue;
    final accent = isRepeated ? _coral : _apricot;
    final bottom = isRepeated ? _blue : p.dark;
    p.ring(32, 82, 32, 6, 90, 180, top);
    p.rect(32, 50, 20, 26, top);
    p.pie(50, 50, 27, 0, 90, accent);
    p.ring(48, 118, 32, 6, -90, 180, bottom);
    p.rect(28, 124, 20, 26, bottom);
    p.rect(0, 124, 29, 26, accent);
    for (final x in const [6.0, 13.0, 20.0]) {
      p.line(x, 124, x, 150);
    }
    p.rect(31, 88, 18, 26, accent);
  }

  // Panel 4.
  static void _t(_Pen p, bool _) {
    p.polygon(const [(26, 50), (26, 82), (0, 82)], p.dark);
    p.rect(26, 10, 38, 140, _blue);
    p.polygon(const [(26, 150), (64, 60), (64, 150)], p.dark);
    p.rect(64, 50, 22, 32, _apricot);
    p.disc(45, 31, 12, _apricot);
    p.line(64, 66, 86, 66);
    p.pie(64, 150, 22, -90, 90, _coral);
  }

  static void _stemWithDisc(_Pen p, double top, double height) {
    final square = top + height - 50;
    p.rect(0, top, 38, height - 50, _blue);
    p.rect(0, square, 38, 50, _apricot);
    p.line(0, square + 25, 38, square + 25);
    p.disc(19, square + 25, 14, _black);
  }

  /// Crossing, hole and thin lines of the "a" and the "g".
  static void _bowlDetails(_Pen p, Color hole) {
    // The part of the disc that the stem covers.
    final angle = math.acos(19 / 50) * 180 / math.pi;
    p.segment(50, 100, 50, -angle, angle * 2, p.dark);
    p.disc(44, 100, 18, hole);
    p.line(0, 100, 26, 100);
    p.arc(44, 100, 31, 90, 180);
  }

  static const Color _coral = AppColors.coral;
  static const Color _blue = AppColors.blue;
  static const Color _apricot = AppColors.apricot;
  static const Color _black = AppColors.onFlat;
}

class _Letter {
  const _Letter(this.width, this.draw);

  final double width;
  final void Function(_Pen pen, bool isRepeated) draw;
}

/// Draws the shapes of a letter. Angles are in degrees, like in DESIGN.md.
class _Pen {
  _Pen(this._canvas, this._scale, {required bool isDark})
    : dark = isDark ? AppColors.cream : AppColors.onFlat,
      light = isDark ? AppColors.onFlat : AppColors.cream;

  final Canvas _canvas;
  final double _scale;

  /// Black and cream are swapped in dark mode: the outside of the letters must
  /// stand out from the page.
  final Color dark;
  final Color light;

  void rect(double x, double y, double w, double h, Color color) =>
      _canvas.drawRect(Rect.fromLTWH(x, y, w, h), Paint()..color = color);

  void disc(double x, double y, double radius, Color color) =>
      _canvas.drawCircle(Offset(x, y), radius, Paint()..color = color);

  void polygon(List<(double, double)> points, Color color) => _canvas.drawPath(
    Path()..addPolygon([for (final (x, y) in points) Offset(x, y)], true),
    Paint()..color = color,
  );

  void pie(
    double x,
    double y,
    double radius,
    double start,
    double sweep,
    Color color,
  ) => _fillJoined(
    Path()
      ..moveTo(x, y)
      ..arcTo(_circle(x, y, radius), _radians(start), _radians(sweep), false)
      ..close(),
    color,
  );

  void ring(
    double x,
    double y,
    double outer,
    double inner,
    double start,
    double sweep,
    Color color,
  ) => _fillJoined(
    Path()
      ..arcTo(_circle(x, y, outer), _radians(start), _radians(sweep), true)
      ..arcTo(
        _circle(x, y, inner),
        _radians(start + sweep),
        _radians(-sweep),
        false,
      )
      ..close(),
    color,
  );

  void segment(
    double x,
    double y,
    double radius,
    double start,
    double sweep,
    Color color,
  ) => _canvas.drawPath(
    Path()
      ..addArc(_circle(x, y, radius), _radians(start), _radians(sweep))
      ..close(),
    Paint()..color = color,
  );

  void line(double x1, double y1, double x2, double y2, [Color? color]) =>
      _canvas.drawLine(Offset(x1, y1), Offset(x2, y2), _stroke(color));

  void arc(double x, double y, double radius, double start, double sweep) =>
      _canvas.drawArc(
        _circle(x, y, radius),
        _radians(start),
        _radians(sweep),
        false,
        _stroke(),
      );

  /// A hair wider than the shape: no gap shows between two touching parts.
  void _fillJoined(Path path, Color color) => _canvas
    ..drawPath(path, Paint()..color = color)
    ..drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8,
    );

  /// 1.6 dp on screen, whatever the size of the letters (section 5).
  Paint _stroke([Color? color]) => Paint()
    ..color = color ?? AppColors.onFlat
    ..style = PaintingStyle.stroke
    ..strokeWidth = AppSizes.artStroke / _scale;

  static Rect _circle(double x, double y, double radius) =>
      Rect.fromCircle(center: Offset(x, y), radius: radius);

  static double _radians(double degrees) => degrees * math.pi / 180;
}
