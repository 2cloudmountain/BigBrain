import 'package:big_brain/domain/models/ai_request.dart';
import 'package:big_brain/routing/router.dart';
import 'package:big_brain/ui/core/design/photo_thumbnail.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart' show XFile;
import 'package:material_ui/material_ui.dart';

import '../../helpers/gated_turns.dart';
import '../../helpers/test_app.dart';
import '../../helpers/test_files.dart';

void main() {
  late GatedTurns turns;
  late List<AiRequest> requests;

  Future<TestApp> start(
    WidgetTester tester, {
    int photos = 3,
    Size size = const Size(800, 1000),
    double textScale = 1,
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    turns = GatedTurns();
    requests = [];
    final app = TestApp(
      ask: (request) {
        requests.add(request);
        return exampleAi.ask(request);
      },
    );
    await app.subjects.addSubject('Algèbre');
    app.picker.photos = [for (var i = 1; i <= photos; i++) testPhoto(i)];
    await app.open(tester, Routes.courses, pages: turns.pagesFor(app.picker));
    router.push(Routes.newCourse);
    await tester.pumpAndSettle();
    return app;
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  bool canSend(WidgetTester tester) => tester
      .widget<ButtonStyleButton>(
        find.ancestor(
          of: find.text('Envoyer'),
          matching: find.bySubtype<ButtonStyleButton>(),
        ),
      )
      .enabled;

  List<int> shown(WidgetTester tester) => [
    for (final thumbnail in tester.widgetList<PhotoThumbnail>(
      find.byType(PhotoThumbnail),
    ))
      thumbnail.quarterTurns,
  ];

  /// The end of each page received by the AI: its mark, then its turns.
  List<List<int>> sent() {
    final length = testPhotoLength;
    return [
      for (final file in requests.first.files)
        file.bytes.skip(length - 1).toList(),
    ];
  }

  testWidgets('the turned pixels are sent, and only once ready', (
    tester,
  ) async {
    final app = await start(tester);
    await tap(tester, find.text('Galerie'));
    final button = find.byTooltip('Pivoter la page 2');
    // Without waiting: not even for the screen to be drawn again.
    await tester.tap(button);
    await tester.tap(button);
    await tester.tap(button);
    await tester.pump();
    expect(shown(tester), [0, 3, 0]);
    expect(canSend(tester), isFalse);
    await turns.finish(tester);
    expect(shown(tester), [0, 3, 0]);
    expect(canSend(tester), isTrue);

    await tap(tester, find.text('Envoyer'));
    expect(sent(), [
      [1],
      [2, 3],
      [3],
    ]);
    await app.close(tester);
  });

  testWidgets('moved and removed while they turn', (tester) async {
    final app = await start(tester);
    await tap(tester, find.text('Galerie'));
    await tester.tap(find.byTooltip('Pivoter la page 1'));
    await tester.tap(find.byTooltip('Pivoter la page 2'));
    await tester.pump();
    await tester.tap(find.byTooltip('Retirer la page 2'));
    await tester.pumpAndSettle();
    expect(shown(tester), [1, 0]);

    final handle = find.byIcon(Icons.drag_handle).first;
    final drag = await tester.startGesture(tester.getCenter(handle));
    for (var i = 0; i < 10; i++) {
      await drag.moveBy(const Offset(0, 30));
      await tester.pump(const Duration(milliseconds: 50));
    }
    await drag.up();
    await tester.pumpAndSettle();
    expect(shown(tester), [0, 1]);
    await turns.finish(tester);

    await tap(tester, find.text('Envoyer'));
    expect(sent(), [
      [3],
      [1, 1],
    ]);
    await app.close(tester);
  });

  testWidgets('a failure is said, and the page is left as it was', (
    tester,
  ) async {
    final app = await start(tester, photos: 1);
    await tap(tester, find.text('Galerie'));
    turns.fails = true;
    await tester.tap(find.byTooltip('Pivoter la page 1'));
    await tester.pump();
    expect(shown(tester), [1]);
    await turns.finish(tester);
    expect(shown(tester), [0]);
    expect(find.text('Impossible de pivoter cette photo.'), findsOneWidget);
    expect(canSend(tester), isTrue);
    await app.close(tester);
  });

  testWidgets('a PDF cannot be turned', (tester) async {
    final app = await start(tester);
    app.picker.pdf = XFile.fromData(
      await testPhoto(0).readAsBytes()
        ..setAll(0, '%PDF-1.7'.codeUnits),
      path: 'cours.pdf',
    );
    await tap(tester, find.text('PDF'));
    expect(find.byTooltip('Retirer le PDF'), findsOneWidget);
    expect(find.byIcon(Icons.rotate_90_degrees_cw_outlined), findsNothing);
    await app.close(tester);
  });

  for (final (size, textScale) in [
    (const Size(320, 568), 1.0),
    (const Size(320, 568), 2.0),
    (const Size(360, 800), 1.0),
    (const Size(740, 360), 2.0),
  ]) {
    testWidgets('the buttons fit: $size x$textScale', (tester) async {
      final semantics = tester.ensureSemantics();
      final app = await start(tester, size: size, textScale: textScale);
      await tap(tester, find.text('Galerie'));
      final button = find.byTooltip('Pivoter la page 1');
      await tester.scrollUntilVisible(
        button,
        100,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(button);
      await tester.pumpAndSettle();
      expect(tester.getSize(button).shortestSide, greaterThanOrEqualTo(48));
      expect(find.text('Page 1'), findsOneWidget);
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
      await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
      await tester.tap(button);
      await turns.finish(tester);
      expect(shown(tester).first, 1);
      await app.close(tester);
      semantics.dispose();
    });
  }
}
