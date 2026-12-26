import 'package:material_ui/material_ui.dart';

import 'app_colors.dart';
import 'app_sizes.dart';
import 'art_panel.dart';
import 'colored_header.dart';

/// Screen whose content fills the space left by a [ColoredHeader] and scrolls
/// by itself, like a card (DESIGN.md section 6, templates B and D).
///
/// - Phone: the header stays above the content.
/// - Low window (phone held sideways, very large text): the header scrolls
///   away first, then the content.
/// - Wide window: the header is a column on the left.
///
/// These layouts are different widget trees: give [child] a [GlobalKey] if it
/// must keep its state when the phone turns.
class HeaderLayout extends StatelessWidget {
  const HeaderLayout({
    super.key,
    required this.title,
    required this.artIndex,
    required this.child,
    this.actions = const [],
    this.isReduced = false,
    this.bottomBar,
  });

  final String title;
  final int artIndex;
  final List<Widget> actions;

  /// The lower header of template D.
  final bool isReduced;

  /// Blocks at the very bottom. They are in Scaffold.bottomNavigationBar, so
  /// that Flutter shows the SnackBars above them.
  final Widget? bottomBar;

  final Widget child;

  /// Height the content needs to be comfortable under a fixed header.
  static const double _comfortableContentHeight = 260;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final flatColor = ArtPanel.flatColorFor(artIndex);

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= AppSizes.wideBreakpoint) {
          return Material(
            color: colors.paper,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                ColoredHeader(
                  title: title,
                  flatColor: flatColor,
                  artIndex: artIndex,
                  actions: actions,
                  isWideColumn: true,
                ),
                Expanded(
                  child: Scaffold(
                    backgroundColor: colors.paper,
                    body: SafeArea(
                      left: false,
                      bottom: false,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(
                          AppSizes.spaceXl,
                          AppSizes.spaceXl,
                          AppSizes.spaceXl,
                          AppSizes.spaceNone,
                        ),
                        child: child,
                      ),
                    ),
                    bottomNavigationBar: bottomBar,
                  ),
                ),
              ],
            ),
          );
        }

        final header = ColoredHeader(
          title: title,
          flatColor: flatColor,
          artIndex: artIndex,
          actions: actions,
          bodyMinHeight: isReduced
              ? AppSizes.artMinSize
              : AppSizes.headerBodyMinHeight,
        );
        // In landscape, keeps the content away from the navigation bar and the
        // camera, which are on the sides.
        final content = SafeArea(top: false, bottom: false, child: child);
        // From the size of the window only: it must not change while the
        // content scrolls or when the bottom blocks change.
        final minHeight =
            AppSizes.headerTopBarHeight +
            AppSizes.headerBodyMinHeight +
            (bottomBar == null ? 0 : AppSizes.gradeMinHeight) +
            MediaQuery.textScalerOf(context).scale(_comfortableContentHeight);
        final isLow = constraints.maxHeight < minHeight;

        return Scaffold(
          backgroundColor: colors.paper,
          body: isLow
              ? _buildScrollingHeader(context, flatColor, header, content)
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    header,
                    Expanded(child: content),
                  ],
                ),
          bottomNavigationBar: bottomBar,
        );
      },
    );
  }

  Widget _buildScrollingHeader(
    BuildContext context,
    Color flatColor,
    Widget header,
    Widget content,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Stays there: the text never goes under the status bar.
        ColoredBox(
          color: flatColor,
          child: SizedBox(height: MediaQuery.paddingOf(context).top),
        ),
        Expanded(
          child: MediaQuery.removePadding(
            context: context,
            removeTop: true,
            child: NestedScrollView(
              headerSliverBuilder: (context, _) => [
                SliverToBoxAdapter(child: header),
              ],
              body: content,
            ),
          ),
        ),
      ],
    );
  }
}
