import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:markdown/markdown.dart' as md;
import 'package:material_ui/material_ui.dart';

import 'callout_syntax.dart';
import 'callout_type.dart';
import 'math_markdown.dart';

/// Turns each callout node (made by CalloutSyntax) into a Callout widget.
class CalloutBuilder extends MarkdownElementBuilder {
  /// A callout is a block (like a paragraph), not a piece of a line of text.
  @override
  bool isBlockElement() => true;

  @override
  Widget visitElementAfterWithContext(
    BuildContext context,
    md.Element element,
    TextStyle? preferredStyle,
    TextStyle? parentStyle,
  ) {
    final title = element.attributes[calloutTitleAttribute]!;
    final type = CalloutType.fromName(
      element.attributes[calloutTypeAttribute]!,
    );
    final body = element.attributes[calloutBodyAttribute]!;
    return Callout(type: type, title: title, body: body);
  }
}

/// The seed color of each type: ColorScheme.fromSeed makes a whole palette
/// from it, for the light or the dark theme.
Color _seedColor(CalloutType type) {
  return switch (type) {
    CalloutType.info => Colors.blue,
    CalloutType.important => Colors.red,
    CalloutType.tip => Colors.green,
    CalloutType.note => Colors.grey,
    CalloutType.warning => Colors.orange,
    CalloutType.question => Colors.purple,
    CalloutType.success => Colors.teal,
    CalloutType.abstract => Colors.brown,
  };
}

/// The colors already computed, for each (type, light or dark).
/// ColorScheme.fromSeed does a lot of color math: it is done at most
/// 16 times (8 types x 2 modes), instead of at each drawing of a callout.
final _colorCache = <(CalloutType, Brightness), ColorScheme>{};

/// The colors of a callout. putIfAbsent computes them only the first time.
ColorScheme _colorsOf(CalloutType type, Brightness brightness) {
  return _colorCache.putIfAbsent(
    (type, brightness),
    () => ColorScheme.fromSeed(
      seedColor: _seedColor(type),
      brightness: brightness,
    ),
  );
}

/// The icon of each type.
IconData _icon(CalloutType type) {
  return switch (type) {
    CalloutType.info => Icons.info_outline,
    CalloutType.important => Icons.priority_high_outlined,
    CalloutType.tip => Icons.lightbulb_outline,
    CalloutType.note => Icons.sticky_note_2_outlined,
    CalloutType.warning => Icons.warning_amber_outlined,
    CalloutType.question => Icons.help_outline,
    CalloutType.success => Icons.check_circle_outline,
    CalloutType.abstract => Icons.circle_outlined,
  };
}

/// A colored box with an icon and a title, then the inside of the callout.
class Callout extends StatelessWidget {
  const Callout({
    super.key,
    required this.type,
    required this.title,
    required this.body,
  });

  final CalloutType type;

  /// May contain formulas ($...$).
  final String title;

  /// Markdown text, with formulas.
  final String body;

  @override
  Widget build(BuildContext context) {
    // The palette of the type, light or dark like the theme of the app.
    final colors = _colorsOf(type, Theme.of(context).brightness);

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: colors.primaryContainer,
        borderRadius: BorderRadius.circular(4),
        border: Border(left: BorderSide(color: colors.primary, width: 3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(_icon(type), color: colors.primary, size: 20),
              SizedBox(width: 8),
              // Expanded: the title takes the width left by the icon.
              // Without it, the Row gives it an unlimited width, and the
              // Markdown cannot know where to go to the next line (crash).
              // ** around the title makes it bold. They must touch the text:
              // "** Titre **" would not be bold in Markdown.
              Expanded(child: MathMarkdown('**$title**')),
            ],
          ),
          // A callout with only its first line has no body.
          if (body.isNotEmpty) ...[SizedBox(height: 4), MathMarkdown(body)],
        ],
      ),
    );
  }
}
