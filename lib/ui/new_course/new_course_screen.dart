import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../data/repositories/page_repository.dart';
import '../../data/repositories/subject_repository.dart';
import '../../data/services/background/generation_background.dart';
import '../../domain/models/ai_request.dart';
import '../../domain/use_cases/course_generator.dart';
import '../../routing/router.dart';
import '../core/design/action_block.dart';
import '../core/design/app_colors.dart';
import '../core/design/app_sizes.dart';
import '../core/design/app_text.dart';
import '../core/design/art_panel.dart';
import '../core/design/choice_row.dart';
import '../core/design/colored_header.dart';
import '../core/design/status_line.dart';
import '../core/leave_guard.dart';
import '../core/snack_bars.dart';
import '../subjects/subject_name_dialog.dart';
import 'new_course_view_model.dart';
import 'notification_question.dart';

/// Choice of the subject and of the pages, then sending to the AI.
///
/// Follows template C ("Formulaire ou tâche") in DESIGN.md:
/// - Compact (< 1000 dp): colored header scrolling with the form on [AppColors.paper],
///   primary action block anchored at the bottom.
/// - Wide (>= 1000 dp): 380 dp colored left column with art panel and large
///   title, form and primary action block on the right.
class NewCourseScreen extends StatefulWidget {
  const NewCourseScreen({super.key});

  @override
  State<NewCourseScreen> createState() => _NewCourseScreenState();
}

class _NewCourseScreenState extends State<NewCourseScreen> {
  static const int _artIndex = 0;

  late final NewCourseViewModel _viewModel;

  @override
  void initState() {
    super.initState();
    _viewModel = NewCourseViewModel(
      context.read<SubjectRepository>(),
      context.read<PageRepository>(),
      context.read<CourseGenerator>(),
    );
    // After the first frame: a message cannot be shown before.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _run(_viewModel.recoverPhotos);
    });
  }

  @override
  void dispose() {
    _viewModel.dispose();
    super.dispose();
  }

  /// Runs an action of the ViewModel and shows its message, if any.
  Future<void> _run(Future<String?> Function() action) async {
    final messenger = ScaffoldMessenger.of(context);
    final error = await action();
    if (error != null) showMessage(messenger, error);
  }

  Future<void> _addSubject() => showDialog<void>(
    context: context,
    builder: (context) => SubjectNameDialog(
      title: 'Nouvelle matière',
      confirmLabel: 'Créer',
      onConfirm: _viewModel.addSubject,
    ),
  );

  Future<void> _send() async {
    final messenger = ScaffoldMessenger.of(context);
    final (:id, :error) = await _viewModel.send();
    if (error != null) showMessage(messenger, error);
    if (id == null || !mounted) return;
    // The generation is already running: the answer changes nothing for it.
    await askForNotifications(context, context.read<GenerationBackground>());
    if (!mounted) return;
    // Replaces this screen: "back" must not return to pages already sent.
    context.pushReplacement(Routes.generation(id));
  }

  /// Leaving would lose the pages: asks first.
  Future<bool> _confirmLeaving() async {
    if (_viewModel.isSending) return false;
    final leave = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: const Text('Quitter sans envoyer ?'),
        content: const Text('Les pages ajoutées ici seront oubliées.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Rester'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Quitter'),
          ),
        ],
      ),
    );
    return leave == true;
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);

    return ListenableBuilder(
      listenable: _viewModel,
      // LeaveGuard: asks before leaving when there are pages to lose.
      builder: (context, _) => LeaveGuard(
        hasWorkToLose: _viewModel.files.isNotEmpty || _viewModel.isSending,
        confirmLeaving: _confirmLeaving,
        onLeave: () => context.pop(),
        child: Scaffold(
          backgroundColor: colors.paper,
          body: LayoutBuilder(
            builder: (context, constraints) {
              final isWide = constraints.maxWidth >= AppSizes.wideBreakpoint;
              if (isWide) {
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ColoredHeader(
                      title: 'Nouveau cours',
                      flatColor: ArtPanel.flatColorFor(_artIndex),
                      artIndex: _artIndex,
                      isWideColumn: true,
                    ),
                    Expanded(
                      child: Column(
                        children: [
                          Expanded(
                            child: SafeArea(
                              left: false,
                              bottom: false,
                              child: _buildPages(includeHeader: false),
                            ),
                          ),
                          _buildSendButton(),
                        ],
                      ),
                    ),
                  ],
                );
              }

              return Column(
                children: [
                  Expanded(child: _buildPages(includeHeader: true)),
                  _buildSendButton(),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildSendButton() {
    final colors = AppColors.of(context);
    return PrimaryActionBlock(
      label: _viewModel.isSending ? 'Envoi...' : 'Envoyer',
      isBottomOfScreen: true,
      onPressed: _viewModel.canSend ? _send : null,
      trailing: _viewModel.isSending
          ? StatusRing(
              size: AppSizes.actionIconSize,
              strokeWidth: AppSizes.statusRingStroke,
              color: colors.actionDisabledForeground,
            )
          : const Icon(Icons.auto_awesome_outlined),
    );
  }

  Widget _buildPages({required bool includeHeader}) {
    final colors = AppColors.of(context);
    final files = _viewModel.files;
    final pdfName = _viewModel.pdfName;
    final canEdit = !_viewModel.isSending;

    // The list can be reordered by dragging the handle of a photo. Header and
    // footer scroll with it, but do not move.
    return ReorderableListView.builder(
      padding: EdgeInsets.zero,
      header: _buildHeader(includeColoredHeader: includeHeader),
      footer: _buildFooter(),
      // We draw our own handle: by default a long press is needed on Android,
      // and nothing shows it.
      buildDefaultDragHandles: false,
      proxyDecorator: (child, index, animation) => Material(
        color: colors.paper,
        elevation: 0,
        child: DecoratedBox(
          decoration: BoxDecoration(
            border: Border.symmetric(
              horizontal: BorderSide(
                color: colors.ink,
                width: AppSizes.fieldUnderline,
              ),
            ),
          ),
          child: child,
        ),
      ),
      itemCount: files.length,
      onReorderItem: _viewModel.moveFile,
      itemBuilder: (context, index) {
        final file = files[index];
        return _PageRow(
          // The key tells Flutter which photo is which when they move.
          key: ObjectKey(file),
          file: file,
          index: index,
          pdfName: pdfName,
          canEdit: canEdit,
          canReorder: files.length > 1,
          onRemove: () => _viewModel.removeFile(file),
        );
      },
    );
  }

  Widget _buildHeader({required bool includeColoredHeader}) {
    final colors = AppColors.of(context);
    final canEdit = !_viewModel.isSending;
    final hintText = _viewModel.subjectHint;
    final hint = hintText == null
        ? null
        : Text(
            hintText,
            style: AppText.heading.copyWith(color: colors.inkSoft),
          );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (includeColoredHeader)
          ColoredHeader(
            title: 'Nouveau cours',
            flatColor: ArtPanel.flatColorFor(_artIndex),
            artIndex: _artIndex,
          ),
        Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSizes.pageMargin,
            vertical: AppSizes.spaceM,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Expanded(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(
                    minHeight: AppSizes.fieldMinHeight,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Matière',
                        style: AppText.small.copyWith(color: colors.inkSoft),
                      ),
                      DropdownButtonFormField<int>(
                        // initialValue is only read once: a new key starts the
                        // field again when a subject has just been created.
                        key: ValueKey(_viewModel.subjectId),
                        initialValue: _viewModel.subjectId,
                        isExpanded: true,
                        // Without any subject, the field is disabled.
                        hint: hint,
                        disabledHint: hint,
                        itemHeight: null,
                        dropdownColor: colors.paper,
                        borderRadius: BorderRadius.zero,
                        style: AppText.heading.copyWith(
                          color: canEdit ? colors.ink : colors.disabledContent,
                        ),
                        icon: Icon(
                          Icons.keyboard_arrow_down,
                          size: AppSizes.iconSize,
                          color: canEdit ? colors.ink : colors.disabledContent,
                        ),
                        decoration: const InputDecoration(
                          constraints: BoxConstraints(
                            minHeight: AppSizes.minTouchTarget,
                          ),
                          contentPadding: EdgeInsets.only(
                            top: AppSizes.spaceXs,
                            bottom: AppSizes.spaceS,
                          ),
                        ),
                        selectedItemBuilder: (context) => [
                          for (final subject in _viewModel.subjects)
                            Align(
                              alignment: Alignment.centerLeft,
                              child: Text(
                                subject.name,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: AppText.heading.copyWith(
                                  color: canEdit
                                      ? colors.ink
                                      : colors.disabledContent,
                                ),
                              ),
                            ),
                        ],
                        items: [
                          for (final subject in _viewModel.subjects)
                            DropdownMenuItem(
                              value: subject.id,
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  minHeight: AppSizes.menuRowMinHeight,
                                ),
                                child: Align(
                                  alignment: Alignment.centerLeft,
                                  child: Text(
                                    subject.name,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: AppText.menuItem.copyWith(
                                      color: colors.ink,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                        ],
                        onChanged: _viewModel.isSending
                            ? null
                            : _viewModel.selectSubject,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: AppSizes.spaceS),
              IconButton(
                onPressed: _viewModel.isSending ? null : _addSubject,
                icon: const Icon(Icons.create_new_folder_outlined),
                tooltip: 'Nouvelle matière',
              ),
            ],
          ),
        ),
        _Hairline(color: colors.line),
        ChoiceRow(
          items: [
            ChoiceItem(
              icon: Icons.photo_camera_outlined,
              label: 'Photo',
              onPressed: _viewModel.canAddPhotos
                  ? () => _run(_viewModel.takePhoto)
                  : null,
            ),
            ChoiceItem(
              icon: Icons.photo_library_outlined,
              label: 'Galerie',
              onPressed: _viewModel.canAddPhotos
                  ? () => _run(_viewModel.choosePhotos)
                  : null,
            ),
            ChoiceItem(
              icon: Icons.picture_as_pdf_outlined,
              label: 'PDF',
              onPressed: _viewModel.canAddPdf
                  ? () => _run(_viewModel.choosePdf)
                  : null,
            ),
          ],
        ),
        _Hairline(color: colors.line),
      ],
    );
  }

  Widget _buildFooter() {
    final colors = AppColors.of(context);
    final toPrepare = _viewModel.toPrepare;
    if (toPrepare > 0) {
      return StatusLine(
        label:
            'Préparation des photos ($toPrepare '
            '${toPrepare == 1 ? 'restante' : 'restantes'})...',
      );
    }
    final count = _viewModel.files.length;
    if (_viewModel.pdfName != null || count == 1) {
      return const SizedBox.shrink();
    }
    final isEmpty = count == 0;
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: AppSizes.pageMargin,
        vertical: isEmpty ? AppSizes.spaceXl : AppSizes.spaceL,
      ),
      child: Align(
        alignment: Alignment.centerLeft,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: AppSizes.maxReadingWidth),
          child: Text(
            isEmpty ? 'Ajoutez les photos du cours, ou un seul PDF.' : 'Faites glisser les poignées pour mettre les pages dans l’ordre.',
            style: isEmpty
                ? AppText.heading.copyWith(color: colors.ink)
                : AppText.small.copyWith(color: colors.inkSoft),
          ),
        ),
      ),
    );
  }
}

class _Hairline extends StatelessWidget {
  const _Hairline({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: color,
      child: const SizedBox(height: AppSizes.hairline, width: double.infinity),
    );
  }
}

class _PageRow extends StatelessWidget {
  const _PageRow({
    super.key,
    required this.file,
    required this.index,
    required this.pdfName,
    required this.canEdit,
    required this.canReorder,
    required this.onRemove,
  });

  final AiFile file;
  final int index;
  final String? pdfName;
  final bool canEdit;
  final bool canReorder;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    final isPdf = pdfName != null;

    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.paper,
        border: Border(
          bottom: BorderSide(color: colors.line, width: AppSizes.hairline),
        ),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: AppSizes.rowMinHeight),
        child: Padding(
          padding: EdgeInsets.only(
            left: isPdf ? AppSizes.pageMargin : AppSizes.spaceNone,
            right: AppSizes.spaceS,
            top: isPdf ? AppSizes.spaceM : AppSizes.spaceNone,
            bottom: isPdf ? AppSizes.spaceM : AppSizes.spaceNone,
          ),
          child: Row(
            children: [
              if (isPdf)
                Icon(
                  Icons.picture_as_pdf_outlined,
                  size: AppSizes.iconSize,
                  color: canEdit ? colors.ink : colors.disabledContent,
                )
              else
                _Thumbnail(file),
              const SizedBox(width: AppSizes.spaceM),
              Expanded(
                child: Text(
                  pdfName ?? 'Page ${index + 1}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.strong.copyWith(
                    color: canEdit ? colors.ink : colors.disabledContent,
                  ),
                ),
              ),
              const SizedBox(width: AppSizes.spaceS),
              IconButton(
                onPressed: canEdit ? onRemove : null,
                icon: const Icon(Icons.delete_outline),
                tooltip: isPdf
                    ? 'Retirer le PDF'
                    : 'Retirer la page ${index + 1}',
              ),
              if (canReorder) ...[
                const SizedBox(width: AppSizes.spaceS),
                ReorderableDragStartListener(
                  index: index,
                  enabled: canEdit,
                  child: SizedBox.square(
                    dimension: AppSizes.minTouchTarget,
                    child: Center(
                      child: Icon(
                        Icons.drag_handle,
                        size: AppSizes.iconSize,
                        color: canEdit ? colors.ink : colors.disabledContent,
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _Thumbnail extends StatefulWidget {
  const _Thumbnail(this.file);

  final AiFile file;

  @override
  State<_Thumbnail> createState() => _ThumbnailState();
}

class _ThumbnailState extends State<_Thumbnail> {
  ImageProvider? _image;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final width =
        AppSizes.thumbnailWidth * MediaQuery.devicePixelRatioOf(context);
    _image?.evict();
    // Decoded small: a full page would take 14 MB of memory.
    _image = ResizeImage(MemoryImage(widget.file.bytes), width: width.round());
  }

  @override
  void dispose() {
    // Flutter keeps the images already shown, and with them the whole photo.
    // The page is removed or the screen closed: no longer needed.
    _image?.evict();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Image(
      image: _image!,
      width: AppSizes.thumbnailWidth,
      height: AppSizes.thumbnailHeight,
      fit: BoxFit.cover,
      // "Page 1" next to it is enough for a screen reader.
      excludeFromSemantics: true,
    );
  }
}
