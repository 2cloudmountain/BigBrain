import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../data/repositories/card_repository.dart';
import '../../data/repositories/course_repository.dart';
import '../../data/repositories/subject_repository.dart';
import '../../domain/models/card.dart' as model;
import '../../routing/router.dart';
import '../core/card_options_menu.dart';
import '../core/design/flat_icon_button.dart';
import '../core/design/header_layout.dart';
import '../core/design/header_note.dart';
import '../core/design/message_top_bar.dart';
import '../core/design/poster_message.dart';
import '../core/design/status_line.dart';
import '../core/flash_card.dart';
import '../core/snack_bars.dart';
import '../generation/create_cards.dart';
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
  /// Art of a single course: this screen does not know its subject.
  static const int _courseArtIndex = 2;

  late final BrowseViewModel _viewModel;
  final PageController _pageController = PageController();

  /// Keeps the current page and the side of its card when the layout changes
  /// (phone turned, window resized).
  final GlobalKey _pagesKey = GlobalKey();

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

  /// Opens the editor. The Stream then brings the new content of the card.
  Future<void> _editCard(model.Card card) async {
    final messenger = ScaffoldMessenger.of(context);
    final edited = await context.push<model.Card>(
      Routes.editCard(card.id, subjectId: widget.subjectId),
    );
    if (edited != null) showMessage(messenger, 'Fiche modifiée');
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
      builder: (context, _) => _buildScreen(),
    );
  }

  /// One of the 5 states: loading, error, deleted, empty, cards PageView.
  Widget _buildScreen() {
    final title = _viewModel.title ?? 'Fiches';
    final cards = _viewModel.cards;
    final shuffleIcon = _viewModel.isShuffled
        ? Icons.shuffle_on
        : Icons.shuffle;
    final shuffleTooltip = _viewModel.isShuffled
        ? "Remettre dans l'ordre"
        : 'Mélanger';
    final onShuffle = cards.isEmpty ? null : _toggleShuffle;

    if (!_viewModel.isLoading && (_viewModel.hasError || cards.isEmpty)) {
      final isProblem = _viewModel.hasError || _viewModel.isMissing;
      final courseId = widget.courseId;
      final courseTitle = _viewModel.title;
      return Scaffold(
        // Without a title, the course is not read yet, or was deleted.
        bottomNavigationBar:
            _viewModel.hasError || courseId == null || courseTitle == null
            ? null
            : CreateCardsBlock(courseId: courseId, title: courseTitle),
        body: PosterMessage(
          shrinksInLowWindow: true,
          message: _viewModel.hasError
              ? 'Impossible de lire les fiches.'
              : !_viewModel.isMissing
              ? "Aucune fiche pour l'instant."
              : courseId == null
              ? 'Ce dossier n’existe pas.'
              : 'Ce cours n’existe pas.',
          artIndices: isProblem ? const [0, 1] : const [2, 3],
          topTrailing: MessageTopBar(
            title: title,
            actions: [
              IconButton(
                onPressed: onShuffle,
                icon: Icon(shuffleIcon),
                tooltip: shuffleTooltip,
              ),
            ],
          ),
        ),
      );
    }

    final page = cards.isEmpty ? 0 : _currentPage.clamp(0, cards.length - 1);
    return HeaderLayout(
      title: title,
      artIndex: widget.subjectId ?? _courseArtIndex,
      actions: [
        if (cards.isNotEmpty) HeaderNote('${page + 1} / ${cards.length}'),
        FlatIconButton(
          onPressed: onShuffle,
          icon: shuffleIcon,
          tooltip: shuffleTooltip,
        ),
      ],
      child: _viewModel.isLoading
          ? const Center(child: StatusRing())
          : _buildPages(cards),
    );
  }

  Widget _buildPages(List<model.Card> cards) {
    return PageView.builder(
      key: _pagesKey,
      controller: _pageController,
      itemCount: cards.length,
      onPageChanged: (index) => setState(() => _setPage(index)),
      itemBuilder: (context, index) {
        final card = cards[index];
        // Keyed by card id so each card keeps its own state while swiping and
        // resets cleanly when another card takes its slot.
        return FlashCard(
          key: ValueKey(card.id),
          card: card,
          menu: CardOptionsMenu(
            isSuspended: card.suspended,
            onEdit: () => _editCard(card),
            onToggleSuspended: () => _toggleSuspended(card),
            onDelete: () => _deleteCard(card),
          ),
        );
      },
    );
  }
}
