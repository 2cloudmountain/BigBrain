import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../data/repositories/ai_repository.dart';
import '../core/snack_bars.dart';
import 'api_key_dialog.dart';
import 'settings_view_model.dart';

/// Settings tab: the Claude API key, and the AI used (debug mode).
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
    _viewModel = SettingsViewModel(context.read<AiRepository>());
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

  Future<void> _chooseAi(bool useRealAi) async {
    final messenger = ScaffoldMessenger.of(context);
    final error = await _viewModel.setUsesRealAi(useRealAi);
    if (error != null) showMessage(messenger, error);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Réglages')),
      body: ListenableBuilder(
        listenable: _viewModel,
        builder: (context, _) => _viewModel.isLoading
            ? const Center(child: CircularProgressIndicator())
            : ListView(children: _buildSettings(context)),
      ),
    );
  }

  List<Widget> _buildSettings(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final error = _viewModel.error;
    final result = _viewModel.testResult;
    // The key must not change while it is being tested.
    final canEdit = !_viewModel.isTesting;
    return [
      if (error != null)
        ListTile(
          leading: Icon(Icons.error_outline, color: colors.error),
          title: Text(error),
        ),
      ListTile(
        leading: const Icon(Icons.key),
        title: const Text('Clé API Claude'),
        subtitle: Text(
          _viewModel.hasKey
              ? 'Enregistrée (se termine par ${_viewModel.keyEnding})'
              : 'Non configurée',
        ),
        enabled: canEdit,
        onTap: _editKey,
        trailing: _viewModel.hasKey
            ? IconButton(
                onPressed: canEdit ? _deleteKey : null,
                icon: const Icon(Icons.delete_outline),
                tooltip: 'Supprimer la clé',
              )
            : null,
      ),
      if (_viewModel.hasKey)
        ListTile(
          leading: _viewModel.isTesting
              ? const SizedBox.square(
                  dimension: 24,
                  child: CircularProgressIndicator(strokeWidth: 3),
                )
              : switch (result?.isValid) {
                  null => const Icon(Icons.network_check),
                  true => Icon(Icons.check_circle, color: colors.primary),
                  false => Icon(Icons.error_outline, color: colors.error),
                },
          title: const Text('Tester la clé'),
          subtitle: Text(
            _viewModel.isTesting
                ? 'Test en cours...'
                : result?.message ??
                      'Envoie une très courte demande (bien moins d’un '
                          'centime).',
          ),
          enabled: canEdit,
          onTap: _viewModel.testKey,
        ),
      if (_viewModel.canChooseProvider)
        SwitchListTile(
          secondary: const Icon(Icons.science_outlined),
          title: const Text('Utiliser la vraie IA'),
          subtitle: const Text(
            'Mode debug seulement. Désactivé : cours d’exemple, sans appel '
            'payant.',
          ),
          value: _viewModel.usesRealAi,
          onChanged: _chooseAi,
        ),
    ];
  }
}
