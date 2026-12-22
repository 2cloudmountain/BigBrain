import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:flutter_math_fork/flutter_math.dart';
import 'package:markdown/markdown.dart' as md;
import 'package:material_ui/material_ui.dart';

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
    final math = Math.tex(
      tex,
      mathStyle: display ? MathStyle.display : MathStyle.text,
      // Same size and color as the text around (bold inside **...**).
      textStyle: parentStyle,
      // If the formula cannot be read, shows its code instead of crashing.
      onErrorFallback: (error) {
        debugPrint('Formula error: ${error.message} in: $tex');
        return MathError(tex: tex, display: display);
      },
    );

    if (display) {
      // On its own line, centered. A formula wider than the screen scrolls
      // sideways instead of being cut.
      return Align(
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(vertical: 4),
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
    try {
      parts = math.texBreak().parts;
    } on Object catch (error) {
      // texBreak refuses a line break outside an environment (\\, \cr or
      // \newline), and onErrorFallback does not cover it: show the code too.
      debugPrint('Formula error: $error in: $tex');
      parts = [MathError(tex: tex, display: display)];
    }
    return Text.rich(
      TextSpan(
        children: [
          for (final part in parts)
            WidgetSpan(
              // Aligns the bottom of the letters of the formula with the
              // bottom of the letters of the text.
              alignment: PlaceholderAlignment.baseline,
              baseline: TextBaseline.alphabetic,
              // A piece wider than the space (in a narrow table cell, for
              // example) is shrunk until it fits, instead of overflowing.
              // A piece that fits keeps its size.
              child: FittedBox(fit: BoxFit.scaleDown, child: part),
            ),
        ],
      ),
    );
  }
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
    final delimiter = display ? r'$$' : r'$';
    return Text(
      '$delimiter$tex$delimiter',
      style: TextStyle(
        color: Theme.of(context).colorScheme.error,
        fontFamily: 'monospace',
      ),
    );
  }
}
