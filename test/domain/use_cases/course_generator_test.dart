import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:big_brain/data/repositories/card_repository.dart';
import 'package:big_brain/data/repositories/course_repository.dart';
import 'package:big_brain/data/repositories/generation_repository.dart';
import 'package:big_brain/data/repositories/subject_repository.dart';
import 'package:big_brain/data/services/ai/fake_ai_service.dart';
import 'package:big_brain/data/services/database/app_database.dart';
import 'package:big_brain/data/services/files/generation_files.dart';
import 'package:big_brain/domain/generation/ai_answers.dart';
import 'package:big_brain/domain/models/ai_exception.dart';
import 'package:big_brain/domain/models/ai_request.dart';
import 'package:big_brain/domain/models/document_kind.dart';
import 'package:big_brain/domain/models/generation.dart';
import 'package:big_brain/domain/models/generation_output.dart';
import 'package:big_brain/domain/use_cases/course_generator.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_generation_background.dart';

Future<String> readAsset(String path) => File(path).readAsString();

void main() {
  // The "restart" tests open the same file with a second AppDatabase, after
  // closing the first one.
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late Directory folder;
  late AppDatabase db;
  late GenerationRepository generations;
  late CourseGenerator generator;
  late FakeGenerationBackground background;
  late int subjectId;

  /// The requests received by the AI since the beginning of the test.
  late List<AiRequest> requests;

  /// Replaces the answer of the fake AI if it does not return null.
  late FutureOr<String?> Function(AiRequest request) answer;

  /// Moves forward by one minute at each call to the AI.
  late DateTime clock;

  List<AiTask> tasks() => [for (final request in requests) request.task];

  /// Opens the app: everything is new, except the files on the disk.
  void open() {
    db = AppDatabase(NativeDatabase(File('${folder.path}/db.sqlite')));
    generations = GenerationRepository(
      db: db,
      files: GenerationFiles(() async => folder),
      courses: CourseRepository(db),
      cards: CardRepository(db),
    );
    const fake = FakeAiService(loadAsset: readAsset, delay: Duration.zero);
    background = FakeGenerationBackground();
    generator = CourseGenerator(
      background: background,
      generations: generations,
      loadPrompt: readAsset,
      now: () => clock,
      ask: (request) async {
        requests.add(request);
        clock = clock.add(const Duration(minutes: 1));
        final text = await answer(request) ?? (await fake.ask(request)).text;
        return AiResponse(
          text: text,
          model: 'test',
          inputTokens: 100,
          outputTokens: 10,
        );
      },
    );
  }

  setUp(() async {
    folder = Directory.systemTemp.createTempSync('course_generator');
    requests = [];
    clock = DateTime.utc(2026);
    answer = (_) => null;
    open();
    subjectId = await SubjectRepository(db).addSubject('Algèbre');
  });

  tearDown(() async {
    await db.close();
    folder.deleteSync(recursive: true);
  });

  /// Saves a generation of two photos, without starting it.
  Future<int> add() => generations.addGeneration(
    subjectId: subjectId,
    files: [
      AiFile(AiFileType.jpeg, Uint8List.fromList([1])),
      AiFile(AiFileType.jpeg, Uint8List.fromList([2])),
    ],
  );

  Future<Generation> read(int id) async =>
      (await generations.getGeneration(id))!;

  Future<int> count(String table) async =>
      (await db.customSelect('SELECT COUNT(*) AS n FROM $table').getSingle())
          .read<int>('n');

  /// The generation is done, with exactly one course and all its cards.
  Future<void> expectDone(int id) async {
    final generation = await read(id);
    expect(generation.nextStep, GenerationStep.done);
    expect(generation.error, isNull);
    expect(await count('courses'), 1);
    expect(await count('cards'), greaterThanOrEqualTo(10));
  }

  test('complete generation', () async {
    final id = await generator.start(
      subjectId: subjectId,
      files: [
        AiFile(AiFileType.jpeg, Uint8List.fromList([1])),
        AiFile(AiFileType.jpeg, Uint8List.fromList([2])),
      ],
    );
    await generator.run(id); // Already running: waits for the same work.

    await expectDone(id);
    expect(tasks(), AiTask.values);
    expect(requests.first.files.map((f) => f.bytes.single), [1, 2]);
    expect(
      requests.first.instructions,
      startsWith((await readAsset('assets/prompts/course.md')).trim()),
    );
    final generation = await read(id);
    expect((generation.inputTokens, generation.outputTokens), (300, 30));
    expect([for (final call in generation.calls) call.task], AiTask.values);
    for (final call in generation.calls) {
      expect(
        (call.model, call.inputTokens, call.outputTokens),
        ('test', 100, 10),
      );
      expect(call.duration, const Duration(minutes: 1));
    }
    final course = await CourseRepository(db).getCourse(generation.courseId!);
    expect(course.subjectId, subjectId);
    // The review found nothing: the course is the draft, unchanged.
    expect(course.content, generation.draft);
    expect('# ${course.title}', course.content.split('\n').first);
  });

  test('the corrections are applied before the cards', () async {
    answer = (request) => switch (request.task) {
      AiTask.course => '# Calcul\n\nDonc 1 + 1 = 3.',
      AiTask.review =>
        '```json\n{"fixes": [{"find": "= 3", "replace": "= 2"}]}\n```',
      AiTask.cards => null,
    };
    final id = await add();
    await generator.run(id);

    await expectDone(id);
    expect(requests[1].text, contains('= 3'));
    expect(requests[2].text, contains('= 2'));
    final course = await CourseRepository(db)
        .getCourse((await read(id)).courseId!);
    expect(course.title, 'Calcul');
    expect(course.content, '# Calcul\n\nDonc 1 + 1 = 2.');
  });

  for (final failing in AiTask.values) {
    final before = AiTask.values.take(failing.index).toList();
    final after = AiTask.values.skip(failing.index).toList();

    test('error at "${failing.name}", then retry', () async {
      answer = (request) => request.task == failing
          ? throw const AiException(AiErrorKind.network, 'cut')
          : null;
      final id = await add();
      await generator.run(id);

      final stopped = await read(id);
      expect(stopped.error!.kind, AiErrorKind.network);
      expect(stopped.nextStep.name, failing.name);
      expect(await count('courses'), 0);
      // An error waits for the user, even after a restart.
      await generator.resumeInterrupted();
      expect(tasks(), [...before, failing]);

      requests.clear();
      answer = (_) => null;
      await generator.retry(id);
      expect(tasks(), after);
      await expectDone(id);
    });

    test('app closed during "${failing.name}", then opened again', () async {
      // The answer never comes: the first generator stays stuck, like an app
      // killed by Android.
      final reached = Completer<void>();
      answer = (request) {
        if (request.task != failing) return null;
        reached.complete();
        return Completer<String?>().future;
      };
      final id = await add();
      unawaited(generator.run(id));
      await reached.future;
      await db.close();

      requests.clear();
      answer = (_) => null;
      open();
      await generations.deleteUnusedFiles();
      await generator.resumeInterrupted();
      expect(tasks(), after);
      await expectDone(id);
    });
  }

  group('what the user asked for', () {
    Future<int> addFor(
      GenerationOutput output, {
      DocumentKind kind = DocumentKind.course,
    }) => generations.addGeneration(
      subjectId: subjectId,
      files: [
        AiFile(AiFileType.jpeg, Uint8List.fromList([1])),
      ],
      kind: kind,
      output: output,
    );
    const pageCards =
        r'{"title": "# Suites  **réelles**", "cards": [{"type": "memorize", '
        r'"context": "Suites", "front": "Question ?", "back": "Réponse.", '
        r'"flag": "none"}]}';

    test('text only: no call for the cards, which can be made later', () async {
      final id = await addFor(GenerationOutput.textOnly);
      await generator.run(id);
      expect(tasks(), [AiTask.course, AiTask.review]);
      final generation = await read(id);
      expect(generation.nextStep, GenerationStep.done);
      expect(await count('courses'), 1);
      expect(await count('cards'), 0);

      requests.clear();
      final cards = (await generator.startCards(generation.courseId!))!;
      await generator.run(cards);
      expect(tasks(), [AiTask.cards]);
      expect(requests.single.files, isEmpty);
      expect(await count('cards'), greaterThan(0));
    });

    for (final kind in DocumentKind.values) {
      test(
        '${kind.name}, cards only: one call, which reads the pages',
        () async {
          answer = (_) => pageCards;
          final id = await addFor(GenerationOutput.cardsOnly, kind: kind);
          await generator.run(id);
          expect(tasks(), [AiTask.cards]);
          expect(requests.single.files, hasLength(1));
          expect(requests.single.text, isEmpty);
          expect(requests.single.instructions, contains('AUCUN_CONTENU'));
          expect(requests.single.instructions, contains('tu pars des pages'));
          expect(requests.single.instructions, isNot(contains('{titre}')));

          final course = await CourseRepository(db)
              .getCourse((await read(id)).courseId!);
          expect(course.title, 'Suites réelles');
          expect(course.hasText, isFalse);
          expect(course.kind, kind);
          expect(await count('cards'), 1);

          // No text: making its cards again would be paid for nothing.
          await db.customStatement('DELETE FROM cards');
          expect(await generator.startCards(course.id), isNull);
        },
      );
    }

    test('cards only without a title: the cards are not lost', () async {
      answer = (_) => pageCards.replaceFirst('"title"', '"titre"');
      final id = await addFor(GenerationOutput.cardsOnly);
      await generator.run(id);
      final course = await CourseRepository(db)
          .getCourse((await read(id)).courseId!);
      expect(course.title, 'Fiches sans titre');
    });

    test('cards only, app closed during the call: same choice after', () async {
      final reached = Completer<void>();
      answer = (_) {
        reached.complete();
        return Completer<String?>().future;
      };
      final id = await addFor(GenerationOutput.cardsOnly);
      unawaited(generator.run(id));
      await reached.future;
      await db.close();
      requests.clear();
      answer = (_) => pageCards;
      open();
      await generator.resumeInterrupted();
      expect(tasks(), [AiTask.cards]);
      expect(await count('cards'), 1);
    });
  });

  group('nothing to study in the pages', () {
    for (final output in GenerationOutput.values) {
      test('${output.name}: stops after one call, until confirmed', () async {
        answer = (_) => '`AUCUN_CONTENU`.';
        final id = await generations.addGeneration(
          subjectId: subjectId,
          files: [
            AiFile(AiFileType.jpeg, Uint8List.fromList([1])),
          ],
          output: output,
        );
        await generator.run(id);
        expect(requests, hasLength(1));
        expect((await read(id)).error!.kind, AiErrorKind.noContent);
        expect(await count('courses'), 0);
        // The small answer was billed.
        expect(await count('ai_expenses'), 1);

        requests.clear();
        answer = (_) => null;
        await generator.retry(id, confirmContent: true);
        expect((await read(id)).nextStep, GenerationStep.done);
        expect(
          requests.first.instructions,
          allOf(
            contains('a vérifié ses pages'),
            isNot(contains('AUCUN_CONTENU')),
          ),
        );
      });
    }

    test('the user\'s word is kept after another error', () async {
      answer = (_) => 'AUCUN_CONTENU';
      final id = await add();
      await generator.run(id);
      answer = (_) => throw const AiException(AiErrorKind.network);
      await generator.retry(id, confirmContent: true);
      answer = (_) => null;
      await generator.retry(id);
      await expectDone(id);
      expect(requests[2].instructions, isNot(contains('AUCUN_CONTENU')));
    });

    test('a course that only mentions the word is a course', () {
      expect(saysNoContent('# AUCUN_CONTENU\n\nUn vrai cours.'), isFalse);
      expect(saysNoContent(''), isFalse);
      expect(saysNoContent('**AUCUN_CONTENU**\n'), isTrue);
      expect(saysNoContent('AUCUN_CONTENU : un chat sur un lit.'), isTrue);
    });
  });

  test('failure while saving the course: nothing half-made', () async {
    await db.customStatement(
      'CREATE TRIGGER full BEFORE INSERT ON cards '
      "BEGIN SELECT RAISE(ABORT, 'disk full'); END",
    );
    final id = await add();
    await generator.run(id);
    expect((await read(id)).nextStep, GenerationStep.save);
    expect((await read(id)).error!.kind, AiErrorKind.notSaved);
    expect(await count('courses'), 0);

    await db.customStatement('DROP TRIGGER full');
    requests.clear();
    await generator.retry(id);
    expect(requests, isEmpty); // Everything was already paid for.
    await expectDone(id);

    // Running a finished generation again changes nothing.
    await generator.run(id);
    await expectDone(id);
  });

  test('an unusable answer is not saved, but its tokens are', () async {
    answer = (request) =>
        request.task == AiTask.cards ? 'Voici les fiches :' : null;
    final id = await add();
    await generator.run(id);

    final generation = await read(id);
    expect(generation.error!.kind, AiErrorKind.badAnswer);
    expect(generation.cardsJson, isNull);
    expect(generation.inputTokens, 300);
    expect(generation.calls, hasLength(3));
    expect(await count('ai_expenses'), 3);
  });

  test('an answer cut by the AI is counted, then the retry too', () async {
    answer = (_) => throw const AiException(
      AiErrorKind.truncated,
      null,
      AiResponse(text: '# Dé', model: 'test', outputTokens: 64000),
    );
    final id = await add();
    await generator.run(id);
    expect((await read(id)).error!.kind, AiErrorKind.truncated);
    expect((await read(id)).calls.single.outputTokens, 64000);

    answer = (_) => null;
    await generator.retry(id);
    await expectDone(id);
    expect(
      [for (final call in (await read(id)).calls) call.task],
      [AiTask.course, ...AiTask.values],
    );
  });

  test('missing photos: a clear error, without calling the AI', () async {
    final id = await add();
    Directory('${folder.path}/generations').deleteSync(recursive: true);
    await generator.run(id);
    expect((await read(id)).error!.kind, AiErrorKind.missingFiles);
    expect(requests, isEmpty);
  });

  test('subject deleted during a call: it stops quietly', () async {
    answer = (_) async {
      await SubjectRepository(db).deleteSubject(subjectId);
      return null;
    };
    final id = await add();
    await generator.run(id);
    expect(tasks(), [AiTask.course]);
    expect(await generations.getGeneration(id), isNull);
    expect(await count('courses'), 0);
    // The answer was billed all the same.
    expect(await count('ai_expenses'), 1);
  });

  test(
    'abandoned during a call: stopped, and what it used is counted',
    () async {
      final called = Completer<void>();
      final background = FakeGenerationBackground();
      final generator = CourseGenerator(
        background: background,
        generations: generations,
        loadPrompt: readAsset,
        ask: (request) async {
          called.complete();
          await request.whenAbandoned;
          throw const AiException(
            AiErrorKind.network,
            'abandoned',
            AiResponse(
              text: '',
              model: 'test',
              inputTokens: 7,
              outputTokens: 3,
            ),
          );
        },
      );
      final id = await add();
      final work = generator.run(id);
      await called.future;
      await generator.abandon(id);
      expect(background.log.last, 'progress {}');

      await work;
      expect(await generations.getGeneration(id), isNull);
      final expense = (await db.select(db.aiExpenses).get()).single;
      expect((expense.inputTokens, expense.outputTokens), (7, 3));
      expect(background.log, isNot(contains(startsWith('failure'))));
    },
  );

  test('deleting the course does not start the generation again', () async {
    final id = await add();
    await generator.run(id);
    await CourseRepository(db).deleteCourse((await read(id)).courseId!);
    expect(await generations.getGeneration(id), isNull);
    expect(await generations.getInterruptedIds(), isEmpty);
    // The money stays spent.
    final expenses = await generations.watchExpenses().first;
    expect([
      for (final e in expenses) (e.model, e.inputTokens, e.outputTokens),
    ], List.filled(3, ('test', 100, 10)));
  });

  test('double tap on retry: a new error is kept, not paid twice', () async {
    answer = (_) => throw const AiException(AiErrorKind.network);
    final id = await add();
    await generator.run(id);
    requests.clear();

    final wait = Completer<void>();
    answer = (_) async {
      await wait.future;
      throw const AiException(AiErrorKind.overloaded);
    };
    final first = generator.retry(id);
    while (requests.isEmpty) {
      await pumpEventQueue();
    }
    final second = generator.retry(id);
    wait.complete();
    await Future.wait([first, second]);
    expect(requests, hasLength(1));
    expect((await read(id)).error!.kind, AiErrorKind.overloaded);

    // A real new attempt still works.
    answer = (_) => null;
    await generator.retry(id);
    await expectDone(id);
  });

  test('two calls to run do the work only once', () async {
    final id = await add();
    await Future.wait([generator.run(id), generator.run(id)]);
    expect(tasks(), AiTask.values);
    await expectDone(id);
  });

  test('watchGeneration follows the steps', () async {
    final id = await add();
    final steps = expectLater(
      generations.watchGeneration(id).map((g) => g?.nextStep).distinct(),
      emitsThrough(GenerationStep.done),
    );
    final unfinished = expectLater(
      generations.watchUnfinished().map((list) => list.length).distinct(),
      emitsInOrder([1, 0]),
    );
    await generator.run(id);
    await steps;
    await unfinished;
  });

  group('background', () {
    test('each step is shown, then the course is announced', () async {
      final id = await add();
      await generator.run(id);
      final title = (await CourseRepository(
        db,
      ).getCourse((await read(id)).courseId!)).title;
      expect(background.log, [
        'progress {$id: course}',
        'progress {$id: review}',
        'progress {$id: cards}',
        'progress {$id: save}',
        'ready $id $title',
        'progress {}',
      ]);

      // Already done: nothing is announced twice.
      background.log.clear();
      await generator.run(id);
      expect(background.log, ['progress {}']);
    });

    test('an error is announced, then a new attempt', () async {
      answer = (_) => throw const AiException(AiErrorKind.network);
      final id = await add();
      await generator.run(id);
      expect(background.log, [
        'progress {$id: course}',
        'failure $id',
        'progress {}',
      ]);

      background.log.clear();
      answer = (_) => null;
      await generator.retry(id);
      // The old failure is removed before the work starts again.
      expect(background.log.take(2), ['hide $id', 'progress {$id: course}']);
      expect(background.log, contains(startsWith('ready $id ')));
      expect(background.log.last, 'progress {}');
    });

    test('two generations: stops only after the last one', () async {
      final [first, second] = [await add(), await add()];
      final wait = Completer<void>();
      answer = (_) async {
        // The first call belongs to the first generation: it stays blocked.
        if (requests.length == 1) await wait.future;
        return null;
      };
      final firstRun = generator.run(first);
      while (requests.isEmpty) {
        await pumpEventQueue();
      }
      await generator.run(second);
      expect(
        background.log,
        contains('progress {$first: course, $second: cards}'),
      );
      expect(background.log.last, 'progress {$first: course}');
      wait.complete();
      await firstRun;
      expect(
        background.log.where((line) => line == 'progress {}'),
        hasLength(1),
      );
      expect(background.log.last, 'progress {}');
    });

    test('resuming never stops between two generations', () async {
      final [first, second] = [await add(), await add()];
      await generator.resumeInterrupted();
      expect(
        background.log.first,
        'progress {$first: course, $second: course}',
      );
      expect(
        background.log.indexOf('progress {}'),
        greaterThan(
          background.log.indexWhere((l) => l.startsWith('ready $second')),
        ),
      );
      expect(tasks(), [...AiTask.values, ...AiTask.values]);
    });

    test('deleted during a call: stops without a notification', () async {
      answer = (_) async {
        await SubjectRepository(db).deleteSubject(subjectId);
        return null;
      };
      final id = await add();
      await generator.run(id);
      expect(background.log, ['progress {$id: course}', 'progress {}']);
    });

    test('a broken or silent phone does not change the generation', () async {
      background.isBroken = true;
      final id = await add();
      await generator.run(id);
      await expectDone(id);
      expect(tasks(), AiTask.values);

      background
        ..isBroken = false
        ..isStuck = true;
      final other = await add();
      await generator.run(other);
      expect((await read(other)).nextStep, GenerationStep.done);
    });
  });
}
