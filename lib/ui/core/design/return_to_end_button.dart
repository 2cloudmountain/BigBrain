import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';
import 'app_sizes.dart';

/// Over a conversation scrolled up: goes back to its end (DESIGN.md section 7,
/// "Retour en bas").
class ReturnToEndButton extends StatelessWidget {
  const ReturnToEndButton({super.key, required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return IconButton(
      onPressed: onPressed,
      icon: const Icon(Icons.arrow_downward),
      tooltip: 'Aller à la fin',
      style: IconButton.styleFrom(
        foregroundColor: colors.ink,
        backgroundColor: colors.paper,
        fixedSize: const Size.square(AppSizes.minTouchTarget),
        shape: const RoundedRectangleBorder(),
        // Apart from the shape: the theme also gives one, which would win.
        side: BorderSide(color: colors.ink, width: AppSizes.fieldUnderline),
      ),
    );
  }
}
