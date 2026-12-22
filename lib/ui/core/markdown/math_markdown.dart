import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:markdown/markdown.dart' as md;
import 'package:material_ui/material_ui.dart';

import 'callout_builder.dart';
import 'callout_syntax.dart';
import 'html_as_text_syntax.dart';
import 'math_builder.dart';
import 'math_syntax.dart';

/// Shows a Markdown text with its LaTeX formulas ($...$ and $$...$$).
///
/// Used by the course reader and by the cards. It does not
/// scroll by itself: put it in a scrolling widget if the text is long.
class MathMarkdown extends StatelessWidget {
  const MathMarkdown(this.data, {super.key});

  /// The Markdown text.
  final String data;

  @override
  Widget build(BuildContext context) {
    return MarkdownBody(
      data: data,
      styleSheet: markdownStyleSheet(Theme.of(context)),
      // Tried before the usual Markdown rules: a $ starts a formula before
      // anything else can use the characters inside it (_, *, \...).
      blockSyntaxes: _blockSyntaxes,
      inlineSyntaxes: _inlineSyntaxes,
      builders: _builders,
      // A line break in the text is a line break on the screen, as in
      // Obsidian. By default, Markdown replaces it with a space, and a card
      // with one idea per line became a single block of text.
      softLineBreak: true,
      // An image ![text](address) is never loaded: only its text is shown.
      // Otherwise a course written by the AI could make the app download
      // files from any address.
      imageBuilder: imagePlaceholder,
    );
  }
}

// Created once and shared by every MathMarkdown (a course has one, plus one
// or two per callout). They keep nothing from one text to the next, so
// sharing them is safe, and the RegExp of MathInlineSyntax is built once.
final _blockSyntaxes = <md.BlockSyntax>[
  MathBlockSyntax(),
  CalloutSyntax(),
  HtmlAsTextSyntax(),
];
final _inlineSyntaxes = <md.InlineSyntax>[MathInlineSyntax()];
final _builders = <String, MarkdownElementBuilder>{
  mathTag: MathBuilder(),
  calloutTag: CalloutBuilder(),
};

/// What is shown instead of an image: its text, between brackets.
Widget imagePlaceholder(Uri uri, String? title, String? alt) {
  final text = (alt == null || alt.isEmpty) ? 'Image' : 'Image : $alt';
  return Text('[$text]', style: const TextStyle(fontStyle: FontStyle.italic));
}

/// The colors and sizes of the Markdown, taken from the app's theme.
///
/// flutter_markdown_plus looks for the theme of package:flutter/material,
/// but the app uses the one of package:material_ui: it would not find it
/// and would always use light colors (dark text in dark mode). So every
/// style is given here, from our theme.
MarkdownStyleSheet markdownStyleSheet(ThemeData theme) {
  final text = theme.textTheme;
  final colors = theme.colorScheme;
  final body = text.bodyLarge!;
  return MarkdownStyleSheet(
    p: body,
    pPadding: EdgeInsets.zero,
    a: body.copyWith(color: colors.primary),
    em: const TextStyle(fontStyle: FontStyle.italic),
    strong: const TextStyle(fontWeight: FontWeight.bold),
    del: const TextStyle(decoration: TextDecoration.lineThrough),
    code: body.copyWith(
      fontFamily: 'monospace',
      fontSize: body.fontSize! * 0.85,
      backgroundColor: colors.surfaceContainerHighest,
    ),
    h1: text.headlineSmall,
    h1Padding: const EdgeInsets.only(top: 8),
    h2: text.titleLarge,
    h2Padding: const EdgeInsets.only(top: 16),
    h3: text.titleMedium,
    h3Padding: const EdgeInsets.only(top: 8),
    h4: text.titleSmall,
    h4Padding: EdgeInsets.zero,
    h5: text.titleSmall,
    h5Padding: EdgeInsets.zero,
    h6: text.titleSmall,
    h6Padding: EdgeInsets.zero,
    img: body,
    checkbox: body.copyWith(color: colors.primary),
    blockSpacing: 8,
    listIndent: 24,
    listBullet: body,
    listBulletPadding: const EdgeInsets.only(right: 4),
    blockquote: body,
    blockquotePadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
    blockquoteDecoration: BoxDecoration(
      color: colors.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(4),
      border: Border(left: BorderSide(color: colors.primary, width: 3)),
    ),
    codeblockPadding: const EdgeInsets.all(8),
    codeblockDecoration: BoxDecoration(
      color: colors.surfaceContainerHighest,
      borderRadius: BorderRadius.circular(4),
    ),
    horizontalRuleDecoration: BoxDecoration(
      border: Border(top: BorderSide(color: colors.outlineVariant)),
    ),
    tableHead: body.copyWith(fontWeight: FontWeight.w600),
    tableBody: body,
    tableHeadAlign: TextAlign.center,
    tableBorder: TableBorder.all(color: colors.outlineVariant),
    // The table takes the width of the screen, shared between the columns;
    // the text goes to the next line inside a cell. Not
    // IntrinsicColumnWidth (columns as wide as their content, with sideways
    // scrolling): it measures each cell before drawing it, and
    // flutter_math_fork cannot be measured in advance (crash).
    tableColumnWidth: const FlexColumnWidth(),
    tablePadding: const EdgeInsets.only(bottom: 4),
    tableCellsPadding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
    tableCellsDecoration: const BoxDecoration(),
  );
}
