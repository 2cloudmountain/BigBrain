import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';
import 'app_sizes.dart';
import 'app_text.dart';
import 'select_row.dart';

/// A [SelectRow] in a form: the name of the field above, a hairline on both
/// sides (DESIGN.md section 7, "Rangée de sélection").
class SelectField<T> extends StatelessWidget {
  const SelectField({
    super.key,
    required this.label,
    required this.options,
    required this.selected,
    required this.onChanged,
  });

  final String label;

  /// Value and label of each block.
  final List<(T, String)> options;

  final T selected;

  /// null: the choice can be seen, not changed.
  final ValueChanged<T>? onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final hairline = ColoredBox(
      color: colors.line,
      child: const SizedBox(height: AppSizes.hairline),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSizes.pageMargin,
            AppSizes.spaceNone,
            AppSizes.pageMargin,
            AppSizes.spaceS,
          ),
          child: Text(
            label,
            style: AppText.small.copyWith(color: colors.inkSoft),
          ),
        ),
        hairline,
        SelectRow<T>(
          options: options,
          selected: selected,
          onChanged: onChanged,
        ),
        hairline,
      ],
    );
  }
}
