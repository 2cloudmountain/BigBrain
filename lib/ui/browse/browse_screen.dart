import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../data/repositories/card_repository.dart';
import '../../data/repositories/course_repository.dart';
import '../../data/repositories/subject_repository.dart';
import '../../domain/models/card.dart' as model;
import '../core/card_options_menu.dart';
import '../core/flash_card.dart';
import '../core/snack_bars.dart';
import 'browse_view_model.dart';

/// Browse screen: lets the user swipe through the cards of a subject or a
/// course without changing their review state.
class BrowseScreen extends StatefulWidget {
  /// Opens Browse mode for all cards of [subjectId].
  const BrowseScreen.subject({super.key, required int this.subjectId})
    : courseId = null;

  /// Opens Browse mode for the cards of [courseId].
  const BrowseScreen.course({super.key, required int this.courseId})
    : subjectId = null;

  /// Id of the subject being browsed, or null when browsing a single course.
  final int? subjectId;

  /// Id of the course being browsed, or null when browsing a whole subject.
  final int? courseId;

  @override
  State<BrowseScreen> createState() => _BrowseScreenState();
}

class _BrowseScreenState extends State<BrowseScreen> {
  late final BrowseViewModel _viewModel;
  final PageController _pageController = PageController();
  int _currentPage = 0;

  /// Id of the card on screen, to find it again when the list changes.
  int? _currentCardId;

  @override
  void initState() {
    super.initState();
    final cards = context.read<CardRepository>();
    if (widget.subjectId != null) {
      _viewModel = BrowseViewModel.subject(
        widget.subjectId!,
        cards,
        context.read<SubjectRepository>(),
      );
    } else {
      _viewModel = BrowseViewModel.course(
        widget.courseId!,
        cards,
        context.read<CourseRepository>(),
      );
    }
    _viewModel.addListener(_syncCurrentPage);
  }

  @override
  void dispose() {
    _viewModel.removeListener(_syncCurrentPage);
    _pageController.dispose();
    _viewModel.dispose();
    super.dispose();
  }

  /// Stays on the same card when the list changes: a card restored before it
  /// moves it one page further. If the card itself is gone, stays on the same
  /// page number, or goes to the last page.
  void _syncCurrentPage() {
    final cards = _viewModel.cards;
    if (cards.isEmpty) {
      _setPage(0);
      return;
    }
    final index = cards.indexWhere((card) => card.id == _currentCardId);
    final target = index >= 0 ? index : _currentPage.clamp(0, cards.length - 1);
    final moved = target != _currentPage;
    _setPage(target);
    if (!moved) return;
    // After the next frame: the PageView does not know the new list yet.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_pageController.hasClients) return;
      if (_pageController.page?.round() != _currentPage) {
        _pageController.jumpToPage(_currentPage);
      }
    });
  }

  void _setPage(int page) {
    final cards = _viewModel.cards;
    _currentPage = page;
    _currentCardId = page < cards.length ? cards[page].id : null;
  }

  Future<void> _toggleSuspended(model.Card card) async {
    final messenger = ScaffoldMessenger.of(context);
    final error = await _viewModel.setSuspended(card, !card.suspended);
    if (error != null) showMessage(messenger, error);
  }

  Future<void> _deleteCard(model.Card card) async {
    final confirmed = await confirmDeleteCard(context);
    if (!confirmed || !mounted) return;

    // Taken before the await, so that "Annuler" still works if the user
    // leaves the screen before tapping it.
    final messenger = ScaffoldMessenger.of(context);
    final (:deleted, :error) = await _viewModel.deleteCard(card);
    if (error != null) return showMessage(messenger, error);
    if (deleted == null) return;
    showUndoMessage(
      messenger,
      'Fiche supprimée',
      onUndo: () => _viewModel.restoreCard(deleted),
    );
  }

  void _toggleShuffle() {
    _viewModel.toggleShuffle();
    // Return to the first card whenever the order changes.
    if (_pageController.hasClients) {
      _pageController.jumpToPage(0);
    }
    setState(() => _setPage(0));
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) => Scaffold(
        appBar: AppBar(
          title: Text(_viewModel.title ?? 'Fiches'),
          actions: [
            IconButton(
              onPressed: _viewModel.cards.isEmpty ? null : _toggleShuffle,
              icon: Icon(
                _viewModel.isShuffled ? Icons.shuffle_on : Icons.shuffle,
              ),
              tooltip: _viewModel.isShuffled
                  ? "Remettre dans l'ordre"
                  : 'Mélanger',
            ),
          ],
        ),
        // In landscape, keeps the cards away from the navigation bar and the
        // camera, which are on the sides.
        body: SafeArea(top: false, bottom: false, child: _buildBody()),
      ),
    );
  }

  /// One of the 4 states: loading, error, empty, cards PageView.
  Widget _buildBody() {
    if (_viewModel.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_viewModel.hasError) {
      return const Center(child: Text('Impossible de lire les fiches.'));
    }
    final cards = _viewModel.cards;
    if (cards.isEmpty) {
      return const Center(child: Text("Aucune fiche pour l'instant."));
    }
    final page = _currentPage.clamp(0, cards.length - 1);
    return Column(
      children: [
        Expanded(
          child: PageView.builder(
            controller: _pageController,
            itemCount: cards.length,
            onPageChanged: (index) => setState(() => _setPage(index)),
            itemBuilder: (context, index) {
              final card = cards[index];
              return Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                // Keyed by card id so each card keeps its own state while
                // swiping and resets cleanly when another card takes its slot.
                child: FlashCard(
                  key: ValueKey(card.id),
                  card: card,
                  menu: CardOptionsMenu(
                    isSuspended: card.suspended,
                    onToggleSuspended: () => _toggleSuspended(card),
                    onDelete: () => _deleteCard(card),
                  ),
                ),
              );
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
          child: Text(
            '${page + 1} / ${cards.length}',
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      ],
    );
  }
}
