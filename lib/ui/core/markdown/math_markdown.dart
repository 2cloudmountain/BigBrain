import 'dart:math' as math;

import 'package:flutter/rendering.dart' show OverflowBoxFit;
import 'package:flutter_markdown_plus/flutter_markdown_plus.dart';
import 'package:markdown/markdown.dart' as md;
import 'package:material_ui/material_ui.dart';

import '../design/app_colors.dart';
import '../design/app_sizes.dart';
import '../design/app_text.dart';
import 'callout_builder.dart';
import 'callout_syntax.dart';
import 'markdown_blocks.dart';
import 'math_builder.dart';
import 'math_syntax.dart';

/// Shows a Markdown text with its LaTeX formulas ($...$ and $$...$$).
///
/// Used by the course reader and by the cards. It does not
/// scroll by itself: put it in a scrolling widget if the text is long.
class MathMarkdown extends StatelessWidget {
  const MathMarkdown(this.data, {super.key, this.baseStyle});

  /// The Markdown text.
  final String data;

  /// Optional paragraph text style override (defaults to [AppText.body]).
  final TextStyle? baseStyle;

  @override
  Widget build(BuildContext context) {
    return MarkdownBody(
      data: data,
      styleSheet: markdownStyleSheet(
        Theme.of(context),
        baseStyle: baseStyle,
        textScaler: MediaQuery.textScalerOf(context),
      ),
      // Tried before the usual Markdown rules: a $ starts a formula before
      // anything else can use the characters inside it (_, *, \...).
      blockSyntaxes: appBlockSyntaxes,
      inlineSyntaxes: _inlineSyntaxes,
      builders: _builders,
      bulletBuilder: (bullet) => _ListMarker(bullet, style: baseStyle),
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
final _inlineSyntaxes = <md.InlineSyntax>[MathInlineSyntax()];
final _builders = <String, MarkdownElementBuilder>{
  mathTag: MathBuilder(),
  calloutTag: CalloutBuilder(),
};

/// The dot or the number in front of a list item.
///
/// A number wider than the indent ("10.") goes over the left margin, on one
/// line. By default, it was cut: "10", then the dot on a second line.
class _ListMarker extends StatelessWidget {
  const _ListMarker(this.bullet, {this.style});

  final MarkdownBulletParameters bullet;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final isNumber = bullet.style == BulletStyle.orderedList;
    return OverflowBox(
      minWidth: 0,
      maxWidth: double.infinity,
      alignment: isNumber ? Alignment.centerRight : Alignment.center,
      fit: OverflowBoxFit.deferToChild,
      child: Text(
        isNumber ? '${bullet.index + 1}.' : '•',
        softWrap: false,
        style: (style ?? AppText.body).copyWith(
          color: AppColors.of(context).ink,
        ),
      ),
    );
  }
}

/// What is shown instead of an image: its text, between brackets.
Widget imagePlaceholder(Uri uri, String? title, String? alt) {
  final text = (alt == null || alt.isEmpty) ? 'Image' : 'Image : $alt';
  return Builder(
    builder: (context) {
      final colors = AppColors.of(context);
      return Text(
        '[$text]',
        style: AppText.small.copyWith(color: colors.inkSoft),
      );
    },
  );
}

/// The colors and sizes of the Markdown, taken from the design system tokens.
///
/// flutter_markdown_plus looks for the theme of package:flutter/material,
/// but the app uses the one of package:material_ui: it would not find it
/// and would always use light colors (dark text in dark mode). So every
/// style is given here, from our theme.
MarkdownStyleSheet markdownStyleSheet(
  ThemeData theme, {
  TextStyle? baseStyle,
  TextScaler textScaler = TextScaler.noScaling,
}) {
  final colors =
      theme.extension<AppColors>() ??
      (theme.brightness == Brightness.dark ? AppColors.dark : AppColors.light);
  final body = (baseStyle ?? AppText.body).copyWith(color: colors.ink);
  final codeSize = math.max(
    AppText.tag.fontSize!,
    (body.fontSize ?? AppText.body.fontSize!) * 0.88,
  );
  // Cap scaled h1 size at 42 dp (the 200 % size of heading) so long French
  // words in course chapter titles never split mid-word on a 320 dp screen.
  final rawH1Size = AppText.band.fontSize!;
  final scaledH1 = textScaler.scale(rawH1Size);
  const maxScaledH1 = 42.0;
  final h1Size = scaledH1 > maxScaledH1
      ? rawH1Size * (maxScaledH1 / scaledH1)
      : rawH1Size;
  final h1Style = AppText.band.copyWith(
    fontSize: h1Size,
    letterSpacing: (AppText.band.letterSpacing ?? 0) * (h1Size / rawH1Size),
    color: colors.ink,
  );

  return MarkdownStyleSheet(
    p: body,
    pPadding: EdgeInsets.zero,
    a: body.copyWith(color: colors.ink, fontWeight: FontWeight.w600),
    em: const TextStyle(fontStyle: FontStyle.italic),
    strong: const TextStyle(fontWeight: FontWeight.w600),
    del: const TextStyle(decoration: TextDecoration.lineThrough),
    code: body.copyWith(
      fontFamily: 'monospace',
      fontSize: codeSize,
      backgroundColor: colors.page,
    ),
    h1: h1Style,
    h1Padding: const EdgeInsets.only(
      top: AppSizes.spaceM,
      bottom: AppSizes.spaceXs,
    ),
    h2: AppText.heading.copyWith(color: colors.ink),
    h2Padding: const EdgeInsets.only(
      top: AppSizes.spaceXl,
      bottom: AppSizes.spaceXs,
    ),
    h3: AppText.strong.copyWith(color: colors.ink),
    h3Padding: const EdgeInsets.only(
      top: AppSizes.spaceL,
      bottom: AppSizes.spaceXs,
    ),
    h4: AppText.strong.copyWith(color: colors.ink),
    h4Padding: const EdgeInsets.only(top: AppSizes.spaceM),
    h5: AppText.small.copyWith(color: colors.ink, fontWeight: FontWeight.w600),
    h5Padding: const EdgeInsets.only(top: AppSizes.spaceS),
    h6: AppText.tag.copyWith(color: colors.inkSoft),
    h6Padding: const EdgeInsets.only(top: AppSizes.spaceS),
    img: body,
    checkbox: body.copyWith(color: colors.ink),
    blockSpacing: AppSizes.spaceM,
    // As big as the text: the markers grow with it.
    listIndent: textScaler.scale(AppSizes.spaceL),
    listBullet: body,
    listBulletPadding: const EdgeInsets.only(right: AppSizes.spaceS),
    blockquote: body,
    blockquotePadding: const EdgeInsets.fromLTRB(
      AppSizes.spaceM,
      AppSizes.spaceXs,
      AppSizes.spaceNone,
      AppSizes.spaceXs,
    ),
    blockquoteDecoration: BoxDecoration(
      border: Border(
        left: BorderSide(color: colors.line, width: AppSizes.spaceXs),
      ),
    ),
    codeblockPadding: const EdgeInsets.all(AppSizes.spaceM),
    codeblockDecoration: BoxDecoration(color: colors.page),
    horizontalRuleDecoration: BoxDecoration(
      border: Border(
        top: BorderSide(color: colors.line, width: AppSizes.hairline),
      ),
    ),
    tableHead: body.copyWith(fontWeight: FontWeight.w600),
    tableBody: body,
    tableHeadAlign: TextAlign.left,
    tableBorder: TableBorder.all(color: colors.line, width: AppSizes.hairline),
    // The table takes the width of the screen, shared between the columns;
    // the text goes to the next line inside a cell. Not
    // IntrinsicColumnWidth (columns as wide as their content, with sideways
    // scrolling): it measures each cell before drawing it, and
    // flutter_math_fork cannot be measured in advance (crash).
    tableColumnWidth: const FlexColumnWidth(),
    tablePadding: const EdgeInsets.symmetric(vertical: AppSizes.spaceS),
    tableCellsPadding: const EdgeInsets.symmetric(
      horizontal: AppSizes.spaceS,
      vertical: AppSizes.spaceS,
    ),
    tableCellsDecoration: const BoxDecoration(),
  );
}
