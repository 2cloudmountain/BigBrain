import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';
import 'app_sizes.dart';
import 'app_text.dart';

/// One part of a [PathBar]: a folder, and how to open it.
typedef PathStep = ({String name, VoidCallback onTap});

/// Path of the open folder on a flat color, "Dossiers / Semestre 1 /"
/// (DESIGN.md section 7, "Chemin"). Each part opens its folder.
///
/// If it is too long, it scrolls sideways and shows its end first.
class PathBar extends StatelessWidget {
  const PathBar({super.key, required this.steps});

  final List<PathStep> steps;

  @override
  Widget build(BuildContext context) {
    final style = AppText.body.copyWith(
      height: 1.2,
      fontWeight: FontWeight.w500,
      color: AppColors.onFlat,
    );
    return LayoutBuilder(
      builder: (context, constraints) => SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        // Starts at the end. The minimum width keeps a short path on the left.
        reverse: true,
        child: ConstrainedBox(
          constraints: BoxConstraints(minWidth: constraints.maxWidth),
          child: Row(
            children: [
              for (final step in steps) ...[
                TextButton(
                  onPressed: step.onTap,
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.onFlat,
                    textStyle: style,
                    minimumSize: const Size.square(AppSizes.minTouchTarget),
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSizes.spaceXs,
                    ),
                    shape: const RoundedRectangleBorder(),
                  ),
                  child: Text(step.name, maxLines: 1),
                ),
                ExcludeSemantics(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSizes.spaceXs,
                    ),
                    child: Text('/', style: style),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
