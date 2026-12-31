import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// A SliverToBoxAdapter whose [child] can change height without moving what
/// comes after it on the screen, once the user has scrolled.
///
/// For the header of a conversation: its title arrives while the user reads.
class SteadySliver extends SingleChildRenderObjectWidget {
  const SteadySliver({super.key, super.child});

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderSteadySliver();
}

class _RenderSteadySliver extends RenderSliverToBoxAdapter {
  double? _extent;
  double? _width;

  @override
  void performLayout() {
    super.performLayout();
    final known = _extent;
    final extent = geometry!.scrollExtent;
    final isSameWidth = _width == constraints.crossAxisExtent;
    _extent = extent;
    _width = constraints.crossAxisExtent;
    final offset = constraints.scrollOffset;
    if (known == null ||
        !isSameWidth ||
        extent == known ||
        offset <= 0 ||
        // Before the center of the list, it already grows upwards.
        constraints.growthDirection == GrowthDirection.reverse) {
      return;
    }
    // Never above the start of the list.
    final correction = extent - known < -offset ? -offset : extent - known;
    geometry = SliverGeometry(scrollOffsetCorrection: correction);
  }
}
