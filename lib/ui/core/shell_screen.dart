import 'dart:math' as math;

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../data/repositories/card_repository.dart';
import '../../data/repositories/settings_repository.dart';
import 'design/app_colors.dart';
import 'design/app_sizes.dart';
import 'design/app_text.dart';
import 'design/word_fit.dart';
import 'shell_view_model.dart';

const _tabCount = 4;

/// The "shell" shared by the 4 tabs: the displayed tab in the middle,
/// the navigation bar at the bottom (or centered pill at the top on wide
/// windows >= 1000 dp) with a live badge on the Fiches tab.
class ShellScreen extends StatefulWidget {
  const ShellScreen({
    super.key,
    required this.navigationShell,
    this.clock = DateTime.now,
  });

  /// Provided by go_router: holds the 4 tabs and knows which one is shown.
  final StatefulNavigationShell navigationShell;

  /// Clock used to compute today's review count (overridden in tests).
  final DateTime Function() clock;

  @override
  State<ShellScreen> createState() => _ShellScreenState();
}

class _ShellScreenState extends State<ShellScreen> {
  late final ShellViewModel _viewModel;
  late final AppLifecycleListener _lifecycleListener;

  @override
  void initState() {
    super.initState();
    _viewModel = ShellViewModel(
      context.read<CardRepository>(),
      context.read<SettingsRepository>(),
      clock: widget.clock,
    );
    // Day bounds go stale the next morning while the app sits in the background:
    // re-check whenever the app comes back to the foreground.
    _lifecycleListener = AppLifecycleListener(
      onResume: _viewModel.refreshIfDayChanged,
    );
  }

  @override
  void dispose() {
    _lifecycleListener.dispose();
    _viewModel.dispose();
    super.dispose();
  }

  void _selectBranch(int index) {
    widget.navigationShell.goBranch(
      index,
      // Tapping the tab that is already open goes back to its first screen.
      initialLocation: index == widget.navigationShell.currentIndex,
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth >= AppSizes.wideBreakpoint;
        if (isWide) {
          return Scaffold(
            backgroundColor: AppColors.of(context).page,
            body: Column(
              children: [
                // Only the navigation listens to the ViewModel so badge
                // updates do not rebuild the active tab's content.
                ListenableBuilder(
                  listenable: _viewModel,
                  builder: (context, _) => _WideNavigationPill(
                    selectedIndex: widget.navigationShell.currentIndex,
                    reviewCount: _viewModel.reviewCount,
                    onSelect: _selectBranch,
                  ),
                ),
                Expanded(child: widget.navigationShell),
              ],
            ),
          );
        }

        return Scaffold(
          body: widget.navigationShell,
          // Only the bottom bar listens to the ViewModel so badge updates do
          // not rebuild the active tab's content.
          bottomNavigationBar: ListenableBuilder(
            listenable: _viewModel,
            builder: (context, _) => _MobileNavigationBar(
              selectedIndex: widget.navigationShell.currentIndex,
              reviewCount: _viewModel.reviewCount,
              onSelect: _selectBranch,
            ),
          ),
        );
      },
    );
  }
}

class _MobileNavigationBar extends StatelessWidget {
  const _MobileNavigationBar({
    required this.selectedIndex,
    required this.reviewCount,
    required this.onSelect,
  });

  final int selectedIndex;
  final int reviewCount;
  final ValueChanged<int> onSelect;

  /// The names of the tabs stay on one line, inside their quarter of the
  /// screen: on a small one, the text is enlarged less.
  TextScaler _labelScaler(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context)
        .clamp(maxScaleFactor: AppSizes.maxDisplayTextScale);
    final width = singleLineWidth('Réglages', AppText.labelActive, scaler);
    final tabWidth =
        (MediaQuery.sizeOf(context).width -
            MediaQuery.paddingOf(context).horizontal) /
        _tabCount;
    final available = tabWidth - AppSizes.spaceS;
    if (width <= available) return scaler;
    final fontSize = AppText.labelActive.fontSize!;
    return TextScaler.linear(
      scaler.scale(fontSize) / fontSize * available / width,
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final labelHeight =
        MediaQuery.textScalerOf(context).scale(AppText.label.fontSize!) *
        (AppText.label.height ?? 1.2);
    final barHeight = math.max(
      AppSizes.navBarHeight,
      AppSizes.iconSize + labelHeight + AppSizes.spaceXl,
    );

    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.paper,
        border: Border(
          top: BorderSide(color: colors.line, width: AppSizes.hairline),
        ),
      ),
      child: Stack(
        children: [
          MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: _labelScaler(context)),
            child: NavigationBar(
              height: barHeight,
              selectedIndex: selectedIndex,
              onDestinationSelected: onSelect,
              destinations: [
                const NavigationDestination(
                  icon: Icon(Icons.menu_book_outlined),
                  selectedIcon: Icon(Icons.menu_book_outlined),
                  label: 'Cours',
                ),
                const NavigationDestination(
                  icon: Icon(Icons.chat_bubble_outline),
                  selectedIcon: Icon(Icons.chat_bubble_outline),
                  label: 'Tchat',
                ),
                NavigationDestination(
                  icon: _CardsBadgeIcon(count: reviewCount),
                  selectedIcon: _CardsBadgeIcon(count: reviewCount),
                  label: 'Fiches',
                ),
                const NavigationDestination(
                  icon: Icon(Icons.settings_outlined),
                  selectedIcon: Icon(Icons.settings_outlined),
                  label: 'Réglages',
                ),
              ],
            ),
          ),
          // 5 dp blue indicator bar flush at the top of the active tab
          // (DESIGN.md section 7).
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: IgnorePointer(
              child: Row(
                children: [
                  for (var i = 0; i < _tabCount; i++)
                    Expanded(
                      child: SizedBox(
                        height: AppSizes.navActiveBarHeight,
                        child: ColoredBox(
                          color: i == selectedIndex
                              ? AppColors.blue
                              : Colors.transparent,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _WideNavigationPill extends StatelessWidget {
  const _WideNavigationPill({
    required this.selectedIndex,
    required this.reviewCount,
    required this.onSelect,
  });

  final int selectedIndex;
  final int reviewCount;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);

    return ColoredBox(
      color: colors.page,
      child: SafeArea(
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSizes.pageMargin,
            vertical: AppSizes.spaceS,
          ),
          child: Center(
            child: Material(
              color: colors.paper,
              shape: const StadiumBorder(),
              clipBehavior: Clip.antiAlias,
              child: Padding(
                padding: const EdgeInsets.all(AppSizes.spaceXs),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _PillTab(
                      selected: selectedIndex == 0,
                      icon: const Icon(Icons.menu_book_outlined),
                      label: 'Cours',
                      onTap: () => onSelect(0),
                    ),
                    _PillTab(
                      selected: selectedIndex == 1,
                      icon: const Icon(Icons.chat_bubble_outline),
                      label: 'Tchat',
                      onTap: () => onSelect(1),
                    ),
                    _PillTab(
                      selected: selectedIndex == 2,
                      icon: _CardsBadgeIcon(count: reviewCount),
                      label: 'Fiches',
                      onTap: () => onSelect(2),
                    ),
                    _PillTab(
                      selected: selectedIndex == 3,
                      icon: const Icon(Icons.settings_outlined),
                      label: 'Réglages',
                      onTap: () => onSelect(3),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PillTab extends StatelessWidget {
  const _PillTab({
    required this.selected,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final bool selected;
  final Widget icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final foreground = selected ? colors.onAction : colors.ink;

    return Semantics(
      selected: selected,
      button: true,
      child: TextButton(
        onPressed: onTap,
        style: ButtonStyle(
          elevation: const WidgetStatePropertyAll(0),
          shape: const WidgetStatePropertyAll(StadiumBorder()),
          minimumSize: const WidgetStatePropertyAll(
            Size(AppSizes.minTouchTarget, AppSizes.navPillHeight),
          ),
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(
              horizontal: AppSizes.pageMargin,
              vertical: AppSizes.spaceS,
            ),
          ),
          backgroundColor: WidgetStatePropertyAll(
            selected ? colors.action : Colors.transparent,
          ),
          foregroundColor: WidgetStatePropertyAll(foreground),
          overlayColor: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.pressed)) {
              return selected
                  ? colors.onAction.withValues(alpha: 0.12)
                  : colors.pressedVeil;
            }
            return Colors.transparent;
          }),
          side: WidgetStateProperty.resolveWith((states) {
            if (states.contains(WidgetState.focused)) {
              return BorderSide(
                color: selected ? colors.onAction : colors.ink,
                width: AppSizes.focusOutline,
              );
            }
            return BorderSide.none;
          }),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            IconTheme.merge(
              data: IconThemeData(color: foreground, size: AppSizes.iconSize),
              child: icon,
            ),
            const SizedBox(width: AppSizes.spaceS),
            Text(
              label,
              style: (selected ? AppText.labelActive : AppText.label).copyWith(
                color: foreground,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CardsBadgeIcon extends StatelessWidget {
  const _CardsBadgeIcon({required this.count});

  final int count;

  @override
  Widget build(BuildContext context) {
    return Badge.count(
      count: count,
      isLabelVisible: count > 0,
      backgroundColor: AppColors.coral,
      textColor: AppColors.onFlat,
      textStyle: AppText.badge,
      largeSize: AppSizes.badgeHeight,
      child: const Icon(Icons.style_outlined),
    );
  }
}
