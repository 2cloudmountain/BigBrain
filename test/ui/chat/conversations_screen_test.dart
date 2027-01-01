import 'package:big_brain/data/services/database/app_database.dart';
import 'package:big_brain/routing/router.dart';
import 'package:big_brain/ui/chat/conversation_screen.dart';
import 'package:big_brain/ui/core/design/message_bar.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/scripted_chat.dart';
import '../../helpers/test_app.dart';
import '../../helpers/test_files.dart';

void main() {
  testWidgets('empty, then the most recent first, and back', (tester) async {
    final app = TestApp();
    await app.open(tester, Routes.chat);
    expect(find.textContaining('Posez une question'), findsOneWidget);
    expect(find.bySemanticsLabel('Tchat'), findsWidgets);

    final first = await addConversation(app);
    await app.chats.renameConversation(first, 'Suites');
    await app.db
        .update(app.db.conversations)
        .write(
          ConversationsCompanion(
            lastMessageAt: Value(
              DateTime.now().subtract(const Duration(days: 1)).toUtc(),
            ),
          ),
        );
    await addConversation(app);
    await tester.pumpAndSettle();
    expect(find.textContaining('Posez une question'), findsNothing);
    final recent = find.text('Aujourd’hui');
    expect(
      tester.getTopLeft(recent).dy,
      lessThan(tester.getTopLeft(find.text('Hier')).dy),
    );
    expect(find.text('Nouvelle conversation'), findsOneWidget);
    expect(find.text('Votre question'), findsOneWidget);

    await tester.tap(find.text('Suites'));
    await tester.pumpAndSettle();
    expect(find.byType(ConversationScreen), findsOneWidget);
    expect(findMarkdown('Réponse 1'), findsOneWidget);
    // Above the tabs.
    expect(find.text('Réglages').hitTestable(), findsNothing);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(ConversationScreen), findsNothing);
    expect(find.text('Réglages').hitTestable(), findsOneWidget);
    await app.close(tester);
  });

  testWidgets('a question with a photo starts a conversation and opens it', (
    tester,
  ) async {
    final chat = ScriptedChat();
    final app = TestApp(chat: chat);
    await app.open(tester, Routes.chat);
    app.picker.photos = [testPhoto(1)];
    await tester.tap(find.byTooltip('Ajouter une photo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Galerie'));
    await tester.pumpAndSettle();
    expect(find.text('1 photo'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Par où commencer ?');
    await tester.pump();

    // Another tab, and back: nothing is lost, nothing is created.
    await tester.tap(find.text('Réglages').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Tchat').last);
    await tester.pumpAndSettle();
    expect(find.text('Par où commencer ?'), findsOneWidget);
    expect(find.text('1 photo'), findsOneWidget);
    expect(await app.db.select(app.db.conversations).get(), isEmpty);

    // Twice: one question, and its answer is not stopped.
    await tester.tap(find.byTooltip('Envoyer'));
    await tester.tap(find.byTooltip('Envoyer'), warnIfMissed: false);
    await pumpChat(tester);
    await pumpChat(tester);
    final created = await app.db.select(app.db.conversations).getSingle();
    expect(router.state.uri.path, Routes.conversation(created.id));
    expect(find.byType(ConversationScreen), findsOneWidget);
    expect(find.text('Par où commencer ?'), findsOneWidget);
    expect(find.byTooltip('Arrêter'), findsOneWidget);
    expect(app.chatFiles.saved, hasLength(1));
    chat
      ..start()
      ..write('Par le début.')
      ..end();
    await settleChat(tester);
    expect(findMarkdown('Par le début.'), findsOneWidget);

    // The tab is ready for another conversation.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(ConversationScreen), findsNothing);
    expect(find.text('1 photo'), findsNothing);
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.controller!.text, isEmpty);
    expect(field.focusNode!.hasFocus, isFalse, reason: 'no keyboard');
    await tester.enterText(find.byType(TextField), 'Et ensuite ?');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byTooltip('Envoyer'));
    await pumpChat(tester);
    await pumpChat(tester);
    expect(await app.db.select(app.db.conversations).get(), hasLength(2));
    chat
      ..start()
      ..write('Voilà.')
      ..end();
    await settleChat(tester);
    await app.close(tester);
  });

  testWidgets('photos taken before Android closed the app come back', (
    tester,
  ) async {
    final app = TestApp();
    app.picker
      ..lostPhotos = [testPhoto(7)]
      ..lostAsker = 'conversation:new';
    await app.open(tester, Routes.chat);
    expect(find.text('1 photo'), findsOneWidget);
    await app.close(tester);
  });

  for (final (name, size, scale) in [
    ('phone', const Size(392, 846), 1.0),
    ('small, big text', const Size(320, 568), 2.0),
    ('landscape', const Size(740, 360), 1.0),
    ('wide', const Size(1280, 800), 1.0),
  ]) {
    testWidgets('the message bar stays above the keyboard: $name', (
      tester,
    ) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      final app = TestApp();
      for (var i = 0; i < 20; i++) {
        await addConversation(app);
      }
      await app.open(tester, Routes.chat);
      final bar = find.byType(MessageBar);
      if (size.width < 1000) {
        expect(
          tester.getRect(bar).bottom,
          closeTo(tester.getRect(find.byType(NavigationBar)).top, 1.5),
        );
      } else {
        expect(tester.getRect(bar).bottom, size.height);
      }
      // Still there once the giant word is gone.
      await tester.drag(
        find.byType(CustomScrollView).first,
        const Offset(0, -600),
      );
      await tester.pumpAndSettle();
      expect(bar.hitTestable(), findsOneWidget);

      tester.view.viewInsets = FakeViewPadding(bottom: size.height * 0.45);
      await tester.pumpAndSettle();
      expect(tester.getRect(bar).bottom, closeTo(size.height * 0.55, 1));
      expect(tester.takeException(), isNull);
      await app.close(tester);
    });
  }

  testWidgets('renamed', (tester) async {
    final app = TestApp();
    final id = await addConversation(app);
    await app.open(tester, Routes.chat);
    await tester.tap(find.byTooltip('Options'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Renommer'));
    await tester.pumpAndSettle();
    final field = find.descendant(
      of: find.byType(AlertDialog),
      matching: find.byType(TextField),
    );
    expect(tester.widget<TextField>(field).controller!.text, isEmpty);
    await tester.tap(find.widgetWithText(FilledButton, 'Renommer'));
    await tester.pumpAndSettle();
    expect(find.text('Écrivez un titre.'), findsOneWidget);
    await tester.enterText(field, ' Suites ');
    await tester.tap(find.widgetWithText(FilledButton, 'Renommer'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('Suites'), findsOneWidget);
    expect((await app.chats.getConversation(id))!.title, 'Suites');
    await app.close(tester);
  });

  testWidgets('deletion: only after a yes', (tester) async {
    final app = TestApp();
    final id = await addConversation(app);
    await app.chats.renameConversation(id, 'Suites');
    await app.open(tester, Routes.chat);

    Future<void> choose(String answer) async {
      await tester.tap(find.byTooltip('Options'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Supprimer'));
      await tester.pumpAndSettle();
      expect(
        find.text('Supprimer «\u00A0Suites\u00A0»\u00A0?'),
        findsOneWidget,
      );
      await tester.tap(find.text(answer));
      await tester.pumpAndSettle();
    }

    await choose('Annuler');
    expect(find.text('Suites'), findsOneWidget);
    await choose('Supprimer');
    expect(find.text('Suites'), findsNothing);
    expect(await app.chats.getConversation(id), isNull);
    await app.close(tester);
  });

  for (final width in [400.0, 1280.0]) {
    testWidgets('the four tabs in order, width $width', (tester) async {
      tester.view.physicalSize = Size(width, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final app = TestApp();
      await app.open(tester, Routes.courses);
      const tabs = ['Cours', 'Tchat', 'Fiches', 'Réglages'];
      final lefts = [
        for (final tab in tabs) tester.getTopLeft(find.text(tab).last).dx,
      ];
      expect(lefts, [...lefts]..sort());
      for (final (tab, path) in [
        ('Tchat', Routes.chat),
        ('Fiches', Routes.cards),
        ('Réglages', Routes.settings),
        ('Cours', Routes.courses),
      ]) {
        await tester.tap(find.text(tab).last);
        await tester.pumpAndSettle();
        expect(router.state.uri.path, path);
      }
      await app.close(tester);
    });
  }

  for (final scale in [1.0, 1.3, 2.0]) {
    testWidgets('« Réglages » fits at 320, text x $scale', (tester) async {
      await loadAppFont(tester);
      tester.view.physicalSize = const Size(320, 568);
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      final app = TestApp();
      await app.open(tester, Routes.settings);
      final label = tester.getRect(find.text('Réglages').last);
      final other = tester.getRect(find.text('Cours').last);
      expect(label.right, lessThanOrEqualTo(320));
      expect(label.width, lessThanOrEqualTo(80));
      // On one line.
      expect(label.height, closeTo(other.height, 0.5));
      await app.close(tester);
    });
  }

  for (final (size, scale, keyboard) in [
    (const Size(320, 568), 2.0, 220.0),
    (const Size(740, 360), 1.0, 180.0),
  ]) {
    testWidgets('an error fits over the keyboard: $size', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      final app = TestApp();
      await app.open(tester, Routes.chat);
      // One too many: the message says it.
      app.picker.photos = [for (var i = 1; i <= 6; i++) testPhoto(i)];
      await tester.tap(find.byTooltip('Ajouter une photo'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Galerie'));
      await tester.pumpAndSettle();
      expect(find.textContaining('photos au maximum'), findsOneWidget);
      tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.byType(TextField).hitTestable(), findsOneWidget);
      await app.close(tester);
    });
  }
}
