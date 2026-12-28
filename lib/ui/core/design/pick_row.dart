import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';
import 'app_sizes.dart';
import 'app_text.dart';
import 'word_fit.dart';

/// Row of a tree where a single item can be chosen (DESIGN.md section 7,
/// "Ligne à choisir"). The chosen one is on [AppColors.page], with a check.
///
/// [depth] shifts the row to the right, at most [AppSizes.treeMaxIndents]
/// times, and less if a word would no longer fit.
class PickRow extends StatelessWidget {
  const PickRow({
    super.key,
    required this.title,
    this.subtitle,
    this.depth = 0,
    required this.isSelected,
    required this.onTap,
  });

  final String title;
  final String? subtitle;
  final int depth;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final textScaler = MediaQuery.textScalerOf(context);
    final titleStyle = AppText.strong.copyWith(color: colors.ink);
    return Semantics(
      selected: isSelected,
      inMutuallyExclusiveGroup: true,
      button: true,
      child: Material(
        color: isSelected ? colors.page : colors.paper,
        child: InkWell(
          onTap: onTap,
          overlayColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.pressed)
                ? colors.pressedVeil
                : Colors.transparent,
          ),
          child: LayoutBuilder(
            builder: (context, constraints) {
              // The place of the check is always kept: the text does not move
              // when the row is chosen.
              final textWidth =
                  constraints.maxWidth -
                  AppSizes.pageMargin * 2 -
                  AppSizes.spaceS -
                  AppSizes.iconSize;
              final longestWord = title
                  .split(' ')
                  .map((word) => singleLineWidth(word, titleStyle, textScaler))
                  .reduce(math.max);
              final wanted =
                  math.min(depth, AppSizes.treeMaxIndents) *
                  AppSizes.treeIndent;
              final indent = wanted.clamp(
                0.0,
                math.max(0.0, textWidth - longestWord - 1),
              );
              return Container(
                constraints: const BoxConstraints(
                  minHeight: AppSizes.rowMinHeight,
                ),
                padding: EdgeInsets.fromLTRB(
                  AppSizes.pageMargin + indent,
                  AppSizes.spaceM,
                  AppSizes.pageMargin,
                  AppSizes.spaceM,
                ),
                decoration: BoxDecoration(
                  border: Border(
                    bottom: BorderSide(
                      color: colors.line,
                      width: AppSizes.hairline,
                    ),
                  ),
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: fitLongestWord(
                              title,
                              style: titleStyle,
                              maxWidth: textWidth - indent,
                              textScaler: textScaler,
                              minFontSize: AppText.tag.fontSize,
                            ),
                          ),
                          if (subtitle != null) ...[
                            const SizedBox(height: AppSizes.spaceXs),
                            Text(
                              subtitle!,
                              style: AppText.small.copyWith(
                                color: colors.inkSoft,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(width: AppSizes.spaceS),
                    SizedBox(
                      width: AppSizes.iconSize,
                      child: isSelected
                          ? Icon(
                              Icons.check,
                              size: AppSizes.iconSize,
                              color: colors.ink,
                            )
                          : null,
                    ),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
