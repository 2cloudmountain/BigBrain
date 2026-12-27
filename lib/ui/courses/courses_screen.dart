import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../data/repositories/course_repository.dart';
import '../../data/repositories/subject_repository.dart';
import '../../domain/models/course_summary.dart';
import '../../routing/router.dart';
import '../core/design/app_colors.dart';
import '../core/design/app_sizes.dart';
import '../core/design/app_text.dart';
import '../core/design/art_panel.dart';
import '../core/design/colored_header.dart';
import '../core/design/poster_message.dart';
import '../core/design/reading_row.dart';
import '../core/design/status_line.dart';
import '../core/snack_bars.dart';
import '../subjects/subject_name_dialog.dart';
import 'courses_view_model.dart';

/// Choices of the menu of a course.
enum _CourseAction { review, rename, delete }

/// Courses of one subject (opened by tapping a subject).
///
/// Follows template B ("Écran ouvert") in DESIGN.md:
/// - Compact (< 1000 dp): full-bleed colored header for the subject, then
///   reading rows on [AppColors.paper].
/// - Wide (>= 1000 dp): 380 dp colored left column with art panel and large
///   title, reading rows on the right.
/// - Error: template F ([PosterMessage]) with a top bar keeping the back
///   action reachable.
///
/// Keep the constructor as it is: the router (lib/routing/router.dart)
/// calls it with the id taken from the path.
class CoursesScreen extends StatefulWidget {
  const CoursesScreen({super.key, required this.subjectId});

  /// Id of the subject whose courses are shown.
  final int subjectId;

  @override
  State<CoursesScreen> createState() => _CoursesScreenState();
}

class _CoursesScreenState extends State<CoursesScreen> {
  static const List<int> _errorFriezeIndices = [0, 1];

  late final CoursesViewModel _viewModel;

  @override
  void initState() {
    super.initState();
    // Inside the State, the constructor's values are reached with widget.
    _viewModel = CoursesViewModel(
      widget.subjectId,
      context.read<CourseRepository>(),
      context.read<SubjectRepository>(),
    );
  }

  @override
  void dispose() {
    _viewModel.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);

    // The whole Scaffold is in the ListenableBuilder: the title (subject's
    // name) and the body both depend on the ViewModel.
    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) => Scaffold(
        backgroundColor: colors.paper,
        body: LayoutBuilder(
          builder: (context, constraints) {
            final isWide = constraints.maxWidth >= AppSizes.wideBreakpoint;
            if (_viewModel.hasError) {
              return _buildError(context, isWide: isWide);
            }
            return isWide
                ? _buildWideLayout(context)
                : _buildCompactLayout(context);
          },
        ),
      ),
    );
  }

  String get _title => _viewModel.subjectName ?? 'Cours';

  Color get _flatColor => ArtPanel.flatColorFor(widget.subjectId);

  Widget _buildHeader({required bool isWideColumn}) {
    return ColoredHeader(
      title: _title,
      flatColor: _flatColor,
      artIndex: widget.subjectId,
      isWideColumn: isWideColumn,
    );
  }

  Widget _buildCompactLayout(BuildContext context) {
    final header = _buildHeader(isWideColumn: false);

    if (_viewModel.isLoading) {
      return CustomScrollView(
        slivers: [
          SliverToBoxAdapter(child: header),
          const SliverFillRemaining(
            hasScrollBody: false,
            child: Padding(
              padding: EdgeInsets.all(AppSizes.spaceXl),
              child: Center(child: StatusRing()),
            ),
          ),
        ],
      );
    }

    final courses = _viewModel.courses;
    if (courses.isEmpty) {
      return CustomScrollView(
        slivers: [
          SliverToBoxAdapter(child: header),
          SliverToBoxAdapter(
            child: SafeArea(
              top: false,
              bottom: false,
              child: _buildEmptyMessage(context),
            ),
          ),
        ],
      );
    }

    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(child: header),
        SliverSafeArea(
          top: false,
          bottom: false,
          sliver: SliverList.builder(
            itemCount: courses.length,
            itemBuilder: (context, index) => _buildCourseRow(courses[index]),
          ),
        ),
      ],
    );
  }

  Widget _buildWideLayout(BuildContext context) {
    final Widget rightContent;
    if (_viewModel.isLoading) {
      rightContent = const Center(child: StatusRing());
    } else if (_viewModel.courses.isEmpty) {
      rightContent = SingleChildScrollView(child: _buildEmptyMessage(context));
    } else {
      final courses = _viewModel.courses;
      rightContent = ListView.builder(
        padding: EdgeInsets.zero,
        itemCount: courses.length,
        itemBuilder: (context, index) => _buildCourseRow(courses[index]),
      );
    }

    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _buildHeader(isWideColumn: true),
        Expanded(
          child: SafeArea(
            left: false,
            top: false,
            bottom: false,
            child: rightContent,
          ),
        ),
      ],
    );
  }

  Widget _buildCourseRow(CourseSummary course) {
    return ReadingRow(
      title: course.title,
      trailing: _buildOptionsMenu(course),
      backgroundColor: AppColors.of(context).paper,
      showBottomHairline: true,
      // go (not push), as for the subjects: the reader is a sub-route.
      onTap: () => context.go(Routes.courseReader(widget.subjectId, course.id)),
    );
  }

  Widget _buildOptionsMenu(CourseSummary course) {
    return PopupMenuButton<_CourseAction>(
      tooltip: 'Options',
      icon: const Icon(Icons.more_vert),
      onSelected: (action) {
        switch (action) {
          case _CourseAction.review:
            // push: closing the session returns to this list.
            context.push(Routes.reviewCourses(widget.subjectId, [course.id]));
          case _CourseAction.rename:
            _renameCourse(course);
          case _CourseAction.delete:
            _deleteCourse(course);
        }
      },
      itemBuilder: (context) => const [
        PopupMenuItem(value: _CourseAction.review, child: Text('Réviser')),
        PopupMenuItem(value: _CourseAction.rename, child: Text('Renommer')),
        PopupMenuItem(value: _CourseAction.delete, child: Text('Supprimer')),
      ],
    );
  }

  /// Asks for the new title (the field starts with the current one).
  Future<void> _renameCourse(CourseSummary course) => showDialog<void>(
    context: context,
    builder: (context) => SubjectNameDialog(
      title: 'Renommer le cours',
      fieldLabel: 'Titre du cours',
      confirmLabel: 'Renommer',
      initialName: course.title,
      onConfirm: (title) => _viewModel.renameCourse(course, title),
    ),
  );

  /// Asks for confirmation, then deletes.
  Future<void> _deleteCourse(CourseSummary course) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        // The title contains the one of the course, which can be long.
        scrollable: true,
        title: Text('Supprimer «\u00A0${course.title}\u00A0»\u00A0?'),
        content: const Text(
          'Ses fiches et leur historique de révision seront supprimés aussi. '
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
    final error = await _viewModel.deleteCourse(course);
    if (error != null) showMessage(messenger, error);
  }

  Widget _buildEmptyMessage(BuildContext context) {
    final colors = AppColors.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: AppSizes.pageMargin,
        vertical: AppSizes.spaceXl,
      ),
      child: Align(
        alignment: Alignment.centerLeft,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: AppSizes.maxReadingWidth),
          child: Text(
            'Aucun cours dans cette matière.',
            style: AppText.heading.copyWith(color: colors.ink),
          ),
        ),
      ),
    );
  }

  Widget _buildError(BuildContext context, {required bool isWide}) {
    final canPop = ModalRoute.of(context)?.impliesAppBarDismissal ?? false;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (canPop)
          SafeArea(
            top: !isWide,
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
        Expanded(
          child: PosterMessage(
            message: 'Impossible de lire les cours.',
            artIndices: _errorFriezeIndices,
            includeTopInset: !canPop && !isWide,
          ),
        ),
      ],
    );
  }
}
