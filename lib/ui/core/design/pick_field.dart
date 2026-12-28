import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';
import 'app_sizes.dart';
import 'app_text.dart';

/// Field of a form whose value is chosen on another screen (DESIGN.md section
/// 7, "Champ à choisir"). The whole field can be tapped.
class PickField extends StatelessWidget {
  const PickField({
    super.key,
    required this.label,
    required this.value,
    this.hint,
    this.detail,
    required this.onTap,
  });

  final String label;

  /// Null if nothing is chosen: [hint] is shown instead.
  final String? value;
  final String? hint;

  /// Second line, e.g. where the chosen folder is.
  final String? detail;

  /// Null to disable the field.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final isEnabled = onTap != null;
    final softColor = isEnabled ? colors.inkSoft : colors.disabledContent;
    final inkColor = isEnabled ? colors.ink : colors.disabledContent;
    return MergeSemantics(
      child: Semantics(
        button: true,
        enabled: isEnabled,
        child: InkWell(
          onTap: onTap,
          overlayColor: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.pressed)
                ? colors.pressedVeil
                : Colors.transparent,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSizes.pageMargin,
              vertical: AppSizes.spaceM,
            ),
            child: Container(
              constraints: const BoxConstraints(
                minHeight: AppSizes.fieldMinHeight,
              ),
              padding: const EdgeInsets.only(bottom: AppSizes.spaceS),
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(
                    color: inkColor,
                    width: AppSizes.fieldUnderline,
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
                          label,
                          style: AppText.small.copyWith(color: softColor),
                        ),
                        Text(
                          value ?? hint ?? '',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: AppText.heading.copyWith(
                            color: value == null ? softColor : inkColor,
                          ),
                        ),
                        if (detail != null)
                          Text(
                            detail!,
                            style: AppText.small.copyWith(color: softColor),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(width: AppSizes.spaceS),
                  Icon(
                    Icons.chevron_right,
                    size: AppSizes.iconSize,
                    color: inkColor,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
