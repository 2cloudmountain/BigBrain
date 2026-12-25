import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../data/repositories/generation_repository.dart';
import '../../domain/models/generation.dart';
import '../../domain/models/subject.dart';
import '../../routing/router.dart';
import 'generation_step_label.dart';
import 'unfinished_generations_view_model.dart';

/// The courses being written, or stopped by an error. Takes no room if there
/// are none.
class UnfinishedGenerations extends StatefulWidget {
  const UnfinishedGenerations({super.key, required this.subjects});

  /// To show the name of the subject of each course.
  final List<Subject> subjects;

  @override
  State<UnfinishedGenerations> createState() => _UnfinishedGenerationsState();
}

class _UnfinishedGenerationsState extends State<UnfinishedGenerations> {
  late final UnfinishedGenerationsViewModel _viewModel;

  @override
  void initState() {
    super.initState();
    _viewModel = UnfinishedGenerationsViewModel(
      context.read<GenerationRepository>(),
    );
  }

  @override
  void dispose() {
    _viewModel.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) => Column(
        children: [
          for (final generation in _viewModel.generations)
            _buildTile(generation),
        ],
      ),
    );
  }

  Widget _buildTile(Generation generation) {
    final hasError = generation.error != null;
    final subject = widget.subjects
        .where((subject) => subject.id == generation.subjectId)
        .firstOrNull;
    return ListTile(
      leading: hasError
          ? Icon(
              Icons.error_outline,
              color: Theme.of(context).colorScheme.error,
            )
          : const SizedBox.square(
              dimension: 24,
              child: CircularProgressIndicator(strokeWidth: 3),
            ),
      title: Text(hasError ? 'Cours à reprendre' : 'Cours en préparation'),
      subtitle: Text(
        [
          ?subject?.name,
          hasError
              ? 'arrêté par une erreur'
              : generationStepLabel(generation.nextStep),
        ].join(' – '),
      ),
      onTap: () => context.push(Routes.generation(generation.id)),
    );
  }
}
