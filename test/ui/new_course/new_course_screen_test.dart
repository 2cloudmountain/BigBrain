import 'dart:async';
import 'dart:typed_data';

import 'package:big_brain/domain/models/ai_request.dart';
import 'package:big_brain/routing/router.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart' show XFile;
import 'package:material_ui/material_ui.dart';

import '../../helpers/test_app.dart';
import '../../helpers/test_files.dart';

void main() {
  /// The marks of the pages received by the AI (see testPhoto).
  List<int> marks(AiRequest request) => [
    for (final file in request.files) file.bytes.last,
  ];

  bool canSend(WidgetTester tester) => tester
      .widget<ButtonStyleButton>(
        find.ancestor(
          of: find.text('Envoyer'),
          matching: find.bySubtype<ButtonStyleButton>(),
        ),
      )
      .enabled;

  /// Opens the screen like the user does, so that "back" has somewhere to go.
  Future<void> openNewCourse(WidgetTester tester, TestApp app) async {
    await app.open(tester, Routes.courses);
    await tester.tap(find.text('Nouveau cours'));
    await tester.pumpAndSettle();
  }

  testWidgets('3 photos, put in order, become the example course', (
    tester,
  ) async {
    final requests = <AiRequest>[];
    final app = TestApp(
      ask: (request) {
        requests.add(request);
        return exampleAi.ask(request);
      },
    );
    await app.subjects.addSubject('Algèbre');
    app.picker.photos = [testPhoto(1), testPhoto(2), testPhoto(3)];
    await openNewCourse(tester, app);
    expect(canSend(tester), isFalse);

    await tester.tap(find.text('Galerie'));
    await tester.pumpAndSettle();
    expect(find.text('Page 3'), findsOneWidget);

    // The first page is dragged to the end.
    final handle = find.byIcon(Icons.drag_handle).first;
    final drag = await tester.startGesture(tester.getCenter(handle));
    for (var i = 0; i < 10; i++) {
      await drag.moveBy(const Offset(0, 30));
      await tester.pump(const Duration(milliseconds: 50));
    }
    await drag.up();
    await tester.pumpAndSettle();

    // The only subject is already selected.
    await tester.tap(find.text('Envoyer'));
    await tester.pumpAndSettle();
    expect(marks(requests.first), [2, 3, 1]);

    expect(find.textContaining('fiches créées'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Mon chapitre');
    await tester.ensureVisible(find.text('Ouvrir le cours'));
    await tester.tap(find.text('Ouvrir le cours'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(AppBar, 'Mon chapitre'), findsOneWidget);

    final course = (await app.db.select(app.db.courses).get()).single;
    expect(course.title, 'Mon chapitre');
    expect(course.content, startsWith('# Mon chapitre\n'));
    expect(await app.db.select(app.db.cards).get(), isNotEmpty);
    await app.close(tester);
  });

  testWidgets('photos: remove, and forbid mixing with a PDF', (tester) async {
    final app = TestApp();
    await app.subjects.addSubject('Algèbre');
    app.picker.photos = [testPhoto(1)];
    app.picker.pdf = XFile.fromData(Uint8List.fromList('%PDF-1'.codeUnits));
    await openNewCourse(tester, app);

    await tester.tap(find.text('Photo'));
    await tester.pumpAndSettle();
    expect(canSend(tester), isTrue);
    await tester.tap(find.text('PDF'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Retirer le PDF'), findsNothing);

    await tester.tap(find.byTooltip('Retirer la page 1'));
    await tester.pumpAndSettle();
    expect(canSend(tester), isFalse);

    await tester.tap(find.text('PDF'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Retirer le PDF'), findsOneWidget);
    await tester.tap(find.text('Galerie'));
    await tester.pumpAndSettle();
    expect(find.text('Page 1'), findsNothing);
    await app.close(tester);
  });

  testWidgets('a subject created here is selected', (tester) async {
    final app = TestApp();
    await app.subjects.addSubject('Algèbre');
    await app.subjects.addSubject('Topologie');
    app.picker.photos = [testPhoto(1)];
    await openNewCourse(tester, app);
    await tester.tap(find.text('Photo'));
    await tester.pumpAndSettle();
    expect(canSend(tester), isFalse); // Two subjects: the user must choose.

    await tester.tap(find.byTooltip('Nouvelle matière'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Analyse');
    await tester.tap(find.text('Créer'));
    await tester.pumpAndSettle();
    expect(find.text('Analyse'), findsOneWidget);
    expect(canSend(tester), isTrue);
    await app.close(tester);
  });

  testWidgets('back asks before losing the pages', (tester) async {
    final app = TestApp();
    await app.subjects.addSubject('Algèbre');
    // Android closed the app while the camera was open: the photo comes back.
    app.picker.lostPhotos = [testPhoto(1)];
    await openNewCourse(tester, app);
    expect(find.text('Page 1'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rester'));
    await tester.pumpAndSettle();
    expect(find.text('Page 1'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Quitter'));
    await tester.pumpAndSettle();
    expect(find.text('Matières'), findsOneWidget);
    await app.close(tester);
  });

  for (final size in [const Size(740, 360), const Size(320, 568)]) {
    testWidgets('fits with large text: $size', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final app = TestApp(ask: (_) => Completer<AiResponse>().future);
      final subject = await app.subjects.addSubject(
        'Une matière avec un nom vraiment très long',
      );
      app.picker.photos = [testPhoto(1), testPhoto(2)];
      await app.open(tester, Routes.newCourse);
      await tester.ensureVisible(find.text('Galerie'));
      await tester.tap(find.text('Galerie'));
      await tester.pumpAndSettle();

      final id = await app.generator.start(
        subjectId: subject,
        files: [AiFile(AiFileType.jpeg, Uint8List(1))],
      );
      router.go(Routes.generation(id));
      // Not pumpAndSettle: the progress circle never stops.
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Rédaction du cours'), findsOneWidget);
      await app.close(tester);
    });
  }
}
