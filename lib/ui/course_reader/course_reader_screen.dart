import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../data/repositories/course_repository.dart';
import '../../domain/models/course.dart';
import '../../routing/router.dart';
import '../core/design/app_colors.dart';
import '../core/design/app_sizes.dart';
import '../core/design/art_panel.dart';
import '../core/design/collapsed_bar.dart';
import '../core/design/colored_header.dart';
import '../core/design/flat_icon_button.dart';
import '../core/design/poster_message.dart';
import '../core/design/status_line.dart';
import '../core/markdown/math_markdown.dart';
import 'course_reader_view_model.dart';

/// Shows one course: its Markdown text with the formulas.
///
/// Follows template E ("Lecture") in DESIGN.md:
/// - While loading or on error, no colored header is drawn because the subject
///   id is not known yet (prevents color flashing); the back button and the
///   disabled "Fiches de ce cours" action remain in a 48 dp top row.
/// - Compact (< 1000 dp): colored header for the course's subject that scrolls
///   away and gives way to a 64 dp [CollapsedBar] in the same flat color once
///   completely off screen (subject to the same rules as tab screens).
/// - Wide (>= 1000 dp): 380 dp colored left column with art panel and large
///   title, course text limited to 680 dp on the right.
class CourseReaderScreen extends StatefulWidget {
  const CourseReaderScreen({super.key, required this.courseId});

  /// Id of the course shown (taken from the path by the router).
  final int courseId;

  @override
  State<CourseReaderScreen> createState() => _CourseReaderScreenState();
}

class _CourseReaderScreenState extends State<CourseReaderScreen> {
  static const List<int> _errorFriezeIndices = [0, 1];
  static const double _collapseHysteresis = 12;

  late final CourseReaderViewModel _viewModel;
  final ScrollController _scrollController = ScrollController();
  final GlobalKey _compactHeaderKey = GlobalKey();
  double _compactHeaderHeight = 0;
  bool _isCollapsed = false;

  @override
  void initState() {
    super.initState();
    _viewModel = CourseReaderViewModel(
      widget.courseId,
      context.read<CourseRepository>(),
    );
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
                _buildCardsButton(null, onFlat: false),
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
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _measureCompactHeader();
    });

    final canPop = ModalRoute.of(context)?.impliesAppBarDismissal ?? false;
    final flatColor = ArtPanel.flatColorFor(course.subjectId);
    final showCollapsedBar = allowPinnedBar && _isCollapsed;
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : AppSizes.motionDuration;

    return Stack(
      children: [
        Positioned.fill(
          child: SingleChildScrollView(
            controller: _scrollController,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                KeyedSubtree(
                  key: _compactHeaderKey,
                  child: ColoredHeader(
                    title: course.title,
                    flatColor: flatColor,
                    artIndex: course.subjectId,
                    actions: [
                      // Keep the top-row slot height constant while the
                      // collapsed bar owns the IconButton so the header height
                      // never shifts during scroll.
                      if (showCollapsedBar)
                        const SizedBox.square(
                          dimension: AppSizes.minTouchTarget,
                        )
                      else
                        _buildCardsButton(course, onFlat: true),
                    ],
                  ),
                ),
                // In landscape, keeps the text away from the navigation bar
                // and the camera, which are on the sides.
                SafeArea(
                  top: false,
                  bottom: false,
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSizes.pageMargin,
                      AppSizes.spaceL,
                      AppSizes.pageMargin,
                      AppSizes.spaceXxl,
                    ),
                    child: Align(
                      alignment: Alignment.topLeft,
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          maxWidth: AppSizes.maxReadingWidth,
                        ),
                        child: MathMarkdown(course.content),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (allowPinnedBar)
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: AnimatedSwitcher(
              duration: duration,
              switchInCurve: AppSizes.motionCurve,
              switchOutCurve: AppSizes.motionCurve,
              child: showCollapsedBar
                  ? CollapsedBar(
                      key: const ValueKey('collapsed-bar'),
                      title: course.title,
                      flatColor: flatColor,
                      leading: canPop
                          ? const BackButton(color: AppColors.onFlat)
                          : null,
                      actions: [_buildCardsButton(course, onFlat: true)],
                    )
                  : const SizedBox.shrink(key: ValueKey('no-collapsed-bar')),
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
          actions: [_buildCardsButton(course, onFlat: true)],
        ),
        Expanded(
          child: SafeArea(
            left: false,
            top: false,
            bottom: false,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(
                AppSizes.spaceXl,
                AppSizes.spaceXl,
                AppSizes.spaceXl,
                AppSizes.spaceXxl,
              ),
              child: Align(
                alignment: Alignment.topLeft,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    maxWidth: AppSizes.maxReadingWidth,
                  ),
                  child: MathMarkdown(course.content),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildCardsButton(Course? course, {required bool onFlat}) {
    const icon = Icons.style_outlined;
    const tooltip = 'Fiches de ce cours';
    // Disabled until the course is loaded (or if loading failed).
    final onPressed = course == null
        ? null
        : () => context.go(Routes.courseCards(course.subjectId, course.id));
    return onFlat
        ? FlatIconButton(icon: icon, tooltip: tooltip, onPressed: onPressed)
        : IconButton(
            icon: const Icon(icon),
            tooltip: tooltip,
            onPressed: onPressed,
          );
  }
}
