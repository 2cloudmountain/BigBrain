import 'dart:math' as math;

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../data/repositories/subject_repository.dart';
import '../../domain/models/subject.dart';
import '../../routing/router.dart';
import '../core/design/action_block.dart';
import '../core/design/app_colors.dart';
import '../core/design/app_sizes.dart';
import '../core/design/app_text.dart';
import '../core/design/art_panel.dart';
import '../core/design/poster_message.dart';
import '../core/design/status_line.dart';
import '../core/design/subject_band.dart';
import '../core/design/tab_scroll_scaffold.dart';
import '../generation/unfinished_generations.dart';
import 'subject_name_dialog.dart';
import 'subject_options_menu.dart';
import 'subjects_view_model.dart';

/// Courses tab, first screen: the folders at the root.
///
/// Follows template A ("Onglet") in DESIGN.md:
/// - Phone / tablet (< 1000 dp): split giant word ("Dos|siers") on
///   [AppColors.page], unfinished generations, full-bleed subject bands, and
///   a full-width primary action block ("Nouveau cours") above navigation,
///   collapsing cleanly to a 64 dp bar via [TabScrollScaffold].
/// - Wide window (>= 1000 dp): giant word at 194 dp, vertical subject posters
///   of varying heights glued to the bottom edge (shortened smoothly when
///   vertical space is tight so names are never clipped), and a large
///   bottom-right primary action block.
class SubjectsScreen extends StatefulWidget {
  const SubjectsScreen({super.key});

  @override
  State<SubjectsScreen> createState() => _SubjectsScreenState();
}

class _SubjectsScreenState extends State<SubjectsScreen> {
  static const List<int> _tabArtIndices = [0, 1, 2];
  static const List<int> _errorFriezeIndices = [0, 1];

  late final SubjectsViewModel _viewModel;

  @override
  void initState() {
    super.initState();
    // context.read finds the SubjectRepository given by MultiProvider in
    // main.dart.
    _viewModel = SubjectsViewModel(context.read<SubjectRepository>());
  }

  @override
  void dispose() {
    _viewModel.dispose();
    super.dispose();
  }

  void _openNewCourse() => context.push(Routes.newCourse);

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);

    return Scaffold(
      backgroundColor: colors.page,
      resizeToAvoidBottomInset: false,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth >= AppSizes.wideBreakpoint;
          return ListenableBuilder(
            listenable: _viewModel,
            builder: (context, _) => isWide
                ? _buildWideLayout(context, constraints)
                : _buildCompactLayout(context),
          );
        },
      ),
    );
  }

  /// Phone and medium tablet layout (< 1000 dp).
  Widget _buildCompactLayout(BuildContext context) {
    if (_viewModel.isLoading) {
      return const Center(child: StatusRing());
    }

    final subjects = _viewModel.subjects;
    if (_viewModel.hasError || subjects.isEmpty) {
      return Column(
        children: [
          Expanded(
            child: _viewModel.hasError
                ? _buildErrorBody(showAddButton: true, isWide: false)
                : _buildCompactEmpty(context),
          ),
          PrimaryActionBlock(
            label: 'Nouveau cours',
            trailing: const Icon(Icons.add),
            onPressed: _openNewCourse,
          ),
        ],
      );
    }

    final bandColors = ArtPanel.bandColorsFor(subjects.map((s) => s.id));
    final isLongList = subjects.length >= AppSizes.bandCompactThreshold;

    return TabScrollScaffold(
      title: 'Dossiers',
      leftPart: 'Dos',
      rightPart: 'siers',
      artIndices: _tabArtIndices,
      topAction: _buildTopActions(),
      bottomActionLabel: 'Nouveau cours',
      bottomActionIcon: Icons.add,
      onBottomAction: _openNewCourse,
      collapsedActions: [
        _buildImportButton(),
        _buildAddSubjectButton(),
        const SizedBox(width: AppSizes.spaceS),
        CompactActionSquare(
          icon: Icons.add,
          tooltip: 'Nouveau cours',
          onPressed: _openNewCourse,
        ),
      ],
      slivers: [
        SliverToBoxAdapter(
          child: UnfinishedGenerations(subjects: _viewModel.allSubjects),
        ),
        SliverList.builder(
          itemCount: subjects.length,
          itemBuilder: (context, index) => _buildSubjectBand(
            subjects[index],
            flatColor: bandColors[index],
            compact: isLongList,
          ),
        ),
      ],
    );
  }

  Widget _buildCompactEmpty(BuildContext context) {
    final colors = AppColors.of(context);
    return ColoredBox(
      color: colors.paper,
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ColoredBox(
              color: colors.page,
              child: SafeArea(
                bottom: false,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                      height: AppSizes.minTouchTarget,
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: Padding(
                          padding: const EdgeInsets.only(
                            right: AppSizes.spaceS,
                          ),
                          child: _buildTopActions(),
                        ),
                      ),
                    ),
                    const GiantWord(
                      leftPart: 'Dos',
                      rightPart: 'siers',
                      artIndices: _tabArtIndices,
                      topPadding: AppSizes.spaceXs,
                    ),
                  ],
                ),
              ),
            ),
            _buildEmptyMessage(context),
          ],
        ),
      ),
    );
  }

  /// Wide window layout (>= 1000 dp).
  Widget _buildWideLayout(BuildContext context, BoxConstraints constraints) {
    if (_viewModel.isLoading) {
      return const Center(child: StatusRing());
    }

    if (_viewModel.hasError) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(child: _buildErrorBody(showAddButton: true, isWide: true)),
          Align(
            alignment: Alignment.bottomRight,
            child: WideActionBlock(
              label: 'Nouveau cours',
              icon: Icons.add,
              onPressed: _openNewCourse,
            ),
          ),
        ],
      );
    }

    final subjects = _viewModel.subjects;
    if (subjects.isEmpty) {
      final colors = AppColors.of(context);
      return ColoredBox(
        color: colors.paper,
        child: SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ColoredBox(color: colors.page, child: _buildWideHeader()),
                    _buildEmptyMessage(context),
                  ],
                ),
                Align(
                  alignment: Alignment.bottomRight,
                  child: WideActionBlock(
                    label: 'Nouveau cours',
                    icon: Icons.add,
                    onPressed: _openNewCourse,
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final bandColors = ArtPanel.bandColorsFor(subjects.map((s) => s.id));

    // When height is comfortable (>= 560 dp), fit the vertical posters into the
    // exact remaining height below GiantWord + UnfinishedGenerations so names
    // at the bottom are never clipped by the bottom of the window.
    final fitsHeight =
        constraints.maxHeight >= AppSizes.wideMinHeightForFixedLayout;

    // Scrolls only if the posters do not fit (low window, unfinished
    // generations, very large text).
    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(child: _buildWideHeader()),
        SliverToBoxAdapter(
          child: UnfinishedGenerations(subjects: _viewModel.allSubjects),
        ),
        SliverLayoutBuilder(
          builder: (context, sliver) {
            final remaining = math.max(
              0.0,
              sliver.viewportMainAxisExtent - sliver.precedingScrollExtent,
            );
            return SliverToBoxAdapter(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: remaining),
                child: Padding(
                  padding: EdgeInsets.only(
                    top: fitsHeight ? AppSizes.spaceNone : AppSizes.spaceS,
                  ),
                  child: _buildWideBottomRow(
                    subjects: subjects,
                    bandColors: bandColors,
                    availableHeight: fitsHeight
                        ? remaining
                        : AppSizes.widePosterHeights.reduce(math.max),
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  Widget _buildWideBottomRow({
    required List<Subject> subjects,
    required List<Color> bandColors,
    required double availableHeight,
  }) {
    final maxSpecHeight = AppSizes.widePosterHeights.reduce(math.max);
    final usableHeight = math.max(
      AppSizes.artMinSize + AppSizes.widePosterTextAreaReserve,
      availableHeight - AppSizes.spaceS,
    );
    final heightScale = usableHeight < maxSpecHeight
        ? usableHeight / maxSpecHeight
        : 1.0;

    return Align(
      alignment: Alignment.bottomCenter,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (var i = 0; i < subjects.length; i++) ...[
                    () {
                      final rawHeight =
                          AppSizes.widePosterHeights[i %
                              AppSizes.widePosterHeights.length] *
                          heightScale;
                      final posterHeight = math.max(
                        AppSizes.artMinSize +
                            AppSizes.widePosterTextAreaReserve,
                        rawHeight,
                      );
                      final artHeight = math.min(
                        AppSizes.widePosterWidth,
                        posterHeight - AppSizes.widePosterTextAreaReserve,
                      );
                      return SubjectPoster(
                        name: subjects[i].name,
                        flatColor: bandColors[i],
                        artIndex: subjects[i].id,
                        minHeight: posterHeight,
                        artHeight: artHeight,
                        onTap: () =>
                            context.go(Routes.subjectCourses(subjects[i].id)),
                        trailing: _buildOptionsMenu(subjects[i]),
                      );
                    }(),
                  ],
                ],
              ),
            ),
          ),
          WideActionBlock(
            label: 'Nouveau cours',
            icon: Icons.add,
            onPressed: _openNewCourse,
          ),
        ],
      ),
    );
  }

  Widget _buildWideHeader() {
    return Stack(
      children: [
        const GiantWord(
          leftPart: 'Dos',
          rightPart: 'siers',
          artIndices: _tabArtIndices,
          baseStyle: AppText.giantWide,
          topPadding: AppSizes.spaceXs,
          bottomPadding: AppSizes.spaceS,
        ),
        Positioned(
          top: AppSizes.spaceNone,
          right: AppSizes.spaceS,
          child: _buildTopActions(),
        ),
      ],
    );
  }

  /// Template F full-screen error state (DESIGN.md sections 6 F and 8).
  Widget _buildErrorBody({required bool showAddButton, required bool isWide}) {
    return PosterMessage(
      message: 'Impossible de lire les dossiers.',
      artIndices: _errorFriezeIndices,
      includeTopInset: !isWide,
      topTrailing: showAddButton ? _buildAddSubjectButton() : null,
    );
  }

  Widget _buildEmptyMessage(BuildContext context) {
    final colors = AppColors.of(context);
    return ColoredBox(
      color: colors.paper,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSizes.pageMargin,
          vertical: AppSizes.spaceXl,
        ),
        child: Align(
          alignment: Alignment.centerLeft,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: AppSizes.maxReadingWidth,
            ),
            child: Text(
              'Aucun dossier pour le moment.\n'
              'Ajoutez-en un avec le bouton en haut à droite.',
              style: AppText.heading.copyWith(color: colors.ink),
            ),
          ),
        ),
      ),
    );
  }

  /// The two secondary actions, side by side.
  Widget _buildTopActions() => Row(
    mainAxisSize: MainAxisSize.min,
    children: [_buildImportButton(), _buildAddSubjectButton()],
  );

  Widget _buildImportButton() {
    return IconButton(
      onPressed: () => context.push(Routes.importNotes),
      icon: const Icon(Icons.file_download_outlined),
      tooltip: 'Importer des notes',
    );
  }

  Widget _buildAddSubjectButton() {
    return IconButton(
      onPressed: _addSubject,
      icon: const Icon(Icons.create_new_folder_outlined),
      tooltip: 'Nouveau dossier',
    );
  }

  Widget _buildSubjectBand(
    Subject subject, {
    required Color flatColor,
    required bool compact,
  }) {
    return SubjectBand(
      name: subject.name,
      flatColor: flatColor,
      artIndex: subject.id,
      compact: compact,
      // go (not push): the courses screen is a sub-route of /courses, so
      // go_router puts the subjects screen under it and "back" returns here.
      onTap: () => context.go(Routes.subjectCourses(subject.id)),
      trailing: _buildOptionsMenu(subject),
    );
  }

  Widget _buildOptionsMenu(Subject subject) => SubjectOptionsMenu(
    subject: subject,
    actions: _viewModel,
    iconColor: AppColors.onFlat,
  );

  /// Asks for a name. The dialog gives it to the ViewModel and shows its
  /// message if the name is refused.
  Future<void> _addSubject() {
    return showDialog<void>(
      context: context,
      builder: (context) => SubjectNameDialog(
        title: 'Nouveau dossier',
        confirmLabel: 'Créer',
        onConfirm: _viewModel.addSubject,
      ),
    );
  }
}
