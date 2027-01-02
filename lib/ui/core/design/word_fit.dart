import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';
import 'app_sizes.dart';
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

/// Width of the longest word of [text]. A line can also break after a hyphen. A
/// no-break space keeps its two words together, so it does not separate them.
double longestWordWidth(String text, TextStyle style, TextScaler textScaler) {
  var longest = 0.0;
  for (final word in text.split(RegExp(r'[ \t\n]+|(?<=-)'))) {
    final width = singleLineWidth(word, style, textScaler);
    if (width > longest) longest = width;
  }
  return longest;
}

/// Returns [style], made smaller only if the longest word of [text] is wider
/// than [maxWidth]: a word of a huge title is never cut in the middle.
///
/// It never goes below [minFontSize] (by default the size of
/// [AppText.heading]).
TextStyle fitLongestWord(
  String text, {
  required TextStyle style,
  required double maxWidth,
  required TextScaler textScaler,
  double? minFontSize,
}) {
  final longest = longestWordWidth(text, style, textScaler);
  // One pixel of margin, for the rounding of the text layout.
  final available = maxWidth - 1;
  if (longest <= available || available <= 0) return style;

  final fontSize = style.fontSize!;
  final minRatio = math.min(
    1.0,
    (minFontSize ?? AppText.heading.fontSize!) / fontSize,
  );
  final ratio = (available / longest).clamp(minRatio, 1.0);
  return style.copyWith(
    fontSize: fontSize * ratio,
    letterSpacing: (style.letterSpacing ?? 0) * ratio,
  );
}

/// Style of the name of a subject on its flat color, for a text [maxWidth]
/// wide. See [fitLongestWord].
TextStyle fitSubjectName(BuildContext context, String name, double maxWidth) =>
    fitLongestWord(
      name,
      style: AppText.band.copyWith(color: AppColors.onFlat),
      maxWidth: maxWidth,
      textScaler: MediaQuery.textScalerOf(context),
      minFontSize: AppSizes.minBlueFlatTextSize,
    );
