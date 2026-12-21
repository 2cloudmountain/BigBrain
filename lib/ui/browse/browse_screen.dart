import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../data/repositories/card_repository.dart';
import '../../data/repositories/course_repository.dart';
import '../../data/repositories/subject_repository.dart';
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
  }

  @override
  void dispose() {
    _pageController.dispose();
    _viewModel.dispose();
    super.dispose();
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
                child: FlashCard(key: ValueKey(card.id), card: card),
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
