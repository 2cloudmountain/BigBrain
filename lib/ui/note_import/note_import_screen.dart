import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../data/repositories/note_import_repository.dart';
import '../../data/repositories/subject_repository.dart';
import '../../domain/notes/note_import.dart';
import '../../routing/router.dart';
import '../core/design/action_block.dart';
import '../core/design/app_colors.dart';
import '../core/design/app_sizes.dart';
import '../core/design/app_text.dart';
import '../core/design/choice_row.dart';
import '../core/design/header_layout.dart';
import '../core/design/pick_field.dart';
import '../core/design/poster_message.dart';
import '../core/design/reading_row.dart';
import '../core/design/select_row.dart';
import '../core/design/status_line.dart';
import '../core/leave_guard.dart';
import '../core/snack_bars.dart';
import '../subjects/subject_picker_screen.dart';
import 'conflict_dialog.dart';
import 'name_list_dialog.dart';
import 'note_import_view_model.dart';

/// Imports Obsidian notes: choice, reading, summary, then the result.
///
/// Follows template C ("Formulaire ou tâche") in DESIGN.md, and template F for
/// the result. Nothing is saved before "Importer".
class NoteImportScreen extends StatefulWidget {
  const NoteImportScreen({super.key, this.subjectId});

  /// The folder the user comes from; null: the root.
  final int? subjectId;

  @override
  State<NoteImportScreen> createState() => _NoteImportScreenState();
}

class _NoteImportScreenState extends State<NoteImportScreen> {
  static const int _artIndex = 0;

  late final NoteImportViewModel _viewModel;

  @override
  void initState() {
    super.initState();
    _viewModel = NoteImportViewModel(
      context.read<NoteImportRepository>(),
      context.read<SubjectRepository>(),
      destinationId: widget.subjectId,
    );
  }

  @override
  void dispose() {
    _viewModel.dispose();
    super.dispose();
  }

  Future<void> _run(Future<String?> Function() action) async {
    final messenger = ScaffoldMessenger.of(context);
    final message = await action();
    if (message != null) showMessage(messenger, message);
  }

  /// Returns true if a folder was chosen.
  Future<bool> _chooseDestination({required bool allowsRoot}) async {
    var isChosen = false;
    await SubjectPickerScreen.open(
      context,
      SubjectPickerScreen(
        title: 'Importer dans',
        confirmLabel: 'Choisir ce dossier',
        confirmIcon: Icons.check,
        artIndex: _artIndex,
        initialId: _viewModel.destinationId,
        allowsRoot: allowsRoot,
        onConfirm: (id) async {
          await _viewModel.selectDestination(id);
          isChosen = true;
          return null;
        },
      ),
    );
    return isChosen;
  }

  Future<void> _chooseFiles() async {
    // A course needs a folder, and files do not bring one.
    if (!_viewModel.canReceiveFiles &&
        !await _chooseDestination(allowsRoot: false)) {
      return;
    }
    if (mounted) await _run(_viewModel.chooseFiles);
  }

  Future<void> _import() async {
    final messenger = ScaffoldMessenger.of(context);
    ConflictChoice? choice;
    var conflicts = _viewModel.plan?.conflicts.length ?? 0;
    while (true) {
      if (conflicts > 0) {
        choice = await showDialog<ConflictChoice>(
          context: context,
          builder: (context) => ConflictDialog(count: conflicts),
        );
        if (choice == null || !mounted) return;
      }
      final (:needsChoice, :error) = await _viewModel.save(choice);
      if (error != null) showMessage(messenger, error);
      if (!needsChoice || !mounted) return;
      // A course appeared since the summary: the question is asked now.
      conflicts = _viewModel.plan?.conflicts.length ?? 0;
      if (conflicts == 0) return;
    }
  }

  Future<bool> _confirmLeaving() async {
    // A few seconds at most, and it cannot be stopped in the middle.
    if (_viewModel.stage == NoteImportStage.saving) return false;
    final leave = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: const Text('Quitter sans importer\u00A0?'),
        content: const Text('Rien n’a encore été enregistré.'),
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

  Future<void> _openFolders() async {
    // go closes all the screens: one of them may hold work not saved.
    if (!await LeaveGuard.confirmLeavingAll() || !mounted) return;
    final id = _viewModel.destinationId;
    context.go(id == null ? Routes.courses : Routes.subjectCourses(id));
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) => LeaveGuard(
        hasWorkToLose: _viewModel.hasWorkToLose,
        confirmLeaving: _confirmLeaving,
        onLeave: () => context.pop(),
        child: _viewModel.stage == NoteImportStage.done
            ? _buildResult(context, _viewModel.result!)
            : HeaderLayout(
                title: 'Importer des notes',
                artIndex: _artIndex,
                bottomBar: _buildBottomAction(context),
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: switch (_viewModel.stage) {
                      NoteImportStage.choosing => _buildChoice(context),
                      NoteImportStage.reading => _buildReading(context),
                      _ => _buildSummary(context),
                    },
                  ),
                ),
              ),
      ),
    );
  }

  Widget? _buildBottomAction(BuildContext context) {
    switch (_viewModel.stage) {
      case NoteImportStage.reading:
        return PrimaryActionBlock(
          label: 'Annuler',
          trailing: const Icon(Icons.close),
          isBottomOfScreen: true,
          onPressed: _viewModel.cancelReading,
        );
      case NoteImportStage.summary:
        return PrimaryActionBlock(
          label: 'Importer',
          trailing: const Icon(Icons.file_download_outlined),
          isBottomOfScreen: true,
          onPressed: _viewModel.canSave ? _import : null,
        );
      case NoteImportStage.saving:
        return PrimaryActionBlock(
          label: 'Import...',
          trailing: StatusRing(
            size: AppSizes.actionIconSize,
            color: AppColors.of(context).actionDisabledForeground,
          ),
          isBottomOfScreen: true,
          onPressed: null,
        );
      case NoteImportStage.choosing || NoteImportStage.done:
        return null;
    }
  }

  Widget _buildDestination({required bool allowsRoot}) => PickField(
    label: 'Importer dans',
    value: _viewModel.destinationName,
    detail: _viewModel.destinationDetail,
    onTap: _viewModel.stage == NoteImportStage.saving
        ? null
        : () => _chooseDestination(allowsRoot: allowsRoot),
  );

  List<Widget> _buildChoice(BuildContext context) => [
    _buildDestination(allowsRoot: true),
    ChoiceRow(
      items: [
        ChoiceItem(
          icon: Icons.description_outlined,
          label: 'Des fichiers',
          onPressed: _chooseFiles,
        ),
        ChoiceItem(
          icon: Icons.folder_outlined,
          label: 'Un dossier',
          onPressed: () => _run(_viewModel.chooseFolder),
        ),
      ],
    ),
    _buildText(
      context,
      'Des notes Obsidian ou tout autre fichier .md. Avec un dossier, tous ses '
      'sous-dossiers sont recréés.\n\n'
      'L’import est gratuit\u00A0: l’IA n’est pas utilisée.',
    ),
  ];

  List<Widget> _buildReading(BuildContext context) {
    final total = _viewModel.totalCount;
    return [
      StatusLine(
        label: 'Lecture des notes',
        subtitle: total == null
            ? 'Exploration du dossier'
            : '${_viewModel.doneCount} sur $total',
        backgroundColor: AppColors.of(context).paper,
        showBottomHairline: true,
      ),
      _buildText(context, 'Rien n’est encore enregistré.'),
    ];
  }

  List<Widget> _buildSummary(BuildContext context) {
    final colors = AppColors.of(context);
    final plan = _viewModel.plan;
    final folderName = _viewModel.folderName;
    final images = _viewModel.missingImages;
    final skipped = _viewModel.skipped;
    final newFolders = plan?.newFolders.map((f) => f.label).toList() ?? [];
    final merged = plan?.mergedFolders.map((f) => f.label).toList() ?? [];
    final conflicts = plan?.conflicts.length ?? 0;
    return [
      _buildDestination(allowsRoot: folderName != null),
      if (folderName != null) ...[
        Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSizes.pageMargin,
            AppSizes.spaceS,
            AppSizes.pageMargin,
            AppSizes.spaceS,
          ),
          child: Text(
            _viewModel.canExcludeFolder
                ? 'Dossier choisi\u00A0: $folderName'
                : 'Le dossier «\u00A0$folderName\u00A0» sera créé, car il '
                      'contient directement des notes.',
            style: AppText.small.copyWith(color: colors.inkSoft),
          ),
        ),
        if (_viewModel.canExcludeFolder)
          SelectRow<bool>(
            options: const [
              (false, 'Seulement son contenu'),
              (true, 'Le dossier aussi'),
            ],
            selected: _viewModel.includesFolder,
            onChanged: (value) {
              if (_viewModel.stage == NoteImportStage.summary) {
                _viewModel.setIncludesFolder(value);
              }
            },
          ),
      ],
      if (folderName == null && !_viewModel.canReceiveFiles)
        _buildText(context, 'Choisissez un dossier pour ces notes.')
      else if (plan == null)
        const Padding(
          padding: EdgeInsets.all(AppSizes.spaceXl),
          child: Center(child: StatusRing()),
        )
      else ...[
        if (newFolders.isNotEmpty)
          _buildListRow(
            newFolders.length == 1
                ? '1 dossier à créer'
                : '${newFolders.length} dossiers à créer',
            newFolders,
          ),
        if (merged.isNotEmpty)
          _buildListRow(
            merged.length == 1
                ? '1 dossier déjà là, complété'
                : '${merged.length} dossiers déjà là, complétés',
            merged,
          ),
        _buildListRow(
          plan.courses.isEmpty
              ? 'Aucun cours à importer'
              : '${plan.courses.length} cours',
          [
            for (final course in plan.courses)
              [
                if (course.folder.label.isNotEmpty) course.folder.label,
                course.title,
              ].join(' / '),
          ],
          subtitle: switch (conflicts) {
            0 => '',
            1 => 'dont 1 déjà présent',
            _ => 'dont $conflicts déjà présents',
          },
        ),
      ],
      if (images.isNotEmpty)
        _buildListRow(
          images.length == 1
              ? '1 image non importée'
              : '${images.length} images non importées',
          images,
          subtitle: 'Leur nom restera dans le texte.',
        ),
      if (skipped.isNotEmpty)
        _buildListRow(
          skipped.length == 1
              ? '1 fichier ne sera pas importé'
              : '${skipped.length} fichiers ne seront pas importés',
          skipped.map(_skippedText).toList(),
          subtitle: 'Voir pourquoi',
        ),
    ];
  }

  /// A row that opens the whole list of [names]. By default, the second line
  /// shows the first ones.
  Widget _buildListRow(String title, List<String> names, {String? subtitle}) {
    const shown = 3;
    final others = names.length - shown;
    final text =
        subtitle ??
        [
          names.take(shown).join(', '),
          if (others > 0) 'et $others ${others == 1 ? 'autre' : 'autres'}',
        ].join(' ');
    return ReadingRow(
      title: title,
      subtitle: text.isEmpty ? null : text,
      trailing: names.isEmpty ? null : const Icon(Icons.chevron_right),
      onTap: names.isEmpty
          ? null
          : () => showDialog<void>(
              context: context,
              builder: (context) => NameListDialog(title: title, names: names),
            ),
      backgroundColor: AppColors.of(context).paper,
      showBottomHairline: true,
    );
  }

  Widget _buildResult(BuildContext context, ImportResult result) {
    final colors = AppColors.of(context);
    final (:added, :replaced, :skipped, :newFolders) = result;
    final files = _viewModel.skipped;
    final images = _viewModel.missingImages.length;
    final lines = [
      added == 1 ? '1 cours ajouté.' : '$added cours ajoutés.',
      if (newFolders > 0)
        newFolders == 1 ? '1 dossier créé.' : '$newFolders dossiers créés.',
      if (replaced > 0)
        replaced == 1
            ? '1 texte remplacé, ses fiches sont gardées.'
            : '$replaced textes remplacés, leurs fiches sont gardées.',
      if (skipped > 0)
        skipped == 1
            ? '1 cours ignoré, il existait déjà.'
            : '$skipped cours ignorés, ils existaient déjà.',
      if (images > 0)
        images == 1 ? '1 image non importée.' : '$images images non importées.',
    ];
    return Scaffold(
      backgroundColor: colors.paper,
      body: PosterMessage(
        message: 'Import terminé',
        style: AppText.verdict,
        artIndices: const [2, 3],
        shrinksInLowWindow: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              lines.join('\n'),
              style: AppText.body.copyWith(color: colors.ink),
            ),
            if (files.isNotEmpty) ...[
              const SizedBox(height: AppSizes.spaceXl),
              Text(
                files.length == 1
                    ? '1 fichier non importé'
                    : '${files.length} fichiers non importés',
                style: AppText.strong.copyWith(color: colors.ink),
              ),
              const SizedBox(height: AppSizes.spaceXs),
              Text(
                files.map(_skippedText).join('\n'),
                style: AppText.small.copyWith(color: colors.inkSoft),
              ),
            ],
          ],
        ),
      ),
      bottomNavigationBar: PrimaryActionBlock(
        label: 'Voir les dossiers',
        trailing: const Icon(Icons.chevron_right),
        isBottomOfScreen: true,
        onPressed: _openFolders,
      ),
    );
  }

  Widget _buildText(BuildContext context, String text) => Padding(
    padding: const EdgeInsets.symmetric(
      horizontal: AppSizes.pageMargin,
      vertical: AppSizes.spaceL,
    ),
    child: Align(
      alignment: Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: AppSizes.maxReadingWidth),
        child: Text(
          text,
          style: AppText.body.copyWith(color: AppColors.of(context).ink),
        ),
      ),
    ),
  );

  static String _skippedText(SkippedFile file) {
    final reason = switch (file.problem) {
      NoteProblem.notMarkdown => 'ce n’est pas un fichier .md',
      NoteProblem.unreadable => 'impossible à lire',
      NoteProblem.notUtf8 => 'texte illisible (pas en UTF-8)',
      NoteProblem.empty => 'rien à lire',
      NoteProblem.tooLarge => 'trop lourd (plus de 1 Mo)',
    };
    return '${file.path}\u00A0: $reason';
  }
}
