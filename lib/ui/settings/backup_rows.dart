import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../data/repositories/backup_repository.dart';
import '../../routing/router.dart';
import '../core/design/app_colors.dart';
import '../core/design/app_sizes.dart';
import '../core/design/reading_row.dart';
import '../core/design/status_line.dart';
import '../core/snack_bars.dart';
import 'backup_view_model.dart';

/// The two rows of the settings that export and import a backup.
class BackupRows extends StatefulWidget {
  const BackupRows({super.key});

  @override
  State<BackupRows> createState() => _BackupRowsState();
}

class _BackupRowsState extends State<BackupRows> {
  late final _viewModel = BackupViewModel(context.read<BackupRepository>());

  @override
  void dispose() {
    _viewModel.dispose();
    super.dispose();
  }

  Future<void> _export() async {
    final messenger = ScaffoldMessenger.of(context);
    final destination = await showDialog<BackupDestination>(
      context: context,
      builder: (context) => const _DestinationDialog(),
    );
    if (destination == null || !mounted) return;
    final message = await _viewModel.export(destination);
    if (message != null) showMessage(messenger, message);
  }

  Future<void> _import() async {
    final messenger = ScaffoldMessenger.of(context);
    var error = await _viewModel.chooseFile();
    final backup = _viewModel.chosen;
    if (error == null) {
      if (backup == null || !mounted) return;
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => _ConfirmImportDialog(backup),
      );
      if (confirmed != true) return _viewModel.forgetChosen();
      error = await _viewModel.restore();
    }
    showMessage(messenger, error ?? 'Sauvegarde importée.');
    // The Courses tab may still show a course that no longer exists: this
    // brings it back to its first screen, with the imported subjects.
    if (error == null && mounted) context.go(Routes.courses);
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);
    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) {
        final task = _viewModel.task;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (task == BackupTask.exporting)
              StatusLine(
                label: 'Exporter une sauvegarde',
                subtitle: 'Export en cours...',
                backgroundColor: colors.paper,
                showBottomHairline: true,
              )
            else
              ReadingRow(
                leading: const Icon(Icons.file_upload_outlined),
                title: 'Exporter une sauvegarde',
                subtitle:
                    'Crée un fichier avec vos dossiers, cours, fiches et '
                    'révisions, sans la clé API.',
                enabled: task == null,
                onTap: _export,
                backgroundColor: colors.paper,
                showBottomHairline: true,
              ),
            if (task == BackupTask.importing)
              StatusLine(
                label: 'Importer une sauvegarde',
                subtitle: 'Import en cours...',
                backgroundColor: colors.paper,
                showBottomHairline: true,
              )
            else
              ReadingRow(
                leading: const Icon(Icons.file_download_outlined),
                title: 'Importer une sauvegarde',
                subtitle:
                    'Remplace tout le contenu de l’app par celui d’un fichier '
                    'exporté.',
                enabled: task == null,
                onTap: _import,
                backgroundColor: colors.paper,
                showBottomHairline: true,
              ),
          ],
        );
      },
    );
  }
}

/// "Boîte de choix" of DESIGN.md.
class _DestinationDialog extends StatelessWidget {
  const _DestinationDialog();

  @override
  Widget build(BuildContext context) {
    return Dialog(
      // Large text on a small phone: everything scrolls.
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                AppSizes.pageMargin,
                AppSizes.dialogPadding,
                AppSizes.pageMargin,
                AppSizes.spaceM,
              ),
              child: Text(
                'Où mettre la sauvegarde\u00A0?',
                style: Theme.of(context).dialogTheme.titleTextStyle,
              ),
            ),
            ReadingRow(
              leading: const Icon(Icons.folder_outlined),
              title: 'Enregistrer sur le téléphone',
              subtitle:
                  'Dans un dossier de votre choix. Le fichier reste si vous '
                  'désinstallez l’app, mais pas si vous perdez le téléphone.',
              onTap: () => Navigator.pop(context, BackupDestination.phone),
              showBottomHairline: true,
            ),
            ReadingRow(
              leading: const Icon(Icons.share_outlined),
              title: 'Partager',
              subtitle: 'Vers une autre app : cloud, mail...',
              onTap: () => Navigator.pop(context, BackupDestination.otherApp),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSizes.pageMargin,
                  AppSizes.spaceS,
                  AppSizes.pageMargin,
                  AppSizes.pageMargin,
                ),
                child: TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Annuler'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ConfirmImportDialog extends StatelessWidget {
  const _ConfirmImportDialog(this.backup);

  final Backup backup;

  static String _count(int count, String one, String many) =>
      '$count ${count < 2 ? one : many}';

  @override
  Widget build(BuildContext context) {
    final date = backup.exportedAt.toLocal();
    String twoDigits(int number) => number.toString().padLeft(2, '0');
    return AlertDialog(
      scrollable: true,
      title: const Text('Remplacer toutes les données ?'),
      content: Text(
        'Sauvegarde du ${twoDigits(date.day)}/${twoDigits(date.month)}/'
        '${date.year} : '
        '${_count(backup.subjects.length, 'dossier', 'dossiers')}, '
        '${backup.courses.length} cours, '
        '${_count(backup.cards.length, 'fiche', 'fiches')}, '
        '${_count(backup.reviews.length, 'révision', 'révisions')}.\n\n'
        'Tout ce qui est dans l’app sera effacé et remplacé. Pour le garder, '
        'annulez et exportez d’abord une sauvegarde.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Annuler'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: const Text('Remplacer'),
        ),
      ],
    );
  }
}
