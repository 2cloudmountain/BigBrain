import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../data/repositories/card_repository.dart';
import '../../domain/models/review_grade.dart';
import '../../domain/scheduling/review_day.dart';
import '../../domain/scheduling/scheduler.dart';
import '../../routing/router.dart';
import '../core/card_options_menu.dart';
import '../core/flash_card.dart';
import '../core/snack_bars.dart';
import '../core/tap_guard.dart';
import 'review_session_view_model.dart';

/// Full-screen spaced repetition review session (outside the bottom tab bar).
///
/// When [subjectId] is null, reviews due and new cards across all subjects.
/// When [subjectId] is given, restricts the session to that subject.
class ReviewSessionScreen extends StatefulWidget {
  const ReviewSessionScreen({
    super.key,
    this.subjectId,
    this.clock = DateTime.now,
    this.newCardsPerDay = defaultNewCardsPerDay,
  });

  /// Subject to review, or null for all subjects.
  final int? subjectId;

  /// Clock passed to [ReviewSessionViewModel] (defaults to [DateTime.now]).
  final DateTime Function() clock;

  /// Daily cap on newly introduced cards (defaults to 20).
  final int newCardsPerDay;

  @override
  State<ReviewSessionScreen> createState() => _ReviewSessionScreenState();
}

class _ReviewSessionScreenState extends State<ReviewSessionScreen> {
  late final ReviewSessionViewModel _viewModel;

  @override
  void initState() {
    super.initState();
    _viewModel = ReviewSessionViewModel(
      context.read<CardRepository>(),
      context.read<Scheduler>(),
      subjectId: widget.subjectId,
      clock: widget.clock,
      newCardsPerDay: widget.newCardsPerDay,
    );
  }

  @override
  void dispose() {
    _viewModel.dispose();
    super.dispose();
  }

  void _close() {
    if (context.canPop()) {
      context.pop();
    } else {
      context.go(Routes.cards);
    }
  }

  // The messenger is taken before each await, so that the message and its
  // "Annuler" button still work if the user closes the screen in between.

  Future<void> _answer(ReviewGrade grade) async {
    final messenger = ScaffoldMessenger.of(context);
    await _viewModel.answer(grade);
    final error = _viewModel.saveError;
    if (error == null || !mounted) return;
    showMessage(messenger, error);
    _viewModel.clearSaveError();
  }

  Future<void> _undoLastAnswer() async {
    final messenger = ScaffoldMessenger.of(context);
    final error = await _viewModel.undoLastAnswer();
    if (error != null) showMessage(messenger, error);
  }

  Future<void> _suspendCard() async {
    final messenger = ScaffoldMessenger.of(context);
    final (:card, :error) = await _viewModel.suspendCurrentCard();
    if (error != null) return showMessage(messenger, error);
    if (card == null) return; // Ignored: a save was already running.
    showUndoMessage(
      messenger,
      'Fiche suspendue',
      onUndo: () => _viewModel.undoSuspend(card),
    );
  }

  Future<void> _deleteCard() async {
    final confirmed = await confirmDeleteCard(context);
    if (!confirmed || !mounted) return;

    final messenger = ScaffoldMessenger.of(context);
    final (:deleted, :card, :error) = await _viewModel.deleteCurrentCard();
    if (error != null) return showMessage(messenger, error);
    if (deleted == null || card == null) return;
    showUndoMessage(
      messenger,
      'Fiche supprimée',
      onUndo: () => _viewModel.undoDelete(deleted, card),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) {
        final showRemaining =
            _viewModel.state == ReviewSessionState.question ||
            _viewModel.state == ReviewSessionState.answer;
        return Scaffold(
          appBar: AppBar(
            title: const Text('Révision'),
            actions: [
              // Also on the summary screen, for the last card.
              if (showRemaining ||
                  _viewModel.state == ReviewSessionState.finished)
                IconButton(
                  onPressed: _viewModel.canUndoLastAnswer
                      ? _undoLastAnswer
                      : null,
                  icon: const Icon(Icons.undo),
                  tooltip: 'Annuler la dernière note',
                ),
              if (showRemaining)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Center(
                    // The bar has little room: the text is enlarged less, as
                    // Flutter already does for the title.
                    child: MediaQuery.withClampedTextScaling(
                      maxScaleFactor: 1.3,
                      child: Text(
                        _remainingLabel(_viewModel.remaining),
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          // In landscape, keeps the content away from the navigation bar and
          // the camera, which are on the sides.
          body: SafeArea(top: false, bottom: false, child: _buildBody(context)),
          // Putting the bottom buttons in bottomNavigationBar makes Flutter
          // display SnackBars above them instead of covering the answer buttons.
          bottomNavigationBar: showRemaining ? _buildBottomBar(context) : null,
        );
      },
    );
  }

  Widget _buildBody(BuildContext context) {
    return switch (_viewModel.state) {
      ReviewSessionState.loading => const Center(
        child: CircularProgressIndicator(),
      ),
      ReviewSessionState.error => const Center(
        child: Text('Impossible de charger la session de révision.'),
      ),
      ReviewSessionState.empty => _buildEmpty(context),
      ReviewSessionState.question ||
      ReviewSessionState.answer => _buildCardStep(context),
      ReviewSessionState.finished => _buildFinished(context),
    };
  }

  Widget _buildEmpty(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.check_circle_outline, size: 56, color: colors.primary),
            const SizedBox(height: 16),
            Text(
              "Rien à réviser pour l'instant.",
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 24),
            FilledButton(onPressed: _close, child: const Text('Retour')),
          ],
        ),
      ),
    );
  }

  Widget _buildCardStep(BuildContext context) {
    final card = _viewModel.currentCard!;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      // Key includes totalAnswers so a fresh FlashCard is created after
      // each answer (even if the same card comes back immediately after
      // "again"), while keeping the same instance on question -> answer
      // so AnimatedSwitcher animates the flip.
      // The second tap of a double tap would hide the answer just shown.
      // restartOn and not a key: a new key would stop the flip animation.
      child: TapGuard(
        restartOn: _viewModel.state,
        child: FlashCard(
          key: ValueKey('${card.id}-${_viewModel.totalAnswers}'),
          card: card,
          showBack: _viewModel.isBackVisible,
          onTap: _viewModel.isSaving ? null : _viewModel.flipCard,
          menu: CardOptionsMenu(
            isSuspended: card.suspended,
            enabled: !_viewModel.isSaving,
            onToggleSuspended: _suspendCard,
            onDelete: _deleteCard,
          ),
        ),
      ),
    );
  }

  Widget _buildBottomBar(BuildContext context) {
    final isAnswer = _viewModel.state == ReviewSessionState.answer;
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        // "Afficher la réponse" and the grades take each other's place: a
        // double tap would grade a card before its answer has been read.
        child: TapGuard(
          key: ValueKey(
            '${_viewModel.currentCard?.id}-${_viewModel.totalAnswers}-$isAnswer',
          ),
          child: isAnswer
              ? _buildGradeButtons(context)
              : SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: _viewModel.isSaving
                        ? null
                        : _viewModel.showAnswer,
                    child: const Text('Afficher la réponse'),
                  ),
                ),
        ),
      ),
    );
  }

  Widget _buildGradeButtons(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final grades = ReviewGrade.values;

    return Row(
      children: [
        for (var i = 0; i < grades.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          Expanded(
            child: _GradeButton(
              label: _gradeLabel(grades[i]),
              intervalLabel: '${_viewModel.previewIntervalDays(grades[i])} j',
              backgroundColor: _gradeColors(grades[i], colors).$1,
              foregroundColor: _gradeColors(grades[i], colors).$2,
              onPressed: _viewModel.isSaving ? null : () => _answer(grades[i]),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildFinished(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final distinctCards = _viewModel.distinctCardsReviewed;
    final totalAnswers = _viewModel.totalAnswers;
    final gradeCounts = _viewModel.gradeCounts;

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Icon(Icons.check_circle_outline, size: 56, color: colors.primary),
              const SizedBox(height: 16),
              Text(
                'Session terminée',
                textAlign: TextAlign.center,
                style: theme.textTheme.headlineSmall,
              ),
              const SizedBox(height: 12),
              Text(
                distinctCards == 1
                    ? '1 fiche révisée'
                    : '$distinctCards fiches révisées',
                textAlign: TextAlign.center,
                style: theme.textTheme.titleMedium,
              ),
              const SizedBox(height: 4),
              Text(
                totalAnswers == 1 ? '1 réponse' : '$totalAnswers réponses',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: colors.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 20),
              Card(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  child: Column(
                    children: [
                      for (final grade in ReviewGrade.values)
                        Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                _gradeLabel(grade),
                                style: theme.textTheme.bodyLarge,
                              ),
                              Text(
                                '${gradeCounts[grade] ?? 0}',
                                style: theme.textTheme.titleMedium,
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),
              FilledButton(onPressed: _close, child: const Text('Terminer')),
            ],
          ),
        ),
      ),
    );
  }

  static String _remainingLabel(int remaining) {
    return remaining == 1 ? '1 restante' : '$remaining restantes';
  }

  /// French button and summary labels for each [ReviewGrade].
  static String _gradeLabel(ReviewGrade grade) {
    return switch (grade) {
      ReviewGrade.again => 'À revoir',
      ReviewGrade.hard => 'Difficile',
      ReviewGrade.good => 'Bien',
      ReviewGrade.easy => 'Facile',
    };
  }

  /// Distinct (background, foreground) ColorScheme pairs for each grade,
  /// readable in both light and dark themes.
  static (Color, Color) _gradeColors(ReviewGrade grade, ColorScheme colors) {
    return switch (grade) {
      ReviewGrade.again => (colors.errorContainer, colors.onErrorContainer),
      ReviewGrade.hard => (colors.surfaceContainerHighest, colors.onSurface),
      ReviewGrade.good => (colors.primaryContainer, colors.onPrimaryContainer),
      ReviewGrade.easy => (
        colors.tertiaryContainer,
        colors.onTertiaryContainer,
      ),
    };
  }
}

/// One of the four answer buttons showing the grade label on line 1 and the
/// next interval preview (e.g. "6 j") on line 2.
class _GradeButton extends StatelessWidget {
  const _GradeButton({
    required this.label,
    required this.intervalLabel,
    required this.backgroundColor,
    required this.foregroundColor,
    required this.onPressed,
  });

  final String label;
  final String intervalLabel;
  final Color backgroundColor;
  final Color foregroundColor;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return FilledButton(
      onPressed: onPressed,
      style: FilledButton.styleFrom(
        backgroundColor: backgroundColor,
        foregroundColor: foregroundColor,
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(label, maxLines: 1, style: textTheme.labelLarge),
          ),
          const SizedBox(height: 2),
          Text(intervalLabel, maxLines: 1, style: textTheme.labelSmall),
        ],
      ),
    );
  }
}
