import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../app_version.dart';
import '../../data/repositories/ai_repository.dart';
import '../../data/repositories/generation_repository.dart';
import '../../data/repositories/settings_repository.dart';
import '../../domain/generation/ai_cost.dart';
import '../../routing/router.dart';
import '../core/design/app_colors.dart';
import '../core/design/app_sizes.dart';
import '../core/design/reading_row.dart';
import '../core/design/status_line.dart';
import '../core/design/tab_scroll_scaffold.dart';
import '../core/snack_bars.dart';
import '../generation/usage_text.dart';
import 'api_key_dialog.dart';
import 'backup_rows.dart';
import 'new_cards_dialog.dart';
import 'settings_view_model.dart';

/// Settings tab: the Claude API key, the AI used (debug mode), the money spent,
/// the new cards per day, the backups, the export to Obsidian and the version
/// of the app.
///
/// Follows template A ("Onglet") in DESIGN.md: split giant word ("Ré|glages")
/// on [AppColors.page], followed by a continuous [AppColors.paper] zone of
/// reading rows separated by 1 dp hairlines (capped at 680 dp on wide screens).
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final SettingsViewModel _viewModel;

  @override
  void initState() {
    super.initState();
    _viewModel = SettingsViewModel(
      context.read<AiRepository>(),
      context.read<SettingsRepository>(),
      context.read<GenerationRepository>(),
    );
  }

  @override
  void dispose() {
    _viewModel.dispose();
    super.dispose();
  }

  Future<void> _editKey() => showDialog<void>(
    context: context,
    builder: (context) => ApiKeyDialog(onConfirm: _viewModel.saveKey),
  );

  Future<void> _deleteKey() async {
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        scrollable: true,
        title: const Text('Supprimer la clé ?'),
        content: const Text(
          'Elle sera effacée de ce téléphone, mais restera active sur '
          'platform.claude.com.',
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
    if (confirmed != true) return;
    final error = await _viewModel.deleteKey();
    if (error != null) showMessage(messenger, error);
  }

  Future<void> _editNewCards() => showDialog<void>(
    context: context,
    builder: (context) => NewCardsDialog(
      initialValue: _viewModel.newCardsPerDay,
      onConfirm: _viewModel.setNewCardsPerDay,
    ),
  );

  Future<void> _chooseAi(bool useRealAi) async {
    final messenger = ScaffoldMessenger.of(context);
    final error = await _viewModel.setUsesRealAi(useRealAi);
    if (error != null) showMessage(messenger, error);
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);

    return Scaffold(
      backgroundColor: colors.page,
      resizeToAvoidBottomInset: false,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final isWide = constraints.maxWidth >= AppSizes.wideBreakpoint;
          return ListenableBuilder(
            listenable: _viewModel,
            builder: (context, _) {
              if (_viewModel.isLoading) {
                return const Center(child: StatusRing());
              }
              return TabScrollScaffold(
                title: 'Réglages',
                isWide: isWide,
                slivers: [
                  if (_viewModel.error != null)
                    SliverToBoxAdapter(
                      child: _constrainWide(
                        isWide: isWide,
                        child: StatusLine(
                          label: _viewModel.error!,
                          kind: StatusKind.error,
                          backgroundColor: colors.page,
                        ),
                      ),
                    ),
                  SliverToBoxAdapter(
                    child: _constrainWide(
                      isWide: isWide,
                      child: ColoredBox(
                        color: colors.paper,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: _buildSettingRows(context),
                        ),
                      ),
                    ),
                  ),
                  if (isWide)
                    const SliverToBoxAdapter(
                      child: SizedBox(height: AppSizes.spaceXl),
                    ),
                ],
              );
            },
          );
        },
      ),
    );
  }

  List<Widget> _buildSettingRows(BuildContext context) {
    final colors = AppColors.of(context);
    final result = _viewModel.testResult;
    // The key must not change while it is being tested.
    final canEdit = !_viewModel.isTesting;

    return [
      ReadingRow(
        leading: const Icon(Icons.key_outlined),
        title: 'Clé API Claude',
        subtitle: _viewModel.hasKey
            ? 'Enregistrée (se termine par ${_viewModel.keyEnding})'
            : 'Non configurée',
        enabled: canEdit,
        onTap: _editKey,
        backgroundColor: colors.paper,
        showBottomHairline: true,
        trailing: _viewModel.hasKey
            ? IconButton(
                onPressed: canEdit ? _deleteKey : null,
                icon: const Icon(Icons.delete_outline),
                tooltip: 'Supprimer la clé',
              )
            : null,
      ),
      if (_viewModel.hasKey)
        if (_viewModel.isTesting)
          StatusLine(
            label: 'Tester la clé',
            subtitle: 'Test en cours...',
            kind: StatusKind.inProgress,
            backgroundColor: colors.paper,
            showBottomHairline: true,
          )
        else
          ReadingRow(
            leading: switch (result?.isValid) {
              null => const Icon(Icons.network_check),
              true => const StatusDoneBadge(),
              false => const StatusErrorBadge(),
            },
            title: 'Tester la clé',
            subtitle:
                result?.message ??
                'Envoie une très courte demande (bien moins d’un centime).',
            subtitleColor: result?.isValid == false ? colors.error : null,
            enabled: canEdit,
            onTap: _viewModel.testKey,
            backgroundColor: colors.paper,
            showBottomHairline: true,
          ),
      if (_viewModel.canChooseProvider)
        // One element for a screen reader: alone, the switch has no name.
        MergeSemantics(
          child: ReadingRow(
            leading: const Icon(Icons.science_outlined),
            title: 'Utiliser la vraie IA',
            subtitle: _viewModel.isTrial
                ? 'Version d’essai. Désactivé : cours et réponses inventés, '
                      'sans appel payant.'
                : 'Mode debug seulement. Désactivé : cours d’exemple, sans '
                      'appel payant.',
            onTap: () => _chooseAi(!_viewModel.usesRealAi),
            backgroundColor: colors.paper,
            trailing: Switch(
              value: _viewModel.usesRealAi,
              onChanged: _chooseAi,
            ),
            showBottomHairline: true,
          ),
        ),
      ReadingRow(
        leading: const Icon(Icons.payments_outlined),
        title: 'Dépenses IA',
        subtitle: _spendingText(),
        subtitleColor: _viewModel.hasExpensesError ? colors.error : null,
        backgroundColor: colors.paper,
        showBottomHairline: true,
      ),
      ReadingRow(
        leading: const Icon(Icons.style_outlined),
        title: 'Nouvelles fiches par jour',
        subtitle: '${_viewModel.newCardsPerDay} au maximum',
        onTap: _editNewCards,
        backgroundColor: colors.paper,
        showBottomHairline: true,
      ),
      const BackupRows(),
      ReadingRow(
        leading: const Icon(Icons.drive_folder_upload_outlined),
        title: 'Exporter vers Obsidian',
        subtitle:
            'Crée un dossier avec tous vos cours en Markdown, sans les fiches.',
        onTap: () => context.push(Routes.exportNotes),
        backgroundColor: colors.paper,
        showBottomHairline: true,
      ),
      ReadingRow(
        leading: const Icon(Icons.info_outline),
        title: 'Version de l’app',
        subtitle: appVersion,
        backgroundColor: colors.paper,
      ),
    ];
  }

  String _spendingText() {
    if (_viewModel.hasExpensesError) return 'Impossible de lire les dépenses.';
    final spending = _viewModel.spending;
    if (spending == null) return 'Calcul en cours...';
    String amount(Spending spending) => spending.isComplete
        ? costText(spending.dollars)
        : 'au moins ${costText(spending.dollars)}';
    return 'Ce mois-ci : ${amount(spending.month)}\n'
        'Total : ${amount(spending.total)}\n'
        'Estimation hors taxes, sans les tests de la clé.';
  }

  /// On wide windows (>= 1000 dp), keeps the list capped at 680 dp aligned on
  /// the reading margin (DESIGN.md section 6, "Grand écran").
  Widget _constrainWide({required bool isWide, required Widget child}) {
    if (!isWide) return child;
    return Align(
      alignment: Alignment.centerLeft,
      child: Padding(
        padding: const EdgeInsets.only(left: AppSizes.pageMargin),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: AppSizes.maxReadingWidth),
          child: child,
        ),
      ),
    );
  }
}
