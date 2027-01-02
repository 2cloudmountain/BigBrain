import 'package:drift/drift.dart';

import '../../domain/models/ai_call.dart';
import '../../domain/models/ai_exception.dart';
import '../../domain/models/ai_expense.dart';
import '../../domain/models/ai_request.dart';
import '../../domain/models/card_draft.dart';
import '../../domain/models/course.dart';
import '../../domain/models/document_kind.dart';
import '../../domain/models/generation.dart';
import '../../domain/models/generation_output.dart';
import '../services/database/app_database.dart';
import '../services/files/generation_files.dart';
import 'card_repository.dart';
import 'course_repository.dart';

/// The only way for the rest of the app to read and change generations.
/// It only saves; CourseGenerator decides what to do.
class GenerationRepository {
  GenerationRepository({
    required this._db,
    required this._files,
    required this._courses,
    required this._cards,
  });

  final AppDatabase _db;
  final GenerationFiles _files;
  final CourseRepository _courses;
  final CardRepository _cards;

  /// The errors that could not be saved (phone full), by generation. Read as if
  /// they were in the database: otherwise it would look in progress forever.
  final _unsavedErrors = <int, AiException>{};

  /// The calls that could not be counted, by generation. Counted with the next
  /// result that is saved.
  final _uncounted = <int, List<AiCall>>{};

  /// Emits again after each step. null if the generation was deleted.
  Stream<Generation?> watchGeneration(int id) =>
      _byId(id).watchSingleOrNull().map(_toGenerationOrNull);

  /// The generations in progress or stopped by an error, oldest first.
  Stream<List<Generation>> watchUnfinished() =>
      _unfinished().watch().map((rows) => rows.map(_toGeneration).toList());

  Future<Generation?> getGeneration(int id) =>
      _byId(id).getSingleOrNull().then(_toGenerationOrNull);

  /// The generations cut by the closing of the app, oldest first. Those
  /// stopped by an error are not included: they wait for the user.
  Future<List<int>> getInterruptedIds() async {
    final rows = await (_unfinished()..where((g) => g.errorKind.isNull()))
        .get();
    return [for (final row in rows) row.id];
  }

  /// Copies [files] into the app, then saves a new generation.
  Future<int> addGeneration({
    required int subjectId,
    required List<AiFile> files,
    DocumentKind kind = DocumentKind.course,
    GenerationOutput output = GenerationOutput.textAndCards,
  }) async {
    final paths = await _files.save(files);
    return _db
        .into(_db.generations)
        .insert(
          GenerationsCompanion.insert(
            subjectId: subjectId,
            files: paths,
            createdAt: DateTime.now().toUtc(),
            kind: Value(kind),
            output: Value(output),
          ),
        );
  }

  /// Saves a new generation that only makes the cards of the course
  /// [courseId], and returns its id.
  ///
  /// If one is not finished yet for this course, returns that one: the cards
  /// must never be paid for twice. null if there is nothing to do: the course
  /// already has cards, has no text, or no longer exists.
  Future<({int id, bool isNew})?> addCardsGeneration(int courseId) =>
      // In a transaction: a double tap cannot pass between the checks and the
      // insertion.
      _db.transaction(() async {
        final course = await (_db.select(
          _db.courses,
        )..where((c) => c.id.equals(courseId))).getSingleOrNull();
        if (course == null || course.content.trim().isEmpty) return null;
        final unfinished = await _unfinishedCards(courseId);
        if (unfinished != null) return (id: unfinished.id, isNew: false);
        final card =
            await (_db.select(_db.cards)
                  ..where((c) => c.courseId.equals(courseId))
                  ..limit(1))
                .getSingleOrNull();
        if (card != null) return null;
        final id = await _db
            .into(_db.generations)
            .insert(
              GenerationsCompanion.insert(
                subjectId: course.subjectId,
                files: const [],
                createdAt: DateTime.now().toUtc(),
                cardsForCourseId: Value(courseId),
                kind: Value(course.kind),
              ),
            );
        return (id: id, isNew: true);
      });

  /// The generation, not finished, that makes the cards of the course
  /// [courseId]; null if there is none.
  Future<int?> findUnfinishedCards(int courseId) async =>
      (await _unfinishedCards(courseId))?.id;

  Future<GenerationRow?> _unfinishedCards(int courseId) =>
      (_unfinished()
            ..where((g) => g.cardsForCourseId.equals(courseId))
            ..limit(1))
          .getSingleOrNull();

  /// The present text of the course that waits for its cards.
  Future<Course> getCourseForCards(Generation generation) =>
      _courses.getCourse(generation.cardsForCourseId!);

  /// The courses directly in the folder [subjectId], oldest first, without the
  /// exams and the exercises.
  Future<List<Course>> getCoursesWithoutCorrections(int subjectId) async {
    final rows =
        await (_db.select(_db.courses)
              ..where(
                (c) =>
                    c.subjectId.equals(subjectId) &
                    c.kind.equalsValue(DocumentKind.course),
              )
              ..orderBy([(c) => OrderingTerm.asc(c.id)]))
            .get();
    return [
      for (final row in rows)
        Course(
          id: row.id,
          subjectId: row.subjectId,
          title: row.title,
          content: row.content,
          createdAt: row.createdAt,
          kind: row.kind,
        ),
    ];
  }

  /// Throws a FileSystemException if a file is missing.
  Future<List<AiFile>> readFiles(Generation generation) =>
      _files.read(generation.files);

  /// Saves the result of one AI call: [text] is the cleaned answer.
  Future<void> saveAnswer(Generation generation, String text, AiCall call) =>
      _saveCall(generation, _answer(call.task, text), call);

  /// The same, for a call already given to [saveError].
  Future<void> saveLateAnswer(
    Generation generation,
    AiTask task,
    String text,
  ) => _saveCall(generation, _answer(task, text), null);

  static GenerationsCompanion _answer(AiTask task, String text) =>
      switch (task) {
        AiTask.course => GenerationsCompanion(draft: Value(text)),
        AiTask.review => GenerationsCompanion(reviewJson: Value(text)),
        AiTask.cards => GenerationsCompanion(cardsJson: Value(text)),
      };

  /// [call]: the answer, if there was one but it was unusable. It was billed
  /// all the same. If the phone is too full to save them, both are kept in
  /// memory: never throws for that.
  Future<void> saveError(
    Generation generation,
    AiException error, [
    AiCall? call,
  ]) async {
    try {
      await _saveCall(
        generation,
        GenerationsCompanion(
          errorKind: Value(error.kind),
          errorDetail: Value(error.detail),
        ),
        call,
      );
    } catch (_) {
      _unsavedErrors[generation.id] = error;
      if (call != null) (_uncounted[generation.id] ??= []).add(call);
      // Nothing changed in the database: the screens must read it again.
      _db.notifyUpdates({TableUpdate.onTable(_db.generations)});
    }
  }

  /// Everything the AI was asked since the first course, deleted ones
  /// included. Emits again after each call.
  Stream<List<AiExpense>> watchExpenses() => _db
      .select(_db.aiExpenses)
      .watch()
      .map(
        (rows) => [
          for (final row in rows)
            AiExpense(
              spentAt: row.spentAt,
              model: row.model,
              inputTokens: row.inputTokens,
              outputTokens: row.outputTokens,
              cacheWriteTokens: row.cacheWriteTokens,
              cacheReadTokens: row.cacheReadTokens,
            ),
        ],
      );

  /// [confirmContent]: the user says that the pages do hold something to study.
  Future<void> clearError(int id, {bool confirmContent = false}) async {
    // Before: the screens read the generation again after the update. Put back
    // if the phone is still too full.
    final unsaved = _unsavedErrors.remove(id);
    try {
      await _update(
        id,
        GenerationsCompanion(
          errorKind: const Value(null),
          errorDetail: const Value(null),
          isContentConfirmed: confirmContent
              ? const Value(true)
              : const Value.absent(),
        ),
      );
    } catch (_) {
      if (unsaved != null) _unsavedErrors[id] = unsaved;
      rethrow;
    }
  }

  /// Creates the course and its cards and marks the generation as done, all
  /// in one transaction: a failure in the middle leaves no half-made course,
  /// and a second call cannot create the course twice.
  Future<void> finish(
    int id, {
    required String title,
    required String content,
    required List<CardDraft> cards,
  }) => _db.transaction(() async {
    final row = await _byId(id).getSingleOrNull();
    if (row == null || row.courseId != null) return;
    final courseId = await _courses.addCourse(
      subjectId: row.subjectId,
      title: title,
      content: content,
      kind: row.kind,
    );
    await _cards.addCards(courseId, cards);
    await _update(id, GenerationsCompanion(courseId: Value(courseId)));
  });

  /// Adds the cards to the course that waits for them, whose text does not
  /// change, and marks the generation as done. Same guarantees as [finish].
  Future<void> finishCards(int id, List<CardDraft> cards) =>
      _db.transaction(() async {
        final row = await _byId(id).getSingleOrNull();
        // Without its course, the row no longer exists either (cascade).
        if (row == null || row.courseId != null) return;
        final courseId = row.cardsForCourseId!;
        await _cards.addCards(courseId, cards);
        await _update(id, GenerationsCompanion(courseId: Value(courseId)));
      });

  /// Gives up a generation. If it is running, CourseGenerator stops by itself
  /// after the current call. Its photos are deleted at the next launch.
  Future<void> deleteGeneration(int id) =>
      (_db.delete(_db.generations)..where((g) => g.id.equals(id))).go();

  /// Deletes the photos whose generation no longer exists (subject or course
  /// deleted). Only at launch: later, it could delete the photos of a
  /// generation being created.
  Future<void> deleteUnusedFiles() async {
    final rows = await _db.select(_db.generations).get();
    await _files.deleteAllExcept(rows.expand((row) => row.files));
  }

  SimpleSelectStatement<$GenerationsTable, GenerationRow> _byId(int id) =>
      _db.select(_db.generations)..where((g) => g.id.equals(id));

  SimpleSelectStatement<$GenerationsTable, GenerationRow> _unfinished() =>
      _db.select(_db.generations)
        ..where((g) => g.courseId.isNull())
        ..orderBy([(g) => OrderingTerm.asc(g.id)]);

  /// Does nothing if the generation was deleted in the meantime.
  Future<void> _update(int id, GenerationsCompanion changes) => (_db.update(
    _db.generations,
  )..where((g) => g.id.equals(id))).write(changes);

  /// Saves [changes] and what [call] used, together. The expense is saved even
  /// if the generation was deleted during the call: it was billed.
  Future<void> _saveCall(
    Generation generation,
    GenerationsCompanion changes,
    AiCall? call,
  ) async {
    final calls = [...?_uncounted[generation.id], ?call];
    await _db.transaction(() async {
      for (final call in calls) {
        await _db
            .into(_db.aiExpenses)
            .insert(
              AiExpensesCompanion.insert(
                spentAt: DateTime.now().toUtc(),
                model: call.model,
                inputTokens: call.inputTokens,
                outputTokens: call.outputTokens,
              ),
            );
      }
      await _update(generation.id, _withUsage(changes, generation, calls));
    });
    _uncounted.remove(generation.id);
  }

  static GenerationsCompanion _withUsage(
    GenerationsCompanion changes,
    Generation generation,
    List<AiCall> calls,
  ) => calls.isEmpty
      ? changes
      : changes.copyWith(
          inputTokens: Value(
            calls.fold(generation.inputTokens, (sum, c) => sum + c.inputTokens),
          ),
          outputTokens: Value(
            calls.fold(
              generation.outputTokens,
              (sum, c) => sum + c.outputTokens,
            ),
          ),
          calls: Value([...generation.calls, ...calls]),
        );

  Generation? _toGenerationOrNull(GenerationRow? row) =>
      row == null ? null : _toGeneration(row);

  Generation _toGeneration(GenerationRow row) {
    final errorKind = row.errorKind;
    return Generation(
      id: row.id,
      subjectId: row.subjectId,
      files: row.files,
      createdAt: row.createdAt,
      kind: row.kind,
      output: row.output,
      isContentConfirmed: row.isContentConfirmed,
      draft: row.draft,
      reviewJson: row.reviewJson,
      cardsJson: row.cardsJson,
      courseId: row.courseId,
      cardsForCourseId: row.cardsForCourseId,
      error: errorKind == null
          ? _unsavedErrors[row.id]
          : AiException(errorKind, row.errorDetail),
      inputTokens: row.inputTokens,
      outputTokens: row.outputTokens,
      calls: row.calls,
    );
  }
}
