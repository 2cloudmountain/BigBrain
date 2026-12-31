import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../data/repositories/generation_repository.dart';
import '../../domain/models/generation.dart';
import '../../domain/models/subject.dart';
import '../../routing/router.dart';
import '../core/design/app_colors.dart';
import '../core/design/status_line.dart';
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
    final colors = AppColors.of(context);

    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) {
        final generations = _viewModel.generations;
        if (generations.isEmpty) return const SizedBox.shrink();
        return ColoredBox(
          color: colors.page,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < generations.length; i++)
                _buildTile(
                  generations[i],
                  showBottomHairline: i < generations.length - 1,
                ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildTile(Generation generation, {required bool showBottomHairline}) {
    final colors = AppColors.of(context);
    final product = generation.isCardsOnly
        ? 'Fiches'
        : generation.isCorrection
        ? 'Corrigé'
        : 'Cours';
    final hasError = generation.error != null;
    final subject = widget.subjects
        .where((subject) => subject.id == generation.subjectId)
        .firstOrNull;
    return StatusLine(
      label:
          '$product '
          '${hasError ? 'à reprendre' : 'en préparation'}',
      subtitle: [
        ?subject?.name,
        hasError
            ? 'arrêté par une erreur'
            : generationStepLabel(
                generation.nextStep,
                isCorrection: generation.isCorrection,
              ),
      ].join(' – '),
      kind: hasError ? StatusKind.error : StatusKind.inProgress,
      backgroundColor: colors.page,
      showBottomHairline: showBottomHairline,
      onTap: () => context.push(Routes.generation(generation.id)),
    );
  }
}
