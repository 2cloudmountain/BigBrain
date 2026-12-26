import 'dart:async';
import 'dart:typed_data';

import 'package:big_brain/domain/models/ai_exception.dart';
import 'package:big_brain/domain/models/ai_request.dart';
import 'package:big_brain/routing/router.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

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
    expect(find.bySemanticsLabel('Matières'), findsOneWidget);
    expect(find.text('Cours en préparation'), findsNothing);

    // The answer arrives too late.
    answer.complete(const AiResponse(text: '# Trop tard', model: 'test'));
    await tester.pumpAndSettle();
    await work;
    expect(await app.db.select(app.db.generations).get(), isEmpty);
    expect(await app.db.select(app.db.courses).get(), isEmpty);
    await app.close(tester);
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
    expect(find.textContaining('0,034 \$', skipOffstage: false), findsWidgets);
    await tester.scrollUntilVisible(find.textContaining('Total'), 200);
    // The price of one model is unknown: no false total.
    expect(find.textContaining('coût inconnu (6000'), findsOneWidget);
    await app.close(tester);
  });

  testWidgets('a generation that no longer exists', (tester) async {
    final app = TestApp();
    await app.open(tester, Routes.generation(99));
    expect(find.text('Cet envoi n’existe plus.'), findsOneWidget);
    await app.close(tester);
  });
}
