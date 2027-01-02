import 'package:big_brain/routing/router.dart';
import 'package:big_brain/ui/core/design/action_block.dart';
import 'package:big_brain/ui/core/design/photo_thumbnail.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/gated_turns.dart';
import '../../helpers/scripted_chat.dart';
import '../../helpers/test_app.dart';
import '../../helpers/test_files.dart';

void main() {
  final turns = GatedTurns();

  Future<TestApp> start(WidgetTester tester, {required int photos}) async {
    turns.fails = false;
    final app = TestApp(chat: ScriptedChat());
    app.picker.photos = [for (var i = 1; i <= photos; i++) testPhoto(i)];
    await app.open(tester, Routes.chat, pages: turns.pagesFor(app.picker));
    router.push(Routes.newConversation);
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Ajouter une photo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Galerie'));
    await tester.pumpAndSettle();
    return app;
  }

  bool canSend(WidgetTester tester) =>
      tester
          .widget<CompactActionSquare>(find.byType(CompactActionSquare))
          .onPressed !=
      null;

  List<int> shown(WidgetTester tester) => [
    for (final thumbnail in tester.widgetList<PhotoThumbnail>(
      find.byType(PhotoThumbnail),
    ))
      thumbnail.quarterTurns,
  ];

  testWidgets('the turned pixels are sent, and only once ready', (
    tester,
  ) async {
    final app = await start(tester, photos: 3);
    final button = find.byTooltip('Pivoter la photo 2');
    expect(tester.getSize(button).shortestSide, greaterThanOrEqualTo(48));
    await tester.tap(button);
    await tester.tap(button);
    await tester.tap(find.byTooltip('Pivoter la photo 1'));
    await tester.pump();
    expect(shown(tester), [1, 2, 0]);
    expect(canSend(tester), isFalse);
    // Removed while it turns.
    await tester.tap(find.byTooltip('Supprimer la photo 1'));
    await tester.pump();
    expect(canSend(tester), isFalse);
    await turns.finish(tester);
    expect(shown(tester), [2, 0]);
    expect(canSend(tester), isTrue);

    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byTooltip('Envoyer'));
    await pumpChat(tester);
    expect(
      [
        for (final file in app.chatFiles.saved.values)
          file.bytes.skip(testPhotoLength - 1),
      ],
      [
        [2, 2],
        [3],
      ],
    );
    await app.close(tester);
  });

  testWidgets('alone; a failure is said', (tester) async {
    final app = await start(tester, photos: 1);
    turns.fails = true;
    await tester.tap(find.byTooltip('Pivoter la photo'));
    await tester.pump();
    expect(shown(tester), [1]);
    await turns.finish(tester);
    expect(shown(tester), [0]);
    expect(find.text('Impossible de pivoter cette photo.'), findsOneWidget);
    expect(canSend(tester), isTrue);
    await app.close(tester);
  });
}
