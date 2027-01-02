import 'dart:async';

import 'package:big_brain/data/repositories/ai_repository.dart';
import 'package:big_brain/data/repositories/page_repository.dart';
import 'package:big_brain/data/services/database/app_database.dart';
import 'package:big_brain/domain/models/ai_choice.dart';
import 'package:big_brain/domain/models/ai_provider.dart';
import 'package:big_brain/domain/models/ai_request.dart';
import 'package:big_brain/domain/models/ai_usage.dart';
import 'package:big_brain/domain/models/chat_exchange.dart';
import 'package:big_brain/domain/models/chat_message.dart';
import 'package:big_brain/routing/router.dart';
import 'package:big_brain/ui/chat/chat_photo.dart';
import 'package:big_brain/ui/chat/chat_texts.dart';
import 'package:big_brain/ui/chat/conversation_view_model.dart';
import 'package:big_brain/ui/core/design/action_block.dart';
import 'package:big_brain/ui/core/design/pending_photos.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart' show XFile;
import 'package:material_ui/material_ui.dart';

import '../../helpers/scripted_chat.dart';
import '../../helpers/test_ai.dart';
import '../../helpers/test_app.dart';
import '../../helpers/test_files.dart';

const _summaryMark =
    'Pour l’IA, les messages au-dessus sont résumés. Vous pouvez toujours les '
    'relire ici.';

final _add = find.byTooltip('Ajouter une photo');
final _send = find.byTooltip('Envoyer');

bool _canSend(WidgetTester tester) =>
    tester
        .widget<CompactActionSquare>(find.byType(CompactActionSquare))
        .onPressed !=
    null;

Future<void> _choose(WidgetTester tester, String source) async {
  await tester.tap(_add);
  await tester.pumpAndSettle();
  await tester.tap(find.text(source));
  await tester.pumpAndSettle();
}

Future<void> _tapSend(WidgetTester tester) async {
  await tester.pump(const Duration(milliseconds: 400));
  await tester.tap(_send);
  await pumpChat(tester);
}

/// The images of the tests are only decoded in real time.
Future<void> _loadImages(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 20)),
    );
    await tester.pump();
  }
}

Future<TestApp> _start(
  WidgetTester tester, {
  ScriptedChat? chat,
  AiRepository? ai,
  String location = Routes.newConversation,
}) async {
  final app = TestApp(chat: chat, ai: ai);
  await app.open(tester, Routes.chat);
  router.push(location);
  await tester.pumpAndSettle();
  return app;
}

void main() {
  group('photos', () {
    testWidgets('added, removed, then sent without text', (tester) async {
      final chat = ScriptedChat();
      final app = await _start(tester, chat: chat);
      app.picker.photos = [testPhoto(1)];
      expect(_canSend(tester), isFalse);
      await tester.tap(_add);
      await tester.pumpAndSettle();
      expect(find.text('Photo'), findsOneWidget);
      await tester.tap(find.byTooltip('Fermer'));
      await tester.pumpAndSettle();
      expect(find.text('Photo'), findsNothing);

      await _choose(tester, 'Photo');
      expect(find.text('1 photo'), findsOneWidget);
      expect(_canSend(tester), isTrue);
      await tester.tap(find.byTooltip('Supprimer la photo'));
      await tester.pumpAndSettle();
      expect(find.byType(PendingPhotos), findsNothing);
      expect(_canSend(tester), isFalse);

      app.picker.photos = [testPhoto(1), testPhoto(2), testPhoto(3)];
      await _choose(tester, 'Galerie');
      await tester.tap(find.byTooltip('Supprimer la photo 2'));
      await tester.pumpAndSettle();
      expect(app.chatFiles.saved, isEmpty, reason: 'nothing saved before');
      await _tapSend(tester);
      expect(app.chatFiles.saved.values.map((f) => f.bytes.last), [1, 3]);
      expect(find.byType(QuestionPhotos), findsOneWidget);
      expect(find.bySemanticsLabel(RegExp('Photo 2 sur 2')), findsOneWidget);
      chat
        ..start()
        ..write('Vu.')
        ..end();
      await settleChat(tester);
      expect(find.byType(PendingPhotos), findsNothing);
      expect(app.picker.askers, everyElement('conversation:new'));

      // The next one is taken for this conversation.
      await _choose(tester, 'Photo');
      expect(app.picker.askers.last, startsWith('conversation:'));
      expect(app.picker.askers.last, isNot('conversation:new'));
      await app.close(tester);
    });

    testWidgets('too many, or unreadable: the message says it', (tester) async {
      final app = await _start(tester);
      app.picker.photos = [for (var i = 0; i < 4; i++) testPhoto(i)];
      await _choose(tester, 'Galerie');
      await _choose(tester, 'Galerie');
      expect(
        find.text(
          'Une question a 5 photos au maximum : les suivantes n’ont pas été '
          'ajoutées.',
        ),
        findsOneWidget,
      );
      expect(
        tester.widget<PendingPhotos>(find.byType(PendingPhotos)).photos.length,
        ConversationViewModel.maxPhotos,
      );
      final add = tester.widget<IconButton>(
        find.ancestor(of: _add, matching: find.byType(IconButton)).first,
      );
      expect(add.onPressed, isNull);

      // The row scrolls sideways.
      await tester.ensureVisible(find.byTooltip('Supprimer la photo 5'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Supprimer la photo 5'));
      await tester.pumpAndSettle();
      expect(find.textContaining('au maximum'), findsNothing);
      app.picker.photos = [XFile('/missing.jpg')];
      await tester.runAsync(() async {
        await tester.tap(_add);
        await tester.pump();
        await tester.tap(find.text('Galerie'));
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.pumpAndSettle();
      expect(
        find.text('Une photo est illisible : elle n’a pas été ajoutée.'),
        findsOneWidget,
      );
      await app.close(tester);
    });

    testWidgets('of a correction given up while they are prepared: not in the '
        'draft', (tester) async {
      final app = TestApp();
      final id = await addConversation(app);
      var gate = Completer<void>()..complete();
      await app.open(
        tester,
        Routes.conversation(id),
        pages: PageRepository(
          app.picker,
          shrink: (bytes) async {
            await gate.future;
            return bytes;
          },
        ),
      );
      Iterable<int> ready() => tester
          .widget<PendingPhotos>(find.byType(PendingPhotos))
          .photos
          .map((photo) => photo.bytes.last);
      app.picker.photos = [for (var i = 0; i < 5; i++) testPhoto(i)];
      await _choose(tester, 'Galerie');
      expect(ready(), [0, 1, 2, 3, 4]);

      await tester.tap(find.byTooltip('Modifier la question').last);
      await tester.pumpAndSettle();
      gate = Completer<void>();
      app.picker.photos = [for (var i = 5; i < 10; i++) testPhoto(i)];
      await tester.tap(_add);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Galerie'));
      // No pumpAndSettle: the ring turns until the photos are ready.
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      await tester.tap(find.byTooltip('Annuler la modification'));
      await tester.pump();
      gate.complete();
      await tester.pumpAndSettle();
      expect(ready(), [0, 1, 2, 3, 4]);
      expect(_canSend(tester), isTrue);

      // Kept if the correction goes on.
      await tester.tap(find.byTooltip('Modifier la question').last);
      await tester.pumpAndSettle();
      await _choose(tester, 'Galerie');
      expect(ready(), [5, 6, 7, 8, 9]);
      await app.close(tester);
    });

    testWidgets('taken before Android closed the app: only on the screen that '
        'asked', (tester) async {
      final app = TestApp();
      final id = await addConversation(app);
      app.picker
        ..lostPhotos = [testPhoto(7)]
        ..lostAsker = 'conversation:$id';
      await app.open(tester, Routes.chat);
      for (final other in [
        Routes.newConversation,
        Routes.conversation(await addConversation(app)),
        Routes.newCourse,
      ]) {
        router.push(other);
        await tester.pumpAndSettle();
        expect(find.byType(PendingPhotos), findsNothing);
        expect(app.picker.lostPhotos, hasLength(1), reason: other);
        router.pop();
        await tester.pumpAndSettle();
      }
      router.push(Routes.conversation(id));
      await tester.pumpAndSettle();
      expect(find.text('1 photo'), findsOneWidget);
      await app.close(tester);
    });

    testWidgets('opened in full; missing after a restored backup', (
      tester,
    ) async {
      final app = TestApp();
      final ids = await app.chats.addQuestion(
        'Corrigez.',
        photos: [
          for (var i = 0; i < 3; i++)
            AiFile(AiFileType.jpeg, await testPhoto(i).readAsBytes()),
        ],
      );
      await app.chats.endAnswer(ids.answerId, AnswerState.stopped);
      await app.open(tester, Routes.conversation(ids.conversationId));
      await _loadImages(tester);
      await tester.tap(find.bySemanticsLabel(RegExp('Photo 3 sur 3')));
      await tester.pumpAndSettle();
      expect(find.byType(PhotoScreen), findsOneWidget);
      expect(find.text('Photo 3 sur 3'), findsOneWidget);
      expect(find.byType(InteractiveViewer), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(PhotoScreen), findsNothing);

      // A backup has no photos.
      await app.db
          .update(app.db.messages)
          .write(const MessagesCompanion(photos: Value([])));
      router.go(Routes.chat);
      await tester.pumpAndSettle();
      router.push(Routes.conversation(ids.conversationId));
      await tester.pumpAndSettle();
      expect(find.byType(QuestionPhotos), findsNothing);
      expect(
        find.text('3 photos envoyées, qui ne sont plus sur ce téléphone.'),
        findsOneWidget,
      );
      expect(
        lostPhotosText(1),
        '1 photo envoyée, qui n’est plus sur ce téléphone.',
      );
      await app.close(tester);
    });

    testWidgets('nothing moves when an image arrives', (tester) async {
      tester.view.physicalSize = const Size(400, 850);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final app = TestApp();
      final ids = await app.chats.addQuestion(
        'Corrigez.',
        photos: [
          for (var i = 0; i < 4; i++)
            AiFile(AiFileType.jpeg, await testPhoto(i).readAsBytes()),
        ],
      );
      app.chats.appendText(ids.answerId, 'Fin de la réponse.');
      await app.chats.endAnswer(ids.answerId, AnswerState.complete);
      await app.open(tester, Routes.conversation(ids.conversationId));
      double y() => tester.getTopLeft(findMarkdown('Fin de la réponse.')).dy;
      Iterable<RawImage> loaded() => tester
          .widgetList<RawImage>(find.byType(RawImage))
          .where((image) => image.image != null);
      expect(loaded(), isEmpty);
      final before = y();
      await _loadImages(tester);
      expect(loaded(), hasLength(4));
      expect(y(), before);
      await app.close(tester);
    });
  });

  group('summary', () {
    testWidgets('its status, "Arrêter", then its mark; the messages stay', (
      tester,
    ) async {
      final chat = ScriptedChat();
      final app = TestApp(chat: chat);
      final id = await addConversation(
        app,
        count: 4,
        usage: const [AiUsage(model: 'claude-sonnet-5-6', inputTokens: 60000)],
      );
      // The history of the same AI.
      final messages = await app.chats.getMessages(id);
      for (final message in messages) {
        await app.chats.saveCall(
          message.id,
          history: [chat.encode(ChatTurn(message.role, message.text))],
        );
      }
      await app.open(tester, Routes.conversation(id));
      await tester.enterText(find.byType(TextField), 'Encore ?');
      await _tapSend(tester);
      expect(find.text('Résumé des messages précédents…'), findsOneWidget);
      expect(find.byTooltip('Arrêter'), findsOneWidget);
      expect(chat.requests.last.purpose, ChatPurpose.summary);
      chat.write('Le résumé');
      await pumpChat(tester);
      expect(findMarkdown('Le résumé'), findsNothing);
      chat.end();
      await pumpChat(tester);
      expect(find.text('Réflexion…'), findsOneWidget);
      chat
        ..start()
        ..write('Voilà.')
        ..end();
      await settleChat(tester);
      final mark = find.text(_summaryMark, skipOffstage: false);
      await tester.scrollUntilVisible(
        mark,
        -100,
        scrollable: find
            .descendant(
              of: find.byType(CustomScrollView),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      double y(Finder finder) => tester.getTopLeft(finder).dy;
      expect(
        y(mark),
        greaterThan(
          y(
            find.textContaining(
              'Réponse 1',
              findRichText: true,
              skipOffstage: false,
            ),
          ),
        ),
      );
      expect(
        y(mark),
        lessThan(y(find.text('Question 2', skipOffstage: false))),
      );
      // Not wider than the text on a big screen.
      tester.view.physicalSize = const Size(1280, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        mark,
        -100,
        scrollable: find
            .descendant(
              of: find.byType(CustomScrollView),
              matching: find.byType(Scrollable),
            )
            .first,
      );
      expect(tester.getSize(mark).width, lessThanOrEqualTo(680));
      await app.close(tester);
    });
  });

  testWidgets('the title arrives while the user reads: nothing moves', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final app = TestApp();
    final id = await addConversation(
      app,
      answer: (_) => [for (var i = 0; i < 40; i++) 'Ligne $i.'].join('\n\n'),
    );
    await app.open(tester, Routes.conversation(id));
    final line = findMarkdown('Ligne 30.');
    await tester.ensureVisible(line);
    await tester.pumpAndSettle();
    final y = tester.getTopLeft(line).dy;
    await app.chats.saveGeneratedTitle(
      id,
      'Un titre bien plus long que celui par défaut, sur plusieurs lignes',
      answerId: (await app.chats.getMessages(id)).last.id,
    );
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(line).dy, y);
    await app.close(tester);
  });

  testWidgets('free trial: the screen says that the answers are invented', (
    tester,
  ) async {
    final ai = testAiRepository(choice: AiChoice.trial);
    var app = await _start(tester, ai: ai);
    expect(find.text(inventedAnswersText), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Bonjour');
    await _tapSend(tester);
    await settleChat(tester);
    expect(findMarkdown('Avec plaisir'), findsOneWidget);
    expect(find.text(inventedAnswersText), findsOneWidget);
    // The title of the fake AI.
    expect(find.text('Bonjour'), findsWidgets);
    await app.close(tester);

    await ai.setProvider(AiProvider.claude);
    app = await _start(tester, ai: ai);
    expect(find.text(inventedAnswersText), findsNothing);
    await app.close(tester);
    app = await _start(tester);
    expect(find.text(inventedAnswersText), findsNothing);
    await app.close(tester);
  });

  testWidgets('free trial: the Tchat tab follows the choice of the AI', (
    tester,
  ) async {
    final ai = testAiRepository(choice: AiChoice.trial);
    final app = TestApp(ai: ai);
    await app.open(tester, Routes.chat);
    for (final (provider, isShown) in [
      (AiProvider.claude, false),
      (AiProvider.fake, true),
    ]) {
      await ai.setProvider(provider);
      await tester.pumpAndSettle();
      expect(
        find.text(inventedAnswersText),
        isShown ? findsOneWidget : findsNothing,
      );
    }
    await app.close(tester);
  });
}
