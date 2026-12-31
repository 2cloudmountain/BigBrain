import 'dart:async';
import 'dart:convert';

import 'package:big_brain/domain/generation/ai_answers.dart';
import 'package:big_brain/domain/generation/ai_prompts.dart';
import 'package:big_brain/domain/models/ai_call.dart';
import 'package:big_brain/domain/models/ai_exception.dart';
import 'package:big_brain/domain/models/ai_request.dart';
import 'package:big_brain/domain/models/card_type.dart';
import 'package:big_brain/domain/models/document_kind.dart';
import 'package:big_brain/data/repositories/backup_repository.dart';
import 'package:big_brain/data/services/ai/claude_api_service.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../../helpers/test_ai.dart';
import '../../helpers/test_app.dart';
import '../../helpers/test_files.dart';

/// The cards of a course that already exists.
void main() {
  // One test opens a second app, on another database in memory.
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late TestApp app;
  late int subject;
  late int course;
  late List<AiRequest> requests;

  /// Done during the call to the AI. Can throw.
  late FutureOr<void> Function() duringCall;

  setUp(() async {
    requests = [];
    duringCall = () {};
    app = TestApp(
      ask: (request) async {
        requests.add(request);
        await duringCall();
        final answer = await exampleAi.ask(request);
        return AiResponse(
          text: answer.text,
          model: 'test',
          inputTokens: 100,
          outputTokens: 10,
        );
      },
    );
    subject = await app.subjects.addSubject('Analyse');
    course = await app.addCourse(subject, 'Suites');
  });
  tearDown(() => app.db.close());

  Future<int> cardCount() async =>
      (await app.db.select(app.db.cards).get()).length;
  Future<int> expenseCount() async =>
      (await app.db.select(app.db.aiExpenses).get()).length;

  test('one call, the cards go to the course, its text stays', () async {
    final before = await app.courses.getCourse(course);
    final id = (await app.generator.startCards(course))!;
    await app.generator.run(id);

    expect(requests.single.task, AiTask.cards);
    expect(requests.single.text, 'Texte de Suites');
    final after = await app.courses.getCourse(course);
    expect((after.title, after.content), (before.title, before.content));
    expect(await app.db.select(app.db.courses).get(), hasLength(1));
    final expected = readCards(
      (await app.generations.getGeneration(id))!.cardsJson!,
    ).cards.length;
    expect(await cardCount(), expected);
    expect(await expenseCount(), 1);
    expect(app.background.log, [
      'progress {$id: cards}',
      'progress {$id: save}',
      'cards ready $id Suites',
      'progress {}',
    ]);
    // Finished: there are cards now, so there is nothing to do any more.
    expect(await app.generator.startCards(course), isNull);
    expect(requests, hasLength(1));
  });

  group('a document that is not a course:', () {
    for (final kind in [DocumentKind.exam, DocumentKind.exercises]) {
      test('${kind.name}: the request for method cards', () async {
        await app.courses.setCourseKind(course, kind);
        final id = (await app.generator.startCards(course))!;
        await app.generator.run(id);

        final request = requests.single;
        expect((request.kind, request.text), (kind, 'Texte de Suites'));
        expect(
          request.instructions,
          await buildPrompt(AiTask.cards, kind, readAsset),
        );
        final cards = await app.db.select(app.db.cards).get();
        expect([
          for (final card in cards) card.type,
        ], everyElement(CardType.method));
        expect(cards, isNotEmpty);
        // They are cards, not a correction being written.
        expect(app.background.log, [
          'progress {$id: cards}',
          'progress {$id: save}',
          'cards ready $id Suites',
          'progress {}',
        ]);
      });
    }

    test('course again: the request is what it always was', () async {
      await app.generator.run((await app.generator.startCards(course))!);
      expect(requests.single.kind, DocumentKind.course);
      expect(
        requests.single.instructions,
        await readAsset('assets/prompts/cards.md'),
      );
    });

    test('changed after an error: the next attempt follows', () async {
      duringCall = () => throw const AiException(AiErrorKind.network);
      final id = (await app.generator.startCards(course))!;
      await app.generator.run(id);
      expect(requests.last.kind, DocumentKind.course);

      duringCall = () {};
      await app.courses.setCourseKind(course, DocumentKind.exam);
      await app.generator.retry(id);
      expect(requests.last.kind, DocumentKind.exam);
      expect(await cardCount(), greaterThan(0));
    });

    test('no card to make, and changed during the call: finished all the '
        'same', () async {
      final empty = TestApp(
        ask: (request) async {
          await duringCall();
          return const AiResponse(text: '{"cards": []}', model: 'test');
        },
      );
      addTearDown(empty.db.close);
      final folder = await empty.subjects.addSubject('Analyse');
      final exam = await empty.addCourse(folder, 'Examen');
      await empty.courses.setCourseKind(exam, DocumentKind.exam);
      duringCall = () => empty.courses.setCourseKind(exam, DocumentKind.course);
      final id = (await empty.generator.startCards(exam))!;
      await empty.generator.run(id);
      final generation = (await empty.generations.getGeneration(id))!;
      expect((generation.error, generation.courseId), (null, exam));
      expect(await empty.db.select(empty.db.cards).get(), isEmpty);
    });
  });

  test('a double tap pays once', () async {
    final ids = await Future.wait([
      app.generator.startCards(course),
      app.generator.startCards(course),
    ]);
    expect(ids.toSet(), hasLength(1));
    await app.generator.run(ids.first!);
    expect(requests, hasLength(1));
    expect(await expenseCount(), 1);
  });

  test('closed after the answer: not asked for again', () async {
    final row = (await app.generations.addCardsGeneration(course))!;
    final generation = (await app.generations.getGeneration(row.id))!;
    await app.generations.saveAnswer(
      generation,
      (await exampleAi.ask(
        const AiRequest(task: AiTask.cards, instructions: ''),
      )).text,
      const AiCall(
        task: AiTask.cards,
        model: 'test',
        inputTokens: 1,
        outputTokens: 1,
        duration: Duration.zero,
      ),
    );
    await app.generator.resumeInterrupted();
    expect(requests, isEmpty);
    expect(await cardCount(), greaterThan(0));
    // A second launch adds nothing.
    final count = await cardCount();
    await app.generator.resumeInterrupted();
    expect(await cardCount(), count);
  });

  test('after an error, a new try reads the present text', () async {
    duringCall = () => throw const AiException(AiErrorKind.network);
    final id = (await app.generator.startCards(course))!;
    await app.generator.run(id);
    expect(app.background.log, contains('cards failure $id'));
    // Not a second generation: the one that failed is shown.
    expect(await app.generator.startCards(course), id);
    expect(requests, hasLength(1));

    duringCall = () {};
    await app.db.customStatement("UPDATE courses SET content = 'Corrigé'");
    await app.generator.retry(id);
    expect(requests.last.text, 'Corrigé');
    expect(await cardCount(), greaterThan(0));
  });

  test('text changed during the call: the cards are kept', () async {
    duringCall = () => app.courses.renameCourse(course, 'Les suites');
    final id = (await app.generator.startCards(course))!;
    await app.generator.run(id);
    expect(await cardCount(), greaterThan(0));
    expect(app.background.log, contains('cards ready $id Les suites'));
  });

  test('course moved, then its old folder deleted: the cards follow', () async {
    final other = await app.subjects.addSubject('Archives');
    duringCall = () async {
      await app.courses.moveCourse(course, other);
      await app.subjects.deleteSubject(subject);
    };
    final id = (await app.generator.startCards(course))!;
    await app.generator.run(id);
    final cards = await app.db.select(app.db.cards).get();
    expect(cards.map((card) => card.courseId).toSet(), {course});
  });

  test('course deleted during the call: only the expense stays', () async {
    duringCall = () => app.courses.deleteCourse(course);
    final id = (await app.generator.startCards(course))!;
    await app.generator.run(id);
    expect(await cardCount(), 0);
    expect(await app.db.select(app.db.generations).get(), isEmpty);
    expect(await expenseCount(), 1);
    expect(app.background.log.where((l) => l.startsWith('cards')), isEmpty);
    expect(await app.generator.startCards(course), isNull);
  });

  test('answer not saved: a new try saves it, without a new call', () async {
    await app.db.customStatement(
      'CREATE TRIGGER full BEFORE UPDATE OF cards_json ON generations '
      "BEGIN SELECT RAISE(ABORT, 'disk full'); END",
    );
    final id = (await app.generator.startCards(course))!;
    await app.generator.run(id);
    final stopped = (await app.generations.getGeneration(id))!;
    expect(stopped.error!.kind, AiErrorKind.notSaved);
    expect(await expenseCount(), 1);

    // Still impossible: the answer is kept all the same.
    await app.generator.retry(id);
    expect(requests, hasLength(1));

    await app.db.customStatement('DROP TRIGGER full');
    await app.generator.retry(id);
    expect(requests, hasLength(1));
    expect(await cardCount(), greaterThan(0));
    // Counted once.
    expect(await expenseCount(), 1);
    expect((await app.generations.getGeneration(id))!.calls, hasLength(1));
  });

  test('given up while the AI is overloaded: no other attempt', () async {
    var sent = 0;
    final service = ClaudeApiService(
      client: MockClient((_) async {
        sent++;
        if (sent == 1) return claudeError(529, 'overloaded_error');
        return http.Response.bytes(utf8.encode(claudeStream(['{}'])), 200);
      }),
      readKey: () async => testKey,
      // The user gives up during the pause before the second attempt.
      wait: (_) => app.db.delete(app.db.generations).go(),
    );
    final other = TestApp(ask: service.ask);
    await app.db.close();
    app = other;
    course = await app.addCourse(
      await app.subjects.addSubject('Analyse'),
      'Suites',
    );
    final id = (await app.generator.startCards(course))!;
    await app.generator.run(id);
    expect(sent, 1);
    expect(await expenseCount(), 0);
  });

  test('no backup is imported meanwhile', () async {
    final backups = BackupRepository(app.db, app.backupFiles);
    await app.generations.addCardsGeneration(course);
    await expectLater(
      backups.choose(),
      throwsA(
        isA<CourseInPreparationException>().having(
          (e) => e.cardsOnly,
          'cardsOnly',
          isTrue,
        ),
      ),
    );
  });
}
