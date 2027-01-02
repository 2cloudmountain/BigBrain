import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:big_brain/data/services/ai/claude_api_service.dart';
import 'package:big_brain/domain/models/ai_exception.dart';
import 'package:big_brain/domain/models/ai_request.dart';
import 'package:big_brain/domain/models/document_kind.dart';
import 'package:big_brain/domain/models/generation.dart';
import 'package:big_brain/routing/close_all_and_go.dart';
import 'package:big_brain/routing/router.dart';
import 'package:big_brain/ui/core/ai_error_message.dart';
import 'package:big_brain/ui/core/design/action_block.dart';
import 'package:big_brain/ui/core/design/app_sizes.dart';
import 'package:big_brain/ui/core/design/art_panel.dart';
import 'package:big_brain/ui/core/design/colored_header.dart';
import 'package:big_brain/ui/core/design/poster_message.dart';
import 'package:big_brain/ui/core/design/step_line.dart';
import 'package:big_brain/ui/generation/generation_screen.dart';
import 'package:big_brain/ui/generation/no_content_message.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/test_ai.dart';
import '../../helpers/test_app.dart';
import '../../helpers/test_files.dart';

void main() {
  /// Adds a subject and a generation, without starting it.
  Future<int> addGeneration(TestApp app) async => app.generations.addGeneration(
    subjectId: await app.subjects.addSubject('Algèbre'),
    files: [AiFile(AiFileType.jpeg, Uint8List(1))],
  );

  /// pumpAndSettle would wait forever for the progress circles.
  Future<void> pumpABit(WidgetTester tester) async {
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 200));
    }
  }

  testWidgets('an error is shown, then "retry" finishes the course', (
    tester,
  ) async {
    var isOnline = false;
    final asked = <AiTask>[];
    final app = TestApp(
      ask: (request) async {
        asked.add(request.task);
        if (request.task == AiTask.review && !isOnline) {
          throw const AiException(AiErrorKind.network);
        }
        return exampleAi.ask(request);
      },
    );
    final id = await addGeneration(app);
    unawaited(app.generator.run(id));
    await app.open(tester, Routes.courses);

    // The Courses tab shows it, and opens its progress.
    expect(find.text('Algèbre – arrêté par une erreur'), findsOneWidget);
    await tester.tap(find.text('Cours à reprendre'));
    await tester.pumpAndSettle();
    expect(find.text('Fait'), findsOneWidget);
    expect(find.text('Arrêté par une erreur'), findsOneWidget);
    expect(find.text('En attente'), findsNWidgets(2));
    expect(find.textContaining('Pas de réponse'), findsOneWidget);

    isOnline = true;
    await tester.tap(find.text('Réessayer'));
    await tester.pumpAndSettle();
    expect(find.text('Fait'), findsNWidgets(4));
    // The course was not written twice.
    expect(asked, [AiTask.course, AiTask.review, AiTask.review, AiTask.cards]);

    await tester.enterText(find.byType(TextField), ' ');
    await tester.ensureVisible(find.text('Ouvrir le cours'));
    await tester.tap(find.text('Ouvrir le cours'));
    await tester.pumpAndSettle();
    expect(find.text('Le titre ne peut pas être vide.'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Cours à reprendre'), findsNothing);
    await app.close(tester);
  });

  testWidgets('nothing to study: said at once, and the user can go on', (
    tester,
  ) async {
    var isConfirmed = false;
    final app = TestApp(
      ask: (request) async => isConfirmed
          ? await exampleAi.ask(request)
          : const AiResponse(text: 'AUCUN_CONTENU', model: 'fake'),
    );
    final id = await addGeneration(app);
    await app.generator.run(id);
    await app.open(tester, Routes.generation(id));
    expect(
      find.textContaining('Il n’y a pas de cours sur la photo.'),
      findsOneWidget,
    );
    expect(find.text('Réessayer'), findsNothing);

    isConfirmed = true;
    await tester.tap(find.text('Continuer quand même'));
    await tester.pumpAndSettle();
    expect(find.text('Ouvrir le cours'), findsOneWidget);
    await app.close(tester);
  });

  test('no content: the message follows what was sent', () {
    String message(DocumentKind kind, List<String> files) => noContentMessage(
      Generation(
        id: 1,
        subjectId: 1,
        files: files,
        createdAt: DateTime.utc(2027),
        kind: kind,
      ),
    );
    expect(
      message(DocumentKind.exam, ['a.jpeg', 'b.jpeg']),
      startsWith('Il n’y a pas d’annale sur les photos.'),
    );
    expect(
      message(DocumentKind.exercises, ['a.pdf']),
      startsWith('Il n’y a pas d’exercices dans ce PDF.'),
    );
  });

  testWidgets('a correction stopped, given up; and one without cards', (
    tester,
  ) async {
    var isOnline = false;
    final app = TestApp(
      ask: (request) async {
        if (!isOnline) throw const AiException(AiErrorKind.network);
        if (request.task == AiTask.cards) {
          return const AiResponse(text: '{"cards": []}', model: 'fake');
        }
        return exampleAi.ask(request);
      },
    );
    final subject = await app.subjects.addSubject('Algèbre');
    Future<int> add() => app.generator.start(
      subjectId: subject,
      files: [AiFile(AiFileType.jpeg, Uint8List(1))],
      kind: DocumentKind.exercises,
    );
    await add();
    await app.open(tester, Routes.courses);
    await tester.tap(find.text('Corrigé à reprendre'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Abandonner ce corrigé'));
    await tester.pumpAndSettle();
    expect(find.text('Abandonner ce corrigé ?'), findsOneWidget);
    await tester.tap(find.text('Abandonner'));
    await tester.pumpAndSettle();
    expect(await app.db.select(app.db.generations).get(), isEmpty);

    isOnline = true;
    router.go(Routes.generation(await add()));
    await tester.pumpAndSettle();
    expect(find.textContaining('Aucune fiche créée'), findsOneWidget);
    expect(find.text('Ouvrir le corrigé'), findsOneWidget);
    await app.close(tester);
  });

  testWidgets('phone too full to save even the error: "retry" is offered, '
      'and the answer is not paid again', (tester) async {
    final asked = <AiTask>[];
    final answer = Completer<void>();
    final app = TestApp(
      ask: (request) async {
        asked.add(request.task);
        if (asked.length == 1) await answer.future;
        return exampleAi.ask(request);
      },
    );
    final id = await addGeneration(app);
    unawaited(app.generator.run(id));
    await app.open(tester, Routes.settings);
    router.go(Routes.generation(id));
    await pumpABit(tester);
    for (final (name, event) in [
      ('generations', 'UPDATE ON generations'),
      ('expenses', 'INSERT ON ai_expenses'),
    ]) {
      await app.db.customStatement(
        'CREATE TRIGGER full_$name BEFORE $event '
        "BEGIN SELECT RAISE(ABORT, 'disk full'); END",
      );
    }
    answer.complete();
    await pumpABit(tester);
    expect(find.text('En cours'), findsNothing);
    expect(find.textContaining('Vérifiez l’espace libre'), findsOneWidget);
    expect(app.background.log, contains('failure $id'));

    // Still full: the button stays.
    await tester.tap(find.text('Réessayer'));
    await pumpABit(tester);
    expect(find.text('Impossible de réessayer.'), findsOneWidget);
    expect(find.text('Réessayer'), findsOneWidget);
    expect(asked, [AiTask.course]);

    // The message covers the button for a few seconds.
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    await app.db.customStatement('DROP TRIGGER full_generations');
    await app.db.customStatement('DROP TRIGGER full_expenses');
    await tester.tap(find.text('Réessayer'));
    await tester.pumpAndSettle();
    expect(find.text('Fait'), findsNWidgets(4));
    expect(asked, AiTask.values);
    // Each answer is counted, once.
    expect(await app.db.select(app.db.aiExpenses).get(), hasLength(3));
    final generation = (await app.generations.getGeneration(id))!;
    expect([for (final call in generation.calls) call.task], AiTask.values);
    await app.close(tester);
  });

  testWidgets('giving up during a call leaves nothing behind', (tester) async {
    final answer = Completer<AiResponse>();
    final app = TestApp(ask: (_) => answer.future);
    final id = await addGeneration(app);
    final work = app.generator.run(id);
    await app.open(tester, Routes.settings);
    router.go(Routes.generation(id));
    await pumpABit(tester);
    expect(find.text('En cours'), findsOneWidget);

    await tester.tap(find.byTooltip('Abandonner ce cours'));
    await pumpABit(tester);
    await tester.tap(find.text('Abandonner'));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Dossiers'), findsOneWidget);
    expect(find.text('Cours en préparation'), findsNothing);

    // The answer arrives too late.
    answer.complete(const AiResponse(text: '# Trop tard', model: 'test'));
    await tester.pumpAndSettle();
    await work;
    expect(await app.db.select(app.db.generations).get(), isEmpty);
    expect(await app.db.select(app.db.courses).get(), isEmpty);
    await app.close(tester);
  });

  testWidgets('giving up during a call stops it, counts it and removes its '
      'notification', (tester) async {
    final answer = StreamController<List<int>>();
    var isCut = false;
    final claude = ClaudeApiService(
      // As the real client: once aborted, the answer ends with an error.
      client: MockClient.streaming((request, _) async {
        unawaited(
          (request as http.Abortable).abortTrigger!.then((_) {
            isCut = true;
            answer.addError(http.RequestAbortedException());
            return answer.close();
          }),
        );
        return http.StreamedResponse(answer.stream, 200);
      }),
      readKey: () async => testKey,
    );
    final app = TestApp(ask: claude.ask);
    final id = await addGeneration(app);
    unawaited(app.generator.run(id));
    await app.open(tester, Routes.settings);
    router.go(Routes.generation(id));
    answer.add(utf8.encode(claudeStream(['x' * 300], finished: false)));
    await pumpABit(tester);
    expect(app.background.log.last, 'progress {$id: course}');

    await tester.tap(find.byTooltip('Abandonner ce cours'));
    await pumpABit(tester);
    await tester.tap(find.text('Abandonner'));
    await tester.pumpAndSettle();
    expect(app.background.log.last, 'progress {}');
    expect(isCut, isTrue);
    // Closing a stream needs a real moment: the time is simulated here.
    await tester.runAsync(pumpEventQueue);
    await pumpABit(tester);
    // What is known, and the text received: 300 characters.
    final expense = (await app.db.select(app.db.aiExpenses).get()).single;
    expect((expense.inputTokens, expense.outputTokens), (120, 100));
    expect(await app.db.select(app.db.generations).get(), isEmpty);
    await app.close(tester);
  });

  testWidgets('giving up after an error removes '
      'its notification', (tester) async {
    final app = TestApp(
      ask: (_) async => throw const AiException(AiErrorKind.network),
    );
    final id = await addGeneration(app);
    unawaited(app.generator.run(id));
    await app.open(tester, Routes.settings);
    expect(app.background.log, contains('failure $id'));
    router.go(Routes.generation(id));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Abandonner ce cours'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Abandonner'));
    await tester.pumpAndSettle();
    expect(app.background.log, contains('hide $id'));
    await app.close(tester);
  });

  group('a title changed, then the screen left', () {
    /// The app on the screen of a course just finished.
    Future<(TestApp, int)> openFinished(WidgetTester tester) async {
      final app = TestApp();
      final id = await addGeneration(app);
      unawaited(app.generator.run(id));
      await app.open(tester, Routes.courses);
      unawaited(router.push(Routes.generation(id)));
      await tester.pumpAndSettle();
      return (app, id);
    }

    Future<String> savedTitle(TestApp app) async =>
        (await app.db.select(app.db.courses).get()).single.title;

    for (final (name, leave) in <(String, Future<void> Function(WidgetTester))>[
      ('back of the phone', (tester) => tester.binding.handlePopRoute()),
      ('back of the app', (tester) => tester.tap(find.byType(BackButton))),
      (
        'all the screens closed',
        (tester) async => router.closeAllAndGo(Routes.settings),
      ),
    ]) {
      testWidgets('$name: saved', (tester) async {
        final (app, _) = await openFinished(tester);
        await tester.enterText(find.byType(TextField), ' Mon titre ');
        await leave(tester);
        await tester.pumpAndSettle();
        expect(find.byType(GenerationScreen), findsNothing);
        expect(await savedTitle(app), 'Mon titre');
        await app.close(tester);
      });
    }

    testWidgets('empty: the title of the AI stays', (tester) async {
      final (app, _) = await openFinished(tester);
      final before = await savedTitle(app);
      await tester.enterText(find.byType(TextField), ' ');
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(await savedTitle(app), before);
      await app.close(tester);
    });

    testWidgets('phone full: a message says so', (tester) async {
      final (app, _) = await openFinished(tester);
      await app.db.customStatement(
        'CREATE TRIGGER full BEFORE UPDATE ON courses '
        "BEGIN SELECT RAISE(ABORT, 'disk full'); END",
      );
      await tester.enterText(find.byType(TextField), 'Mon titre');
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Impossible d’enregistrer le titre.'), findsOneWidget);
      await app.close(tester);
    });
  });

  testWidgets('cost and duration, on a small phone with large text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final app = TestApp(
      ask: (request) async => AiResponse(
        text: (await exampleAi.ask(request)).text,
        model: request.task == AiTask.cards ? 'other' : 'claude-sonnet-5-6',
        inputTokens: 2000,
        outputTokens: 3000,
      ),
    );
    final id = await addGeneration(app);
    // Not awaited: time only moves when the test pumps.
    unawaited(app.generator.run(id));
    await app.open(tester, Routes.generation(id));
    // 2000 x 2 $ + 3000 x 10 $, per million.
    expect(
      find.textContaining('0,034\u00A0\$', skipOffstage: false),
      findsWidgets,
    );
    await tester.scrollUntilVisible(
      find.textContaining('Total'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    // The price of one model is unknown: no false total.
    expect(find.textContaining('coût inconnu (6000'), findsOneWidget);
    await app.close(tester);
  });

  testWidgets('a generation that no longer exists', (tester) async {
    final app = TestApp();
    await app.open(tester, Routes.generation(99));
    expect(find.text('Cet envoi n’existe plus.'), findsOneWidget);
    expect(find.byType(PosterMessage), findsOneWidget);
    expect(find.byType(ArtFrieze), findsOneWidget);
    await app.close(tester);
  });

  testWidgets('a course that cannot be read: an error, not an endless wait', (
    tester,
  ) async {
    final app = TestApp();
    final id = await addGeneration(app);
    unawaited(app.generator.run(id));
    await app.open(tester, Routes.settings);
    await tester.pumpAndSettle();
    await app.db.customStatement(
      "UPDATE generations SET cards_json = 'broken'",
    );
    router.go(Routes.generation(id));
    await tester.pumpAndSettle();
    expect(find.text('Impossible de lire ce cours.'), findsOneWidget);
    await app.close(tester);
  });

  test('an unexpected error shows no technical text', () {
    final message = aiErrorMessage(
      const AiException(AiErrorKind.unexpected, 'SqliteException'),
    );
    expect(message, isNot(contains('Sqlite')));
    expect(message, contains('Réessayez'));
  });

  test('a PDF that the AI refuses: what is wrong, and what to do', () {
    for (final (kind, reason) in [
      (AiErrorKind.tooManyPages, '600 au maximum'),
      (AiErrorKind.unusablePdf, 'mot de passe'),
    ]) {
      final message = aiErrorMessage(AiException(kind));
      expect(message, contains(reason));
      // "Réessayer" would send the same file again.
      expect(message, contains('Abandonnez cet envoi'));
      expect(message, isNot(contains('Réessayez')));
    }
  });

  testWidgets('wide window uses 380 dp left header column with subject art', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final app = TestApp();
    final subjectId = await app.subjects.addSubject('Topologie');
    final id = await app.generations.addGeneration(
      subjectId: subjectId,
      files: [AiFile(AiFileType.jpeg, Uint8List(1))],
    );
    unawaited(app.generator.run(id));
    await app.open(tester, Routes.generation(id));

    final header = tester.widget<ColoredHeader>(find.byType(ColoredHeader));
    expect(header.isWideColumn, isTrue);
    expect(header.artIndex, subjectId);
    expect(header.flatColor, ArtPanel.flatColorFor(subjectId));
    expect(
      tester.getSize(find.byType(ColoredHeader)).width,
      AppSizes.wideHeaderWidth,
    );
    expect(find.byType(StepLine), findsNWidgets(4));
    expect(find.byType(PrimaryActionBlock), findsOneWidget);
    await app.close(tester);
  });

  for (final (label, size, textScale, brightness) in [
    ('320x568 @ 200% light', const Size(320, 568), 2.0, Brightness.light),
    ('320x568 @ 200% dark', const Size(320, 568), 2.0, Brightness.dark),
    ('740x360 landscape light', const Size(740, 360), 1.0, Brightness.light),
    ('740x360 @ 200% dark', const Size(740, 360), 2.0, Brightness.dark),
    ('393x852 phone dark', const Size(393, 852), 1.0, Brightness.dark),
    ('1280x800 wide dark', const Size(1280, 800), 1.0, Brightness.dark),
  ]) {
    testWidgets('error and give-up dialog fit without overflow: $label', (
      tester,
    ) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = textScale;
      tester.platformDispatcher.platformBrightnessTestValue = brightness;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);

      final app = TestApp(
        ask: (request) async {
          if (request.task == AiTask.review) {
            throw const AiException(AiErrorKind.network);
          }
          return AiResponse(
            text: (await exampleAi.ask(request)).text,
            model: 'claude-sonnet-5-6',
            inputTokens: 2000,
            outputTokens: 3000,
          );
        },
      );
      final id = await addGeneration(app);
      unawaited(app.generator.run(id));
      await app.open(tester, Routes.generation(id));

      expect(find.byType(StepLine), findsNWidgets(4));
      expect(find.byType(PrimaryActionBlock), findsOneWidget);
      expect(find.text('Réessayer'), findsOneWidget);

      await tester.tap(find.byTooltip('Abandonner ce cours'));
      await tester.pumpAndSettle();
      expect(find.text('Abandonner ce cours ?'), findsOneWidget);
      await tester.tap(find.text('Annuler'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await app.close(tester);
    });
  }
}
