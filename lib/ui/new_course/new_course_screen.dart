import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../data/repositories/page_repository.dart';
import '../../data/repositories/subject_repository.dart';
import '../../data/services/background/generation_background.dart';
import '../../domain/models/ai_request.dart';
import '../../domain/models/document_kind.dart';
import '../../domain/models/generation_output.dart';
import '../../domain/use_cases/course_generator.dart';
import '../../routing/router.dart';
import '../core/design/action_block.dart';
import '../core/design/app_colors.dart';
import '../core/design/app_sizes.dart';
import '../core/design/app_text.dart';
import '../core/design/art_panel.dart';
import '../core/design/choice_row.dart';
import '../core/design/colored_header.dart';
import '../core/design/photo_thumbnail.dart';
import '../core/design/pick_field.dart';
import '../core/design/select_field.dart';
import '../core/design/status_line.dart';
import '../core/document_kind_name.dart';
import '../core/leave_guard.dart';
import '../core/snack_bars.dart';
import '../subjects/subject_picker_screen.dart';
import 'new_course_view_model.dart';
import 'notification_question.dart';

/// Choice of the folder, of the kind of document and of its pages, then sending
/// to the AI.
///
/// Follows template C ("Formulaire ou tâche") in DESIGN.md:
/// - Compact (< 1000 dp): colored header scrolling with the form on [AppColors.paper],
///   primary action block anchored at the bottom.
/// - Wide (>= 1000 dp): 380 dp colored left column with art panel and large
///   title, form and primary action block on the right.
class NewCourseScreen extends StatefulWidget {
  const NewCourseScreen({super.key, this.subjectId});

  /// The folder selected at first: the one the user comes from.
  final int? subjectId;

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
      subjectId: widget.subjectId,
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

  Future<void> _chooseSubject() => SubjectPickerScreen.open(
    context,
    SubjectPickerScreen(
      title: 'Choisir un dossier',
      confirmLabel: 'Choisir ce dossier',
      confirmIcon: Icons.check,
      artIndex: _artIndex,
      initialId: _viewModel.subjectId,
      onConfirm: (id) async {
        _viewModel.selectSubject(id);
        return null;
      },
    ),
  );

  Future<void> _send() async {
    final messenger = ScaffoldMessenger.of(context);
    final (:id, :error) = await _viewModel.send();
    if (error != null) showMessage(messenger, error);
    if (id == null || !mounted) return;
    // The generation is already running: the answer changes nothing for it.
    await askForNotifications(
      context,
      context.read<GenerationBackground>(),
      isCorrection: _viewModel.kind.isCorrection,
    );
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

  String get _title => switch (_viewModel.kind) {
    DocumentKind.course => 'Nouveau cours',
    DocumentKind.exam => 'Nouvelle annale',
    DocumentKind.exercises => 'Nouveau TD',
  };

  /// What to do when there is no page yet.
  String get _emptyText => switch (_viewModel.kind) {
    DocumentKind.course => 'Ajoutez les photos du cours, ou un seul PDF.',
    DocumentKind.exam => 'Ajoutez les photos d’un seul sujet, ou son PDF.',
    DocumentKind.exercises =>
      'Ajoutez les photos d’une seule feuille, ou son PDF.',
  };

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
                      title: _title,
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
          key: ObjectKey(file.original),
          file: file,
          index: index,
          pdfName: pdfName,
          canEdit: canEdit,
          canReorder: files.length > 1,
          shownTurns: _viewModel.shownTurns(file),
          onTurn: () => _run(() => _viewModel.turnPhoto(file)),
          onRemove: () => _viewModel.removeFile(file),
        );
      },
    );
  }

  Widget _buildHeader({required bool includeColoredHeader}) {
    final colors = AppColors.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (includeColoredHeader)
          ColoredHeader(
            title: _title,
            flatColor: ArtPanel.flatColorFor(_artIndex),
            artIndex: _artIndex,
          ),
        PickField(
          label: 'Dossier',
          value: _viewModel.subjectName,
          hint: _viewModel.subjectHint,
          detail: _viewModel.parentPath,
          onTap: _viewModel.isSending ? null : _chooseSubject,
        ),
        _Hairline(color: colors.line),
        const SizedBox(height: AppSizes.spaceM),
        SelectField<DocumentKind>(
          label: 'Type de document',
          options: [
            for (final kind in DocumentKind.values)
              (kind, documentKindName(kind)),
          ],
          selected: _viewModel.kind,
          onChanged: _viewModel.canChooseKind ? _viewModel.selectKind : null,
        ),
        const SizedBox(height: AppSizes.spaceM),
        SelectField<GenerationOutput>(
          label: 'À créer',
          options: [
            (
              GenerationOutput.textAndCards,
              _viewModel.kind.isCorrection
                  ? 'Corrigé et fiches'
                  : 'Cours et fiches',
            ),
            (
              GenerationOutput.textOnly,
              _viewModel.kind.isCorrection ? 'Corrigé seul' : 'Cours seul',
            ),
            (GenerationOutput.cardsOnly, 'Fiches seules'),
          ],
          selected: _viewModel.output,
          onChanged: _viewModel.canChooseKind ? _viewModel.selectOutput : null,
        ),
        // Apart from the next blocks: glued, both would look like one grid.
        const SizedBox(height: AppSizes.spaceL),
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
            isEmpty ? _emptyText : 'Faites glisser les poignées pour mettre les pages dans l’ordre.',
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
    required this.shownTurns,
    required this.onTurn,
    required this.onRemove,
  });

  final AiFile file;
  final int index;
  final String? pdfName;
  final bool canEdit;
  final bool canReorder;
  final int shownTurns;
  final VoidCallback onTurn;
  final VoidCallback onRemove;

  /// Width kept for "Page 12". With less, the buttons go under it.
  static const double _labelMinWidth = 72;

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
          child: LayoutBuilder(
            builder: (context, constraints) {
              final label = Text(
                pdfName ?? 'Page ${index + 1}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppText.strong.copyWith(
                  color: canEdit ? colors.ink : colors.disabledContent,
                ),
              );
              final buttons = _buildButtons(colors);
              const spaced = AppSizes.minTouchTarget + AppSizes.spaceS;
              final labelWidth =
                  constraints.maxWidth -
                  AppSizes.thumbnailWidth -
                  AppSizes.spaceM -
                  spaced * (canReorder ? 3 : 2);
              final isNarrow =
                  !isPdf &&
                  labelWidth <
                      MediaQuery.textScalerOf(context).scale(_labelMinWidth);
              return Row(
                children: [
                  if (isPdf)
                    Icon(
                      Icons.picture_as_pdf_outlined,
                      size: AppSizes.iconSize,
                      color: canEdit ? colors.ink : colors.disabledContent,
                    )
                  else
                    PhotoThumbnail(file, quarterTurns: shownTurns),
                  const SizedBox(width: AppSizes.spaceM),
                  Expanded(
                    child: isNarrow
                        ? Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [label, buttons],
                          )
                        : label,
                  ),
                  if (!isNarrow) ...[
                    const SizedBox(width: AppSizes.spaceS),
                    buttons,
                  ],
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildButtons(AppColors colors) {
    final isPdf = pdfName != null;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (!isPdf) ...[
          IconButton(
            onPressed: canEdit ? onTurn : null,
            icon: const Icon(Icons.rotate_90_degrees_cw_outlined),
            tooltip: 'Pivoter la page ${index + 1}',
          ),
          const SizedBox(width: AppSizes.spaceS),
        ],
        IconButton(
          onPressed: canEdit ? onRemove : null,
          icon: const Icon(Icons.delete_outline),
          tooltip: isPdf ? 'Retirer le PDF' : 'Retirer la page ${index + 1}',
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
    );
  }
}
