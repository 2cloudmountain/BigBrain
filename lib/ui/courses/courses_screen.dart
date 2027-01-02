import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../data/repositories/browsing_memory_repository.dart';
import '../../data/repositories/course_repository.dart';
import '../../data/repositories/subject_repository.dart';
import '../../domain/models/course_summary.dart';
import '../../domain/models/subject.dart';
import '../../routing/router.dart';
import '../core/design/action_block.dart';
import '../core/design/app_colors.dart';
import '../core/design/app_sizes.dart';
import '../core/design/app_text.dart';
import '../core/design/art_panel.dart';
import '../core/design/colored_header.dart';
import '../core/design/flat_icon_button.dart';
import '../core/design/folder_row.dart';
import '../core/design/poster_message.dart';
import '../core/design/reading_row.dart';
import '../core/design/status_line.dart';
import '../subjects/subject_name_dialog.dart';
import '../subjects/subject_options_menu.dart';
import 'course_options_menu.dart';
import 'courses_view_model.dart';
import 'folder_entries.dart';
import 'resume_row.dart';

/// One folder: the folders inside it, then its courses. The folders unfold in
/// place, except those that have their own screen (see FolderScreens). The path
/// at the top leads to the folders that contain it, and "back" to the closest
/// one that has a screen.
///
/// Follows template B ("Écran ouvert") in DESIGN.md:
/// - Compact (< 1000 dp): full-bleed colored header for the folder, then
///   folder rows on [AppColors.page] and reading rows on [AppColors.paper].
/// - Wide (>= 1000 dp): 380 dp colored left column with art panel and large
///   title, reading rows on the right.
/// - Error: template F ([PosterMessage]) with a top bar keeping the back
///   action reachable.
///
/// Keep the constructor as it is: the router (lib/routing/router.dart)
/// calls it with the id taken from the path.
class CoursesScreen extends StatefulWidget {
  const CoursesScreen({super.key, required this.subjectId});

  /// Id of the folder shown.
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
      context.read<SubjectRepository>(),
      context.read<CourseRepository>(),
      context.read<BrowsingMemoryRepository>(),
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

    // The whole Scaffold is in the ListenableBuilder: the title (name of the
    // folder) and the body both depend on the ViewModel.
    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) {
        final backFolder = _viewModel.backFolder;
        // go_router only knows the root of the tab under this screen. Inside
        // another folder that has a screen, "back" is stopped here and opens
        // that folder instead.
        return PopScope(
          canPop: backFolder == null,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) _openFolder(backFolder?.id);
          },
          child: LayoutBuilder(
            builder: (context, constraints) {
              final isWide = constraints.maxWidth >= AppSizes.wideBreakpoint;
              final hasError = _viewModel.hasError;
              return Scaffold(
                backgroundColor: colors.paper,
                body: hasError
                    ? _buildError(context, isWide: isWide)
                    : isWide
                    ? _buildWideLayout(context)
                    : _buildCompactLayout(context),
                // Here and not in the body, so that the messages are shown
                // above it.
                bottomNavigationBar: hasError || isWide
                    ? null
                    : _buildNewCourseBlock(),
              );
            },
          ),
        );
      },
    );
  }

  /// Opens another folder (null: the root) in place of this one.
  void _openFolder(int? id) =>
      context.go(id == null ? Routes.courses : Routes.subjectCourses(id));

  /// Opens a folder of the path. One that only unfolds has no screen: it is
  /// shown unfolded, in the closest one that has, or at the root.
  void _openAncestor(Subject folder) {
    final shown = _viewModel.closestWithScreen(folder.id);
    if (shown?.id != folder.id) _viewModel.reveal(folder);
    _openFolder(shown?.id);
  }

  /// go (not push): the reader is a sub-route of this screen, so "back" returns
  /// here, wherever the course is.
  void _openCourse(CourseSummary course) =>
      context.go(Routes.courseReader(widget.subjectId, course.id));

  void _openNewCourse() => context.push(Routes.newCourseIn(widget.subjectId));

  Future<void> _addFolder() => showDialog<void>(
    context: context,
    builder: (context) => SubjectNameDialog(
      title: 'Nouveau dossier',
      confirmLabel: 'Créer',
      onConfirm: (name) =>
          _viewModel.addSubject(name, parentId: widget.subjectId),
    ),
  );

  Widget _buildNewCourseBlock() => PrimaryActionBlock(
    label: 'Nouveau cours',
    trailing: const Icon(Icons.add),
    // Disabled until the folder is known to exist.
    onPressed: _viewModel.subject == null ? null : _openNewCourse,
  );

  String get _title => _viewModel.subjectName ?? 'Cours';

  Color get _flatColor => ArtPanel.flatColorFor(widget.subjectId);

  Widget _buildHeader({required bool isWideColumn}) {
    final subject = _viewModel.subject;
    return ColoredHeader(
      title: _title,
      flatColor: _flatColor,
      artIndex: widget.subjectId,
      isWideColumn: isWideColumn,
      path: [
        if (subject != null) (name: 'Dossiers', onTap: () => _openFolder(null)),
        for (final ancestor in _viewModel.ancestors)
          (name: ancestor.name, onTap: () => _openAncestor(ancestor)),
      ],
      // The next actions on the open folder go in this menu.
      actions: [
        if (subject != null) ...[
          FlatIconButton(
            icon: Icons.create_new_folder_outlined,
            tooltip: 'Nouveau dossier',
            onPressed: _addFolder,
          ),
          SubjectOptionsMenu(
            subject: subject,
            actions: _viewModel,
            tooltip: 'Options du dossier',
            iconColor: AppColors.onFlat,
            // Both are already on this screen.
            canAdd: false,
            onDeleted: () {
              if (mounted) {
                _openFolder(_viewModel.closestWithScreen(subject.parentId)?.id);
              }
            },
          ),
        ],
      ],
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

    final resumeRow = _buildResumeRow();
    if (_rowCount == 0) {
      return CustomScrollView(
        slivers: [
          SliverToBoxAdapter(child: header),
          SliverToBoxAdapter(
            child: SafeArea(
              top: false,
              bottom: false,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [?resumeRow, _buildEmptyMessage(context)],
              ),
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
          sliver: SliverMainAxisGroup(
            slivers: [
              if (resumeRow != null) SliverToBoxAdapter(child: resumeRow),
              SliverList.builder(
                itemCount: _rowCount,
                itemBuilder: (context, index) => _buildRow(index),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildWideLayout(BuildContext context) {
    final Widget rightContent;
    if (_viewModel.isLoading) {
      rightContent = const Center(child: StatusRing());
    } else if (_rowCount == 0) {
      rightContent = SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [?_buildResumeRow(), _buildEmptyMessage(context)],
        ),
      );
    } else {
      final resumeRow = _buildResumeRow();
      rightContent = CustomScrollView(
        slivers: [
          if (resumeRow != null) SliverToBoxAdapter(child: resumeRow),
          SliverList.builder(
            itemCount: _rowCount,
            itemBuilder: (context, index) => _buildRow(index),
          ),
        ],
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
            child: Column(
              children: [
                Expanded(child: rightContent),
                _buildNewCourseBlock(),
              ],
            ),
          ),
        ),
      ],
    );
  }

  int get _rowCount => _viewModel.children.length + _viewModel.courses.length;

  /// The folders first, then the courses.
  Widget _buildRow(int index) {
    final children = _viewModel.children;
    return index < children.length
        ? _buildFolderRow(children[index])
        : _buildCourseRow(_viewModel.courses[index - children.length]);
  }

  Widget _buildFolderRow(Subject folder) {
    final hasOwnScreen = _viewModel.hasOwnScreen(folder);
    final isOpen = !hasOwnScreen && _viewModel.isOpen(folder);
    return FolderRow(
      key: ValueKey(folder.id),
      name: folder.name,
      artIndex: folder.id,
      onTap: () =>
          hasOwnScreen ? _openFolder(folder.id) : _viewModel.toggle(folder),
      trailing: SubjectOptionsMenu(
        subject: folder,
        actions: _viewModel,
        onFolderAdded: () => _viewModel.reveal(folder),
      ),
      isOpen: hasOwnScreen ? null : isOpen,
      entries: isOpen
          ? folderEntries(
              _viewModel,
              folder,
              openFolder: (folder) => _openFolder(folder.id),
              openCourse: _openCourse,
            )
          : const [],
    );
  }

  Widget _buildCourseRow(CourseSummary course) {
    return ReadingRow(
      title: course.title,
      subtitle: courseDetail(course),
      trailing: CourseOptionsMenu(
        course: course,
        actions: _viewModel,
        hasNoCards: _viewModel.hasNoCards(course),
      ),
      backgroundColor: AppColors.of(context).paper,
      showBottomHairline: true,
      onTap: () => _openCourse(course),
    );
  }

  /// The last course read, above the folders. Null if there is none.
  Widget? _buildResumeRow() => switch (_viewModel.lastCourse) {
    final course? when _viewModel.subject != null => ResumeRow(
      course: course,
      onTap: () => _openCourse(course),
    ),
    _ => null,
  };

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
            _viewModel.subject == null
                ? 'Ce dossier n’existe pas.'
                : 'Ce dossier est vide.\nAjoutez un cours ou un dossier.',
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
