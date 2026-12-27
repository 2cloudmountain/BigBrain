import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';
import 'app_sizes.dart';
import 'reading_row.dart';

/// Reading row with a check box, to choose several items of a list (DESIGN.md
/// section 7, "Ligne à cocher"). The whole row can be tapped.
class CheckRow extends StatelessWidget {
  const CheckRow({
    super.key,
    required this.title,
    this.subtitle,
    required this.isChecked,
    required this.onChanged,
  });

  final String title;
  final String? subtitle;
  final bool isChecked;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    void toggle() => onChanged(!isChecked);

    return MergeSemantics(
      child: Semantics(
        checked: isChecked,
        child: ReadingRow(
          title: title,
          subtitle: subtitle,
          backgroundColor: colors.paper,
          showBottomHairline: true,
          onTap: toggle,
          // The row already says it to screen readers and handles the taps.
          leading: ExcludeSemantics(
            child: IgnorePointer(
              child: ExcludeFocus(
                child: Checkbox(
                  value: isChecked,
                  onChanged: (_) => toggle(),
                  activeColor: colors.ink,
                  checkColor: colors.paper,
                  side: BorderSide(
                    color: colors.ink,
                    width: AppSizes.fieldUnderline,
                  ),
                  shape: const RoundedRectangleBorder(
                    borderRadius: BorderRadius.zero,
                  ),
                  materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
