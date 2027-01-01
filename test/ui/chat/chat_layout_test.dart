import 'package:big_brain/domain/models/ai_choice.dart';
import 'package:big_brain/domain/models/ai_exception.dart';
import 'package:big_brain/domain/models/ai_usage.dart';
import 'package:big_brain/domain/models/chat_message.dart';
import 'package:big_brain/routing/router.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/scripted_chat.dart';
import '../../helpers/test_ai.dart';
import '../../helpers/test_app.dart';
import '../../helpers/test_files.dart';

const _long =
    'Anticonstitutionnellement, l’hydroélectrométallurgie des espaces '
    'topologiques séparés';

/// Every state of the chat on extreme screens. An overflow fails the test by
/// itself. The buttons must be named and big enough.
void main() {
  for (final (name, size, scale, brightness) in [
    ('phone', const Size(392, 846), 1.0, Brightness.light),
    ('phone, dark', const Size(392, 846), 1.0, Brightness.dark),
    ('small phone x2', const Size(320, 568), 2.0, Brightness.light),
    ('landscape', const Size(740, 360), 1.0, Brightness.dark),
    ('landscape x2', const Size(740, 360), 2.0, Brightness.light),
    ('tablet', const Size(800, 1100), 1.0, Brightness.light),
    ('wide', const Size(1280, 800), 1.0, Brightness.dark),
    ('wide and low x2', const Size(1000, 420), 2.0, Brightness.light),
  ]) {
    testWidgets('every state fits: $name', (tester) async {
      await loadAppFont(tester);
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      tester.view.padding = const FakeViewPadding(top: 24, bottom: 16);
      final platform = tester.platformDispatcher
        ..textScaleFactorTestValue = scale
        ..platformBrightnessTestValue = brightness;
      addTearDown(tester.view.reset);
      addTearDown(platform.clearAllTestValues);
      final semantics = tester.ensureSemantics();

      Future<void> check(String state) async {
        expect(tester.takeException(), isNull, reason: state);
        for (final rule in [
          labeledTapTargetGuideline,
          androidTapTargetGuideline,
        ]) {
          final result = await rule.evaluate(tester);
          expect(result.passed, isTrue, reason: '$state: ${result.reason}');
        }
      }

      Future<void> tap(Finder finder) async {
        if (finder.evaluate().isEmpty) {
          await tester.scrollUntilVisible(finder, 50, scrollable: _list);
        }
        // In the middle: not under the bar at the top.
        await Scrollable.ensureVisible(tester.element(finder), alignment: 0.5);
        await tester.pump(const Duration(milliseconds: 400));
        await tester.tap(finder);
      }

      final chat = ScriptedChat();
      final app = TestApp(
        chat: chat,
        ai: testAiRepository(choice: AiChoice.trial),
      );
      final subject = await app.subjects.addSubject(_long);
      final course = await app.addCourse(subject, _long, count: 1);
      await app.open(tester, Routes.chat);
      await check('empty');
      final id = await addConversation(
        app,
        question: (_) => '$_long ' * 8,
        documents: [
          UsedDocument(courseId: course, title: _long),
          const UsedDocument(courseId: null, title: _long),
        ],
        usage: const [AiUsage(model: 'claude-sonnet-5-6', inputTokens: 9999)],
      );
      await app.chats.renameConversation(id, _long);
      await tester.pumpAndSettle();
      await check('list');
      await tap(find.byTooltip('Options'));
      await tester.pumpAndSettle();
      await check('menu');
      await tester.tap(find.text('Supprimer'));
      await tester.pumpAndSettle();
      await check('deletion');
      await tester.tap(find.text('Annuler'));
      await tester.pumpAndSettle();

      router.push(Routes.conversation(id));
      await tester.pumpAndSettle();
      await check('end of a conversation');
      _toStart(tester);
      await tester.pumpAndSettle();
      await check('start of a conversation');
      await tester.scrollUntilVisible(
        find.text('Tout afficher'),
        100,
        scrollable: _list,
      );
      await tap(find.text('Tout afficher'));
      await tester.pumpAndSettle();
      await check('long question');

      // With the keyboard.
      tester.view.viewInsets = const FakeViewPadding(bottom: 200);
      await tester.enterText(find.byType(TextField), '$_long ' * 6);
      await tester.pumpAndSettle();
      await check('typing');
      tester.view.viewInsets = FakeViewPadding.zero;
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Envoyer'));
      await pumpChat(tester);
      await check('thinking');
      chat
        ..start()
        ..write('$_long\n\n> [!info] $_long\n> \$x\$');
      await pumpChat(tester);
      await check('writing');
      await tester.tap(find.byTooltip('Arrêter'));
      await settleChat(tester);
      await check('stopped');
      final position = tester.state<ScrollableState>(_list).position;
      expect(position.pixels, position.maxScrollExtent, reason: 'at the end');
      for (final kind in [AiErrorKind.missingKey, AiErrorKind.noCredit]) {
        await tap(find.text('Réessayer'));
        await pumpChat(tester);
        chat.fail(AiException(kind));
        await settleChat(tester);
        await check(kind.name);
      }
      await tap(find.text('Réessayer'));
      await pumpChat(tester);
      chat
        ..start()
        ..fail(const AiException(AiErrorKind.network));
      await settleChat(tester);
      await check('interrupted');
      await app.chats.deleteConversation(id);
      await tester.pumpAndSettle();
      await check('gone');

      router.pop();
      await tester.pumpAndSettle();
      router.push(Routes.newConversation);
      await tester.pumpAndSettle();
      await check('new');

      // The photos, in a free trial.
      await tester.tap(find.byTooltip('Ajouter une photo'));
      await tester.pumpAndSettle();
      await check('choosing photos');
      app.picker.photos = [for (var i = 0; i < 6; i++) testPhoto(i)];
      await tester.tap(find.text('Galerie'));
      await tester.pumpAndSettle();
      await check('photos to send');
      tester.view.viewInsets = const FakeViewPadding(bottom: 200);
      await tester.enterText(find.byType(TextField), '$_long ' * 6);
      await tester.pumpAndSettle();
      await check('photos to send, typing');
      tester.view.viewInsets = FakeViewPadding.zero;
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Envoyer'));
      await pumpChat(tester);
      chat
        ..start()
        ..write('Court.')
        ..end();
      await settleChat(tester);
      _toStart(tester);
      await tester.pumpAndSettle();
      await check('question with photos');
      await tap(find.byTooltip('Modifier la question').first);
      await tester.pumpAndSettle();
      await check('correcting a question');
      tester.view.viewInsets = const FakeViewPadding(bottom: 200);
      await tester.pumpAndSettle();
      await check('correcting a question, typing');
      tester.view.viewInsets = FakeViewPadding.zero;
      await tester.pumpAndSettle();
      await tap(find.byTooltip('Annuler la modification'));
      await tester.pumpAndSettle();
      _toStart(tester);
      await tester.pumpAndSettle();
      final photo = find.bySemanticsLabel(RegExp('Photo 1 sur 5'));
      await tap(photo);
      await tester.pumpAndSettle();
      expect(find.byType(InteractiveViewer), findsOneWidget);
      await check('photo in full');
      router.pop();
      await tester.pumpAndSettle();

      // A summary, then a card to join.
      final [row] = await app.db.select(app.db.conversations).get();
      final last = (await app.chats.getMessages(row.id)).last;
      await app.chats.saveSummary(last.id, 'Résumé');
      await app.chats.addQuestion('Et ?', conversationId: row.id);
      await app.chats.markInterruptedAnswers();
      router.pop();
      await tester.pumpAndSettle();
      router.push(Routes.conversation(row.id));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.textContaining('sont résumés'),
        -50,
        scrollable: _list,
      );
      await check('summary');
      router.pop();
      await tester.pumpAndSettle();
      final [card] = await app.db.select(app.db.cards).get();
      router.push(Routes.newConversationAbout(card.id));
      await tester.pumpAndSettle();
      expect(find.text('Joints à votre question'), findsOneWidget);
      await check('card to join');
      router.pop();
      await tester.pumpAndSettle();
      router.push(Routes.review);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Afficher la réponse'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('Poser une question'), findsOneWidget);
      expect(tester.takeException(), isNull, reason: 'review');
      semantics.dispose();
      await app.close(tester);
    });
  }
}

final _list = find
    .descendant(
      of: find.byType(CustomScrollView),
      matching: find.byType(Scrollable),
    )
    .first;

void _toStart(WidgetTester tester) {
  final position = tester.state<ScrollableState>(_list).position;
  position.jumpTo(position.minScrollExtent);
}
