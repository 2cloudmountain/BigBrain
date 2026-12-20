import 'package:material_ui/material_ui.dart';

/// Dialog asking for the name of a subject (to create or rename it).
///
/// Closes with the typed name, or with null if the user cancels.
/// StatefulWidget: the text field needs a TextEditingController, which must
/// be created once and disposed when the dialog closes.
class SubjectNameDialog extends StatefulWidget {
  const SubjectNameDialog({
    super.key,
    required this.title,
    required this.confirmLabel,
    this.initialName = '',
  });

  final String title;

  /// Text of the confirm button, e.g. "Créer" or "Renommer".
  final String confirmLabel;

  /// Text already in the field (the current name when renaming).
  final String initialName;

  @override
  State<SubjectNameDialog> createState() => _SubjectNameDialogState();
}

class _SubjectNameDialogState extends State<SubjectNameDialog> {
  late final TextEditingController _controller;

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

  /// Closes the dialog and gives the typed name to whoever opened it.
  void _confirm() => Navigator.pop(context, _controller.text);

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        controller: _controller,
        autofocus: true,
        textCapitalization: TextCapitalization.sentences,
        decoration: const InputDecoration(labelText: 'Nom de la matière'),
        // The "OK" key of the keyboard does the same as the confirm button.
        onSubmitted: (_) => _confirm(),
      ),
      actions: [
        TextButton(
          // pop without a value: the dialog gives back null.
          onPressed: () => Navigator.pop(context),
          child: const Text('Annuler'),
        ),
        FilledButton(onPressed: _confirm, child: Text(widget.confirmLabel)),
      ],
    );
  }
}
