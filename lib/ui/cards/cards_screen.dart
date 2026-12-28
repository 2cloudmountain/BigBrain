import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../data/repositories/course_repository.dart';
import '../../data/repositories/subject_repository.dart';
import '../../domain/models/subject.dart';
import '../../routing/router.dart';
import '../core/design/action_block.dart';
import '../core/design/app_colors.dart';
import '../core/design/app_sizes.dart';
import '../core/design/app_text.dart';
import '../core/design/art_panel.dart';
import '../core/design/expandable_subject_band.dart';
import '../core/design/flat_icon_button.dart';
import '../core/design/poster_message.dart';
import '../core/design/status_line.dart';
import '../core/design/tab_scroll_scaffold.dart';
import 'cards_view_model.dart';

/// Cards tab: lets the user start a full review or pick a subject/course to
/// browse its cards.
///
/// Follows template A ("Onglet") in DESIGN.md: split giant word ("Fi|ches") on
/// [AppColors.page], primary action ("Réviser tout") right under it, and
/// unfolding subject bands ("Bande dépliée"). On wide screens (>= 1000 dp),
/// the list stays under the giant word and is capped at 680 dp.
class CardsScreen extends StatefulWidget {
  const CardsScreen({super.key});

  @override
  State<CardsScreen> createState() => _CardsScreenState();
}

class _CardsScreenState extends State<CardsScreen> {
  static const List<int> _tabArtIndices = [0, 1, 2];
  static const List<int> _errorFriezeIndices = [0, 1];

  late final CardsViewModel _viewModel;

  @override
  void initState() {
    super.initState();
    _viewModel = CardsViewModel(
      context.read<SubjectRepository>(),
      context.read<CourseRepository>(),
    );
  }

  @override
  void dispose() {
    _viewModel.dispose();
    super.dispose();
  }

  void _openReviewAll() => context.push(Routes.review);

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
            builder: (context, _) => _buildBody(context, isWide: isWide),
          );
        },
      ),
    );
  }

  /// One of the 4 states: loading, error, empty, list.
  Widget _buildBody(BuildContext context, {required bool isWide}) {
    if (_viewModel.isLoading) {
      return const Center(child: StatusRing());
    }
    if (_viewModel.hasError) {
      return PosterMessage(
        message: 'Impossible de lire les fiches.',
        artIndices: _errorFriezeIndices,
        includeTopInset: !isWide,
      );
    }

    final subjects = _viewModel.subjects;
    if (subjects.isEmpty) {
      return _buildEmpty(context, isWide: isWide);
    }

    final bandColors = ArtPanel.bandColorsFor(subjects.map((s) => s.id));
    final isLongList = subjects.length >= AppSizes.bandCompactThreshold;

    return TabScrollScaffold(
      title: 'Fiches',
      leftPart: 'Fi',
      rightPart: 'ches',
      artIndices: _tabArtIndices,
      isWide: isWide,
      // Primary action sits right under the giant word (section 6 A) and
      // turns into a 64 x 64 square inside CollapsedBar once scrolled off.
      headerExtra: _constrainWide(
        isWide: isWide,
        child: PrimaryActionBlock(
          label: 'Réviser tout',
          trailing: const Icon(Icons.school_outlined),
          // push (not go): /review is outside the tab shell, so the bottom
          // bar hides during the session and closing it returns here.
          onPressed: _openReviewAll,
        ),
      ),
      collapsedActions: [
        CompactActionSquare(
          icon: Icons.school_outlined,
          tooltip: 'Réviser tout',
          onPressed: _openReviewAll,
        ),
      ],
      slivers: [
        SliverList.builder(
          itemCount: subjects.length,
          itemBuilder: (context, index) => _constrainWide(
            isWide: isWide,
            child: _buildSubjectBand(
              subjects[index],
              flatColor: bandColors[index],
              compact: isLongList,
            ),
          ),
        ),
        if (isWide)
          const SliverToBoxAdapter(child: SizedBox(height: AppSizes.spaceXl)),
      ],
    );
  }

  Widget _buildEmpty(BuildContext context, {required bool isWide}) {
    final colors = AppColors.of(context);
    return SizedBox.expand(
      child: ColoredBox(
        color: colors.paper,
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ColoredBox(
                color: colors.page,
                child: SafeArea(
                  top: !isWide,
                  bottom: false,
                  child: GiantWord(
                    leftPart: 'Fi',
                    rightPart: 'ches',
                    artIndices: _tabArtIndices,
                    baseStyle: isWide ? AppText.giantWide : AppText.giant,
                    bottomPadding: isWide
                        ? AppSizes.spaceS
                        : AppSizes.giantWordBottom,
                  ),
                ),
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
                      "Aucun dossier. Créez-en un dans l'onglet Cours.",
                      style: AppText.heading.copyWith(color: colors.ink),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildSubjectBand(
    Subject subject, {
    required Color flatColor,
    required bool compact,
  }) {
    return ExpandableSubjectBand(
      // Keeps this band's open/closed state when scrolling or switching tabs.
      key: PageStorageKey<int>(subject.id),
      name: subject.name,
      flatColor: flatColor,
      artIndex: subject.id,
      compact: compact,
      entries: [
        BandChoice(
          icon: Icons.school_outlined,
          label: 'Réviser ce dossier',
          // push (not go): review opens full-screen above the tab bar.
          onTap: () => context.push(Routes.reviewSubject(subject.id)),
        ),
        // With a single course, there is nothing to choose. Only here and not
        // in each folder inside: this choice already shows all their courses.
        if (_viewModel.courseCountInside(subject.id) > 1)
          BandChoice(
            icon: Icons.checklist_outlined,
            label: 'Choisir des cours à réviser',
            onTap: () => context.push(Routes.chooseCoursesToReview(subject.id)),
          ),
        ..._contentsOf(subject),
      ],
    );
  }

  /// All the cards of a folder, then the folders and the courses inside it.
  List<BandEntry> _contentsOf(Subject subject) => [
    BandChoice(
      icon: Icons.style_outlined,
      label: 'Toutes les fiches du dossier',
      // go (not push): Browse is a sub-route of /cards, so the bottom bar
      // stays visible and "back" returns here.
      onTap: () => context.go(Routes.browseSubject(subject.id)),
    ),
    for (final child in _viewModel.childrenOf(subject.id))
      BandFolder(
        id: child.id,
        name: child.name,
        entries: _contentsOf(child),
        action: FlatIconButton(
          icon: Icons.school_outlined,
          tooltip: 'Réviser ce dossier',
          onPressed: () => context.push(Routes.reviewSubject(child.id)),
        ),
      ),
    for (final course in _viewModel.coursesOf(subject.id))
      BandChoice(
        icon: Icons.article_outlined,
        label: course.title,
        onTap: () => context.go(Routes.browseCourse(course.id)),
        action: FlatIconButton(
          icon: Icons.school_outlined,
          tooltip: 'Réviser ce cours',
          onPressed: () =>
              context.push(Routes.reviewCourses(subject.id, [course.id])),
        ),
      ),
  ];

  /// On wide windows (>= 1000 dp), keeps the list capped at 680 dp aligned on
  /// the reading margin (DESIGN.md section 6, "Grand écran").
  Widget _constrainWide({required bool isWide, required Widget child}) {
    if (!isWide) return child;
    return Align(
      alignment: Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.only(left: AppSizes.pageMargin),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: AppSizes.maxReadingWidth),
          child: child,
        ),
      ),
    );
  }
}
