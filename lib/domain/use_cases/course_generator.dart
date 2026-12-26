import 'dart:async';
import 'dart:io';

import '../../data/repositories/generation_repository.dart';
import '../generation/ai_answers.dart';
import '../models/ai_call.dart';
import '../models/ai_exception.dart';
import '../models/ai_request.dart';
import '../models/generation.dart';

/// Turns photos or a PDF into a course and its cards, one step at a time.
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
  });

  final GenerationRepository _generations;

  /// AiRepository.ask in the app.
  final Future<AiResponse> Function(AiRequest request) _ask;

  /// Reads a file of assets/ (rootBundle.loadString in the app).
  final Future<String> Function(String path) _loadPrompt;

  /// The clock, replaced in the tests. Not a Stopwatch: on Android it stops
  /// while the phone sleeps, and a call can go on with the screen off.
  final DateTime Function() _now;

  /// The generations at work, so that none runs twice at the same time.
  final _running = <int, Future<void>>{};

  /// The calls to [retry] that are not finished.
  final _retrying = <int, Future<void>>{};

  /// Saves the [files] and starts the generation. Returns its id without
  /// waiting for the end: follow it with GenerationRepository.watchGeneration.
  Future<int> start({
    required int subjectId,
    required List<AiFile> files,
  }) async {
    if (files.isEmpty) throw ArgumentError('No page to send.');
    final id = await _generations.addGeneration(
      subjectId: subjectId,
      files: files,
    );
    unawaited(run(id));
    return id;
  }

  /// Continues a generation stopped by an error.
  ///
  /// Called again before the end (double tap), it only waits for the first
  /// call: otherwise it would erase a new error and make another paid call.
  Future<void> retry(int id) => _retrying[id] ??= _retry(id).whenComplete(() {
    // Braces needed: see run.
    _retrying.remove(id);
  });

  Future<void> _retry(int id) async {
    await _running[id];
    await _generations.clearError(id);
    await run(id);
  }

  /// Continues, one after the other, the generations cut by the closing of
  /// the app. To call once, at launch.
  Future<void> resumeInterrupted() async {
    for (final id in await _generations.getInterruptedIds()) {
      await run(id);
    }
  }

  /// Does all the missing steps, until the end or the first error.
  Future<void> run(int id) => _running[id] ??= _run(id).whenComplete(() {
    // Braces needed: "=> _running.remove(id)" would return this same Future,
    // and whenComplete would wait for itself forever.
    _running.remove(id);
  });

  Future<void> _run(int id) async {
    while (true) {
      // Read again at each turn: the database is the only truth.
      final generation = await _generations.getGeneration(id);
      // Deleted in the meantime, or stopped by an error.
      if (generation == null || generation.error != null) return;
      switch (generation.nextStep) {
        case GenerationStep.course:
          await _call(generation, AiTask.course);
        case GenerationStep.review:
          await _call(generation, AiTask.review);
        case GenerationStep.cards:
          await _call(generation, AiTask.cards);
        case GenerationStep.save:
          await _save(generation);
        case GenerationStep.done:
          return;
      }
    }
  }

  /// Makes one AI call and saves its result, or the error.
  Future<void> _call(Generation generation, AiTask task) async {
    AiResponse? response;
    final start = _now();
    var duration = Duration.zero;
    try {
      response = await _ask(
        AiRequest(
          task: task,
          instructions: await _loadPrompt('assets/prompts/${task.name}.md'),
          text: switch (task) {
            AiTask.course => '',
            AiTask.review => generation.draft!,
            AiTask.cards => _correctedCourse(generation),
          },
          files: task == AiTask.course
              ? await _generations.readFiles(generation)
              : const [],
        ),
      );
      duration = _now().difference(start);
      final text = withoutFence(response.text);
      // Checked now: once saved, the answer would never be asked for again.
      switch (task) {
        case AiTask.course:
          if (text.isEmpty) throw const FormatException('Empty course.');
        case AiTask.review:
          applyFixes(generation.draft!, text);
        case AiTask.cards:
          readCards(text);
      }
      await _generations.saveAnswer(
        generation,
        text,
        _toCall(task, response, duration),
      );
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
    }
  }

  Future<void> _save(Generation generation) async {
    try {
      final content = _correctedCourse(generation);
      await _generations.finish(
        generation.id,
        title: courseTitle(content),
        content: content,
        cards: readCards(generation.cardsJson!).cards,
      );
    } catch (error) {
      await _generations.saveError(
        generation,
        AiException(AiErrorKind.notSaved, '${error.runtimeType}'),
      );
    }
  }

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
