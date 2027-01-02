import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../data/repositories/course_repository.dart';
import '../../data/repositories/subject_repository.dart';
import '../../domain/models/course_summary.dart';
import '../../domain/models/document_kind.dart';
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
import '../core/document_kind_name.dart';
import '../core/snack_bars.dart';
import '../generation/create_cards.dart';
import '../note_export/course_export.dart';
import '../subjects/subject_name_dialog.dart';
import '../subjects/subject_options_menu.dart';
import '../subjects/subject_picker_screen.dart';
import 'course_kind_dialog.dart';
import 'courses_view_model.dart';
import 'folder_positions.dart';

/// Choices of the menu of a course.
enum _CourseAction {
  review,
  createCards,
  export,
  rename,
  move,
  changeKind,
  delete,
}

/// One folder: the folders inside it, then its courses. The path at the top
/// leads to the folders that contain it, and "back" to its parent.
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

  /// On the list only, and not on the ring shown before it: a position is
  /// restored when the list appears.
  static const _listKey = PageStorageKey<String>('list');

  late final CoursesViewModel _viewModel;
  late final PageStorageBucket _position;

  @override
  void initState() {
    super.initState();
    // Inside the State, the constructor's values are reached with widget.
    _viewModel = CoursesViewModel(
      widget.subjectId,
      context.read<CourseRepository>(),
      context.read<SubjectRepository>(),
    );
    _position = FolderPositions.of(context, widget.subjectId);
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
        final parentId = _viewModel.subject?.parentId;
        // go_router only knows the root of the tab under this screen. Inside
        // another folder, "back" is stopped here and opens the parent instead.
        return PopScope(
          canPop: parentId == null,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) _openFolder(parentId);
          },
          child: LayoutBuilder(
            builder: (context, constraints) {
              final isWide = constraints.maxWidth >= AppSizes.wideBreakpoint;
              final hasError = _viewModel.hasError;
              return Scaffold(
                backgroundColor: colors.paper,
                body: PageStorage(
                  bucket: _position,
                  child: hasError
                      ? _buildError(context, isWide: isWide)
                      : isWide
                      ? _buildWideLayout(context)
                      : _buildCompactLayout(context),
                ),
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
          (name: ancestor.name, onTap: () => _openFolder(ancestor.id)),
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
            canImport: true,
            onDeleted: () {
              if (mounted) _openFolder(subject.parentId);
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

    if (_rowCount == 0) {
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
      key: _listKey,
      slivers: [
        SliverToBoxAdapter(child: header),
        SliverSafeArea(
          top: false,
          bottom: false,
          sliver: SliverList.builder(
            itemCount: _rowCount,
            itemBuilder: (context, index) => _buildRow(index),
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
      rightContent = SingleChildScrollView(child: _buildEmptyMessage(context));
    } else {
      rightContent = ListView.builder(
        key: _listKey,
        padding: EdgeInsets.zero,
        itemCount: _rowCount,
        itemBuilder: (context, index) => _buildRow(index),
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

  Widget _buildFolderRow(Subject folder) => FolderRow(
    name: folder.name,
    artIndex: folder.id,
    onTap: () {
      FolderPositions.forget(context, folder.id);
      _openFolder(folder.id);
    },
    trailing: SubjectOptionsMenu(subject: folder, actions: _viewModel),
  );

  Widget _buildCourseRow(CourseSummary course) {
    return ReadingRow(
      title: course.title,
      // Most documents are courses: only the others say what they are.
      subtitle: course.kind.isCorrection ? documentKindName(course.kind) : null,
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
          case _CourseAction.createCards:
            createCards(context, courseId: course.id, title: course.title);
          case _CourseAction.export:
            exportCourse(context, courseId: course.id);
          case _CourseAction.rename:
            _renameCourse(course);
          case _CourseAction.move:
            _moveCourse(course);
          case _CourseAction.changeKind:
            _changeKind(course);
          case _CourseAction.delete:
            _deleteCourse(course);
        }
      },
      itemBuilder: (context) => [
        const PopupMenuItem(
          value: _CourseAction.review,
          child: Text('Réviser'),
        ),
        if (_viewModel.hasNoCards(course))
          const PopupMenuItem(
            value: _CourseAction.createCards,
            child: Text('Créer les fiches'),
          ),
        const PopupMenuItem(
          value: _CourseAction.export,
          child: Text('Exporter en Markdown'),
        ),
        const PopupMenuItem(
          value: _CourseAction.rename,
          child: Text('Renommer'),
        ),
        const PopupMenuItem(value: _CourseAction.move, child: Text('Déplacer')),
        const PopupMenuItem(
          value: _CourseAction.changeKind,
          child: Text('Changer le type'),
        ),
        const PopupMenuItem(
          value: _CourseAction.delete,
          child: Text('Supprimer'),
        ),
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

  Future<void> _moveCourse(CourseSummary course) => SubjectPickerScreen.open(
    context,
    SubjectPickerScreen(
      title: 'Déplacer',
      confirmLabel: 'Déplacer ici',
      confirmIcon: Icons.drive_file_move_outlined,
      artIndex: course.subjectId,
      initialId: course.subjectId,
      mustChange: true,
      // Never null: the root is not proposed.
      onConfirm: (id) => _viewModel.moveCourse(course, id!),
    ),
  );

  Future<void> _changeKind(CourseSummary course) async {
    final kind = await showDialog<DocumentKind>(
      context: context,
      builder: (context) => CourseKindDialog(course),
    );
    if (kind == null || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    final error = await _viewModel.changeKind(course, kind);
    if (error != null) showMessage(messenger, error);
  }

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
