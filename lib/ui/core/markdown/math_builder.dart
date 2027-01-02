import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_math_fork/ast.dart';
import 'package:flutter_math_fork/flutter_math.dart';
import 'package:markdown/markdown.dart' as md;
import 'package:material_ui/material_ui.dart';

import '../design/app_colors.dart';
import '../design/app_sizes.dart';
import '../design/app_text.dart';
import 'math_syntax.dart';

/// Turns each formula node (made by math_syntax.dart) into a widget drawn by
/// flutter_math_fork.
class MathBuilder extends MarkdownElementBuilder {
  @override
  Widget visitElementAfterWithContext(
    BuildContext context,
    md.Element element,
    TextStyle? preferredStyle,
    TextStyle? parentStyle,
  ) {
    final tex = element.textContent;
    final display = element.attributes[displayAttribute] == 'true';
    final formula = Math.tex(
      tex,
      mathStyle: display ? MathStyle.display : MathStyle.text,
      // Same size and color as the text around (bold inside **...**).
      textStyle: parentStyle,
      // Inline (1): Flutter already enlarges a WidgetSpan with the font size
      // chosen on the phone. Without it, the formula would be enlarged twice.
      textScaleFactor: display ? null : 1,
      // If the formula cannot be read, shows its code instead of crashing.
      onErrorFallback: (error) {
        debugPrint('Formula error: ${error.message} in: $tex');
        return MathError(tex: tex, display: display);
      },
    );

    // flutter_math_fork reads a matrix without any cell, but stops while placing
    // it: nothing was drawn from there to the end of the page.
    final isEmptyMatrix = _hasEmptyMatrix(formula.ast?.greenRoot);
    final math = isEmptyMatrix
        ? MathError(tex: tex, display: display)
        : formula;

    if (display) {
      // On its own line, centered. A formula wider than the screen scrolls
      // sideways instead of being cut.
      return Align(
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(vertical: AppSizes.spaceS),
          child: math,
        ),
      );
    }

    // Inline: the formula must stay inside the line of text. A WidgetSpan
    // puts a widget inside a text, like a big letter. flutter_markdown_plus
    // merges this Text.rich with the text around it into one paragraph.
    // texBreak cuts the formula after its = and + signs, so that a long
    // formula can continue on the next line, as on paper.
    List<Widget> parts;
    var unreadable = formula.parseError != null || isEmptyMatrix;
    try {
      parts = isEmptyMatrix
          ? [math]
          : _withTrailingSpace(formula.texBreak().parts);
    } on Object catch (error) {
      // texBreak refuses a line break outside an environment (\\, \cr or
      // \newline), and onErrorFallback does not cover it: show the code too.
      debugPrint('Formula error: $error in: $tex');
      parts = [MathError(tex: tex, display: display)];
      unreadable = true;
    }
    final punctuation = element.attributes[punctuationAttribute] ?? '';
    // Said and drawn after the last piece, in the same widget: they cannot be
    // on two lines. The code of an unreadable formula is long text instead.
    // An empty formula has no piece at all.
    final isGlued = punctuation.isNotEmpty && !unreadable && parts.isNotEmpty;
    return Text.rich(
      TextSpan(
        children: [
          for (final (index, part) in parts.indexed)
            WidgetSpan(
              // Aligns the bottom of the letters of the formula with the
              // bottom of the letters of the text.
              alignment: PlaceholderAlignment.baseline,
              baseline: TextBaseline.alphabetic,
              // A piece wider than the space (in a narrow table cell, for
              // example) is shrunk until it fits, instead of overflowing.
              // A piece that fits keeps its size.
              // The code of a formula that cannot be read is text: it goes
              // to the next line, and would be tiny if it was shrunk.
              child: unreadable
                  ? part
                  : FittedBox(
                      fit: BoxFit.scaleDown,
                      child: isGlued && index == parts.length - 1
                          ? _withPunctuation(part, punctuation, parentStyle)
                          : part,
                    ),
            ),
          if (punctuation.isNotEmpty && !isGlued) TextSpan(text: punctuation),
        ],
      ),
    );
  }
}

/// True if [node] has a matrix without any cell inside. An array without rows
/// is not one: its columns are written before.
bool _hasEmptyMatrix(GreenNode? node) =>
    node is MatrixNode && node.cols == 0 ||
    (node?.children.any(_hasEmptyMatrix) ?? false);

Widget _withPunctuation(Widget part, String punctuation, TextStyle? style) =>
    Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.baseline,
      textBaseline: TextBaseline.alphabetic,
      children: [
        part,
        // As the formula, enlarged by the paragraph around it.
        Text(punctuation, style: style, textScaler: TextScaler.noScaling),
      ],
    );

/// Gives back the space that texBreak loses after the sign ending a piece
/// ("a =" then "b" was drawn "a =b").
///
/// flutter_math_fork only puts a space between two neighbors, and the sign no
/// longer has one on its right. So an empty, invisible atom is added there.
List<Math> _withTrailingSpace(List<Math> parts) {
  return [
    for (final (index, part) in parts.indexed)
      if (index == parts.length - 1 || part.ast == null)
        part
      else
        Math(
          ast: SyntaxTree(
            greenRoot: EquationRowNode(
              children: [
                ...part.ast!.greenRoot.children,
                EquationRowNode(children: [], overrideType: AtomType.ord),
              ],
            ),
          ),
          mathStyle: part.mathStyle,
          textStyle: part.textStyle,
          textScaleFactor: part.textScaleFactor,
          onErrorFallback: part.onErrorFallback,
        ),
  ];
}

/// Shown instead of a formula that cannot be read: its code, in the error
/// color, so that the problem is visible and the rest of the course stays
/// readable.
class MathError extends StatelessWidget {
  const MathError({super.key, required this.tex, required this.display});

  final String tex;
  final bool display;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final delimiter = display ? r'$$' : r'$';
    return Text(
      '$delimiter$tex$delimiter',
      style: AppText.small.copyWith(
        color: colors.error,
        fontFamily: 'monospace',
      ),
    );
  }
}
