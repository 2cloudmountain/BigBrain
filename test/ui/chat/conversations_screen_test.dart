import 'package:big_brain/data/services/database/app_database.dart';
import 'package:big_brain/routing/router.dart';
import 'package:big_brain/ui/chat/conversation_screen.dart';
import 'package:drift/drift.dart' show Value;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/scripted_chat.dart';
import '../../helpers/test_app.dart';

void main() {
  testWidgets('empty, then the most recent first, and back', (tester) async {
    final app = TestApp();
    await app.open(tester, Routes.chat);
    expect(find.textContaining('Aucune conversation.'), findsOneWidget);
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
    expect(find.textContaining('Aucune conversation.'), findsNothing);
    final recent = find.text('Aujourd’hui');
    expect(
      tester.getTopLeft(recent).dy,
      lessThan(tester.getTopLeft(find.text('Hier')).dy),
    );
    // The untitled one, and the action.
    expect(find.text('Nouvelle conversation'), findsNWidgets(2));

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

  testWidgets('deletion: only after a yes', (tester) async {
    final app = TestApp();
    final id = await addConversation(app);
    await app.chats.renameConversation(id, 'Suites');
    await app.open(tester, Routes.chat);

    Future<void> choose(String answer) async {
      await tester.tap(find.byTooltip('Options'));
      await tester.pumpAndSettle();
      expect(find.text('Renommer'), findsNothing);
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
}
