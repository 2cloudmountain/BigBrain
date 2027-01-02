import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:big_brain/data/repositories/card_repository.dart';
import 'package:big_brain/data/repositories/course_repository.dart';
import 'package:big_brain/data/repositories/generation_repository.dart';
import 'package:big_brain/data/repositories/subject_repository.dart';
import 'package:big_brain/data/services/ai/claude_request.dart';
import 'package:big_brain/data/services/ai/fake_ai_service.dart';
import 'package:big_brain/data/services/database/app_database.dart';
import 'package:big_brain/data/services/files/generation_files.dart';
import 'package:big_brain/domain/generation/ai_prompts.dart';
import 'package:big_brain/domain/models/ai_exception.dart';
import 'package:big_brain/domain/models/ai_request.dart';
import 'package:big_brain/domain/models/card_type.dart';
import 'package:big_brain/domain/models/document_kind.dart';
import 'package:big_brain/domain/models/generation.dart';
import 'package:big_brain/domain/use_cases/course_generator.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_generation_background.dart';

Future<String> readAsset(String path) => File(path).readAsString();

/// The generator with an exam or an exercise sheet. What does not depend on
/// the kind of document is in course_generator_test.dart.
/// The instructions of a generation that makes the text and the cards.
Future<String> firstInstructions(AiTask task, DocumentKind kind) =>
    buildGenerationPrompt(
      task,
      Generation(
        id: 1,
        subjectId: 1,
        files: const ['a.jpg'],
        createdAt: DateTime.utc(2027),
        kind: kind,
      ),
      readAsset,
    );

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late Directory folder;
  late AppDatabase db;
  late CourseRepository courses;
  late GenerationRepository generations;
  late CourseGenerator generator;
  late FakeGenerationBackground background;
  late int subjectId;
  late List<AiRequest> requests;

  /// Replaces the answer of the fake AI if it does not return null.
  late FutureOr<String?> Function(AiRequest request) answer;

  /// Opens the app: everything is new, except the files on the disk.
  void open() {
    db = AppDatabase(NativeDatabase(File('${folder.path}/db.sqlite')));
    courses = CourseRepository(db);
    generations = GenerationRepository(
      db: db,
      files: GenerationFiles(() async => folder),
      courses: courses,
      cards: CardRepository(db),
    );
    background = FakeGenerationBackground();
    const fake = FakeAiService(loadAsset: readAsset, delay: Duration.zero);
    generator = CourseGenerator(
      background: background,
      generations: generations,
      loadPrompt: readAsset,
      ask: (request) async {
        requests.add(request);
        final text = await answer(request) ?? (await fake.ask(request)).text;
        return AiResponse(text: text, model: 'test');
      },
    );
  }

  setUp(() async {
    folder = Directory.systemTemp.createTempSync('correction_generator');
    requests = [];
    answer = (_) => null;
    open();
    subjectId = await SubjectRepository(db).addSubject('Analyse');
  });

  tearDown(() async {
    await db.close();
    folder.deleteSync(recursive: true);
  });

  final photo = AiFile(AiFileType.jpeg, Uint8List.fromList([1, 2, 3]));

  Future<int> add(DocumentKind kind) => generations.addGeneration(
    subjectId: subjectId,
    files: [photo],
    kind: kind,
  );

  Future<Generation> read(int id) async =>
      (await generations.getGeneration(id))!;

  /// Every request received is about [kind], with its own prompt.
  Future<void> expectRequests(DocumentKind kind, List<AiTask> tasks) async {
    expect([for (final request in requests) request.task], tasks);
    for (final request in requests) {
      expect(request.kind, kind);
      expect(request.instructions, await firstInstructions(request.task, kind));
    }
  }

  for (final (kind, title, type) in [
    (
      DocumentKind.course,
      'Chapitre 2 : Groupes – Partie 4 : Morphismes de groupes',
      isNot(CardType.method),
    ),
    (
      DocumentKind.exam,
      'Examen d\'analyse – session de janvier',
      equals(CardType.method),
    ),
    (
      DocumentKind.exercises,
      'TD 2 – Raisonnement et arithmétique',
      equals(CardType.method),
    ),
  ]) {
    test(
      '${kind.name}: one ordinary entry in the folder, and its cards',
      () async {
        final id = await generator.start(
          subjectId: subjectId,
          files: [photo],
          kind: kind,
        );
        await generator.run(id);

        await expectRequests(kind, AiTask.values);
        final generation = await read(id);
        expect(
          (generation.nextStep, generation.kind),
          (GenerationStep.done, kind),
        );
        final course = await courses.getCourse(generation.courseId!);
        expect(
          (course.subjectId, course.title, course.kind),
          (subjectId, title, kind),
        );
        final cards = await db.select(db.cards).get();
        expect(cards, isNotEmpty);
        expect([for (final card in cards) card.type], everyElement(type));
        expect(
          background.log.contains('correction ready $id $title'),
          kind.isCorrection,
        );
      },
    );

    for (final failing in AiTask.values) {
      final before = AiTask.values.take(failing.index).toList();
      final after = AiTask.values.skip(failing.index).toList();

      test('${kind.name}: error at "${failing.name}", then retry', () async {
        answer = (request) => request.task == failing
            ? throw const AiException(AiErrorKind.network)
            : null;
        final id = await add(kind);
        await generator.run(id);
        await expectRequests(kind, [...before, failing]);

        requests.clear();
        answer = (_) => null;
        await generator.retry(id);
        await expectRequests(kind, after);
        expect((await read(id)).nextStep, GenerationStep.done);
      });

      test(
        '${kind.name}: closed during "${failing.name}", then opened again',
        () async {
          final reached = Completer<void>();
          answer = (request) {
            if (request.task != failing) return null;
            reached.complete();
            return Completer<String?>().future;
          };
          final id = await add(kind);
          unawaited(generator.run(id));
          await reached.future;
          await db.close();

          requests.clear();
          answer = (_) => null;
          open();
          await generator.resumeInterrupted();
          await expectRequests(kind, after);
          expect((await read(id)).nextStep, GenerationStep.done);
          expect(
            background.log.first,
            'progress {$id: ${failing.name}'
            '${kind.isCorrection ? ' (correction)' : ''}}',
          );
        },
      );
    }
  }

  group('the courses of the folder', () {
    Future<int> addCourse(String title, {int? subject}) => courses.addCourse(
      subjectId: subject ?? subjectId,
      title: title,
      content: '# $title\n\n> [!important] Théorème ($title)\n> Texte',
    );

    test('are described in the first request only', () async {
      await addCourse('Suites');
      await generator.run(await add(DocumentKind.exam));
      expect(requests[0].text, endsWith('\n# Suites\n- Théorème (Suites)'));
      expect(requests[0].files, hasLength(1));
      expect(requests[1].text, startsWith('# Examen'));
      expect(requests[2].text, startsWith('# Examen'));
    });

    test('nothing is sent for an empty folder', () async {
      await generator.run(await add(DocumentKind.exercises));
      expect(requests.first.text, '');
      final content =
          (buildClaudeBody(requests.first)['messages']! as List).single as Map;
      expect(content['content'], hasLength(1)); // The photo.
    });

    test('other folders and the corrections are left out', () async {
      final subjects = SubjectRepository(db);
      await addCourse('Ailleurs', subject: await subjects.addSubject('Info'));
      await addCourse(
        'Dedans',
        subject: await subjects.addSubject('Dedans', parentId: subjectId),
      );
      // Written by the AI from a course: an ordinary course.
      await generator.run(await add(DocumentKind.course));
      await addCourse('Suites');
      await generator.run(await add(DocumentKind.exam));
      requests.clear();

      await generator.run(await add(DocumentKind.exercises));

      final titles = [
        for (final line in requests.first.text.split('\n'))
          if (line.startsWith('# ')) line,
      ];
      expect(titles, [startsWith('# Chapitre 2'), '# Suites']);
    });
  });

  test('what the user says a document is decides if it is described', () async {
    final suites = await courses.addCourse(
      subjectId: subjectId,
      title: 'Suites',
      content: '',
    );
    // As after a backup is restored: no generation says that it is an exam.
    final exam = await courses.addCourse(
      subjectId: subjectId,
      title: 'Examen',
      content: '',
      kind: DocumentKind.exam,
    );
    Future<List<int>> described() async => [
      for (final course in await generations.getCoursesWithoutCorrections(
        subjectId,
      ))
        course.id,
    ];
    expect(await described(), [suites]);
    await courses.setCourseKind(suites, DocumentKind.exercises);
    await courses.setCourseKind(exam, DocumentKind.course);
    expect(await described(), [exam]);
  });

  test('the requests for a course never change without a reason', () async {
    // Would be described, for a correction.
    await courses.addCourse(
      subjectId: subjectId,
      title: 'Suites',
      content: '# Suites\n\n## Partie',
    );
    answer = (request) => switch (request.task) {
      AiTask.course => '# Calcul\n\nDonc 1 + 1 = 2.',
      AiTask.review => '{"fixes": []}',
      AiTask.cards => null,
    };
    // Without saying which kind: a course.
    await generator.run(
      await generator.start(subjectId: subjectId, files: [photo]),
    );

    Future<String> body(String prompt, Map<String, Object?> content) async =>
        jsonEncode({
          'model': 'claude-sonnet-5-6',
          'max_tokens': 64000,
          'stream': true,
          'output_config': {'effort': 'medium'},
          'fallbacks': 'default',
          'system': prompt == 'course'
              ? await firstInstructions(AiTask.course, DocumentKind.course)
              : await readAsset('assets/prompts/$prompt.md'),
          'messages': [
            {
              'role': 'user',
              'content': [content],
            },
          ],
        });
    const text = {'type': 'text', 'text': '# Calcul\n\nDonc 1 + 1 = 2.'};
    expect(
      [for (final request in requests) jsonEncode(buildClaudeBody(request))],
      [
        await body('course', {
          'type': 'image',
          'source': {
            'type': 'base64',
            'media_type': 'image/jpeg',
            'data': 'AQID',
          },
        }),
        await body('review', text),
        await body('cards', text),
      ],
    );
  });

  test('exercises without any method: the correction is saved alone', () async {
    answer = (request) => request.task == AiTask.cards ? '{"cards": []}' : null;
    final id = await add(DocumentKind.exercises);
    await generator.run(id);
    expect((await read(id)).nextStep, GenerationStep.done);
    expect(await db.select(db.courses).get(), hasLength(1));
    expect(await db.select(db.cards).get(), isEmpty);

    // A course always has something to learn: still an unusable answer.
    final other = await add(DocumentKind.course);
    await generator.run(other);
    expect((await read(other)).error!.kind, AiErrorKind.badAnswer);
  });

  test('a correction without a title', () async {
    answer = (request) =>
        request.task == AiTask.course ? '## Exercice 1\n\nTexte' : null;
    final id = await add(DocumentKind.exam);
    await generator.run(id);
    final course = await courses.getCourse((await read(id)).courseId!);
    expect(course.title, 'Corrigé sans titre');
  });
}
