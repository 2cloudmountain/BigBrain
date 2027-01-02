import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../data/repositories/course_repository.dart';
import '../../data/repositories/generation_repository.dart';
import '../../domain/generation/ai_answers.dart';
import '../../domain/generation/ai_cost.dart';
import '../../domain/models/ai_call.dart';
import '../../domain/models/ai_exception.dart';
import '../../domain/models/course.dart';
import '../../domain/models/generation.dart';
import '../../domain/use_cases/course_generator.dart';

enum StepStatus { waiting, running, done, failed }

/// Time and money spent. cost: in dollars, null if unknown.
typedef Usage = ({Duration duration, double? cost});

/// ViewModel of the progress screen of one generation.
///
/// It does not run the generation: it only listens to the database, where
/// CourseGenerator saves each result. That is why the screen can be closed
/// and opened again at any time.
class GenerationViewModel extends ChangeNotifier {
  GenerationViewModel(
    this.generationId,
    this._generations,
    this._courses,
    this._generator,
  ) {
    _subscription = _generations
        .watchGeneration(generationId)
        .listen(_onGeneration, onError: _onError);
  }

  final int generationId;
  final GenerationRepository _generations;
  final CourseRepository _courses;
  final CourseGenerator _generator;
  late final StreamSubscription<Generation?> _subscription;

  Generation? _generation;
  bool _isLoading = true;
  bool _hasError = false;
  Course? _course;

  /// The title of [_course] after the last change made here.
  String? _savedTitle;
  int _ignoredFixes = 0;
  int _cardCount = 0;
  int _ignoredCards = 0;
  bool _isDisposed = false;

  bool get isLoading => _isLoading;

  /// True if the generation, or the course it created, could not be read.
  bool get hasError => _hasError;

  /// null if it was deleted (or could not be read: see [hasError]).
  Generation? get generation => _generation;

  /// The course created, or that received the cards. null until the end.
  Course? get course => _course;

  /// Corrections of the AI whose place in the course was not certain.
  int get ignoredFixes => _ignoredFixes;

  int get cardCount => _cardCount;

  /// Cards of the AI that were unusable.
  int get ignoredCards => _ignoredCards;

  /// The steps to show, without the ones that this generation does not have.
  List<GenerationStep> get steps => [
    if (!_generation!.isCardsOnly) ...[
      GenerationStep.course,
      GenerationStep.review,
    ],
    if (_generation!.hasCards) GenerationStep.cards,
    GenerationStep.save,
  ];

  StepStatus statusOf(GenerationStep step) {
    final generation = _generation!;
    final next = generation.nextStep;
    if (step.index < next.index) return StepStatus.done;
    if (step != next) return StepStatus.waiting;
    return generation.error == null ? StepStatus.running : StepStatus.failed;
  }

  /// What [step] used, new attempts included. null if no answer was received.
  Usage? usageOf(GenerationStep step) => _usage(
    // The AI calls have the same names as their steps.
    _generation!.calls.where((call) => call.task.name == step.name),
  );

  /// What the whole generation used until now.
  Usage? get totalUsage => _usage(_generation!.calls);

  static Usage? _usage(Iterable<AiCall> calls) => calls.isEmpty
      ? null
      : (duration: totalDuration(calls), cost: costInDollars(calls));

  Future<void> _onGeneration(Generation? generation) async {
    _generation = generation;
    _isLoading = false;
    _hasError = false;
    notifyListeners();
    final courseId = generation?.courseId;
    if (generation == null || courseId == null || _course != null) return;
    try {
      final course = await _courses.getCourse(courseId);
      if (_isDisposed) return;
      if (!generation.isCardsOnly) {
        _ignoredFixes = applyFixes(
          generation.draft!,
          generation.reviewJson!,
        ).ignored;
      }
      // allowNone: checked when it was received, see CourseGenerator.
      if (generation.hasCards) {
        final cards = readCards(generation.cardsJson!, allowNone: true);
        _cardCount = cards.cards.length;
        _ignoredCards = cards.ignored;
      }
      _course = course;
      notifyListeners();
    } catch (error) {
      debugPrint('GenerationViewModel: $error');
      // Course deleted at the same moment: the Stream says so, before or
      // after this error.
      if (_isDisposed || _generation == null) return;
      _hasError = true;
      notifyListeners();
    }
  }

  void _onError(Object error) {
    debugPrint('GenerationViewModel: $error');
    _isLoading = false;
    _hasError = true;
    notifyListeners();
  }

  /// True if it stopped because the AI found nothing to study in the pages.
  bool get hasNoContent => _generation?.error?.kind == AiErrorKind.noContent;

  /// Continues after an error, even [hasNoContent]: the user has the last
  /// word. The Stream shows the rest.
  Future<String?> retry() async {
    try {
      await _generator.retry(generationId, confirmContent: hasNoContent);
      return null;
    } catch (error) {
      debugPrint('GenerationViewModel.retry: $error');
      return 'Impossible de réessayer.';
    }
  }

  /// Returns null if it worked, otherwise the message to show.
  Future<String?> giveUp() async {
    try {
      await _generator.abandon(generationId);
      return null;
    } catch (error) {
      debugPrint('GenerationViewModel.giveUp: $error');
      final generation = _generation;
      if (generation == null) return 'Impossible d’abandonner ce cours.';
      return generation.isCardsOnly
          ? 'Impossible d’abandonner ces fiches.'
          : generation.isCorrection
          ? 'Impossible d’abandonner ce corrigé.'
          : 'Impossible d’abandonner ce cours.';
    }
  }

  /// Saves the title if it was changed. Returns null if it worked, otherwise
  /// the message to show.
  Future<String?> saveTitle(String title) async {
    final course = _course!;
    final cleanTitle = title.trim();
    if (cleanTitle.isEmpty) return 'Le titre ne peut pas être vide.';
    if (cleanTitle == (_savedTitle ?? course.title)) return null;
    try {
      await _courses.renameCourse(course.id, cleanTitle);
      _savedTitle = cleanTitle;
      return null;
    } catch (error) {
      debugPrint('GenerationViewModel.saveTitle: $error');
      return 'Impossible d’enregistrer le titre.';
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    _subscription.cancel();
    super.dispose();
  }
}
