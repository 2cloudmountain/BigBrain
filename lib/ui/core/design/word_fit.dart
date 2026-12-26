import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'app_text.dart';

/// Width of [text] on a single line, once enlarged by [textScaler].
double singleLineWidth(String text, TextStyle style, TextScaler textScaler) {
  final painter = TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: TextDirection.ltr,
    textScaler: textScaler,
    maxLines: 1,
  )..layout();
  final width = painter.width;
  painter.dispose();
  return width;
}

/// Returns [style], made smaller only if the longest word of [text] is wider
/// than [maxWidth]: a word of a huge title is never cut in the middle.
///
/// It never goes below the size of [AppText.heading].
TextStyle fitLongestWord(
  String text, {
  required TextStyle style,
  required double maxWidth,
  required TextScaler textScaler,
}) {
  // A line can also break after a hyphen. A no-break space keeps its two words
  // together, so it does not separate them here.
  final words = text.split(RegExp(r'[ \t\n]+|(?<=-)'));
  var longest = 0.0;
  for (final word in words) {
    final width = singleLineWidth(word, style, textScaler);
    if (width > longest) longest = width;
  }
  // One pixel of margin, for the rounding of the text layout.
  final available = maxWidth - 1;
  if (longest <= available || available <= 0) return style;

  final fontSize = style.fontSize!;
  final minRatio = math.min(1.0, AppText.heading.fontSize! / fontSize);
  final ratio = (available / longest).clamp(minRatio, 1.0);
  return style.copyWith(
    fontSize: fontSize * ratio,
    letterSpacing: (style.letterSpacing ?? 0) * ratio,
  );
}
