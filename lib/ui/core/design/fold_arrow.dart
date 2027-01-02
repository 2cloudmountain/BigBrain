import 'package:material_ui/material_ui.dart';

import 'app_sizes.dart';
import 'word_fit.dart';

/// Arrow at the end of a folder (DESIGN.md section 7): down if it unfolds in
/// place, up once it is open, to the right if it opens its own screen.
///
/// Only a drawing: the whole row of the folder is the button.
class FoldArrow extends StatelessWidget {
  const FoldArrow({super.key, required this.isOpen, required this.color});

  /// Null if the folder opens its own screen.
  final bool? isOpen;
  final Color color;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: AppSizes.minTouchTarget,
    height: AppSizes.minTouchTarget,
    child: Center(
      child: isOpen == null
          ? Icon(Icons.chevron_right, size: AppSizes.iconSize, color: color)
          : AnimatedRotation(
              turns: isOpen! ? 0.5 : 0,
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : AppSizes.motionDuration,
              curve: AppSizes.motionCurve,
              child: Icon(
                Icons.expand_more,
                size: AppSizes.iconSize,
                color: color,
              ),
            ),
    ),
  );
}

/// Changes of height with a movement, unless the user turned them off.
class AnimatedUnfold extends StatelessWidget {
  const AnimatedUnfold({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    // AnimatedSize crashes when its duration is zero.
    if (MediaQuery.disableAnimationsOf(context)) return child;
    return AnimatedSize(
      duration: AppSizes.motionDuration,
      curve: AppSizes.motionCurve,
      alignment: Alignment.topCenter,
      child: child,
    );
  }
}

/// The menu and the arrow of a folder, between its name and its art panel.
///
/// Side by side, or one above the other if the name needs the width: on a small
/// screen with a large text, they must not cut a word.
class FolderEnd extends StatelessWidget {
  const FolderEnd({
    super.key,
    required this.menu,
    required this.arrow,
    required this.isStacked,
  });

  final Widget? menu;
  final Widget? arrow;
  final bool isStacked;

  /// True if the longest word of [name], in [smallestStyle], does not fit next
  /// to the two of them in [maxWidth], which is the width without them.
  static bool mustStack(
    BuildContext context,
    String name, {
    required TextStyle smallestStyle,
    required double maxWidth,
  }) =>
      longestWordWidth(name, smallestStyle, MediaQuery.textScalerOf(context)) >
      maxWidth - AppSizes.minTouchTarget * 2 - 1;

  @override
  Widget build(BuildContext context) => Flex(
    direction: isStacked ? Axis.vertical : Axis.horizontal,
    mainAxisSize: MainAxisSize.min,
    mainAxisAlignment: MainAxisAlignment.center,
    children: [?menu, ?arrow],
  );
}
