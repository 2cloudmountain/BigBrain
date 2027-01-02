import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../data/repositories/card_repository.dart';
import '../../data/repositories/settings_repository.dart';
import '../../domain/models/card.dart' as model;
import '../../domain/models/review_grade.dart';
import '../../domain/scheduling/scheduler.dart';
import '../../routing/router.dart';
import '../core/card_options_menu.dart';
import '../core/design/action_block.dart';
import '../core/design/app_colors.dart';
import '../core/design/app_sizes.dart';
import '../core/design/app_text.dart';
import '../core/design/flat_icon_button.dart';
import '../core/design/grade_blocks.dart';
import '../core/design/header_layout.dart';
import '../core/design/header_note.dart';
import '../core/design/message_top_bar.dart';
import '../core/design/poster_message.dart';
import '../core/design/status_line.dart';
import '../core/design/word_fit.dart';
import '../core/flash_card.dart';
import '../core/snack_bars.dart';
import '../core/tap_guard.dart';
import 'format_delay.dart';
import 'review_session_view_model.dart';
import 'review_texts.dart';

/// Full-screen spaced repetition review session (outside the bottom tab bar).
///
/// When [subjectId] is null, reviews due and new cards across all subjects.
/// When [subjectId] is given, restricts the session to that subject, and to
/// some of its courses when [courseIds] is given too.
class ReviewSessionScreen extends StatefulWidget {
  const ReviewSessionScreen({
    super.key,
    this.subjectId,
    this.courseIds,
    this.clock = DateTime.now,
  });

  /// Subject to review, or null for all subjects.
  final int? subjectId;

  /// Courses to review, or null for all of them.
  final List<int>? courseIds;

  /// Clock passed to [ReviewSessionViewModel] (defaults to [DateTime.now]).
  final DateTime Function() clock;

  static int _openCount = 0;

  /// True if a review is open, even under other screens (a question to the AI,
  /// then a course). It keeps its cards as they were: grading or deleting them
  /// elsewhere meanwhile would make its next grade wrong, or impossible.
  static bool get isOpen => _openCount > 0;

  @override
  State<ReviewSessionScreen> createState() => _ReviewSessionScreenState();
}

class _ReviewSessionScreenState extends State<ReviewSessionScreen> {
  static const String _title = 'Révision';

  /// Art of a review of all the subjects.
  static const int _allSubjectsArtIndex = 1;

  late final ReviewSessionViewModel _viewModel;
  late final AppLifecycleListener _lifecycleListener;

  /// Number of leech notices on screen: two for a moment, when one replaces
  /// another. Static and by messenger: a notice can outlive its session.
  static final _leechNotices = Expando<int>();

  static bool _hasLeechNotice(ScaffoldMessengerState messenger) =>
      (_leechNotices[messenger] ?? 0) > 0;

  @override
  void initState() {
    super.initState();
    ReviewSessionScreen._openCount++;
    _viewModel = ReviewSessionViewModel(
      context.read<CardRepository>(),
      context.read<Scheduler>(),
      context.read<SettingsRepository>(),
      subjectId: widget.subjectId,
      courseIds: widget.courseIds,
      clock: widget.clock,
    );
    _lifecycleListener = AppLifecycleListener(
      onResume: _viewModel.refreshIfDayChanged,
    );
    // The messenger cannot change while the screen is being built.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _removeOldLeechNotice();
    });
  }

  @override
  void dispose() {
    ReviewSessionScreen._openCount--;
    _lifecycleListener.dispose();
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
    final leech = await _viewModel.answer(grade);
    if (leech != null) return _showLeechNotice(messenger, leech);
    final error = _viewModel.saveError;
    if (error == null || !mounted) return;
    showMessage(messenger, error);
    _viewModel.clearSaveError();
  }

  /// Tells that the card just graded is always forgotten. It is no longer on
  /// screen, so its menu is not there to suspend it.
  Future<void> _showLeechNotice(
    ScaffoldMessengerState messenger,
    model.Card card,
  ) async {
    _leechNotices[messenger] = (_leechNotices[messenger] ?? 0) + 1;
    await showActionMessage(
      messenger,
      leechNoticeText(card.lapses),
      label: 'Suspendre',
      onPressed: () => _suspendLeech(messenger, card.id),
    );
    _leechNotices[messenger] = _leechNotices[messenger]! - 1;
  }

  /// The notice of a closed session would suspend a card that this one may
  /// have in its queue. Removed at once: its button works while it leaves.
  void _removeOldLeechNotice() {
    final messenger = ScaffoldMessenger.of(context);
    if (!_hasLeechNotice(messenger)) return;
    messenger
      ..clearSnackBars()
      ..removeCurrentSnackBar();
  }

  Future<void> _suspendLeech(
    ScaffoldMessengerState messenger,
    int cardId,
  ) async {
    final (:undo, :error) = await _viewModel.suspendAnsweredCard(cardId);
    if (error != null) return showMessage(messenger, error);
    if (undo == null) return; // Ignored: a save was already running.
    showUndoMessage(messenger, 'Fiche suspendue', onUndo: undo);
  }

  Future<void> _undoLastAnswer() async {
    final messenger = ScaffoldMessenger.of(context);
    // The notice may be about the grade being cancelled.
    if (_hasLeechNotice(messenger)) messenger.clearSnackBars();
    final error = await _viewModel.undoLastAnswer();
    if (error != null) showMessage(messenger, error);
  }

  Future<void> _editCard(int cardId) async {
    final messenger = ScaffoldMessenger.of(context);
    final edited = await context.push<model.Card>(
      Routes.editCard(cardId, subjectId: widget.subjectId),
    );
    if (edited == null) return;
    if (mounted) _viewModel.applyEdit(edited);
    showMessage(messenger, 'Fiche modifiée');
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
      builder: (context, _) => switch (_viewModel.state) {
        ReviewSessionState.loading => _buildSession(
          child: const Center(child: StatusRing()),
        ),
        ReviewSessionState.error => const Scaffold(
          body: PosterMessage(
            shrinksInLowWindow: true,
            message: 'Impossible de charger la session de révision.',
            topTrailing: MessageTopBar(title: _title),
          ),
        ),
        ReviewSessionState.empty => _buildEmpty(),
        ReviewSessionState.question ||
        ReviewSessionState.answer => _buildSession(
          actions: [
            HeaderNote(_remainingLabel(_viewModel.remaining)),
            FlatIconButton(
              onPressed: _onUndo,
              icon: Icons.undo,
              tooltip: _undoTooltip,
            ),
          ],
          bottomBar: _buildBottomBar(),
          child: _buildCardStep(),
        ),
        ReviewSessionState.finished => _buildFinished(context),
      },
    );
  }

  static const String _undoTooltip = 'Annuler la dernière note';

  VoidCallback? get _onUndo =>
      _viewModel.canUndoLastAnswer ? _undoLastAnswer : null;

  Widget _buildSession({
    List<Widget> actions = const [],
    Widget? bottomBar,
    required Widget child,
  }) {
    return HeaderLayout(
      title: _title,
      artIndex: widget.subjectId ?? _allSubjectsArtIndex,
      isReduced: true,
      actions: actions,
      bottomBar: bottomBar,
      child: child,
    );
  }

  Widget _buildEmpty() {
    final isLimitReached = _viewModel.isNewCardLimitReached;
    return Scaffold(
      body: PosterMessage(
        shrinksInLowWindow: true,
        message: isLimitReached
            ? newCardLimitReachedText
            : "Rien à réviser pour l'instant.",
        artIndices: const [2, 3],
        topTrailing: const MessageTopBar(title: _title),
        child: isLimitReached
            ? Text(
                newCardLimitHintText,
                style: AppText.body.copyWith(color: AppColors.of(context).ink),
              )
            : null,
      ),
      bottomNavigationBar: _bottomAction(
        label: 'Retour',
        icon: Icons.arrow_back,
        onPressed: _close,
      ),
    );
  }

  Widget _buildCardStep() {
    final card = _viewModel.currentCard!;

    // Key includes totalAnswers so a fresh FlashCard is created after
    // each answer (even if the same card comes back immediately after
    // "again"), while keeping the same instance on question -> answer
    // so AnimatedSwitcher animates the flip.
    // The second tap of a double tap would hide the answer just shown.
    // restartOn and not a key: a new key would stop the flip animation.
    return TapGuard(
      restartOn: _viewModel.state,
      child: FlashCard(
        key: ValueKey('${card.id}-${_viewModel.totalAnswers}'),
        card: card,
        showBack: _viewModel.isBackVisible,
        onTap: _viewModel.isSaving ? null : _viewModel.flipCard,
        menu: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Before, asking about the card would show its answer.
            if (_viewModel.state == ReviewSessionState.answer) ...[
              IconButton(
                // push: the session stays below, as it is.
                onPressed: _viewModel.isSaving
                    ? null
                    : () => context.push(Routes.newConversationAbout(card.id)),
                icon: const Icon(Icons.chat_bubble_outline),
                tooltip: 'Poser une question',
              ),
              const SizedBox(width: AppSizes.spaceS),
            ],
            CardOptionsMenu(
              isSuspended: card.suspended,
              enabled: !_viewModel.isSaving,
              onEdit: () => _editCard(card.id),
              onToggleSuspended: _suspendCard,
              onDelete: _deleteCard,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBottomBar() {
    final isAnswer = _viewModel.state == ReviewSessionState.answer;
    // "Afficher la réponse" and the grades take each other's place: a
    // double tap would grade a card before its answer has been read.
    return TapGuard(
      key: ValueKey(
        '${_viewModel.currentCard?.id}-${_viewModel.totalAnswers}-$isAnswer',
      ),
      child: isAnswer
          ? _buildGradeButtons()
          : _bottomAction(
              label: 'Afficher la réponse',
              icon: Icons.visibility_outlined,
              onPressed: _viewModel.isSaving ? null : _viewModel.showAnswer,
            ),
    );
  }

  /// The main action, as high as the grades which take its place, so that the
  /// text of the card does not move.
  Widget _bottomAction({
    required String label,
    required IconData icon,
    required VoidCallback? onPressed,
  }) {
    return SafeArea(
      top: false,
      bottom: false, // The block itself goes down behind the system bar.
      child: Builder(
        builder: (context) => ConstrainedBox(
          constraints: BoxConstraints(
            minHeight:
                AppSizes.gradeMinHeight + MediaQuery.paddingOf(context).bottom,
          ),
          child: PrimaryActionBlock(
            label: label,
            trailing: Icon(icon),
            isBottomOfScreen: true,
            onPressed: onPressed,
          ),
        ),
      ),
    );
  }

  Widget _buildGradeButtons() {
    final colors = AppColors.of(context);
    return SafeArea(
      top: false,
      bottom: false, // The blocks themselves go down behind the system bar.
      child: GradeBlocks(
        blocks: [
          for (final grade in ReviewGrade.values)
            (
              label: _gradeLabel(grade),
              detail: formatDelay(_viewModel.previewDelay(grade)),
              background: _gradeColors(grade, colors).$1,
              foreground: _gradeColors(grade, colors).$2,
              onPressed: _viewModel.isSaving ? null : () => _answer(grade),
            ),
        ],
      ),
    );
  }

  Widget _buildFinished(BuildContext context) {
    final colors = AppColors.of(context);
    final distinctCards = _viewModel.distinctCardsReviewed;
    final totalAnswers = _viewModel.totalAnswers;
    final isWide = MediaQuery.sizeOf(context).width >= AppSizes.wideBreakpoint;

    return Scaffold(
      body: PosterMessage(
        shrinksInLowWindow: true,
        message: 'Session terminée',
        artIndices: const [2, 3],
        style: isWide ? AppText.posterWide : AppText.verdict,
        topTrailing: MessageTopBar(
          title: _title,
          actions: [
            // Also on the summary screen, for the last card.
            IconButton(
              onPressed: _onUndo,
              icon: const Icon(Icons.undo),
              tooltip: _undoTooltip,
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              distinctCards == 1
                  ? '1 fiche révisée'
                  : '$distinctCards fiches révisées',
              style: AppText.heading.copyWith(color: colors.ink),
            ),
            const SizedBox(height: AppSizes.spaceXs),
            Text(
              totalAnswers == 1 ? '1 réponse' : '$totalAnswers réponses',
              style: AppText.small.copyWith(color: colors.inkSoft),
            ),
            const SizedBox(height: AppSizes.spaceL),
            _GradeCounts(
              counts: [
                for (final grade in ReviewGrade.values)
                  (_gradeLabel(grade), _viewModel.gradeCounts[grade] ?? 0),
              ],
            ),
          ],
        ),
      ),
      // It takes the place of the grades: a double tap on the last one would
      // close the summary, and that grade could no longer be cancelled.
      bottomNavigationBar: TapGuard(
        child: _bottomAction(
          label: 'Terminer',
          icon: Icons.check,
          onPressed: _close,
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

  /// (background, text) of each grade (DESIGN.md section 2).
  static (Color, Color) _gradeColors(ReviewGrade grade, AppColors colors) {
    return switch (grade) {
      ReviewGrade.again => (AppColors.coral, AppColors.onFlat),
      ReviewGrade.hard => (AppColors.apricot, AppColors.onFlat),
      ReviewGrade.good => (AppColors.blue, AppColors.onFlat),
      ReviewGrade.easy => (colors.action, colors.onAction),
    };
  }
}

/// Lines of the summary, two per row so that all of them are visible on a
/// phone, or one per row when a label does not fit (large text).
class _GradeCounts extends StatelessWidget {
  const _GradeCounts({required this.counts});

  final List<(String, int)> counts;

  @override
  Widget build(BuildContext context) {
    final textScaler = MediaQuery.textScalerOf(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final columnWidth = (constraints.maxWidth - AppSizes.spaceXl) / 2;
        final fits = counts.every(
          (entry) =>
              singleLineWidth(entry.$1, AppText.strong, textScaler) +
                  AppSizes.spaceM +
                  singleLineWidth('${entry.$2}', AppText.bar, textScaler) <
              columnWidth,
        );
        final columns = fits ? 2 : 1;
        return Column(
          children: [
            for (var i = 0; i < counts.length; i += columns)
              Row(
                children: [
                  Expanded(child: _GradeCountRow(counts[i])),
                  if (fits) ...[
                    const SizedBox(width: AppSizes.spaceXl),
                    Expanded(child: _GradeCountRow(counts[i + 1])),
                  ],
                ],
              ),
          ],
        );
      },
    );
  }
}

/// Line of the summary: a grade and how many times it was given.
class _GradeCountRow extends StatelessWidget {
  const _GradeCountRow(this.entry);

  final (String, int) entry;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final (label, count) = entry;
    return Container(
      constraints: const BoxConstraints(minHeight: AppSizes.rowMinHeight),
      decoration: BoxDecoration(
        border: Border(
          top: BorderSide(color: colors.line, width: AppSizes.hairline),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: AppText.strong.copyWith(color: colors.ink),
            ),
          ),
          const SizedBox(width: AppSizes.spaceM),
          Text('$count', style: AppText.bar.copyWith(color: colors.ink)),
        ],
      ),
    );
  }
}
