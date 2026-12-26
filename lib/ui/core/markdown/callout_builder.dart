import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:markdown/markdown.dart' as md;
import 'package:material_ui/material_ui.dart';

import '../design/app_colors.dart';
import '../design/app_sizes.dart';
import '../design/app_text.dart';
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

/// Vertical bar color of each callout type (DESIGN.md section 7: "Encadré dans
/// un cours").
Color _barColor(CalloutType type, AppColors colors) {
  return switch (type) {
    CalloutType.info || CalloutType.abstract => AppColors.blue,
    CalloutType.important || CalloutType.warning => AppColors.coral,
    CalloutType.tip || CalloutType.question => AppColors.apricot,
    CalloutType.note || CalloutType.success => colors.ink,
  };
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

/// Course callout: 8 dp vertical bar on the left, no background, 14 dp inner
/// margin, title in [AppText.strong] with outlined icon, then optional body
/// (DESIGN.md section 7).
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
    final colors = AppColors.of(context);
    final barColor = _barColor(type, colors);

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: AppSizes.spaceS),
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: Border(
            left: BorderSide(color: barColor, width: AppSizes.spaceS),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSizes.spaceM,
            vertical: AppSizes.spaceXs,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(_icon(type), color: colors.ink, size: AppSizes.iconSize),
                  const SizedBox(width: AppSizes.spaceS),
                  // Expanded: the title takes the width left by the icon.
                  // Without it, the Row gives it an unlimited width, and the
                  // Markdown cannot know where to go to the next line (crash).
                  Expanded(
                    child: MathMarkdown(
                      title,
                      baseStyle: AppText.strong.copyWith(color: colors.ink),
                    ),
                  ),
                ],
              ),
              // A callout with only its first line has no body.
              if (body.isNotEmpty) ...[
                const SizedBox(height: AppSizes.spaceS),
                MathMarkdown(body),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
