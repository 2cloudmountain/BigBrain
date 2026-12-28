import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';
import 'app_sizes.dart';
import 'app_text.dart';
import 'art_panel.dart';
import 'word_fit.dart';

/// Row of a folder inside another one, above the rows of the courses (DESIGN.md
/// section 7, "Ligne de dossier").
///
/// On [AppColors.page]: the color of the folder stays in its art panel, so that
/// the header remains the only flat color of the screen.
class FolderRow extends StatelessWidget {
  const FolderRow({
    super.key,
    required this.name,
    required this.artIndex,
    required this.onTap,
    required this.trailing,
  });

  final String name;
  final int artIndex;
  final VoidCallback onTap;
  final Widget trailing;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Material(
      color: colors.page,
      child: InkWell(
        onTap: onTap,
        overlayColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.pressed)
              ? colors.pressedVeil
              : Colors.transparent,
        ),
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(color: colors.line, width: AppSizes.hairline),
            ),
          ),
          child: LayoutBuilder(
            builder: (context, constraints) => ConstrainedBox(
              constraints: const BoxConstraints(minHeight: AppSizes.artMinSize),
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(
                            AppSizes.pageMargin,
                            AppSizes.spaceM,
                            AppSizes.spaceS,
                            AppSizes.spaceM,
                          ),
                          child: Text(
                            name,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: fitLongestWord(
                              name,
                              style: AppText.heading.copyWith(
                                color: colors.ink,
                              ),
                              maxWidth:
                                  constraints.maxWidth -
                                  AppSizes.pageMargin -
                                  AppSizes.spaceS -
                                  AppSizes.minTouchTarget -
                                  AppSizes.artMinSize,
                              textScaler: MediaQuery.textScalerOf(context),
                              minFontSize: AppText.small.fontSize,
                            ),
                          ),
                        ),
                      ),
                    ),
                    Center(child: trailing),
                    SizedBox(
                      width: AppSizes.artMinSize,
                      child: ArtPanel(index: artIndex),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
