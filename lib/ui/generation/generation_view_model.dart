import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../data/repositories/course_repository.dart';
import '../../data/repositories/generation_repository.dart';
import '../../domain/generation/ai_answers.dart';
import '../../domain/models/course.dart';
import '../../domain/models/generation.dart';
import '../../domain/use_cases/course_generator.dart';

enum StepStatus { waiting, running, done, failed }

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
  Course? _course;
  int _ignoredFixes = 0;
  int _cardCount = 0;
  int _ignoredCards = 0;
  bool _isDisposed = false;

  bool get isLoading => _isLoading;

  /// null if it was deleted (or could not be read).
  Generation? get generation => _generation;

  /// The course created, null until the end.
  Course? get course => _course;

  /// Corrections of the AI whose place in the course was not certain.
  int get ignoredFixes => _ignoredFixes;

  int get cardCount => _cardCount;

  /// Cards of the AI that were unusable.
  int get ignoredCards => _ignoredCards;

  StepStatus statusOf(GenerationStep step) {
    final generation = _generation!;
    final next = generation.nextStep;
    if (step.index < next.index) return StepStatus.done;
    if (step != next) return StepStatus.waiting;
    return generation.error == null ? StepStatus.running : StepStatus.failed;
  }

  Future<void> _onGeneration(Generation? generation) async {
    _generation = generation;
    _isLoading = false;
    notifyListeners();
    final courseId = generation?.courseId;
    if (generation == null || courseId == null || _course != null) return;
    try {
      final course = await _courses.getCourse(courseId);
      if (_isDisposed) return;
      _ignoredFixes = applyFixes(
        generation.draft!,
        generation.reviewJson!,
      ).ignored;
      final cards = readCards(generation.cardsJson!);
      _cardCount = cards.cards.length;
      _ignoredCards = cards.ignored;
      _course = course;
      notifyListeners();
    } catch (error) {
      // Course deleted at the same moment: the Stream will say so.
      debugPrint('GenerationViewModel: $error');
    }
  }

  void _onError(Object error) {
    debugPrint('GenerationViewModel: $error');
    _generation = null;
    _isLoading = false;
    notifyListeners();
  }

  /// Continues after an error. The Stream shows the rest.
  Future<String?> retry() async {
    try {
      await _generator.retry(generationId);
      return null;
    } catch (error) {
      debugPrint('GenerationViewModel.retry: $error');
      return 'Impossible de réessayer.';
    }
  }

  /// Returns null if it worked, otherwise the message to show.
  Future<String?> giveUp() async {
    try {
      await _generations.deleteGeneration(generationId);
      return null;
    } catch (error) {
      debugPrint('GenerationViewModel.giveUp: $error');
      return 'Impossible d’abandonner ce cours.';
    }
  }

  /// Saves the title if it was changed. Returns null if it worked, otherwise
  /// the message to show.
  Future<String?> saveTitle(String title) async {
    final course = _course!;
    final cleanTitle = title.trim();
    if (cleanTitle.isEmpty) return 'Le titre ne peut pas être vide.';
    if (cleanTitle == course.title) return null;
    try {
      await _courses.renameCourse(course.id, cleanTitle);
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
