import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';
import 'app_sizes.dart';
import 'app_text.dart';
import 'art_panel.dart';
import 'fold_arrow.dart';
import 'unfolded_entries.dart';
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
    required this.isOpen,
    this.entries = const [],
  });

  final String name;
  final int artIndex;
  final VoidCallback onTap;

  /// Options menu.
  final Widget trailing;

  /// Null if the folder opens its own screen.
  final bool? isOpen;

  /// What the folder contains, shown under the row while it is open.
  final List<BandEntry> entries;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildRow(context, colors),
        if (isOpen != null)
          AnimatedUnfold(
            child: isOpen!
                ? Material(
                    color: colors.paper,
                    child: DecoratedBox(
                      decoration: _bottomLine(colors),
                      child: UnfoldedEntries(
                        entries: entries,
                        depth: 1,
                        colors: EntryColors.onPaper(colors),
                        // The row already has a line under it.
                        hasFirstLine: false,
                      ),
                    ),
                  )
                : const SizedBox.shrink(),
          ),
      ],
    );
  }

  static BoxDecoration _bottomLine(AppColors colors) => BoxDecoration(
    border: Border(
      bottom: BorderSide(color: colors.line, width: AppSizes.hairline),
    ),
  );

  Widget _buildRow(BuildContext context, AppColors colors) {
    final style = AppText.heading.copyWith(color: colors.ink);
    return Material(
      color: colors.page,
      child: Semantics(
        button: true,
        expanded: isOpen,
        child: InkWell(
          onTap: onTap,
          overlayColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.pressed)
                ? colors.pressedVeil
                : Colors.transparent,
          ),
          child: DecoratedBox(
            decoration: _bottomLine(colors),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final width =
                    constraints.maxWidth -
                    AppSizes.pageMargin -
                    AppSizes.spaceS -
                    AppSizes.artMinSize;
                final isStacked = FolderEnd.mustStack(
                  context,
                  name,
                  smallestStyle: style.copyWith(
                    fontSize: AppText.small.fontSize,
                  ),
                  maxWidth: width,
                );
                return ConstrainedBox(
                  constraints: const BoxConstraints(
                    minHeight: AppSizes.artMinSize,
                  ),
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
                                  style: style,
                                  maxWidth:
                                      width -
                                      AppSizes.minTouchTarget *
                                          (isStacked ? 1 : 2),
                                  textScaler: MediaQuery.textScalerOf(context),
                                  minFontSize: AppText.small.fontSize,
                                ),
                              ),
                            ),
                          ),
                        ),
                        Center(
                          child: FolderEnd(
                            menu: trailing,
                            arrow: FoldArrow(isOpen: isOpen, color: colors.ink),
                            isStacked: isStacked,
                          ),
                        ),
                        SizedBox(
                          width: AppSizes.artMinSize,
                          child: ArtPanel(index: artIndex),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}
