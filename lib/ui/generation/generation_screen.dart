import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../data/repositories/course_repository.dart';
import '../../data/repositories/generation_repository.dart';
import '../../domain/models/ai_exception.dart';
import '../../domain/models/course.dart';
import '../../domain/models/generation.dart';
import '../../domain/use_cases/course_generator.dart';
import '../../routing/close_all_and_go.dart';
import '../../routing/router.dart';
import '../core/ai_error_message.dart';
import '../core/design/action_block.dart';
import '../core/design/app_colors.dart';
import '../core/design/app_sizes.dart';
import '../core/design/app_text.dart';
import '../core/design/art_panel.dart';
import '../core/design/colored_header.dart';
import '../core/design/flat_icon_button.dart';
import '../core/design/poster_message.dart';
import '../core/design/status_line.dart';
import '../core/design/step_line.dart';
import '../core/leave_guard.dart';
import '../core/snack_bars.dart';
import 'generation_step_label.dart';
import 'generation_view_model.dart';
import 'no_content_message.dart';
import 'usage_text.dart';

/// Progress of the writing of a course or of a correction, then its title.
///
/// Follows template C ("Formulaire ou tâche") in DESIGN.md:
/// - While loading, no colored header is drawn because the subject id is not
///   known yet (prevents color flashing).
/// - Missing or unreadable generation: template F ([PosterMessage]) with a back
///   button.
/// - Compact (< 1000 dp): colored header for the generation's subject, reading
///   area on [AppColors.paper] with steps ([StepLine]) and details ordered
///   from most useful to least useful, and primary action block anchored at
///   the bottom when an action is available ("Réessayer" or "Ouvrir le cours").
/// - Wide (>= 1000 dp): 380 dp colored left column with art panel and large
///   title, steps/details and bottom primary action block on the right.
class GenerationScreen extends StatefulWidget {
  const GenerationScreen({super.key, required this.generationId});

  final int generationId;

  @override
  State<GenerationScreen> createState() => _GenerationScreenState();
}

class _GenerationScreenState extends State<GenerationScreen> {
  static const List<int> _errorFriezeIndices = [0, 1];

  late final GenerationViewModel _viewModel;
  final TextEditingController _titleController = TextEditingController();
  int? _initializedCourseId;
  String? _titleError;

  /// Kept for [dispose], which can no longer look for it.
  late ScaffoldMessengerState _messenger;
  bool _hasLeft = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _messenger = ScaffoldMessenger.of(context);
  }

  @override
  void initState() {
    super.initState();
    _viewModel = GenerationViewModel(
      widget.generationId,
      context.read<GenerationRepository>(),
      context.read<CourseRepository>(),
      context.read<CourseGenerator>(),
    );
  }

  @override
  void dispose() {
    _saveTitleOnLeaving();
    _titleController.dispose();
    _viewModel.dispose();
    super.dispose();
  }

  /// Saves a title changed but not confirmed, unless it is empty: the one of the
  /// AI then stays. Called by "back" and by [dispose], because the router can
  /// also replace the screen without "back".
  Future<void> _saveTitleOnLeaving() async {
    if (_hasLeft) return;
    _hasLeft = true;
    // No course yet, or deleted in the meantime.
    if (_viewModel.course == null || _viewModel.generation == null) return;
    final title = _titleController.text;
    if (title.trim().isEmpty) return;
    final messenger = _messenger;
    final error = await _viewModel.saveTitle(title);
    if (error != null) showMessage(messenger, error);
  }

  /// "cours" or "corrigé": both have the same gender, so the sentences around
  /// it do not change.
  String get _product =>
      _viewModel.generation?.isCorrection ?? false ? 'corrigé' : 'cours';

  Future<void> _retry() async {
    final messenger = ScaffoldMessenger.of(context);
    final error = await _viewModel.retry();
    if (error != null) showMessage(messenger, error);
  }

  Future<void> _giveUp() async {
    final messenger = ScaffoldMessenger.of(context);
    final cardsOnly = _viewModel.generation?.isCardsOnly ?? false;
    final keepsCourse = _viewModel.generation?.isForExistingCourse ?? false;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: Text(
          cardsOnly ? 'Abandonner ces fiches ?' : 'Abandonner ce $_product ?',
        ),
        content: Text(
          keepsCourse
              ? 'Le cours est gardé. Un appel déjà envoyé à l’IA est quand même '
                    'payé.'
              : 'Les pages envoyées et le travail déjà fait par l’IA seront '
                    'perdus.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Abandonner'),
          ),
        ],
      ),
    );
    // The course may have been finished while the dialog was open.
    if (confirmed != true || _viewModel.generation?.courseId != null) return;
    final error = await _viewModel.giveUp();
    if (error != null) {
      showMessage(messenger, error);
    } else if (mounted) {
      if (LeaveGuard.isWorkOpen && context.canPop()) {
        // Opened by a notification above pages not sent or a card being
        // edited: back to that work.
        context.pop();
      } else {
        GoRouter.of(context).closeAllAndGo(Routes.courses);
      }
    }
  }

  /// Saves the title being edited. False if the screen must stay open.
  Future<bool> _saveTitle() async {
    final error = await _viewModel.saveTitle(_titleController.text);
    if (!mounted) return false;
    if (error != null) setState(() => _titleError = error);
    return error == null;
  }

  Future<void> _openCourse() async {
    final course = _viewModel.course;
    if (course == null) return;
    if (!await _saveTitle() || !mounted) return;
    // All the screens are closed. One of them may hold work not saved, if a
    // notification opened this one above it.
    if (!await LeaveGuard.confirmLeavingAll() || !mounted) return;
    // "back" then returns to the courses of the subject.
    GoRouter.of(context)
        .closeAllAndGo(Routes.courseReader(course.subjectId, course.id));
  }

  Future<void> _openCards() async {
    final course = _viewModel.course;
    if (course == null) return;
    // The title of an existing course is not shown here.
    final isNew = !(_viewModel.generation?.isForExistingCourse ?? true);
    if (isNew && !await _saveTitle() || !mounted) return;
    // As in _openCourse.
    if (!await LeaveGuard.confirmLeavingAll() || !mounted) return;
    GoRouter.of(context)
        .closeAllAndGo(Routes.courseCards(course.subjectId, course.id));
  }

  void _syncTitleController(Course? course) {
    if (course != null && _initializedCourseId != course.id) {
      _initializedCourseId = course.id;
      _titleController.text = course.title;
      _titleError = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);

    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) {
        final generation = _viewModel.generation;
        final course = _viewModel.course;
        _syncTitleController(course);

        return PopScope(
          onPopInvokedWithResult: (didPop, _) {
            if (didPop) _saveTitleOnLeaving();
          },
          child: Scaffold(
            backgroundColor: colors.paper,
            body: LayoutBuilder(
              builder: (context, constraints) {
                if (_viewModel.isLoading) {
                  return _buildPendingShell(
                    context,
                    body: const Center(child: StatusRing()),
                  );
                }
                if (_viewModel.hasError || generation == null) {
                  return _buildPendingShell(
                    context,
                    body: PosterMessage(
                      message: _viewModel.hasError
                          ? 'Impossible de lire ce $_product.'
                          : 'Cet envoi n’existe plus.',
                      artIndices: _errorFriezeIndices,
                      includeTopInset: false,
                    ),
                  );
                }

                final isWide = constraints.maxWidth >= AppSizes.wideBreakpoint;
                final bottomAction = _buildBottomAction(generation, course);

                if (isWide) {
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _buildHeader(generation, isWideColumn: true),
                      Expanded(
                        child: Column(
                          children: [
                            Expanded(
                              child: SafeArea(
                                left: false,
                                bottom: bottomAction == null,
                                child: _buildScrollContent(
                                  context,
                                  generation,
                                  course: course,
                                  includeHeader: false,
                                  hasBottomAction: bottomAction != null,
                                ),
                              ),
                            ),
                            ?bottomAction,
                          ],
                        ),
                      ),
                    ],
                  );
                }

                return Column(
                  children: [
                    Expanded(
                      child: _buildScrollContent(
                        context,
                        generation,
                        course: course,
                        includeHeader: true,
                        hasBottomAction: bottomAction != null,
                      ),
                    ),
                    ?bottomAction,
                  ],
                );
              },
            ),
          ),
        );
      },
    );
  }

  Widget _buildPendingShell(BuildContext context, {required Widget body}) {
    final canPop = ModalRoute.of(context)?.impliesAppBarDismissal ?? false;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (canPop)
          SafeArea(
            bottom: false,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: AppSizes.headerTopBarHeight,
              ),
              child: const Align(
                alignment: Alignment.centerLeft,
                child: BackButton(),
              ),
            ),
          ),
        Expanded(child: body),
      ],
    );
  }

  Widget _buildHeader(Generation generation, {required bool isWideColumn}) {
    return ColoredHeader(
      title: generation.isCardsOnly
          ? 'Création des fiches'
          : 'Préparation du $_product',
      flatColor: ArtPanel.flatColorFor(generation.subjectId),
      artIndex: generation.subjectId,
      isWideColumn: isWideColumn,
      actions: [
        if (generation.courseId == null) _buildGiveUpButton(generation),
      ],
    );
  }

  Widget _buildGiveUpButton(Generation generation) {
    return FlatIconButton(
      onPressed: _giveUp,
      icon: Icons.delete_outline,
      tooltip: generation.isCardsOnly
          ? 'Abandonner ces fiches'
          : 'Abandonner ce $_product',
    );
  }

  Widget? _buildBottomAction(Generation generation, Course? course) {
    if (generation.error != null) {
      return PrimaryActionBlock(
        label: _viewModel.hasNoContent ? 'Continuer quand même' : 'Réessayer',
        trailing: Icon(
          _viewModel.hasNoContent ? Icons.chevron_right : Icons.refresh,
        ),
        isBottomOfScreen: true,
        onPressed: _retry,
      );
    }
    if (course != null && generation.isCardsOnly) {
      return PrimaryActionBlock(
        label: 'Voir les fiches',
        trailing: const Icon(Icons.style_outlined),
        isBottomOfScreen: true,
        onPressed: _openCards,
      );
    }
    if (course != null) {
      return PrimaryActionBlock(
        label: 'Ouvrir le $_product',
        trailing: const Icon(Icons.menu_book_outlined),
        isBottomOfScreen: true,
        onPressed: _openCourse,
      );
    }
    return null;
  }

  Widget _buildScrollContent(
    BuildContext context,
    Generation generation, {
    required Course? course,
    required bool includeHeader,
    required bool hasBottomAction,
  }) {
    final colors = AppColors.of(context);
    final error = generation.error;
    final total = _viewModel.totalUsage;
    final bottomPadding =
        AppSizes.spaceXl +
        (hasBottomAction ? 0.0 : MediaQuery.paddingOf(context).bottom);

    final stepsSection = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final step in _viewModel.steps) _buildStep(step),
        if (total != null)
          DecoratedBox(
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(
                  color: colors.line,
                  width: AppSizes.hairline,
                ),
              ),
            ),
            child: _buildReadingBlock(
              verticalPadding: AppSizes.spaceM,
              child: Text(
                'Total : ${durationText(total.duration)}, '
                '${costText(total.cost)} (${generation.inputTokens} tokens lus, '
                '${generation.outputTokens} écrits)',
                style: AppText.small.copyWith(color: colors.inkSoft),
              ),
            ),
          ),
      ],
    );

    return SingleChildScrollView(
      padding: EdgeInsets.only(bottom: bottomPadding),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (includeHeader) _buildHeader(generation, isWideColumn: false),
          SafeArea(
            top: false,
            bottom: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (error != null) ...[
                  DecoratedBox(
                    decoration: BoxDecoration(
                      border: Border(
                        bottom: BorderSide(
                          color: colors.line,
                          width: AppSizes.hairline,
                        ),
                      ),
                    ),
                    child: _buildReadingBlock(
                      verticalPadding: AppSizes.spaceL,
                      child: Text(
                        _viewModel.hasNoContent
                            ? noContentMessage(generation)
                            : aiErrorMessage(
                                error,
                                // Made from pages, it can be too long like a
                                // course: fewer pages are then needed.
                                cardsOnly:
                                    generation.isForExistingCourse ||
                                    generation.isCardsOnly &&
                                        error.kind == AiErrorKind.notSaved,
                                isCorrection: generation.isCorrection,
                              ),
                        style: AppText.body.copyWith(color: colors.error),
                      ),
                    ),
                  ),
                  stepsSection,
                ] else if (course != null) ...[
                  DecoratedBox(
                    decoration: BoxDecoration(
                      border: Border(
                        bottom: BorderSide(
                          color: colors.line,
                          width: AppSizes.hairline,
                        ),
                      ),
                    ),
                    child: _buildReadingBlock(
                      verticalPadding: AppSizes.spaceL,
                      child: generation.isForExistingCourse
                          ? Text(
                              _summary(),
                              style: AppText.body.copyWith(color: colors.ink),
                            )
                          : _buildFinishedSection(context, generation),
                    ),
                  ),
                  stepsSection,
                ] else ...[
                  stepsSection,
                  _buildReadingBlock(
                    verticalPadding: AppSizes.spaceL,
                    child: Text(
                      'Cela prend quelques minutes. Vous pouvez quitter l’app '
                      'ou verrouiller le téléphone. Si l’app est fermée, le '
                      'travail reprendra à la prochaine ouverture.',
                      style: AppText.body.copyWith(color: colors.inkSoft),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFinishedSection(BuildContext context, Generation generation) {
    final colors = AppColors.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(_summary(), style: AppText.body.copyWith(color: colors.ink)),
        const SizedBox(height: AppSizes.spaceL),
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: AppSizes.fieldMinHeight),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                generation.isCardsOnly
                    ? 'Titre des fiches'
                    : 'Titre du $_product',
                style: AppText.small.copyWith(
                  color: _titleError != null ? colors.error : colors.inkSoft,
                ),
              ),
              TextField(
                controller: _titleController,
                textCapitalization: TextCapitalization.sentences,
                style: AppText.heading.copyWith(color: colors.ink),
                decoration: InputDecoration(
                  errorText: _titleError,
                  errorMaxLines: 3,
                  constraints: const BoxConstraints(
                    minHeight: AppSizes.minTouchTarget,
                  ),
                  contentPadding: const EdgeInsets.only(
                    top: AppSizes.spaceXs,
                    bottom: AppSizes.spaceS,
                  ),
                ),
                onChanged: (_) {
                  if (_titleError != null) setState(() => _titleError = null);
                },
                onSubmitted: (_) =>
                    generation.isCardsOnly ? _openCards() : _openCourse(),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildReadingBlock({
    required double verticalPadding,
    required Widget child,
  }) {
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: AppSizes.pageMargin,
        vertical: verticalPadding,
      ),
      child: Align(
        alignment: Alignment.centerLeft,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: AppSizes.maxReadingWidth),
          child: child,
        ),
      ),
    );
  }

  Widget _buildStep(GenerationStep step) {
    final status = _viewModel.statusOf(step);
    final usage = _viewModel.usageOf(step);
    return StepLine(
      label: generationStepLabel(
        step,
        isCorrection: _viewModel.generation?.isCorrection ?? false,
      ),
      statusLabel: switch (status) {
        StepStatus.waiting => 'En attente',
        StepStatus.running => 'En cours',
        StepStatus.done => 'Fait',
        StepStatus.failed => 'Arrêté par une erreur',
      },
      state: switch (status) {
        StepStatus.waiting => StepLineState.waiting,
        StepStatus.running => StepLineState.running,
        StepStatus.done => StepLineState.done,
        StepStatus.failed => StepLineState.failed,
      },
      durationLabel: usage == null ? null : durationText(usage.duration),
      costLabel: usage == null ? null : costText(usage.cost),
    );
  }

  String _summary() {
    final cards = _viewModel.cardCount;
    final ignoredCards = _viewModel.ignoredCards;
    final ignoredFixes = _viewModel.ignoredFixes;
    return [
      if (!_viewModel.generation!.hasCards)
        'Pas de fiches, comme demandé. Vous pourrez en créer plus tard, '
            'depuis ce $_product.'
      // Only possible for a correction.
      else if (cards == 0)
        'Aucune fiche créée : l’IA n’a trouvé aucune question avec une '
            'méthode à retenir.'
      else
        cards == 1 ? '1 fiche créée.' : '$cards fiches créées.',
      if (ignoredCards > 0) 'Fiches inutilisables ignorées : $ignoredCards.',
      if (ignoredFixes > 0)
        'Corrections de l’IA non appliquées, faute de savoir où : '
            '$ignoredFixes.',
    ].join('\n');
  }
}
