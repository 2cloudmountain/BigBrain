import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../data/repositories/browsing_memory_repository.dart';
import '../../data/repositories/course_repository.dart';
import '../../domain/models/course.dart';
import '../../routing/router.dart';
import '../core/design/action_block.dart';
import '../core/design/app_colors.dart';
import '../core/design/app_sizes.dart';
import '../core/design/app_text.dart';
import '../core/design/art_panel.dart';
import '../core/design/collapsed_bar.dart';
import '../core/design/colored_header.dart';
import '../core/design/flat_icon_button.dart';
import '../core/design/poster_message.dart';
import '../core/design/status_line.dart';
import '../core/markdown/math_markdown.dart';
import '../core/snack_bars.dart';
import '../note_export/course_export.dart';
import '../review/review_session_screen.dart';
import 'course_reader_view_model.dart';

/// Shows one course: its Markdown text with the formulas.
///
/// Follows template E ("Lecture") in DESIGN.md:
/// - While loading or on error, no colored header is drawn because the subject
///   id is not known yet (prevents color flashing); the back button and the
///   disabled actions remain in a 48 dp top row.
/// - Compact (< 1000 dp): colored header for the course's subject that scrolls
///   away and gives way to a 64 dp [CollapsedBar] in the same flat color once
///   completely off screen (subject to the same rules as tab screens).
/// - Wide (>= 1000 dp): 380 dp colored left column with art panel and large
///   title, course text limited to 680 dp on the right.
///
/// The course is drawn block by block, only near the visible part: a long
/// course full of formulas would otherwise be slow to open. Scrolling never
/// rebuilds the text, only the bar and the action of the header.
class CourseReaderScreen extends StatefulWidget {
  const CourseReaderScreen({
    super.key,
    required this.courseId,
    this.cardsLocation,
  });

  /// Id of the course shown (taken from the path by the router).
  final int courseId;

  /// Address of its cards in the Courses tab: under this screen, so that "back"
  /// returns here. Null if another screen opened it above the tabs
  /// (Routes.document): its cards then open above it too.
  final String? cardsLocation;

  @override
  State<CourseReaderScreen> createState() => _CourseReaderScreenState();
}

class _CourseReaderScreenState extends State<CourseReaderScreen> {
  static const List<int> _errorFriezeIndices = [0, 1];
  static const double _collapseHysteresis = 12;

  late final CourseReaderViewModel _viewModel;
  final ScrollController _scrollController = ScrollController();
  final GlobalKey _compactHeaderKey = GlobalKey();

  /// How far outside the screen the blocks are prepared, so that they are
  /// ready before they become visible.
  static const double _cacheExtent = 1000;

  /// True once the colored header is off screen. Not a setState: only the
  /// widgets that listen to it are rebuilt, never the course text.
  final ValueNotifier<bool> _isCollapsed = ValueNotifier(false);

  @override
  void initState() {
    super.initState();
    _viewModel = CourseReaderViewModel(
      widget.courseId,
      context.read<CourseRepository>(),
      context.read<BrowsingMemoryRepository>(),
    );
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController
      ..removeListener(_onScroll)
      ..dispose();
    _isCollapsed.dispose();
    _viewModel.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final header =
        _compactHeaderKey.currentContext?.findRenderObject() as RenderBox?;
    if (header == null || !header.hasSize) return;
    final threshold = header.size.height;
    final position = _scrollController.position;

    if (position.maxScrollExtent < threshold) {
      _isCollapsed.value = false;
      return;
    }
    _isCollapsed.value = _isCollapsed.value
        ? position.pixels >= threshold - _collapseHysteresis
        : position.pixels >= threshold;
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);

    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) {
        final course = _viewModel.course;
        return Scaffold(
          backgroundColor: colors.paper,
          body: LayoutBuilder(
            builder: (context, constraints) {
              final isWide = constraints.maxWidth >= AppSizes.wideBreakpoint;
              if (_viewModel.isLoading) {
                return _buildPendingShell(
                  context,
                  isWide: isWide,
                  body: const Center(child: StatusRing()),
                );
              }
              if (_viewModel.hasError || course == null) {
                return _buildPendingShell(
                  context,
                  isWide: isWide,
                  body: const PosterMessage(
                    message: 'Impossible de lire ce cours.',
                    artIndices: _errorFriezeIndices,
                    includeTopInset: false,
                  ),
                );
              }
              return isWide
                  ? _buildWideLoaded(context, course)
                  : _buildCompactLoaded(
                      context,
                      course,
                      allowPinnedBar:
                          constraints.maxHeight >= AppSizes.lowWindowHeight,
                    );
            },
          ),
        );
      },
    );
  }

  /// Plain top row + body used while loading or on error, before the subject
  /// id (and therefore the header's flat color and art) is known.
  Widget _buildPendingShell(
    BuildContext context, {
    required bool isWide,
    required Widget body,
  }) {
    final canPop = ModalRoute.of(context)?.impliesAppBarDismissal ?? false;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SafeArea(
          top: !isWide,
          bottom: false,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: AppSizes.headerTopBarHeight,
            ),
            child: Row(
              children: [
                if (canPop) const BackButton(),
                const Spacer(),
                ..._buildActions(null, onFlat: false),
              ],
            ),
          ),
        ),
        Expanded(child: body),
      ],
    );
  }

  Widget _buildCompactLoaded(
    BuildContext context,
    Course course, {
    required bool allowPinnedBar,
  }) {
    // The size of the window may have changed: check the bar again once the
    // header has its new height.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _onScroll();
    });

    final canPop = ModalRoute.of(context)?.impliesAppBarDismissal ?? false;
    final flatColor = ArtPanel.flatColorFor(course.subjectId);
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : AppSizes.motionDuration;

    return Stack(
      children: [
        Positioned.fill(
          child: CustomScrollView(
            controller: _scrollController,
            scrollCacheExtent: const ScrollCacheExtent.pixels(_cacheExtent),
            slivers: [
              SliverToBoxAdapter(
                child: KeyedSubtree(
                  key: _compactHeaderKey,
                  child: ValueListenableBuilder(
                    valueListenable: _isCollapsed,
                    builder: (context, isCollapsed, _) => ColoredHeader(
                      title: course.title,
                      flatColor: flatColor,
                      artIndex: course.subjectId,
                      actions: [
                        // Keep the top-row slot height constant while the
                        // collapsed bar owns the IconButton so the header
                        // height never shifts during scroll.
                        if (allowPinnedBar && isCollapsed)
                          const SizedBox.square(
                            dimension: AppSizes.minTouchTarget,
                          )
                        else
                          ..._buildActions(course, onFlat: true),
                      ],
                    ),
                  ),
                ),
              ),
              // In landscape, keeps the text away from the navigation bar
              // and the camera, which are on the sides.
              SliverSafeArea(
                top: false,
                bottom: false,
                sliver: SliverPadding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSizes.pageMargin,
                    AppSizes.spaceL,
                    AppSizes.pageMargin,
                    AppSizes.spaceXxl,
                  ),
                  sliver: _buildCourseText(course),
                ),
              ),
            ],
          ),
        ),
        if (allowPinnedBar)
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: ValueListenableBuilder(
              valueListenable: _isCollapsed,
              builder: (context, isCollapsed, _) => AnimatedSwitcher(
                duration: duration,
                switchInCurve: AppSizes.motionCurve,
                switchOutCurve: AppSizes.motionCurve,
                child: isCollapsed
                    ? CollapsedBar(
                        key: const ValueKey('collapsed-bar'),
                        title: course.title,
                        flatColor: flatColor,
                        leading: canPop
                            ? const BackButton(color: AppColors.onFlat)
                            : null,
                        // Not the export: the title needs the room.
                        actions: _buildActions(
                          course,
                          onFlat: true,
                          canExport: false,
                        ),
                      )
                    : const SizedBox.shrink(key: ValueKey('no-collapsed-bar')),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildWideLoaded(BuildContext context, Course course) {
    final flatColor = ArtPanel.flatColorFor(course.subjectId);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ColoredHeader(
          title: course.title,
          flatColor: flatColor,
          artIndex: course.subjectId,
          isWideColumn: true,
          actions: _buildActions(course, onFlat: true),
        ),
        Expanded(
          child: SafeArea(
            left: false,
            top: false,
            bottom: false,
            child: CustomScrollView(
              scrollCacheExtent: const ScrollCacheExtent.pixels(_cacheExtent),
              slivers: [
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSizes.spaceXl,
                    AppSizes.spaceXl,
                    AppSizes.spaceXl,
                    AppSizes.spaceXxl,
                  ),
                  sliver: _buildCourseText(course),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// The course text, one list item per block.
  Widget _buildCourseText(Course course) {
    if (!course.hasText) return SliverToBoxAdapter(child: _buildNoText(course));
    final blocks = _viewModel.blocks;
    return SliverList.builder(
      itemCount: blocks.length,
      itemBuilder: (context, index) => Padding(
        // The space MathMarkdown leaves between two blocks (blockSpacing).
        padding: EdgeInsets.only(top: index == 0 ? 0 : AppSizes.spaceM),
        child: Align(
          alignment: Alignment.topLeft,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              maxWidth: AppSizes.maxReadingWidth,
            ),
            child: MathMarkdown(blocks[index]),
          ),
        ),
      ),
    );
  }

  List<Widget> _buildActions(
    Course? course, {
    required bool onFlat,
    bool canExport = true,
  }) {
    return [
      _buildAction(
        icon: Icons.school_outlined,
        tooltip: 'Réviser ce cours',
        // Disabled until the course is loaded (or if loading failed).
        onPressed: course == null
            ? null
            : () => _unlessReviewing(
                () => context.push(
                  Routes.reviewCourses(course.subjectId, [course.id]),
                ),
              ),
        onFlat: onFlat,
      ),
      _buildAction(
        icon: Icons.style_outlined,
        tooltip: 'Fiches de ce cours',
        onPressed: course == null ? null : () => _openCards(course),
        onFlat: onFlat,
      ),
      if (canExport)
        _buildAction(
          icon: Icons.file_upload_outlined,
          tooltip: 'Exporter en Markdown',
          onPressed: course == null
              ? null
              : () => exportCourse(context, courseId: course.id),
          onFlat: onFlat,
        ),
    ];
  }

  void _openCards(Course course) => _unlessReviewing(
    () => switch (widget.cardsLocation) {
      null => context.push(Routes.documentCards(course.id)),
      final location => context.go(location),
    },
  );

  /// In place of the text, when only the cards were asked for.
  Widget _buildNoText(Course course) => Align(
    alignment: Alignment.topLeft,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: AppSizes.maxReadingWidth),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            'Pas de texte ici : seules les fiches ont été créées.',
            style: AppText.heading.copyWith(color: AppColors.of(context).ink),
          ),
          const SizedBox(height: AppSizes.spaceL),
          PrimaryActionBlock(
            label: 'Voir les fiches',
            trailing: const Icon(Icons.style_outlined),
            onPressed: () => _openCards(course),
          ),
        ],
      ),
    ),
  );

  /// See ReviewSessionScreen.isOpen. Checked at the tap: the review can close
  /// while this screen is shown.
  void _unlessReviewing(VoidCallback open) {
    if (!ReviewSessionScreen.isOpen) return open();
    showMessage(
      ScaffoldMessenger.of(context),
      'Une révision est en cours. Terminez-la ou fermez-la d’abord.',
    );
  }

  Widget _buildAction({
    required IconData icon,
    required String tooltip,
    required VoidCallback? onPressed,
    required bool onFlat,
  }) {
    return onFlat
        ? FlatIconButton(icon: icon, tooltip: tooltip, onPressed: onPressed)
        : IconButton(icon: Icon(icon), tooltip: tooltip, onPressed: onPressed);
  }
}
