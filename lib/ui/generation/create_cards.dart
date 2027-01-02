import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../data/repositories/generation_repository.dart';
import '../../data/services/background/generation_background.dart';
import '../../domain/models/generation.dart';
import '../../domain/use_cases/course_generator.dart';
import '../../routing/router.dart';
import '../core/design/action_block.dart';
import '../core/snack_bars.dart';
import '../new_course/notification_question.dart';

/// Asks for a confirmation, because the AI is paid, then makes the cards of
/// the course [courseId] and shows the progress.
///
/// If they are already being made, only shows the progress.
Future<void> createCards(
  BuildContext context, {
  required int courseId,
  required String title,
}) async {
  final messenger = ScaffoldMessenger.of(context);
  final generator = context.read<CourseGenerator>();
  final background = context.read<GenerationBackground>();
  final router = GoRouter.of(context);
  try {
    var id = await context.read<GenerationRepository>().findUnfinishedCards(
      courseId,
    );
    if (id == null) {
      if (!context.mounted) return;
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (context) => _ConfirmDialog(title: title),
      );
      if (confirmed != true) return;
      id = await generator.startCards(courseId);
      if (id == null) {
        showMessage(
          messenger,
          'Ce cours a déjà des fiches, n’a pas de texte ou n’existe plus.',
        );
        return;
      }
      // The work is already running: the answer changes nothing for it.
      if (context.mounted) await askForNotifications(context, background);
    }
    router.push(Routes.generation(id));
  } catch (error) {
    debugPrint('createCards: ${error.runtimeType}');
    showMessage(messenger, 'Impossible de créer les fiches. Réessayez.');
  }
}

class _ConfirmDialog extends StatelessWidget {
  const _ConfirmDialog({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) => AlertDialog(
    scrollable: true,
    title: const Text('Créer les fiches\u00A0?'),
    content: Text(
      'L’IA va lire «\u00A0$title\u00A0» et écrire ses fiches. C’est un seul '
      'appel payant, compté dans vos dépenses. Le texte du cours ne change '
      'pas.',
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context, false),
        child: const Text('Annuler'),
      ),
      FilledButton(
        onPressed: () => Navigator.pop(context, true),
        child: const Text('Créer les fiches'),
      ),
    ],
  );
}

/// The action at the bottom of the empty cards screen of a course.
class CreateCardsBlock extends StatefulWidget {
  const CreateCardsBlock({
    super.key,
    required this.courseId,
    required this.title,
  });

  final int courseId;
  final String title;

  @override
  State<CreateCardsBlock> createState() => _CreateCardsBlockState();
}

class _CreateCardsBlockState extends State<CreateCardsBlock> {
  late final Stream<List<Generation>> _unfinished;
  bool _isBusy = false;

  @override
  void initState() {
    super.initState();
    // Once, not in build: each call would start listening again.
    _unfinished = context.read<GenerationRepository>().watchUnfinished();
  }

  Future<void> _create() async {
    if (_isBusy) return; // Double tap.
    _isBusy = true;
    await createCards(context, courseId: widget.courseId, title: widget.title);
    _isBusy = false;
  }

  @override
  Widget build(BuildContext context) => StreamBuilder(
    stream: _unfinished,
    builder: (context, snapshot) {
      final isRunning = (snapshot.data ?? const []).any(
        (generation) => generation.cardsForCourseId == widget.courseId,
      );
      return PrimaryActionBlock(
        label: isRunning ? 'Voir la préparation' : 'Créer les fiches',
        trailing: Icon(
          isRunning ? Icons.chevron_right : Icons.auto_awesome_outlined,
        ),
        onPressed: _create,
      );
    },
  );
}
