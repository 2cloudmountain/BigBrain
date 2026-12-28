import 'package:material_ui/material_ui.dart';

import '../core/design/app_colors.dart';
import '../core/design/app_sizes.dart';
import '../core/design/app_text.dart';

/// Dialog asking for the name of a subject (to create or rename it), or for
/// another short name: see [fieldLabel].
///
/// Calls [onConfirm] with the typed name and closes only if it worked.
/// Otherwise the message is shown under the field, and the user can correct
/// the name without typing it again.
///
/// StatefulWidget: the text field needs a TextEditingController, which must
/// be created once and disposed when the dialog closes.
class SubjectNameDialog extends StatefulWidget {
  const SubjectNameDialog({
    super.key,
    required this.title,
    required this.confirmLabel,
    required this.onConfirm,
    this.initialName = '',
    this.fieldLabel = 'Nom du dossier',
  });

  final String title;

  /// Text of the confirm button, e.g. "Créer" or "Renommer".
  final String confirmLabel;

  /// Saves the name. Returns null if it worked, otherwise the message to show.
  final Future<String?> Function(String name) onConfirm;

  /// Text already in the field (the current name when renaming).
  final String initialName;

  /// Text above the field.
  final String fieldLabel;

  @override
  State<SubjectNameDialog> createState() => _SubjectNameDialogState();
}

class _SubjectNameDialogState extends State<SubjectNameDialog> {
  late final TextEditingController _controller;
  String? _error;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialName);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _confirm() async {
    if (_isSaving) return; // Double tap: the first one is enough.
    setState(() => _isSaving = true);
    final error = await widget.onConfirm(_controller.text);
    // The dialog may have been closed during the await. mounted is still true
    // during its closing animation, but isActive is not: pop would then close
    // the screen under it.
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
      // Lets the content scroll when the keyboard leaves little room (phone
      // held sideways).
      scrollable: true,
      title: Text(widget.title),
      content: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: AppSizes.fieldMinHeight),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Kept outside InputDecoration so the label stays at a constant
            // AppText.small size (DESIGN.md section 7).
            Text(
              widget.fieldLabel,
              style: AppText.small.copyWith(
                color: _error != null ? colors.error : colors.inkSoft,
              ),
            ),
            TextField(
              controller: _controller,
              autofocus: true,
              textCapitalization: TextCapitalization.sentences,
              style: AppText.heading.copyWith(color: colors.ink),
              decoration: InputDecoration(
                errorText: _error,
                errorMaxLines: 3,
                constraints: const BoxConstraints(
                  minHeight: AppSizes.minTouchTarget,
                ),
                contentPadding: const EdgeInsets.only(
                  top: AppSizes.spaceXs,
                  bottom: AppSizes.spaceS,
                ),
              ),
              // The message is about the previous name: hide it while typing.
              onChanged: (_) {
                if (_error != null) setState(() => _error = null);
              },
              // The "OK" key of the keyboard does the same as the confirm button.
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
        FilledButton(onPressed: _confirm, child: Text(widget.confirmLabel)),
      ],
    );
  }
}
