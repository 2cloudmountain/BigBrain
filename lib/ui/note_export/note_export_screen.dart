import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../data/repositories/note_export_repository.dart';
import '../../domain/notes/note_export.dart';
import '../core/design/action_block.dart';
import '../core/design/app_colors.dart';
import '../core/design/app_sizes.dart';
import '../core/design/app_text.dart';
import '../core/design/header_layout.dart';
import '../core/design/message_top_bar.dart';
import '../core/design/name_list_row.dart';
import '../core/design/poster_message.dart';
import '../core/design/status_line.dart';
import '../core/leave_guard.dart';
import '../core/snack_bars.dart';
import 'note_export_view_model.dart';

/// Exports a folder, or all of them, to Obsidian: summary, writing, then the
/// result. The opposite of NoteImportScreen.
///
/// Follows template C ("Formulaire ou tâche") in DESIGN.md, and template F for
/// the result. Nothing is written before the user has chosen a folder.
class NoteExportScreen extends StatefulWidget {
  const NoteExportScreen({super.key, this.subjectId});

  /// The folder to export; null: all of them.
  final int? subjectId;

  @override
  State<NoteExportScreen> createState() => _NoteExportScreenState();
}

class _NoteExportScreenState extends State<NoteExportScreen> {
  static const _title = 'Export Obsidian';

  /// Without a folder. The same as for the import.
  static const int _defaultArtIndex = 0;

  late final NoteExportViewModel _viewModel;

  @override
  void initState() {
    super.initState();
    _viewModel = NoteExportViewModel(
      context.read<NoteExportRepository>(),
      subjectId: widget.subjectId,
    );
  }

  @override
  void dispose() {
    _viewModel.dispose();
    super.dispose();
  }

  Future<void> _export() async {
    final messenger = ScaffoldMessenger.of(context);
    final message = await _viewModel.export();
    if (message != null) showMessage(messenger, message);
  }

  Future<bool> _confirmLeaving() async {
    final leave = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: const Text('Arrêter l’export\u00A0?'),
        content: const Text('Ce qui est déjà écrit sera supprimé.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Continuer'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Arrêter'),
          ),
        ],
      ),
    );
    // Finished during the question: the user must see the result.
    if (leave != true || _viewModel.stage == NoteExportStage.done) return false;
    // Now, not when the screen is closed: it could finish meanwhile.
    _viewModel.cancel();
    return true;
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) => LeaveGuard(
        hasWorkToLose: _viewModel.stage == NoteExportStage.writing,
        confirmLeaving: _confirmLeaving,
        onLeave: () => context.pop(),
        child: switch (_viewModel.stage) {
          NoteExportStage.done => _buildResult(context, _viewModel.result!),
          NoteExportStage.failed => _buildError(context),
          _ => HeaderLayout(
            // Another key when the writing starts: back to the top.
            key: ValueKey(
              _viewModel.stage == NoteExportStage.writing ||
                  _viewModel.stage == NoteExportStage.cancelling,
            ),
            title: _title,
            artIndex: widget.subjectId ?? _defaultArtIndex,
            bottomBar: _buildBottomAction(context),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: switch (_viewModel.stage) {
                  NoteExportStage.loading => const [
                    Padding(
                      padding: EdgeInsets.all(AppSizes.spaceXl),
                      child: Center(child: StatusRing()),
                    ),
                  ],
                  NoteExportStage.summary => _buildSummary(
                    context,
                    _viewModel.plan!,
                  ),
                  _ => _buildWriting(context, _viewModel.plan!),
                },
              ),
            ),
          ),
        },
      ),
    );
  }

  Widget? _buildBottomAction(BuildContext context) {
    switch (_viewModel.stage) {
      case NoteExportStage.loading || NoteExportStage.summary:
        return PrimaryActionBlock(
          label: 'Choisir où exporter',
          trailing: const Icon(Icons.folder_outlined),
          isBottomOfScreen: true,
          onPressed: _viewModel.canExport ? _export : null,
        );
      case NoteExportStage.writing:
        return PrimaryActionBlock(
          label: 'Annuler',
          trailing: const Icon(Icons.close),
          isBottomOfScreen: true,
          onPressed: _viewModel.cancel,
        );
      case NoteExportStage.cancelling:
        return PrimaryActionBlock(
          label: 'Annulation...',
          trailing: StatusRing(
            size: AppSizes.actionIconSize,
            color: AppColors.of(context).actionDisabledForeground,
          ),
          isBottomOfScreen: true,
          onPressed: null,
        );
      case NoteExportStage.failed || NoteExportStage.done:
        return null;
    }
  }

  List<Widget> _buildSummary(BuildContext context, ExportPlan plan) {
    final folderTitle = _viewModel.folderTitle;
    if (plan.notes.isEmpty) {
      return [
        _buildText(
          context,
          folderTitle == null
              ? 'Aucun cours à exporter.\nAjoutez d’abord un cours.'
              : 'Le dossier «\u00A0$folderTitle\u00A0» ne contient aucun '
                    'cours.\nAjoutez d’abord un cours.',
          style: AppText.heading,
        ),
      ];
    }
    final folders = plan.folders.length;
    final adapted = [
      for (final (:title, :name) in [
        ...plan.adaptedFolders,
        ...plan.adaptedNotes,
      ])
        '«\u00A0$title\u00A0» devient «\u00A0$name\u00A0»',
    ];
    return [
      NameListRow(
        title: '${plan.notes.length} cours',
        names: [
          for (final note in plan.notes) '${note.folder.label} / ${note.title}',
        ],
      ),
      NameListRow(
        title: folders == 1 ? '1 dossier' : '$folders dossiers',
        names: [for (final folder in plan.folders) folder.label],
      ),
      if (adapted.isNotEmpty)
        NameListRow(
          title: adapted.length == 1
              ? '1 nom adapté'
              : '${adapted.length} noms adaptés',
          subtitle:
              'Déjà pris, trop longs ou avec un signe interdit dans un nom de '
              'fichier.',
          names: adapted,
        ),
      _buildText(
        context,
        'Un nouveau dossier «\u00A0${_viewModel.newFolderName}\u00A0» sera '
        'créé à l’endroit de votre choix. Aucun fichier n’est remplacé.\n\n'
        'Android refuse la racine du téléphone et le dossier '
        'Téléchargements\u00A0: choisissez Documents, par exemple.\n\n'
        'Les fiches et les révisions ne sont pas exportées\u00A0: elles sont '
        'dans la sauvegarde des réglages.',
      ),
    ];
  }

  List<Widget> _buildWriting(BuildContext context, ExportPlan plan) => [
    StatusLine(
      label: 'Écriture des notes',
      subtitle: '${_viewModel.doneCount} sur ${plan.notes.length}',
      backgroundColor: AppColors.of(context).paper,
      showBottomHairline: true,
    ),
    _buildText(context, 'Gardez l’app ouverte jusqu’à la fin.'),
  ];

  Widget _buildError(BuildContext context) {
    final colors = AppColors.of(context);
    final canRetry = _viewModel.canRetry;
    return Scaffold(
      backgroundColor: colors.paper,
      body: PosterMessage(
        message: _viewModel.error!,
        shrinksInLowWindow: true,
        topTrailing: const MessageTopBar(title: _title),
        child: Text(
          canRetry
              ? 'Réessayez, ou revenez plus tard.'
              : 'Revenez en arrière pour en choisir un autre.',
          style: AppText.body.copyWith(color: colors.ink),
        ),
      ),
      bottomNavigationBar: PrimaryActionBlock(
        label: canRetry ? 'Réessayer' : 'Fermer',
        trailing: Icon(canRetry ? Icons.refresh : Icons.close),
        isBottomOfScreen: true,
        onPressed: canRetry ? _viewModel.load : () => context.pop(),
      ),
    );
  }

  Widget _buildResult(BuildContext context, ExportResult result) {
    final colors = AppColors.of(context);
    final (:destination, :folderName, :notes, :folders) = result;
    return Scaffold(
      backgroundColor: colors.paper,
      body: PosterMessage(
        message: 'Export terminé',
        style: AppText.verdict,
        artIndices: const [2, 3],
        shrinksInLowWindow: true,
        child: Text(
          '${notes == 1 ? '1 cours exporté' : '$notes cours exportés'}, '
          '${folders == 1 ? '1 dossier créé' : '$folders dossiers créés'}.\n\n'
          'Tout est dans «\u00A0$destination / $folderName\u00A0». Pour le '
          'lire, ouvrez ce dossier comme coffre dans Obsidian, ou '
          'déplacez-le dans le vôtre.',
          style: AppText.body.copyWith(color: colors.ink),
        ),
      ),
      bottomNavigationBar: PrimaryActionBlock(
        label: 'Fermer',
        trailing: const Icon(Icons.check),
        isBottomOfScreen: true,
        onPressed: () => context.pop(),
      ),
    );
  }

  Widget _buildText(
    BuildContext context,
    String text, {
    TextStyle style = AppText.body,
  }) => Padding(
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
          style: style.copyWith(color: AppColors.of(context).ink),
        ),
      ),
    ),
  );
}
