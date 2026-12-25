import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../data/repositories/subject_repository.dart';
import '../../domain/models/subject.dart';
import '../../routing/router.dart';
import '../core/snack_bars.dart';
import '../generation/unfinished_generations.dart';
import 'subject_name_dialog.dart';
import 'subjects_view_model.dart';

/// Courses tab, first screen: the list of subjects.
///
/// StatefulWidget: the screen creates its ViewModel once (initState) and
/// disposes it when the screen disappears for good (dispose).
class SubjectsScreen extends StatefulWidget {
  const SubjectsScreen({super.key});

  @override
  State<SubjectsScreen> createState() => _SubjectsScreenState();
}

/// The choices of the menu on each subject.
enum _SubjectAction { rename, delete }

class _SubjectsScreenState extends State<SubjectsScreen> {
  late final SubjectsViewModel _viewModel;

  @override
  void initState() {
    super.initState();
    // context.read finds the SubjectRepository given by MultiProvider in
    // main.dart.
    _viewModel = SubjectsViewModel(context.read<SubjectRepository>());
  }

  @override
  void dispose() {
    _viewModel.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Matières'),
        actions: [
          IconButton(
            onPressed: _addSubject,
            icon: const Icon(Icons.create_new_folder_outlined),
            tooltip: 'Nouvelle matière',
          ),
        ],
      ),
      // ListenableBuilder listens to the ViewModel: each notifyListeners
      // calls this builder again, and ONLY this part of the screen is redrawn.
      body: ListenableBuilder(
        listenable: _viewModel,
        builder: (context, _) => _buildBody(),
      ),
      floatingActionButton: FloatingActionButton.extended(
        // push (not go): the screen is stacked on top, and the Android
        // back button returns here.
        onPressed: () => context.push(Routes.newCourse),
        icon: const Icon(Icons.add),
        label: const Text('Nouveau cours'),
      ),
    );
  }

  /// One of the 4 states: loading, error, empty, list.
  Widget _buildBody() {
    if (_viewModel.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_viewModel.hasError) {
      return const Center(child: Text('Impossible de lire les matières.'));
    }
    final subjects = _viewModel.subjects;
    if (subjects.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            'Aucune matière pour le moment.\n'
            'Ajoutez-en une avec le bouton en haut à droite.',
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    return ListView.builder(
      // Space at the bottom so that the last subject is not hidden behind
      // the "Nouveau cours" button.
      padding: const EdgeInsets.only(bottom: 88),
      // The first item is the courses being written (often nothing).
      itemCount: subjects.length + 1,
      itemBuilder: (context, index) => index == 0
          ? UnfinishedGenerations(subjects: subjects)
          : _buildSubjectTile(subjects[index - 1]),
    );
  }

  Widget _buildSubjectTile(Subject subject) {
    return ListTile(
      leading: const Icon(Icons.folder_outlined),
      title: Text(subject.name),
      // go (not push): the courses screen is a sub-route of /courses, so
      // go_router puts the subjects screen under it and "back" returns here.
      onTap: () => context.go(Routes.subjectCourses(subject.id)),
      trailing: PopupMenuButton<_SubjectAction>(
        tooltip: 'Options',
        onSelected: (action) {
          switch (action) {
            case _SubjectAction.rename:
              _renameSubject(subject);
            case _SubjectAction.delete:
              _deleteSubject(subject);
          }
        },
        itemBuilder: (context) => const [
          PopupMenuItem(value: _SubjectAction.rename, child: Text('Renommer')),
          PopupMenuItem(value: _SubjectAction.delete, child: Text('Supprimer')),
        ],
      ),
    );
  }

  /// Asks for a name. The dialog gives it to the ViewModel and shows its
  /// message if the name is refused.
  Future<void> _addSubject() {
    return showDialog<void>(
      context: context,
      builder: (context) => SubjectNameDialog(
        title: 'Nouvelle matière',
        confirmLabel: 'Créer',
        onConfirm: _viewModel.addSubject,
      ),
    );
  }

  /// Asks for the new name (the field starts with the current one).
  Future<void> _renameSubject(Subject subject) {
    return showDialog<void>(
      context: context,
      builder: (context) => SubjectNameDialog(
        title: 'Renommer la matière',
        confirmLabel: 'Renommer',
        initialName: subject.name,
        onConfirm: (name) => _viewModel.renameSubject(subject, name),
      ),
    );
  }

  /// Asks for confirmation, then deletes. Nothing to do afterwards: the
  /// Stream brings the list without this subject.
  Future<void> _deleteSubject(Subject subject) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        // The title contains the name, which can be long.
        scrollable: true,
        // \u00A0: a space that never goes to the next line, so that "?" does
        // not end up alone there.
        title: Text('Supprimer «\u00A0${subject.name}\u00A0»\u00A0?'),
        content: const Text(
          'Ses cours et leurs fiches seront supprimés aussi. '
          'Cette action est définitive.',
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
    // null when the dialog is closed by tapping outside it.
    if (confirmed != true || !mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    final error = await _viewModel.deleteSubject(subject);
    if (error != null) showMessage(messenger, error);
  }
}
