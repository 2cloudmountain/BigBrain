import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';
import 'app_sizes.dart';
import 'app_text.dart';
import 'word_fit.dart';

/// Row of equal, edge-to-edge blocks where exactly one is selected
/// (DESIGN.md section 7, "Rangée de sélection").
///
/// The blocks are stacked if a word does not fit in its block.
class SelectRow<T> extends StatelessWidget {
  const SelectRow({
    super.key,
    required this.options,
    required this.selected,
    required this.onChanged,
  });

  /// Value and label of each block.
  final List<(T, String)> options;

  final T selected;

  /// null: the choice can be seen, not changed.
  final ValueChanged<T>? onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final onChanged = this.onChanged;
    final textScaler = MediaQuery.textScalerOf(context);

    return LayoutBuilder(
      builder: (context, constraints) {
        final tiles = [
          for (final (value, label) in options)
            _SelectTile(
              label: label,
              isSelected: value == selected,
              onPressed: onChanged == null ? null : () => onChanged(value),
            ),
        ];
        final labelWidth =
            (constraints.maxWidth - (tiles.length - 1) * AppSizes.hairline) /
                tiles.length -
            2 * AppSizes.spaceM;
        final fits = options.every(
          (option) => option.$2
              .split(' ')
              .every(
                (word) =>
                    singleLineWidth(word, AppText.strong, textScaler) <
                    labelWidth,
              ),
        );

        if (!fits) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (index, tile) in tiles.indexed) ...[
                if (index > 0)
                  ColoredBox(
                    color: colors.line,
                    child: const SizedBox(height: AppSizes.hairline),
                  ),
                tile,
              ],
            ],
          );
        }
        return IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (index, tile) in tiles.indexed) ...[
                if (index > 0)
                  ColoredBox(
                    color: colors.line,
                    child: const SizedBox(width: AppSizes.hairline),
                  ),
                Expanded(child: tile),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _SelectTile extends StatelessWidget {
  const _SelectTile({
    required this.label,
    required this.isSelected,
    required this.onPressed,
  });

  final String label;
  final bool isSelected;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);

    // Merged: a screen reader says the label and "selected" together.
    return MergeSemantics(
      child: Semantics(
        inMutuallyExclusiveGroup: true,
        selected: isSelected,
        child: DecoratedBox(
          position: DecorationPosition.foreground,
          // Not only a color: the selected block has a bar and a bolder text.
          decoration: BoxDecoration(
            border: isSelected
                ? Border(
                    bottom: BorderSide(
                      color: colors.ink,
                      width: AppSizes.fieldUnderlineFocused,
                    ),
                  )
                : null,
          ),
          child: TextButton(
            onPressed: onPressed,
            style: ButtonStyle(
              shape: const WidgetStatePropertyAll(
                RoundedRectangleBorder(borderRadius: BorderRadius.zero),
              ),
              minimumSize: const WidgetStatePropertyAll(
                Size(AppSizes.minTouchTarget, AppSizes.rowMinHeight),
              ),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              alignment: Alignment.centerLeft,
              padding: const WidgetStatePropertyAll(
                EdgeInsets.all(AppSizes.spaceM),
              ),
              backgroundColor: WidgetStatePropertyAll(
                isSelected ? colors.paper : colors.page,
              ),
              foregroundColor: WidgetStateProperty.resolveWith(
                (states) => states.contains(WidgetState.disabled)
                    ? colors.disabledContent
                    : isSelected
                    ? colors.ink
                    : colors.inkSoft,
              ),
              overlayColor: WidgetStateProperty.resolveWith(
                (states) => states.contains(WidgetState.pressed)
                    ? colors.pressedVeil
                    : Colors.transparent,
              ),
              side: WidgetStateProperty.resolveWith(
                (states) => states.contains(WidgetState.focused)
                    ? BorderSide(
                        color: colors.ink,
                        width: AppSizes.focusOutline,
                      )
                    : BorderSide.none,
              ),
            ),
            child: Text(
              label,
              style: isSelected
                  ? AppText.strong
                  : AppText.strong.copyWith(fontWeight: FontWeight.w400),
            ),
          ),
        ),
      ),
    );
  }
}
