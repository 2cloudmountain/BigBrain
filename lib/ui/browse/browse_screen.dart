import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../data/repositories/card_repository.dart';
import '../../data/repositories/course_repository.dart';
import '../../data/repositories/subject_repository.dart';
import '../../domain/models/card.dart' as model;
import '../core/card_options_menu.dart';
import '../core/flash_card.dart';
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

  /// Keeps [_currentPage] and [_pageController] in bounds when the list shrinks
  /// (for instance when the user deletes the last page or the only card).
  void _syncCurrentPage() {
    final count = _viewModel.cards.length;
    if (count == 0) {
      _currentPage = 0;
      return;
    }
    if (_currentPage >= count) {
      final target = count - 1;
      _currentPage = target;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted ||
            !_pageController.hasClients ||
            _viewModel.cards.isEmpty) {
          return;
        }
        final clamped = _currentPage.clamp(0, _viewModel.cards.length - 1);
        if (_pageController.page?.round() != clamped) {
          _pageController.jumpToPage(clamped);
        }
      });
    }
  }

  Future<void> _toggleSuspended(model.Card card) async {
    final messenger = ScaffoldMessenger.of(context);
    final error = await _viewModel.setSuspended(card, !card.suspended);
    if (error != null && messenger.mounted) {
      messenger
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(error)));
    }
  }

  Future<void> _deleteCard(model.Card card) async {
    final confirmed = await confirmDeleteCard(context);
    if (!confirmed || !mounted) return;

    // Capture ScaffoldMessenger before awaiting so Undo still works even if
    // the user leaves BrowseScreen before tapping "Annuler".
    final messenger = ScaffoldMessenger.of(context);
    final result = await _viewModel.deleteCard(card);
    if (result.error != null) {
      if (messenger.mounted) {
        messenger
          ..hideCurrentSnackBar()
          ..showSnackBar(SnackBar(content: Text(result.error!)));
      }
      return;
    }

    final deleted = result.deleted;
    if (deleted == null || !messenger.mounted) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: const Text('Fiche supprimée'),
          // Recent Flutter keeps SnackBars with an action on screen forever
          // unless persist is set to false.
          persist: false,
          action: SnackBarAction(
            label: 'Annuler',
            onPressed: () async {
              final error = await _viewModel.restoreCard(deleted);
              if (error != null && messenger.mounted) {
                messenger
                  ..hideCurrentSnackBar()
                  ..showSnackBar(SnackBar(content: Text(error)));
              }
            },
          ),
        ),
      );
  }

  void _toggleShuffle() {
    _viewModel.toggleShuffle();
    // Return to the first card whenever the order changes.
    if (_pageController.hasClients) {
      _pageController.jumpToPage(0);
    }
    setState(() {
      _currentPage = 0;
    });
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
        body: _buildBody(),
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
            onPageChanged: (index) => setState(() => _currentPage = index),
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
