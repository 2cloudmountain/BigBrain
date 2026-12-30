import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/design/app_colors.dart';
import '../core/design/app_sizes.dart';
import '../core/design/app_text.dart';

/// Dialog asking for the maximum number of new cards per day.
///
/// Calls [onConfirm] with the number and closes only if it worked.
/// Otherwise the message is shown under the field.
class NewCardsDialog extends StatefulWidget {
  const NewCardsDialog({
    super.key,
    required this.initialValue,
    required this.onConfirm,
  });

  final int initialValue;

  /// Saves the number. Returns null if it worked, otherwise the message.
  final Future<String?> Function(int value) onConfirm;

  @override
  State<NewCardsDialog> createState() => _NewCardsDialogState();
}

class _NewCardsDialogState extends State<NewCardsDialog> {
  /// Up to 999.
  static const _maxDigits = 3;

  late final _controller = TextEditingController(text: '${widget.initialValue}')
    // Selected: typing replaces the old number.
    ..selection = TextSelection(
      baseOffset: 0,
      extentOffset: '${widget.initialValue}'.length,
    );
  String? _error;
  bool _isSaving = false;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _confirm() async {
    if (_isSaving) return; // Double tap: the first one is enough.
    final value = int.tryParse(_controller.text);
    if (value == null) {
      setState(() => _error = 'Entrez un nombre entre 0 et 999.');
      return;
    }
    setState(() => _isSaving = true);
    final error = await widget.onConfirm(value);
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
      title: const Text('Nouvelles fiches par jour'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Nombre maximum, tous dossiers confondus. Avec 0, vous '
            'révisez seulement les fiches déjà commencées.',
            style: AppText.small.copyWith(color: colors.inkSoft),
          ),
          const SizedBox(height: AppSizes.spaceM),
          TextField(
            controller: _controller,
            autofocus: true,
            keyboardType: TextInputType.number,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(_maxDigits),
            ],
            style: AppText.heading.copyWith(color: colors.ink),
            decoration: InputDecoration(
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
