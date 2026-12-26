import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';
import 'app_sizes.dart';
import 'app_text.dart';

/// Short progress text in the top row of a colored header ("3 restantes",
/// "2 / 12").
class HeaderNote extends StatelessWidget {
  const HeaderNote(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    // What is left between the back button and one action. The header is at
    // most as wide as the window, or as its column in a wide window.
    final maxWidth =
        math.min(MediaQuery.sizeOf(context).width, AppSizes.wideHeaderWidth) -
        2 * AppSizes.minTouchTarget -
        2 * AppSizes.spaceM;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSizes.spaceM),
      // The row has little room: the text is enlarged less, like the title.
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: AppSizes.maxDisplayTextScale,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              text,
              maxLines: 1,
              style: AppText.strong.copyWith(color: AppColors.onFlat),
            ),
          ),
        ),
      ),
    );
  }
}
