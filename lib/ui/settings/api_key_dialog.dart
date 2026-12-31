import 'package:material_ui/material_ui.dart';

import '../core/design/app_colors.dart';
import '../core/design/app_sizes.dart';
import '../core/design/app_text.dart';

/// Dialog asking for the Claude API key.
///
/// Calls [onConfirm] with the typed key and closes only if it worked.
/// Otherwise the message is shown under the field.
class ApiKeyDialog extends StatefulWidget {
  const ApiKeyDialog({super.key, required this.onConfirm});

  /// Saves the key. Returns null if it worked, otherwise the message to show.
  final Future<String?> Function(String key) onConfirm;

  @override
  State<ApiKeyDialog> createState() => _ApiKeyDialogState();
}

class _ApiKeyDialogState extends State<ApiKeyDialog> {
  final _controller = TextEditingController();
  String? _error;
  bool _isSaving = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _confirm() async {
    if (_isSaving) return; // Double tap: the first one is enough.
    setState(() => _isSaving = true);
    final error = await widget.onConfirm(_controller.text);
    // Closed during the await: see SubjectNameDialog.
    if (!mounted || !ModalRoute.of(context)!.isActive) return;
    if (error == null) {
      Navigator.pop(context);
      return;
    }
    setState(() {
      _isSaving = false;
      _error = error;
    });
  }

  @override
  Widget build(BuildContext context) {
    final colors = AppColors.of(context);

    return AlertDialog(
      scrollable: true,
      title: const Text('Clé API Claude'),
      content: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: AppSizes.fieldMinHeight),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Kept outside InputDecoration so the label stays at a constant
            // AppText.small size (DESIGN.md section 7).
            Text(
              'Collez la clé',
              style: AppText.small.copyWith(
                color: _error != null ? colors.error : colors.inkSoft,
              ),
            ),
            TextField(
              controller: _controller,
              autofocus: true,
              // Dots instead of the characters, and nothing learned by the
              // keyboard.
              obscureText: true,
              enableSuggestions: false,
              autocorrect: false,
              style: AppText.heading.copyWith(color: colors.ink),
              decoration: InputDecoration(
                hintText: 'sk-ant-...',
                errorText: _error,
                errorMaxLines: 5,
                constraints: const BoxConstraints(
                  minHeight: AppSizes.minTouchTarget,
                ),
                contentPadding: const EdgeInsets.only(
                  top: AppSizes.spaceXs,
                  bottom: AppSizes.spaceS,
                ),
              ),
              onChanged: (_) {
                if (_error != null) setState(() => _error = null);
              },
              onSubmitted: (_) => _confirm(),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Annuler'),
        ),
        FilledButton(onPressed: _confirm, child: const Text('Enregistrer')),
      ],
    );
  }
}
