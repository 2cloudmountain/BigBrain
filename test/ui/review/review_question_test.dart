import 'package:big_brain/domain/models/ai_exception.dart';
import 'package:big_brain/routing/router.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/scripted_chat.dart';
import '../../helpers/test_app.dart';

final _question = find.byTooltip('Poser une question');

/// The card button of a review session: a question to the AI about the card.
void main() {
  late TestApp app;
  late ScriptedChat chat;
  late int course;

  Future<void> start(WidgetTester tester) async {
    chat = ScriptedChat();
    app = TestApp(chat: chat);
    final subject = await app.subjects.addSubject('Analyse 1');
    course = await app.addCourse(subject, 'Suites', count: 3);
    await app.open(tester, Routes.review);
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<int> conversationCount() async =>
      (await app.db.select(app.db.conversations).get()).length;

  testWidgets('only once the answer is shown, and not when browsing', (
    tester,
  ) async {
    await start(tester);
    expect(_question, findsNothing);
    await tap(tester, find.text('Afficher la réponse'));
    expect(_question, findsOneWidget);
    await tap(tester, find.text('Bien'));
    expect(_question, findsNothing);
    router.go(Routes.browseCourse(course));
    await tester.pumpAndSettle();
    expect(findMarkdown('Question 1'), findsOneWidget);
    expect(_question, findsNothing);
    await app.close(tester);
  });

  testWidgets('nothing is saved or sent before "Envoyer"; the session is as it '
      'was: same card, same side, last grade still cancellable', (
    tester,
  ) async {
    await start(tester);
    await tap(tester, find.text('Afficher la réponse'));
    await tap(tester, find.text('Bien'));
    await tap(tester, find.text('Afficher la réponse'));
    expect(findMarkdown('Réponse 2'), findsOneWidget);
    final count = tester.widget<Text>(find.textContaining('restante')).data!;
    await tap(tester, _question);
    expect(find.text('Joints à votre question'), findsOneWidget);
    expect(findMarkdown('Question 2'), findsOneWidget);
    expect(find.text('Suites'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(await conversationCount(), 0);
    expect(chat.requests, isEmpty);
    expect(findMarkdown('Réponse 2'), findsOneWidget);

    // This time, sent; and the answer arrives while the review goes on.
    await tap(tester, _question);
    await tester.enterText(find.byType(TextField), 'Pourquoi ?');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byTooltip('Envoyer'));
    await pumpChat(tester);
    expect(await conversationCount(), 1);
    expect(
      find.text('Avec la fiche et le cours «\u00A0Suites\u00A0»'),
      findsOneWidget,
    );
    expect(find.text('Joints à votre question'), findsNothing);
    final sent = chat.requests.single.history.single;
    expect(sent.content, isNotEmpty);
    chat
      ..start()
      ..write('Parce que.')
      ..end();
    await settleChat(tester);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(findMarkdown('Réponse 2'), findsOneWidget);
    expect(find.text('Bien'), findsOneWidget);
    expect(find.text(count), findsOneWidget);
    await tap(tester, find.byTooltip('Annuler la dernière note'));
    expect(findMarkdown('Réponse 1'), findsOneWidget);
    expect(find.text('3 restantes'), findsOneWidget);
    await app.close(tester);
  });

  testWidgets('the course opened from the question cannot start another review '
      'nor change the cards of this one', (tester) async {
    await start(tester);
    await tap(tester, find.text('Afficher la réponse'));
    await tap(tester, _question);
    await tap(tester, find.text('Suites'));
    for (final icon in [Icons.school_outlined, Icons.style_outlined]) {
      expect(find.byIcon(icon), findsOneWidget);
      await tap(tester, find.byIcon(icon));
      expect(find.textContaining('Une révision est en cours'), findsOneWidget);
      expect(findMarkdown('Texte de Suites'), findsOneWidget);
    }
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tap(tester, find.text('Bien'));
    expect(await app.db.select(app.db.reviews).get(), hasLength(1));

    // Once the review is closed, both work again.
    router.go(Routes.document(course));
    await tester.pumpAndSettle();
    await tap(tester, find.byTooltip('Réviser ce cours'));
    expect(find.text('Afficher la réponse'), findsOneWidget);
    await app.close(tester);
  });

  testWidgets('card or course deleted before sending: the copy leaves anyway', (
    tester,
  ) async {
    await start(tester);
    await tap(tester, find.text('Afficher la réponse'));
    await tap(tester, _question);
    // Its cards go with it.
    await app.courses.deleteCourse(course);
    await tester.pumpAndSettle();
    expect(find.text('Supprimé'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Pourquoi ?');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byTooltip('Envoyer'));
    await pumpChat(tester);
    chat.fail(const AiException(AiErrorKind.network));
    await settleChat(tester);
    final [row] = await app.db.select(app.db.conversations).get();
    final conversation = (await app.chats.getConversation(row.id))!;
    expect(conversation.card!.front, 'Question 1');
    expect(conversation.card!.courseTitle, 'Suites');
    expect(
      (conversation.card!.cardId, conversation.card!.courseId),
      (null, null),
    );
    await app.close(tester);
  });

  testWidgets('a card deleted before the screen opens', (tester) async {
    await start(tester);
    router.push(Routes.newConversationAbout(9999));
    await tester.pumpAndSettle();
    expect(find.text('Cette fiche n’existe plus.'), findsOneWidget);
    await app.close(tester);
  });
}
