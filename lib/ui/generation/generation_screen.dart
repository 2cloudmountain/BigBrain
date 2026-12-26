import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../data/repositories/course_repository.dart';
import '../../data/repositories/generation_repository.dart';
import '../../domain/models/generation.dart';
import '../../domain/use_cases/course_generator.dart';
import '../../routing/router.dart';
import '../core/ai_error_message.dart';
import '../core/snack_bars.dart';
import 'generation_step_label.dart';
import 'generation_view_model.dart';
import 'usage_text.dart';

/// Progress of the writing of a course, then its title.
class GenerationScreen extends StatefulWidget {
  const GenerationScreen({super.key, required this.generationId});

  final int generationId;

  @override
  State<GenerationScreen> createState() => _GenerationScreenState();
}

class _GenerationScreenState extends State<GenerationScreen> {
  late final GenerationViewModel _viewModel;

  @override
  void initState() {
    super.initState();
    _viewModel = GenerationViewModel(
      widget.generationId,
      context.read<GenerationRepository>(),
      context.read<CourseRepository>(),
      context.read<CourseGenerator>(),
    );
  }

  @override
  void dispose() {
    _viewModel.dispose();
    super.dispose();
  }

  Future<void> _retry() async {
    final messenger = ScaffoldMessenger.of(context);
    final error = await _viewModel.retry();
    if (error != null) showMessage(messenger, error);
  }

  Future<void> _giveUp() async {
    final messenger = ScaffoldMessenger.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Abandonner ce cours ?'),
        content: const Text(
          'Les pages envoyées et le travail déjà fait par l’IA seront perdus.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Abandonner'),
          ),
        ],
      ),
    );
    // The course may have been finished while the dialog was open.
    if (confirmed != true || _viewModel.generation?.courseId != null) return;
    final error = await _viewModel.giveUp();
    if (error != null) {
      showMessage(messenger, error);
    } else if (mounted) {
      context.go(Routes.courses);
    }
  }

  Future<String?> _open(String title) async {
    final course = _viewModel.course!;
    final error = await _viewModel.saveTitle(title);
    // go: "back" then returns to the courses of the subject.
    if (error == null && mounted) {
      context.go(Routes.courseReader(course.subjectId, course.id));
    }
    return error;
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _viewModel,
      builder: (context, _) {
        final generation = _viewModel.generation;
        return Scaffold(
          appBar: AppBar(
            title: const Text('Préparation du cours'),
            actions: [
              if (generation != null && generation.courseId == null)
                IconButton(
                  onPressed: _giveUp,
                  icon: const Icon(Icons.delete_outline),
                  tooltip: 'Abandonner ce cours',
                ),
            ],
          ),
          body: SafeArea(top: false, child: _buildBody(generation)),
        );
      },
    );
  }

  Widget _buildBody(Generation? generation) {
    if (_viewModel.isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (generation == null) {
      return const Center(child: Text('Cet envoi n’existe plus.'));
    }
    final error = generation.error;
    final course = _viewModel.course;
    final total = _viewModel.totalUsage;
    final colors = Theme.of(context).colorScheme;
    return ListView(
      padding: const EdgeInsets.symmetric(vertical: 8),
      children: [
        for (final step in GenerationStep.values)
          if (step != GenerationStep.done) _buildStep(step),
        if (total != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Text(
              'Total : ${durationText(total.duration)}, '
              '${costText(total.cost)} (${generation.inputTokens} tokens lus, '
              '${generation.outputTokens} écrits)',
            ),
          ),
        const SizedBox(height: 8),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: error != null
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      aiErrorMessage(error),
                      style: TextStyle(color: colors.error),
                    ),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: _retry,
                      icon: const Icon(Icons.refresh),
                      label: const Text('Réessayer'),
                    ),
                  ],
                )
              : course != null
              ? _FinishedCourse(
                  title: course.title,
                  summary: _summary(),
                  onOpen: _open,
                )
              : const Text(
                  'Cela prend quelques minutes. Vous pouvez quitter cet écran, '
                  'mais gardez l’app ouverte. Si elle se ferme, le travail '
                  'reprendra à la prochaine ouverture.',
                ),
        ),
      ],
    );
  }

  Widget _buildStep(GenerationStep step) {
    final colors = Theme.of(context).colorScheme;
    final status = _viewModel.statusOf(step);
    final usage = _viewModel.usageOf(step);
    return ListTile(
      leading: switch (status) {
        StepStatus.waiting => const Icon(Icons.radio_button_unchecked),
        StepStatus.running => const SizedBox.square(
          dimension: 24,
          child: CircularProgressIndicator(strokeWidth: 3),
        ),
        StepStatus.done => Icon(Icons.check_circle, color: colors.primary),
        StepStatus.failed => Icon(Icons.error_outline, color: colors.error),
      },
      title: Text(generationStepLabel(step)),
      subtitle: Text(switch (status) {
        StepStatus.waiting => 'En attente',
        StepStatus.running => 'En cours',
        StepStatus.done => 'Fait',
        StepStatus.failed => 'Arrêté par une erreur',
      }),
      trailing: usage == null
          ? null
          // Limited: with very large text, it would take the whole row.
          : ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 112),
              child: Text(
                '${durationText(usage.duration)}\n${costText(usage.cost)}',
                textAlign: TextAlign.end,
              ),
            ),
    );
  }

  String _summary() {
    final cards = _viewModel.cardCount;
    final ignoredCards = _viewModel.ignoredCards;
    final ignoredFixes = _viewModel.ignoredFixes;
    return [
      cards == 1 ? '1 fiche créée.' : '$cards fiches créées.',
      if (ignoredCards > 0) 'Fiches inutilisables ignorées : $ignoredCards.',
      if (ignoredFixes > 0)
        'Corrections de l’IA non appliquées, faute de savoir où : '
            '$ignoredFixes.',
    ].join('\n');
  }
}

/// The title proposed by the AI, which can be changed, and the button that
/// opens the course.
class _FinishedCourse extends StatefulWidget {
  const _FinishedCourse({
    required this.title,
    required this.summary,
    required this.onOpen,
  });

  final String title;
  final String summary;

  /// Returns the message to show if the title could not be saved.
  final Future<String?> Function(String title) onOpen;

  @override
  State<_FinishedCourse> createState() => _FinishedCourseState();
}

class _FinishedCourseState extends State<_FinishedCourse> {
  late final _controller = TextEditingController(text: widget.title);
  String? _error;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _open() async {
    final error = await widget.onOpen(_controller.text);
    if (mounted) setState(() => _error = error);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(widget.summary),
        const SizedBox(height: 16),
        TextField(
          controller: _controller,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(
            labelText: 'Titre du cours',
            border: const OutlineInputBorder(),
            errorText: _error,
          ),
          onSubmitted: (_) => _open(),
        ),
        const SizedBox(height: 16),
        FilledButton.icon(
          onPressed: _open,
          icon: const Icon(Icons.menu_book),
          label: const Text('Ouvrir le cours'),
        ),
      ],
    );
  }
}
