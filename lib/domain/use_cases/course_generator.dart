import 'dart:async';
import 'dart:io';

import '../../data/repositories/generation_repository.dart';
import '../../data/services/background/generation_background.dart';
import '../generation/ai_answers.dart';
import '../generation/ai_prompts.dart';
import '../generation/course_outline.dart';
import '../models/ai_call.dart';
import '../models/ai_exception.dart';
import '../models/ai_request.dart';
import '../models/card_draft.dart';
import '../models/document_kind.dart';
import '../models/generation.dart';
import '../models/generation_output.dart';

/// Turns photos or a PDF into a course and its cards, one step at a time, or
/// into a correction and its method cards (see [DocumentKind]). Also makes the
/// cards of a course that already exists (see [startCards]).
///
/// Each result is saved before the next step. After a failure or a restart of
/// the app, the work continues at the first missing result: an answer already
/// paid for is never asked for again.
class CourseGenerator {
  CourseGenerator({
    required this._generations,
    required this._ask,
    required this._loadPrompt,
    this._now = DateTime.now,
    this._background = const NoGenerationBackground(),
  });

  final GenerationRepository _generations;

  /// AiRepository.ask in the app.
  final Future<AiResponse> Function(AiRequest request) _ask;

  /// Reads a file of assets/ (rootBundle.loadString in the app).
  final Future<String> Function(String path) _loadPrompt;

  /// The clock, replaced in the tests. Not a Stopwatch: on Android it stops
  /// while the phone sleeps, and a call can go on with the screen off.
  final DateTime Function() _now;

  /// Keeps the app alive during the work, and shows the notifications.
  final GenerationBackground _background;

  /// The generations shown as in progress, with their current step.
  final _steps = <int, GenerationStep>{};

  /// Those that only make cards. Only for the notifications.
  final _cardsOnly = <int>{};

  /// Those that write a correction. Only for the notifications.
  final _corrections = <int>{};

  /// The generations at work, so that none runs twice at the same time.
  final _running = <int, Future<void>>{};

  /// The calls to [retry] that are not finished.
  final _retrying = <int, Future<void>>{};

  /// The calls to the AI in progress, by generation. Completed by [abandon].
  final _calls = <int, Completer<void>>{};

  /// The answers that could not be saved (phone full), by generation. Kept for
  /// the next attempt: they are already paid for.
  final _unsaved = <int, String>{};

  /// Saves the [files], which are a document of this [kind], and starts making
  /// the [output]. Returns the id of the generation without waiting for the
  /// end: follow it with GenerationRepository.watchGeneration.
  Future<int> start({
    required int subjectId,
    required List<AiFile> files,
    DocumentKind kind = DocumentKind.course,
    GenerationOutput output = GenerationOutput.textAndCards,
  }) async {
    if (files.isEmpty) throw ArgumentError('No page to send.');
    final id = await _generations.addGeneration(
      subjectId: subjectId,
      files: files,
      kind: kind,
      output: output,
    );
    unawaited(run(id));
    return id;
  }

  /// Starts making the cards of the course [courseId], with one paid call.
  /// Returns the id of the generation, without waiting for the end.
  ///
  /// Nothing is started if one is not finished yet for this course: its id is
  /// returned. null if the course already has cards, has no text or no longer
  /// exists.
  Future<int?> startCards(int courseId) async {
    final generation = await _generations.addCardsGeneration(courseId);
    if (generation == null) return null;
    if (generation.isNew) unawaited(run(generation.id));
    return generation.id;
  }

  /// Continues a generation stopped by an error.
  ///
  /// Called again before the end (double tap), it only waits for the first
  /// call: otherwise it would erase a new error and make another paid call.
  ///
  /// [confirmContent]: the AI found nothing to study in the pages, but the user
  /// asks to go on. It is then not checked again.
  Future<void> retry(int id, {bool confirmContent = false}) =>
      _retrying[id] ??= _retry(id, confirmContent).whenComplete(() {
        // Braces needed: see run.
        _retrying.remove(id);
      });

  Future<void> _retry(int id, bool confirmContent) async {
    await _running[id];
    await _generations.clearError(id, confirmContent: confirmContent);
    _tell(() => _background.hideOutcome(id));
    await run(id);
  }

  /// Gives up a generation, even during a call to the AI: the call is stopped,
  /// and what it has already used is counted.
  Future<void> abandon(int id) async {
    // First: if it fails, the work goes on.
    await _generations.deleteGeneration(id);
    _calls.remove(id)?.complete();
    _steps.remove(id);
    _tell(() => _background.hideOutcome(id));
    _showProgress();
  }

  /// Continues, one after the other, the generations cut by the closing of
  /// the app. To call once, at launch.
  Future<void> resumeInterrupted() async {
    final ids = await _generations.getInterruptedIds();
    try {
      // All announced at once. Otherwise the phone could close the app between
      // two of them, and it forbids starting again from the background.
      for (final id in ids) {
        final generation = await _generations.getGeneration(id);
        if (generation == null) continue;
        _steps[id] ??= generation.nextStep;
        _rememberProduct(generation);
      }
      _showProgress();
      for (final id in ids) {
        await run(id);
      }
    } finally {
      // Nothing to remove, unless an error stopped the loop.
      for (final id in ids) {
        if (!_running.containsKey(id)) _steps.remove(id);
      }
      _showProgress();
    }
  }

  /// Does all the missing steps, until the end or the first error.
  Future<void> run(int id) => _running[id] ??= _run(id).whenComplete(() {
    // Braces needed: "=> _running.remove(id)" would return this same Future,
    // and whenComplete would wait for itself forever.
    _running.remove(id);
  });

  Future<void> _run(int id) async {
    try {
      await _doSteps(id);
    } finally {
      _steps.remove(id);
      _showProgress();
    }
  }

  Future<void> _doSteps(int id) async {
    // False until something is done: a generation already finished must not be
    // announced again.
    var hasWorked = false;
    while (true) {
      // Read again at each turn: the database is the only truth.
      final generation = await _generations.getGeneration(id);
      // Deleted in the meantime, or stopped by an error.
      if (generation == null) {
        _unsaved.remove(id);
        return;
      }
      if (generation.error != null) {
        if (hasWorked) {
          _tell(
            () => _background.showFailure(
              id,
              cardsOnly: generation.isCardsOnly,
              isCorrection: generation.isCorrection,
            ),
          );
        }
        return;
      }
      final step = generation.nextStep;
      if (step != GenerationStep.done) {
        hasWorked = true;
        _steps[id] = step;
        _rememberProduct(generation);
        _showProgress();
      }
      switch (step) {
        case GenerationStep.course:
          await _call(generation, AiTask.course);
        case GenerationStep.review:
          await _call(generation, AiTask.review);
        case GenerationStep.cards:
          await _call(generation, AiTask.cards);
        case GenerationStep.save:
          await _save(generation);
        case GenerationStep.done:
          if (hasWorked) {
            final title = generation.isForExistingCourse
                ? await _titleForCards(generation)
                : _title(generation);
            // null: the course was deleted just now.
            if (title != null) {
              _tell(
                () => _background.showReady(
                  id,
                  title: title,
                  cardsOnly: generation.isCardsOnly,
                  isCorrection: generation.isCorrection,
                ),
              );
            }
          }
          return;
      }
    }
  }

  Future<String?> _titleForCards(Generation generation) async {
    try {
      return (await _generations.getCourseForCards(generation)).title;
    } catch (_) {
      return null;
    }
  }

  void _rememberProduct(Generation generation) {
    if (generation.isCardsOnly) _cardsOnly.add(generation.id);
    if (generation.isCorrection) _corrections.add(generation.id);
  }

  void _showProgress() => _tell(
    () => _background.showProgress(
      {..._steps},
      cardsOnly: {..._cardsOnly},
      corrections: {..._corrections},
    ),
  );

  /// Does not wait, and ignores the errors: the notifications must never
  /// block or break a generation.
  static void _tell(Future<void> Function() action) =>
      unawaited(Future.sync(action).catchError((Object _) {}));

  /// Makes one AI call and saves its result, or the error.
  Future<void> _call(Generation generation, AiTask task) async {
    final unsaved = _unsaved[generation.id];
    if (unsaved != null) return _saveAgain(generation, task, unsaved);
    final abandoned = _calls[generation.id] = Completer<void>();
    AiResponse? response;
    final start = _now();
    var duration = Duration.zero;
    try {
      response = await _ask(
        AiRequest(
          task: task,
          kind: generation.kind,
          instructions: await buildGenerationPrompt(
            task,
            generation,
            _loadPrompt,
          ),
          text: switch (task) {
            // Read at each attempt: the folder may have changed. A course is
            // written from its pages alone.
            AiTask.course when generation.isCorrection => courseOutline(
              await _generations.getCoursesWithoutCorrections(
                generation.subjectId,
              ),
            ),
            AiTask.course => '',
            AiTask.review => generation.draft!,
            // Read now and not at the start: after an error, the user may have
            // changed the text.
            AiTask.cards when generation.isForExistingCourse =>
              (await _generations.getCourseForCards(generation)).content,
            // The pages are enough.
            AiTask.cards when generation.isCardsOnly => '',
            AiTask.cards => _correctedCourse(generation),
          },
          files: generation.readsPages(task)
              ? await _generations.readFiles(generation)
              : const [],
          isAbandoned: () async =>
              await _generations.getGeneration(generation.id) == null,
          whenAbandoned: abandoned.future,
        ),
      );
      duration = _now().difference(start);
      final text = withoutFence(response.text);
      if (generation.readsPages(task) && saysNoContent(text)) {
        throw const AiException(AiErrorKind.noContent);
      }
      // Checked now: once saved, the answer would never be asked for again.
      switch (task) {
        case AiTask.course:
          if (text.isEmpty) throw const FormatException('Empty course.');
        case AiTask.review:
          applyFixes(generation.draft!, text);
        case AiTask.cards:
          _readCards(generation, text);
      }
      try {
        await _generations.saveAnswer(
          generation,
          text,
          _toCall(task, response, duration),
        );
      } catch (error) {
        _unsaved[generation.id] = text;
        throw _notSaved(error);
      }
    } catch (error) {
      if (response == null && error is AiException) {
        response = error.response;
        duration = _now().difference(start);
      }
      await _generations.saveError(
        generation,
        _toAiException(error),
        response == null ? null : _toCall(task, response, duration),
      );
    } finally {
      _calls.remove(generation.id);
    }
  }

  /// Saves an answer that could not be saved the first time. What it used was
  /// given to the repository then, with the error.
  Future<void> _saveAgain(
    Generation generation,
    AiTask task,
    String text,
  ) async {
    try {
      await _generations.saveLateAnswer(generation, task, text);
      _unsaved.remove(generation.id);
    } catch (error) {
      await _generations.saveError(generation, _notSaved(error));
    }
  }

  Future<void> _save(Generation generation) async {
    try {
      // Already checked when it was received. The user may have changed the kind
      // of the document since: an empty list must not become an error.
      final cards = generation.hasCards
          ? readCards(generation.cardsJson!, allowNone: true).cards
          : const <CardDraft>[];
      if (generation.isForExistingCourse) {
        await _generations.finishCards(generation.id, cards);
        return;
      }
      await _generations.finish(
        generation.id,
        title: _title(generation),
        // Cards always belong to a course: here, one without text.
        content: generation.isCardsOnly ? '' : _correctedCourse(generation),
        cards: cards,
      );
    } catch (error) {
      await _generations.saveError(generation, _notSaved(error));
    }
  }

  /// The title of the course being made, once its last answer is there.
  static String _title(Generation generation) {
    if (generation.isCardsOnly) {
      return cardsTitle(generation.cardsJson!, untitled: 'Fiches sans titre');
    }
    final content = _correctedCourse(generation);
    return generation.isCorrection
        ? courseTitle(content, untitled: 'Corrigé sans titre')
        : courseTitle(content);
  }

  static List<CardDraft> _readCards(Generation generation, String json) =>
      readCards(json, allowNone: generation.kind.isCorrection).cards;

  static AiException _notSaved(Object error) =>
      AiException(AiErrorKind.notSaved, '${error.runtimeType}');

  static AiCall _toCall(AiTask task, AiResponse response, Duration duration) =>
      AiCall(
        task: task,
        model: response.model,
        inputTokens: response.inputTokens,
        outputTokens: response.outputTokens,
        duration: duration,
      );

  static String _correctedCourse(Generation generation) =>
      applyFixes(generation.draft!, generation.reviewJson!).course;

  /// Any failure must be saved, even an unknown one: otherwise the generation
  /// would look in progress forever.
  static AiException _toAiException(Object error) => switch (error) {
    AiException() => error,
    FormatException() => AiException(AiErrorKind.badAnswer, error.message),
    FileSystemException() => const AiException(AiErrorKind.missingFiles),
    _ => AiException(AiErrorKind.unexpected, '${error.runtimeType}'),
  };
}
