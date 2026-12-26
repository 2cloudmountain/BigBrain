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
import '../core/design/status_line.dart';
import '../core/design/subject_band.dart';
import '../core/snack_bars.dart';
import '../generation/unfinished_generations.dart';
import 'subject_name_dialog.dart';
import 'subjects_view_model.dart';

/// Courses tab, first screen: the list of subjects.
///
/// Follows template A ("Onglet") in DESIGN.md:
/// - Phone / tablet (< 1000 dp): split giant word ("Mati|ères") on
///   [AppColors.page], unfinished generations, full-bleed subject bands, and
///   a full-width primary action block ("Nouveau cours") above navigation. Once
///   the giant word has completely scrolled off screen, a 64 dp overlay bar
///   with a 64 x 64 action square replaces the bottom action block without
///   changing the scroll view height (zero jump, zero flicker).
/// - Wide window (>= 1000 dp): giant word at 194 dp, vertical subject posters
///   of varying heights glued to the bottom edge (shortened smoothly when
///   vertical space is tight so names are never clipped), and a large
///   bottom-right primary action block.
class SubjectsScreen extends StatefulWidget {
  const SubjectsScreen({super.key});

  @override
  State<SubjectsScreen> createState() => _SubjectsScreenState();
}

/// The choices of the menu on each subject.
enum _SubjectAction { rename, delete }

class _SubjectsScreenState extends State<SubjectsScreen> {
  static const List<int> _tabArtIndices = [0, 1, 2];
  static const List<int> _errorFriezeIndices = [0, 1];
  static const double _minHeightForPinnedBar = 420;
  static const double _collapseHysteresis = 12;

  late final SubjectsViewModel _viewModel;
  final ScrollController _scrollController = ScrollController();
  final GlobalKey _compactHeaderKey = GlobalKey();
  double _compactHeaderHeight = 0;
  bool _isCollapsed = false;

  @override
  void initState() {
    super.initState();
    // context.read finds the SubjectRepository given by MultiProvider in
    // main.dart.
    _viewModel = SubjectsViewModel(context.read<SubjectRepository>());
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController
      ..removeListener(_onScroll)
      ..dispose();
    _viewModel.dispose();
    super.dispose();
  }

  void _measureCompactHeader() {
    final box =
        _compactHeaderKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;
    final height = box.size.height;
    if ((height - _compactHeaderHeight).abs() > 0.5) {
      _compactHeaderHeight = height;
      _onScroll();
    }
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final position = _scrollController.position;
    final threshold = _compactHeaderHeight;
    if (threshold <= 0) return;

    // Never collapse if the list is too short to scroll the entire giant word
    // off screen (keeps GiantWord + bottom "Nouveau cours" block).
    if (position.maxScrollExtent < threshold) {
      if (_isCollapsed) setState(() => _isCollapsed = false);
      return;
    }

    final offset = position.pixels;
    final nextCollapsed = _isCollapsed
        ? offset >= threshold - _collapseHysteresis
        : offset >= threshold;
    if (nextCollapsed != _isCollapsed) {
      setState(() => _isCollapsed = nextCollapsed);
    }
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
          final allowPinnedBar = constraints.maxHeight >= _minHeightForPinnedBar;
          return ListenableBuilder(
            listenable: _viewModel,
            builder: (context, _) => isWide
                ? _buildWideLayout(context, constraints)
                : _buildCompactLayout(
                    context,
                    constraints: constraints,
                    allowPinnedBar: allowPinnedBar,
                  ),
          );
        },
      ),
    );
  }

  /// Phone and medium tablet layout (< 1000 dp).
  Widget _buildCompactLayout(
    BuildContext context, {
    required BoxConstraints constraints,
    required bool allowPinnedBar,
  }) {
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

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _measureCompactHeader();
    });

    final bottomReserve = _estimateActionBlockHeight(
      context,
      constraints.maxWidth,
    );
    final pinBottomAction =
        allowPinnedBar && bottomReserve <= constraints.maxHeight * 0.35;
    final showCollapsedBar = pinBottomAction && _isCollapsed;
    final bandColors = ArtPanel.bandColorsFor(subjects.map((s) => s.id));
    final isLongList = subjects.length >= AppSizes.bandCompactThreshold;
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : AppSizes.motionDuration;

    // Constant-height scroll view inside a Stack so showing/hiding the 64 dp
    // collapsed bar and bottom action block never changes maxScrollExtent,
    // never jumps content, and never flickers. On very short viewports (such
    // as 740x360 landscape at 200% text), the action block scrolls with the
    // list so it does not cover half the viewport.
    return Stack(
      children: [
        Positioned.fill(
          child: CustomScrollView(
            controller: _scrollController,
            slivers: [
              SliverToBoxAdapter(
                child: KeyedSubtree(
                  key: _compactHeaderKey,
                  child: _buildCompactHeader(showAddButton: !showCollapsedBar),
                ),
              ),
              SliverToBoxAdapter(
                child: UnfinishedGenerations(subjects: subjects),
              ),
              SliverList.builder(
                itemCount: subjects.length,
                itemBuilder: (context, index) => _buildSubjectBand(
                  subjects[index],
                  flatColor: bandColors[index],
                  compact: isLongList,
                ),
              ),
              if (pinBottomAction)
                // Reserve space for the pinned bottom action block so the last
                // subject can always scroll completely above it.
                SliverToBoxAdapter(child: SizedBox(height: bottomReserve))
              else
                SliverToBoxAdapter(
                  child: PrimaryActionBlock(
                    label: 'Nouveau cours',
                    trailing: const Icon(Icons.add),
                    onPressed: _openNewCourse,
                  ),
                ),
            ],
          ),
        ),
        if (pinBottomAction) ...[
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: AnimatedSwitcher(
              duration: duration,
              switchInCurve: AppSizes.motionCurve,
              switchOutCurve: AppSizes.motionCurve,
              child: showCollapsedBar
                  ? _CollapsedTabBar(
                      key: const ValueKey('collapsed-bar'),
                      title: 'Matières',
                      onAddSubject: _addSubject,
                      onNewCourse: _openNewCourse,
                    )
                  : const SizedBox.shrink(key: ValueKey('no-collapsed-bar')),
            ),
          ),
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: AnimatedSwitcher(
              duration: duration,
              switchInCurve: AppSizes.motionCurve,
              switchOutCurve: AppSizes.motionCurve,
              child: showCollapsedBar
                  ? const SizedBox.shrink(key: ValueKey('no-bottom-action'))
                  : PrimaryActionBlock(
                      key: const ValueKey('bottom-action'),
                      label: 'Nouveau cours',
                      trailing: const Icon(Icons.add),
                      onPressed: _openNewCourse,
                    ),
            ),
          ),
        ],
      ],
    );
  }

  double _estimateActionBlockHeight(BuildContext context, double maxWidth) {
    final availableLabelWidth =
        maxWidth -
        AppSizes.pageMargin * 2 -
        AppSizes.spaceM -
        AppSizes.actionIconSize;
    if (availableLabelWidth <= 0) return AppSizes.actionMinHeight;
    final painter = TextPainter(
      text: const TextSpan(text: 'Nouveau cours', style: AppText.band),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout(maxWidth: availableLabelWidth);
    return math.max(
      AppSizes.actionMinHeight,
      painter.height + AppSizes.spaceM * 2,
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
              child: _buildCompactHeader(showAddButton: true),
            ),
            _buildEmptyMessage(context),
          ],
        ),
      ),
    );
  }

  Widget _buildCompactHeader({required bool showAddButton}) {
    return SafeArea(
      bottom: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Keep the top-right button slot height constant even when the
          // collapsed bar temporarily owns the IconButton, so the header
          // height never shifts while scrolled.
          SizedBox(
            height: AppSizes.minTouchTarget,
            child: showAddButton
                ? Align(
                    alignment: Alignment.centerRight,
                    child: Padding(
                      padding: const EdgeInsets.only(right: AppSizes.spaceS),
                      child: _buildAddSubjectButton(),
                    ),
                  )
                : null,
          ),
          const GiantWord(
            leftPart: 'Mati',
            rightPart: 'ères',
            artIndices: _tabArtIndices,
            topPadding: AppSizes.spaceXs,
          ),
        ],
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
          Expanded(
            child: _buildErrorBody(showAddButton: true, isWide: true),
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
    if (constraints.maxHeight >= AppSizes.wideMinHeightForFixedLayout) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _buildWideHeader(),
          UnfinishedGenerations(subjects: subjects),
          Expanded(
            child: LayoutBuilder(
              builder: (context, bottomConstraints) => _buildWideBottomRow(
                subjects: subjects,
                bandColors: bandColors,
                availableHeight: bottomConstraints.maxHeight,
              ),
            ),
          ),
        ],
      );
    }

    return SingleChildScrollView(
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: constraints.maxHeight),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildWideHeader(),
                UnfinishedGenerations(subjects: subjects),
              ],
            ),
            const SizedBox(height: AppSizes.spaceS),
            _buildWideBottomRow(
              subjects: subjects,
              bandColors: bandColors,
              availableHeight: AppSizes.widePosterHeights.reduce(math.max),
            ),
          ],
        ),
      ),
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
                        onTap: () => context.go(
                          Routes.subjectCourses(subjects[i].id),
                        ),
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
          leftPart: 'Mati',
          rightPart: 'ères',
          artIndices: _tabArtIndices,
          baseStyle: AppText.giantWide,
          topPadding: AppSizes.spaceXs,
          bottomPadding: AppSizes.spaceS,
        ),
        Positioned(
          top: AppSizes.spaceNone,
          right: AppSizes.spaceS,
          child: _buildAddSubjectButton(),
        ),
      ],
    );
  }

  /// Template F full-screen error state (DESIGN.md sections 6 F and 8).
  Widget _buildErrorBody({required bool showAddButton, required bool isWide}) {
    final colors = AppColors.of(context);
    final titleScaler = MediaQuery.textScalerOf(
      context,
    ).clamp(maxScaleFactor: AppSizes.maxDisplayTextScale);

    return SingleChildScrollView(
      child: SafeArea(
        top: !isWide,
        bottom: false,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (showAddButton)
              Align(
                alignment: Alignment.centerRight,
                child: Padding(
                  padding: const EdgeInsets.only(right: AppSizes.spaceS),
                  child: _buildAddSubjectButton(),
                ),
              ),
            const SizedBox(
              height: AppSizes.friezeHeight,
              width: double.infinity,
              child: ArtFrieze(indices: _errorFriezeIndices),
            ),
            Padding(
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
                    'Impossible de lire les matières.',
                    textScaler: titleScaler,
                    style: AppText.poster.copyWith(color: colors.ink),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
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
              'Aucune matière pour le moment.\n'
              'Ajoutez-en une avec le bouton en haut à droite.',
              style: AppText.heading.copyWith(color: colors.ink),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildAddSubjectButton() {
    return IconButton(
      onPressed: _addSubject,
      icon: const Icon(Icons.create_new_folder_outlined),
      tooltip: 'Nouvelle matière',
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

  Widget _buildOptionsMenu(Subject subject) {
    return PopupMenuButton<_SubjectAction>(
      tooltip: 'Options',
      icon: const Icon(Icons.more_vert, color: AppColors.onFlat),
      onSelected: (action) {
        switch (action) {
          case _SubjectAction.rename:
            _renameSubject(subject);
          case _SubjectAction.delete:
            _deleteSubject(subject);
        }
      },
      itemBuilder: (context) => const [
        PopupMenuItem(value: _SubjectAction.rename, child: Text('Renommer')),
        PopupMenuItem(value: _SubjectAction.delete, child: Text('Supprimer')),
      ],
    );
  }

  /// Asks for a name. The dialog gives it to the ViewModel and shows its
  /// message if the name is refused.
  Future<void> _addSubject() {
    return showDialog<void>(
      context: context,
      builder: (context) => SubjectNameDialog(
        title: 'Nouvelle matière',
        confirmLabel: 'Créer',
        onConfirm: _viewModel.addSubject,
      ),
    );
  }

  /// Asks for the new name (the field starts with the current one).
  Future<void> _renameSubject(Subject subject) {
    return showDialog<void>(
      context: context,
      builder: (context) => SubjectNameDialog(
        title: 'Renommer la matière',
        confirmLabel: 'Renommer',
        initialName: subject.name,
        onConfirm: (name) => _viewModel.renameSubject(subject, name),
      ),
    );
  }

  /// Asks for confirmation, then deletes. Nothing to do afterwards: the
  /// Stream brings the list without this subject.
  Future<void> _deleteSubject(Subject subject) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        // The title contains the name, which can be long.
        scrollable: true,
        // \u00A0: a space that never goes to the next line, so that "?" does
        // not end up alone there.
        title: Text('Supprimer «\u00A0${subject.name}\u00A0»\u00A0?'),
        content: const Text(
          'Ses cours et leurs fiches seront supprimés aussi. '
          'Cette action est définitive.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );
    // null when the dialog is closed by tapping outside it.
    if (confirmed != true || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    final error = await _viewModel.deleteSubject(subject);
    if (error != null) showMessage(messenger, error);
  }
}

/// 64 dp collapsed tab bar shown on scroll (DESIGN.md section 6 A).
class _CollapsedTabBar extends StatelessWidget {
  const _CollapsedTabBar({
    super.key,
    required this.title,
    required this.onAddSubject,
    required this.onNewCourse,
  });

  final String title;
  final VoidCallback onAddSubject;
  final VoidCallback onNewCourse;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);

    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.page,
        border: Border(
          bottom: BorderSide(color: colors.line, width: AppSizes.hairline),
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            minHeight: AppSizes.collapsedBarHeight,
          ),
          child: Row(
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(
                    left: AppSizes.pageMargin,
                    right: AppSizes.spaceS,
                  ),
                  child: Semantics(
                    header: true,
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: AppText.bar.copyWith(color: colors.ink),
                    ),
                  ),
                ),
              ),
              IconButton(
                onPressed: onAddSubject,
                icon: const Icon(Icons.create_new_folder_outlined),
                tooltip: 'Nouvelle matière',
              ),
              const SizedBox(width: AppSizes.spaceS),
              CompactActionSquare(
                icon: Icons.add,
                tooltip: 'Nouveau cours',
                onPressed: onNewCourse,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
