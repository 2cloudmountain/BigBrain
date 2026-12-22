import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../data/repositories/card_repository.dart';
import '../../domain/scheduling/review_day.dart';
import 'shell_view_model.dart';

/// The "shell" shared by the 3 tabs: the displayed tab in the middle,
/// the navigation bar at the bottom with a live badge on the Fiches tab.
class ShellScreen extends StatefulWidget {
  const ShellScreen({
    super.key,
    required this.navigationShell,
    this.clock = DateTime.now,
    this.newCardsPerDay = defaultNewCardsPerDay,
  });

  /// Provided by go_router: holds the 3 tabs and knows which one is shown.
  final StatefulNavigationShell navigationShell;

  /// Clock used to compute today's review count (overridden in tests).
  final DateTime Function() clock;

  /// Daily cap on newly introduced cards (defaults to [defaultNewCardsPerDay]).
  final int newCardsPerDay;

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
      clock: widget.clock,
      newCardsPerDay: widget.newCardsPerDay,
    );
    // Day bounds go stale after midnight while the app sits in the background:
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: widget.navigationShell,
      // Only the bottom bar listens to the ViewModel so badge updates do not
      // rebuild the active tab's content.
      bottomNavigationBar: ListenableBuilder(
        listenable: _viewModel,
        builder: (context, _) {
          final count = _viewModel.reviewCount;
          return NavigationBar(
            selectedIndex: widget.navigationShell.currentIndex,
            onDestinationSelected: (index) => widget.navigationShell.goBranch(
              index,
              // Tapping the tab that is already open goes back to its first
              // screen.
              initialLocation: index == widget.navigationShell.currentIndex,
            ),
            destinations: [
              const NavigationDestination(
                icon: Icon(Icons.menu_book_outlined),
                selectedIcon: Icon(Icons.menu_book),
                label: 'Cours',
              ),
              NavigationDestination(
                icon: _buildCardsIcon(Icons.style_outlined, count),
                selectedIcon: _buildCardsIcon(Icons.style, count),
                label: 'Fiches',
              ),
              const NavigationDestination(
                icon: Icon(Icons.settings_outlined),
                selectedIcon: Icon(Icons.settings),
                label: 'Réglages',
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildCardsIcon(IconData icon, int count) {
    return Badge.count(
      count: count,
      isLabelVisible: count > 0,
      child: Icon(icon),
    );
  }
}
