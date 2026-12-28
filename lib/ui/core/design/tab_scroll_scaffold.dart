import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'action_block.dart';
import 'app_sizes.dart';
import 'app_text.dart';
import 'art_panel.dart';
import 'collapsed_bar.dart';

/// Shared Template A tab scroll container with giant word header and smooth,
/// flicker-free collapse to [CollapsedBar] (DESIGN.md section 6 A).
///
/// The scroll view keeps a constant viewport height inside a [Stack] so
/// showing or hiding [CollapsedBar] and the optional pinned bottom
/// [PrimaryActionBlock] never shifts content and never changes
/// `maxScrollExtent`.
class TabScrollScaffold extends StatefulWidget {
  const TabScrollScaffold({
    super.key,
    required this.title,
    required this.leftPart,
    required this.rightPart,
    required this.slivers,
    this.artIndices = const [0, 1, 2],
    this.isWide = false,
    this.topAction,
    this.headerExtra,
    this.bottomActionLabel,
    this.bottomActionIcon,
    this.onBottomAction,
    this.collapsedActions = const [],
  });

  final String title;
  final String leftPart;
  final String rightPart;
  final List<Widget> slivers;
  final List<int> artIndices;
  final bool isWide;

  /// Optional top-right secondary action (e.g. "Nouveau dossier").
  final Widget? topAction;

  /// Optional widget right under the giant word (e.g. "Réviser tout") that
  /// must also scroll completely off screen before [CollapsedBar] appears.
  final Widget? headerExtra;

  /// Optional primary action pinned at the bottom above navigation.
  final String? bottomActionLabel;
  final IconData? bottomActionIcon;
  final VoidCallback? onBottomAction;

  /// Actions shown on the right of [CollapsedBar].
  final List<Widget> collapsedActions;

  @override
  State<TabScrollScaffold> createState() => _TabScrollScaffoldState();
}

class _TabScrollScaffoldState extends State<TabScrollScaffold> {
  static const double _collapseHysteresis = 12;

  final ScrollController _scrollController = ScrollController();
  final GlobalKey _headerKey = GlobalKey();
  double _headerHeight = 0;
  bool _isCollapsed = false;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController
      ..removeListener(_onScroll)
      ..dispose();
    super.dispose();
  }

  void _measureHeader() {
    final box = _headerKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;
    final height = box.size.height;
    if ((height - _headerHeight).abs() > 0.5) {
      _headerHeight = height;
      _onScroll();
    }
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final position = _scrollController.position;
    final threshold = _headerHeight;
    if (threshold <= 0) return;

    // Never collapse if the list is too short to scroll the entire giant word
    // (and any top action block) completely off screen.
    if (position.maxScrollExtent < threshold) {
      if (_isCollapsed) setState(() => _isCollapsed = false);
      return;
    }

    final offset = position.pixels;
    final nextCollapsed = _isCollapsed
        ? offset >= threshold - _collapseHysteresis
        : offset >= threshold;
    if (nextCollapsed != _isCollapsed) {
      setState(() => _isCollapsed = nextCollapsed);
    }
  }

  double _estimateActionBlockHeight(
    BuildContext context,
    double maxWidth,
    String label,
  ) {
    final availableLabelWidth =
        maxWidth -
        AppSizes.pageMargin * 2 -
        AppSizes.spaceM -
        AppSizes.actionIconSize;
    if (availableLabelWidth <= 0) return AppSizes.actionMinHeight;
    final painter = TextPainter(
      text: TextSpan(text: label, style: AppText.band),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout(maxWidth: availableLabelWidth);
    return math.max(
      AppSizes.actionMinHeight,
      painter.height + AppSizes.spaceM * 2,
    );
  }

  Widget _buildHeader({required bool showTopAction}) {
    final giantWord = GiantWord(
      leftPart: widget.leftPart,
      rightPart: widget.rightPart,
      artIndices: widget.artIndices,
      baseStyle: widget.isWide ? AppText.giantWide : AppText.giant,
      topPadding: widget.topAction != null
          ? AppSizes.spaceXs
          : AppSizes.giantWordTop,
      bottomPadding: widget.isWide ? AppSizes.spaceS : AppSizes.giantWordBottom,
    );

    final Widget headerBody = widget.topAction == null
        ? giantWord
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Keep the top-right slot height constant when the collapsed bar
              // temporarily owns the button so header height never shifts.
              SizedBox(
                height: AppSizes.minTouchTarget,
                child: showTopAction
                    ? Align(
                        alignment: Alignment.centerRight,
                        child: Padding(
                          padding: const EdgeInsets.only(
                            right: AppSizes.spaceS,
                          ),
                          child: widget.topAction,
                        ),
                      )
                    : null,
              ),
              giantWord,
            ],
          );

    return SafeArea(
      top: !widget.isWide,
      bottom: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          headerBody,
          if (widget.headerExtra != null) widget.headerExtra!,
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _measureHeader();
        });

        final hasBottomAction =
            widget.bottomActionLabel != null && widget.bottomActionIcon != null;
        final allowPinnedBar =
            constraints.maxHeight >= AppSizes.lowWindowHeight;
        final bottomReserve = hasBottomAction
            ? _estimateActionBlockHeight(
                context,
                constraints.maxWidth,
                widget.bottomActionLabel!,
              )
            : 0.0;
        final pinBottomAction =
            hasBottomAction &&
            allowPinnedBar &&
            bottomReserve <= constraints.maxHeight * 0.35;
        final canCollapse =
            allowPinnedBar && (!hasBottomAction || pinBottomAction);
        final showCollapsedBar = canCollapse && _isCollapsed;
        final duration = MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : AppSizes.motionDuration;

        return Stack(
          children: [
            Positioned.fill(
              // Folding a band shortens the list, and Flutter then moves the
              // content without calling the scroll listener: without this, the
              // collapsed bar would stay above the giant word.
              child: NotificationListener<ScrollMetricsNotification>(
                onNotification: (notification) {
                  // depth 0: this list, not one inside it.
                  if (notification.depth == 0) _onScroll();
                  return false;
                },
                child: CustomScrollView(
                  controller: _scrollController,
                  slivers: [
                    SliverToBoxAdapter(
                      child: KeyedSubtree(
                        key: _headerKey,
                        child: _buildHeader(showTopAction: !showCollapsedBar),
                      ),
                    ),
                    ...widget.slivers,
                    if (hasBottomAction && pinBottomAction)
                      SliverToBoxAdapter(child: SizedBox(height: bottomReserve))
                    else if (hasBottomAction)
                      SliverToBoxAdapter(
                        child: PrimaryActionBlock(
                          label: widget.bottomActionLabel!,
                          trailing: Icon(widget.bottomActionIcon),
                          onPressed: widget.onBottomAction,
                        ),
                      ),
                  ],
                ),
              ),
            ),
            if (canCollapse)
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: AnimatedSwitcher(
                  duration: duration,
                  switchInCurve: AppSizes.motionCurve,
                  switchOutCurve: AppSizes.motionCurve,
                  child: showCollapsedBar
                      ? CollapsedBar(
                          key: const ValueKey('collapsed-bar'),
                          title: widget.title,
                          actions: widget.collapsedActions,
                        )
                      : const SizedBox.shrink(
                          key: ValueKey('no-collapsed-bar'),
                        ),
                ),
              ),
            if (pinBottomAction)
              Positioned(
                bottom: 0,
                left: 0,
                right: 0,
                child: AnimatedSwitcher(
                  duration: duration,
                  switchInCurve: AppSizes.motionCurve,
                  switchOutCurve: AppSizes.motionCurve,
                  child: showCollapsedBar
                      ? const SizedBox.shrink(key: ValueKey('no-bottom-action'))
                      : PrimaryActionBlock(
                          key: const ValueKey('bottom-action'),
                          label: widget.bottomActionLabel!,
                          trailing: Icon(widget.bottomActionIcon),
                          onPressed: widget.onBottomAction,
                        ),
                ),
              ),
          ],
        );
      },
    );
  }
}
