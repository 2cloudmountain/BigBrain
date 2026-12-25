import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../data/repositories/page_repository.dart';
import '../../data/repositories/subject_repository.dart';
import '../../domain/models/ai_request.dart';
import '../../domain/use_cases/course_generator.dart';
import '../../routing/router.dart';
import '../core/snack_bars.dart';
import '../subjects/subject_name_dialog.dart';
import 'new_course_view_model.dart';

/// Choice of the subject and of the pages, then sending to the AI.
class NewCourseScreen extends StatefulWidget {
  const NewCourseScreen({super.key});

  @override
  State<NewCourseScreen> createState() => _NewCourseScreenState();
}

class _NewCourseScreenState extends State<NewCourseScreen> {
  late final NewCourseViewModel _viewModel;

  @override
  void initState() {
    super.initState();
    _viewModel = NewCourseViewModel(
      context.read<SubjectRepository>(),
      context.read<PageRepository>(),
      context.read<CourseGenerator>(),
    );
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

  Future<void> _addSubject() => showDialog<void>(
    context: context,
    builder: (context) => SubjectNameDialog(
      title: 'Nouvelle matière',
      confirmLabel: 'Créer',
      onConfirm: _viewModel.addSubject,
    ),
  );

  Future<void> _send() async {
    final messenger = ScaffoldMessenger.of(context);
    final (:id, :error) = await _viewModel.send();
    if (error != null) showMessage(messenger, error);
    if (id == null || !mounted) return;
    // Replaces this screen: "back" must not return to pages already sent.
    context.pushReplacement(Routes.generation(id));
  }

  /// Leaving would lose the pages: asks first.
  Future<void> _confirmLeaving() async {
    if (_viewModel.isSending) return;
    final leave = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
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
    if (leave == true && mounted) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _viewModel,
      // PopScope: intercepts the back button when there are pages to lose.
      builder: (context, _) => PopScope(
        canPop: _viewModel.files.isEmpty && !_viewModel.isSending,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _confirmLeaving();
        },
        child: Scaffold(
          appBar: AppBar(title: const Text('Nouveau cours')),
          body: SafeArea(
            top: false,
            child: Column(
              children: [
                Expanded(child: _buildPages()),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                  child: SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _viewModel.canSend ? _send : null,
                      icon: const Icon(Icons.auto_awesome),
                      label: Text(
                        _viewModel.isSending ? 'Envoi...' : 'Envoyer',
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPages() {
    final files = _viewModel.files;
    final pdfName = _viewModel.pdfName;
    final canEdit = !_viewModel.isSending;
    // The list can be reordered by dragging the handle of a photo. header and
    // footer scroll with it, but do not move.
    return ReorderableListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
      header: _buildHeader(),
      footer: _buildFooter(),
      // We draw our own handle: by default a long press is needed on Android,
      // and nothing shows it.
      buildDefaultDragHandles: false,
      itemCount: files.length,
      onReorderItem: _viewModel.moveFile,
      itemBuilder: (context, index) {
        final file = files[index];
        return Padding(
          // The key tells Flutter which photo is which when they move.
          key: ObjectKey(file),
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Row(
            children: [
              if (pdfName != null)
                const Icon(Icons.picture_as_pdf_outlined, size: 40)
              else
                _Thumbnail(file),
              const SizedBox(width: 16),
              Expanded(child: Text(pdfName ?? 'Page ${index + 1}')),
              IconButton(
                onPressed: canEdit ? () => _viewModel.removeFile(file) : null,
                icon: const Icon(Icons.delete_outline),
                tooltip: pdfName != null
                    ? 'Retirer le PDF'
                    : 'Retirer la page ${index + 1}',
              ),
              if (files.length > 1)
                ReorderableDragStartListener(
                  index: index,
                  enabled: canEdit,
                  child: const Padding(
                    padding: EdgeInsets.all(12),
                    child: Icon(Icons.drag_handle),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildHeader() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 8),
        Row(
          children: [
            Expanded(
              child: DropdownButtonFormField<int>(
                // initialValue is only read once: a new key starts the field
                // again when a subject has just been created.
                key: ValueKey(_viewModel.subjectId),
                initialValue: _viewModel.subjectId,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Matière',
                  border: OutlineInputBorder(),
                ),
                items: [
                  for (final subject in _viewModel.subjects)
                    DropdownMenuItem(
                      value: subject.id,
                      child: Text(
                        subject.name,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: _viewModel.isSending
                    ? null
                    : _viewModel.selectSubject,
              ),
            ),
            const SizedBox(width: 8),
            IconButton(
              onPressed: _viewModel.isSending ? null : _addSubject,
              icon: const Icon(Icons.create_new_folder_outlined),
              tooltip: 'Nouvelle matière',
            ),
          ],
        ),
        const SizedBox(height: 16),
        // Wrap: the buttons go to the next line if there is no room.
        Wrap(
          spacing: 8,
          children: [
            OutlinedButton.icon(
              onPressed: _viewModel.canAddPhotos
                  ? () => _run(_viewModel.takePhoto)
                  : null,
              icon: const Icon(Icons.photo_camera_outlined),
              label: const Text('Photo'),
            ),
            OutlinedButton.icon(
              onPressed: _viewModel.canAddPhotos
                  ? () => _run(_viewModel.choosePhotos)
                  : null,
              icon: const Icon(Icons.photo_library_outlined),
              label: const Text('Galerie'),
            ),
            OutlinedButton.icon(
              onPressed: _viewModel.canAddPdf
                  ? () => _run(_viewModel.choosePdf)
                  : null,
              icon: const Icon(Icons.picture_as_pdf_outlined),
              label: const Text('PDF'),
            ),
          ],
        ),
        const SizedBox(height: 8),
      ],
    );
  }

  Widget _buildFooter() {
    final toPrepare = _viewModel.toPrepare;
    if (toPrepare > 0) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 16),
        child: Row(
          children: [
            const SizedBox.square(
              dimension: 24,
              child: CircularProgressIndicator(strokeWidth: 3),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Text('Préparation des photos ($toPrepare restantes)...'),
            ),
          ],
        ),
      );
    }
    final count = _viewModel.files.length;
    if (_viewModel.pdfName != null || count == 1) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: Text(
        count == 0
            ? 'Ajoutez les photos du cours, ou un seul PDF.'
            : 'Faites glisser les poignées pour mettre les pages dans l’ordre.',
      ),
    );
  }
}

class _Thumbnail extends StatelessWidget {
  const _Thumbnail(this.file);

  final AiFile file;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(8),
      child: Image.memory(
        file.bytes,
        width: 72,
        height: 96,
        fit: BoxFit.cover,
        // Decoded small: a full page would take 14 MB of memory.
        cacheWidth: (72 * MediaQuery.devicePixelRatioOf(context)).round(),
        // "Page 1" next to it is enough for a screen reader.
        excludeFromSemantics: true,
      ),
    );
  }
}
