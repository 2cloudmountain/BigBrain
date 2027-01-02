import 'package:big_brain/data/startup_cleanup.dart';
import 'package:big_brain/domain/models/ai_exception.dart';
import 'package:big_brain/domain/models/ai_request.dart';
import 'package:big_brain/domain/models/ai_usage.dart';
import 'package:big_brain/domain/models/chat_exchange.dart';
import 'package:big_brain/domain/models/chat_message.dart';
import 'package:big_brain/routing/router.dart';
import 'package:big_brain/ui/chat/conversation_screen.dart';
import 'package:big_brain/ui/core/design/action_block.dart';
import 'package:big_brain/ui/core/design/message_bar.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/scripted_chat.dart';
import '../../helpers/test_ai.dart';
import '../../helpers/test_app.dart';
import '../../helpers/test_files.dart';

const _paid = 'Réessayer est un nouvel appel payant.';

final _send = find.byTooltip('Envoyer');
final _stop = find.byTooltip('Arrêter');
final _retry = find.text('Réessayer');

bool _canSend(WidgetTester tester) =>
    tester
        .widget<CompactActionSquare>(find.byType(CompactActionSquare))
        .onPressed !=
    null;

Future<void> _ask(WidgetTester tester, String question) async {
  await tester.enterText(find.byType(TextField), question);
  await tester.pump(const Duration(milliseconds: 400));
  await tester.tap(_send);
  await pumpChat(tester);
}

/// A new conversation, open on the screen, whose AI is [chat].
Future<TestApp> _start(WidgetTester tester, ScriptedChat chat) async {
  final app = TestApp(chat: chat);
  await app.open(tester, Routes.chat);
  router.push(Routes.newConversation);
  await tester.pumpAndSettle();
  return app;
}

void main() {
  testWidgets('from the question to the answer, with its courses', (
    tester,
  ) async {
    final chat = ScriptedChat();
    final app = TestApp(chat: chat);
    final subject = await app.subjects.addSubject('Analyse 1');
    final course = await app.addCourse(subject, 'Suites réelles');
    await app.open(tester, Routes.chat);
    expect(
      find.text(
        'Posez une question sur vos cours, ou envoyez la photo d’un exercice.',
      ),
      findsOneWidget,
    );
    expect(_canSend(tester), isFalse);
    await tester.enterText(find.byType(TextField), '  \n ');
    await tester.pump();
    expect(_canSend(tester), isFalse);

    await _ask(tester, 'Pourquoi ?');
    expect(find.text('Pourquoi ?'), findsOneWidget);
    expect(find.text('Réflexion…'), findsOneWidget);
    expect(_stop, findsOneWidget);
    expect(_send, findsNothing);

    chat
      ..start()
      ..read(course);
    await pumpChat(tester);
    chat
      ..start()
      ..write(r'Parce que **oui**, $x');
    await pumpChat(tester);
    expect(find.text('Rédaction de la réponse…'), findsOneWidget);
    expect(findMarkdown('Parce que oui,'), findsOneWidget);
    // Not before the end.
    expect(find.text('Cours utilisés'), findsNothing);

    chat
      ..write(r'$.')
      ..end();
    await settleChat(tester);
    expect(_stop, findsNothing);
    expect(_retry, findsNothing);
    expect(find.text('Cours, Analyse 1'), findsOneWidget);
    // An empty field: the question was sent.
    expect(
      tester.widget<TextField>(find.byType(TextField)).controller!.text,
      '',
    );

    // The course, its cards, then back to the conversation each time.
    await tester.tap(find.text('Suites réelles'));
    await tester.pumpAndSettle();
    expect(findMarkdown('Texte de Suites réelles'), findsOneWidget);
    await tester.tap(find.byTooltip('Fiches de ce cours').first);
    await tester.pumpAndSettle();
    expect(router.state.uri.path, Routes.documentCards(course));
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Cours utilisés'), findsOneWidget);

    // Deleted while the conversation is open.
    await app.courses.deleteCourse(course);
    await tester.pumpAndSettle();
    expect(find.text('Supprimé'), findsOneWidget);
    expect(find.byIcon(Icons.chevron_right), findsNothing);
    await tester.tap(find.text('Suites réelles'));
    await tester.pumpAndSettle();
    expect(find.text('Cours utilisés'), findsOneWidget);
    await app.close(tester);
  });

  testWidgets('the next question is written during the answer', (tester) async {
    final chat = ScriptedChat();
    final app = await _start(tester, chat);
    await tester.showKeyboard(find.byType(TextField));
    await _ask(tester, 'Pourquoi ?');
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.focusNode!.hasFocus, isFalse, reason: 'the answer is seen');
    final bar = tester.getRect(find.byType(MessageBar));
    chat
      ..start()
      ..write('Parce que.');
    await tester.enterText(find.byType(TextField), 'Et ensuite ?');
    app.picker.photos = [testPhoto(1)];
    await tester.tap(find.byTooltip('Ajouter une photo'));
    await pumpChat(tester);
    await tester.tap(find.text('Galerie'));
    await pumpChat(tester);
    expect(find.text('1 photo'), findsOneWidget);
    await tester.tap(find.byTooltip('Supprimer la photo'));
    await pumpChat(tester);
    // Same place, same height.
    expect(tester.getRect(find.byType(MessageBar)), bar);
    expect(_stop, findsOneWidget);

    chat.end();
    await tester.pump();
    await tester.pump();
    // Meant for the square: must not send.
    await tester.tapAt(bar.centerRight - const Offset(30, 0));
    await settleChat(tester);
    expect(_stop, findsNothing);
    expect(find.text('Et ensuite ?'), findsOneWidget);
    expect(await app.db.select(app.db.messages).get(), hasLength(2));
    await tester.tap(_send);
    await pumpChat(tester);
    expect(await app.db.select(app.db.messages).get(), hasLength(4));
    chat
      ..start()
      ..write('Voilà.')
      ..end();
    await settleChat(tester);
    await app.close(tester);
  });

  testWidgets('a question is corrected, or not', (tester) async {
    final chat = ScriptedChat();
    final app = TestApp(chat: chat);
    final first = await app.chats.addQuestion(
      'Question 1',
      photos: [AiFile(AiFileType.jpeg, await testPhoto(1).readAsBytes())],
    );
    final id = first.conversationId;
    await app.chats.endAnswer(first.answerId, AnswerState.stopped);
    final second = await app.chats.addQuestion(
      'Question 2',
      conversationId: id,
    );
    app.chats.appendText(second.answerId, 'Réponse 2');
    await app.chats.endAnswer(second.answerId, AnswerState.complete);
    await app.open(tester, Routes.chat);
    router.push(Routes.conversation(id));
    await tester.pumpAndSettle();
    final edit = find.byTooltip('Modifier la question');
    String field() =>
        tester.widget<TextField>(find.byType(TextField)).controller!.text;

    // Given up with the cross, then with "back": the draft returns.
    await tester.enterText(find.byType(TextField), 'Brouillon');
    await tester.tap(edit.last);
    await tester.pumpAndSettle();
    expect(field(), 'Question 2');
    expect(find.textContaining('la réponse sera remplacée'), findsOneWidget);
    await tester.tap(find.byTooltip('Annuler la modification'));
    await tester.pumpAndSettle();
    expect(field(), 'Brouillon');
    await tester.scrollUntilVisible(
      edit.first,
      -100,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(edit.first);
    await tester.pumpAndSettle();
    expect(field(), 'Question 1');
    expect(find.text('1 photo'), findsOneWidget);
    expect(find.textContaining('la suite de la conversation'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(ConversationScreen), findsOneWidget);
    expect(field(), 'Brouillon');
    expect(find.text('1 photo'), findsNothing);
    expect(await app.db.select(app.db.messages).get(), hasLength(4));

    await tester.tap(edit.first);
    await tester.pumpAndSettle();
    await _ask(tester, 'Question corrigée');
    expect(find.text('Question 1'), findsNothing);
    expect(find.text('Question 2'), findsNothing);
    expect(find.text('Question corrigée'), findsOneWidget);
    expect(find.textContaining('Modification'), findsNothing);
    expect(field(), 'Brouillon');
    // Not during an answer.
    final button = tester.widget<IconButton>(
      find.ancestor(of: edit, matching: find.byType(IconButton)).first,
    );
    expect(button.onPressed, isNull);
    chat
      ..start()
      ..write('Nouvelle réponse.')
      ..end();
    await settleChat(tester);
    expect(findMarkdown('Nouvelle réponse.'), findsOneWidget);
    final messages = await app.chats.getMessages(id);
    expect(messages, hasLength(2));
    expect(messages.first.photos, hasLength(1));
    expect(app.chatFiles.saved, hasLength(1));
    await app.close(tester);
  });

  testWidgets('leaving during an answer, and coming back', (tester) async {
    final chat = ScriptedChat();
    final app = await _start(tester, chat);
    await _ask(tester, 'Pourquoi ?');
    chat
      ..start()
      ..write('Début');
    await pumpChat(tester);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(ConversationScreen), findsNothing);

    chat.write(' milieu');
    await pumpChat(tester);
    await tester.tap(find.text('Nouvelle conversation').first);
    await pumpChat(tester);
    expect(findMarkdown('Début milieu'), findsOneWidget);
    expect(find.text('Rédaction de la réponse…'), findsOneWidget);
    expect(_stop, findsOneWidget);

    chat
      ..write(' fin.')
      ..end();
    await settleChat(tester);
    expect(findMarkdown('Début milieu fin.'), findsOneWidget);
    expect(_stop, findsNothing);
    await app.close(tester);
  });

  testWidgets('stopped: not an error, the text stays, a new attempt', (
    tester,
  ) async {
    final chat = ScriptedChat();
    final app = await _start(tester, chat);
    await _ask(tester, 'Pourquoi ?');
    chat
      ..start()
      ..write('Début');
    await pumpChat(tester);
    await tester.tap(_stop);
    await settleChat(tester);
    expect(findMarkdown('Début'), findsOneWidget);
    expect(find.text('Réponse arrêtée'), findsOneWidget);
    expect(find.text(_paid), findsOneWidget);
    expect(find.byIcon(Icons.priority_high), findsNothing);
    // A stopped answer: its cost is a guess, for the conversation too.
    expect(find.textContaining('environ'), findsNWidgets(2));

    await tester.tap(_retry);
    await pumpChat(tester);
    expect(findMarkdown('Début'), findsNothing);
    expect(chat.calls, hasLength(2));
    chat
      ..start()
      ..write('Complet.')
      ..end();
    await settleChat(tester);
    expect(findMarkdown('Complet.'), findsOneWidget);
    expect(_retry, findsNothing);
    // The first attempt was paid too, and is still a guess.
    expect(find.textContaining('environ'), findsNWidgets(2));
    await app.close(tester);
  });

  testWidgets('cut: an error; only the last answer can be asked again', (
    tester,
  ) async {
    final chat = ScriptedChat();
    final app = await _start(tester, chat);
    await _ask(tester, 'Un ?');
    chat
      ..start()
      ..write(r'Soit $\frac{a')
      ..fail(const AiException(AiErrorKind.network));
    await settleChat(tester);
    expect(find.text('Réponse interrompue'), findsOneWidget);
    expect(find.text('Vérifiez la connexion Internet. $_paid'), findsOneWidget);
    expect(_retry, findsOneWidget);
    // Half a formula is never drawn.
    expect(findMarkdown(r'\frac'), findsNothing);

    await _ask(tester, 'Deux ?');
    expect(_retry, findsNothing);
    expect(find.text('Réponse interrompue'), findsOneWidget);
    chat
      ..start()
      ..end(ChatEndReason.refused);
    await settleChat(tester);
    expect(find.text('L’IA a refusé de traiter ce contenu.'), findsOneWidget);
    expect(_retry, findsOneWidget);
    await app.close(tester);
  });

  for (final (kind, text) in [
    (AiErrorKind.noCredit, 'Crédit épuisé'),
    (AiErrorKind.network, 'Pas de réponse.'),
    (AiErrorKind.overloaded, 'L’IA est surchargée.'),
    (AiErrorKind.tooLarge, 'Conversation trop longue'),
    (AiErrorKind.unexpected, 'Une erreur inattendue'),
  ]) {
    testWidgets('failed: ${kind.name}', (tester) async {
      final chat = ScriptedChat();
      final app = await _start(tester, chat);
      await _ask(tester, 'Un ?');
      chat.fail(AiException(kind));
      await settleChat(tester);
      expect(find.textContaining(text), findsOneWidget);
      expect(_retry, findsOneWidget);
      expect(find.text('Ouvrir les réglages'), findsNothing);
      // Nothing was used.
      expect(find.textContaining(r'$'), findsNothing);
      await app.close(tester);
    });
  }

  testWidgets('no key: a way to the settings', (tester) async {
    // The real service of the app, without network.
    final app = TestApp(ai: testAiRepository(saved: {'ai_provider': 'claude'}));
    await app.open(tester, Routes.newConversation);
    await _ask(tester, 'Un ?');
    await settleChat(tester);
    expect(find.textContaining('Aucune clé API.'), findsOneWidget);
    expect(find.text(_paid), findsNothing);
    await tester.tap(find.text('Ouvrir les réglages'));
    await tester.pumpAndSettle();
    expect(find.text('Clé API Claude'), findsOneWidget);
    await app.close(tester);
  });

  testWidgets('no key: the settings do not lose a draft without asking', (
    tester,
  ) async {
    final app = TestApp(ai: testAiRepository(saved: {'ai_provider': 'claude'}));
    await app.open(tester, Routes.chat);
    router.push(Routes.newConversation);
    await tester.pumpAndSettle();
    await _ask(tester, 'Un ?');
    await settleChat(tester);
    await tester.enterText(find.byType(TextField), 'Brouillon');
    await tester.pumpAndSettle();

    await tester.tap(find.text('Ouvrir les réglages'));
    await tester.pumpAndSettle();
    expect(find.text('Quitter sans envoyer\u00A0?'), findsOneWidget);
    await tester.tap(find.text('Rester'));
    await tester.pumpAndSettle();
    expect(find.byType(ConversationScreen), findsOneWidget);
    expect(find.text('Brouillon'), findsOneWidget);

    await tester.tap(find.text('Ouvrir les réglages'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Quitter'));
    await tester.pumpAndSettle();
    expect(find.byType(ConversationScreen), findsNothing);
    expect(find.text('Clé API Claude'), findsOneWidget);
    await app.close(tester);
  });

  testWidgets('a question that cannot be saved stays in the field', (
    tester,
  ) async {
    final chat = ScriptedChat();
    final app = await _start(tester, chat);
    await app.db.customStatement(
      'CREATE TRIGGER full BEFORE INSERT ON messages '
      "BEGIN SELECT RAISE(ABORT, 'full'); END",
    );
    await _ask(tester, 'Pourquoi ?');
    await tester.pumpAndSettle();
    expect(
      find.textContaining('La question n’a pas pu être enregistrée.'),
      findsOneWidget,
    );
    final field = find.byType(TextField);
    expect(tester.widget<TextField>(field).controller!.text, 'Pourquoi ?');
    expect(chat.calls, isEmpty);

    await app.db.customStatement('DROP TRIGGER full');
    await tester.tap(_send);
    await pumpChat(tester);
    expect(chat.calls, hasLength(1));
    expect(find.textContaining('pas pu être enregistrée'), findsNothing);
    chat
      ..start()
      ..write('Oui.')
      ..end();
    await settleChat(tester);
    await app.close(tester);
  });

  testWidgets('a double tap asks once, and does not stop the answer', (
    tester,
  ) async {
    final chat = ScriptedChat();
    final app = await _start(tester, chat);
    await tester.enterText(find.byType(TextField), 'Pourquoi ?');
    await tester.pump(const Duration(milliseconds: 400));
    final place = tester.getCenter(_send);
    await tester.tapAt(place);
    await tester.pump(const Duration(milliseconds: 50));
    await tester.pump(const Duration(milliseconds: 50));
    await tester.tapAt(place);
    await pumpChat(tester);
    expect(chat.calls, hasLength(1));
    expect(_stop, findsOneWidget);
    chat
      ..start()
      ..write('Oui.')
      ..end();
    await settleChat(tester);
    expect(find.text('Réponse arrêtée'), findsNothing);
    await app.close(tester);
  });

  testWidgets('the draft survives the keyboard and the rotation', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(700, 1100);
    addTearDown(tester.view.reset);
    final app = await _start(tester, ScriptedChat());
    await tester.enterText(find.byType(TextField), 'Mon brouillon');
    tester.view.viewInsets = const FakeViewPadding(bottom: 400);
    await tester.pumpAndSettle();
    // Above the keyboard.
    expect(tester.getRect(find.byType(TextField)).bottom, lessThan(701));
    tester.view.viewInsets = FakeViewPadding.zero;
    // Another layout: the header becomes a column.
    tester.view.physicalSize = const Size(1100, 700);
    await tester.pumpAndSettle();
    expect(find.text('Mon brouillon'), findsOneWidget);
    expect(_canSend(tester), isTrue);
    await app.close(tester);
  });

  testWidgets('a conversation deleted while it is open, or unknown', (
    tester,
  ) async {
    final app = TestApp();
    final id = await addConversation(app);
    await app.open(tester, Routes.chat);
    router.push(Routes.conversation(id));
    await tester.pumpAndSettle();
    await app.chats.deleteConversation(id);
    await tester.pumpAndSettle();
    expect(find.text('Cette conversation n’existe plus.'), findsOneWidget);
    await tester.tap(find.text('Retour aux conversations'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Posez une question'), findsOneWidget);
    router.go(Routes.conversation('unknown'));
    await tester.pumpAndSettle();
    expect(find.text('Cette conversation n’existe plus.'), findsOneWidget);
    await app.close(tester);
  });

  testWidgets('an answer cut by the closing of the app', (tester) async {
    final app = TestApp();
    final ids = await app.chats.addQuestion('Un ?');
    await app.chats.markInterruptedAnswers();
    await app.open(tester, Routes.conversation(ids.conversationId));
    expect(find.text('Réponse interrompue'), findsOneWidget);
    expect(_retry, findsOneWidget);
    await app.close(tester);
  });

  testWidgets('a long question is cut at 6 lines', (tester) async {
    final app = TestApp();
    final id = await addConversation(app, question: (_) => 'mot ' * 200);
    await app.open(tester, Routes.conversation(id));
    double height() => tester.getSize(find.textContaining('mot mot')).height;
    final cut = height();
    await tester.ensureVisible(find.text('Tout afficher'));
    await tester.tap(find.text('Tout afficher'));
    await tester.pumpAndSettle();
    expect(height(), greaterThan(cut * 1.5));
    await tester.ensureVisible(find.text('Réduire'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Réduire'));
    await tester.pumpAndSettle();
    expect(height(), cut);
    await app.close(tester);
  });

  for (final showsCosts in [true, false]) {
    testWidgets('costs ${showsCosts ? 'on' : 'off'}', (tester) async {
      final app = TestApp();
      final id = await addConversation(
        app,
        count: 2,
        usage: const [AiUsage(model: 'claude-sonnet-5-6', outputTokens: 4100)],
      );
      final other = await addConversation(
        app,
        usage: const [AiUsage(model: 'new', outputTokens: 4100)],
      );
      final testRouter = GoRouter(
        initialLocation: '/$id',
        routes: [
          GoRoute(
            path: '/:id',
            builder: (context, state) => ConversationScreen(
              key: ValueKey(state.pathParameters['id']),
              conversationId: state.pathParameters['id'],
              showsCosts: showsCosts,
            ),
          ),
        ],
      );
      addTearDown(testRouter.dispose);
      await app.open(tester, Routes.chat, routerConfig: testRouter);
      final count = showsCosts ? 1 : 0;
      expect(find.text('0,041\u00A0\$'), findsNWidgets(count * 2));
      expect(find.text('0,082\u00A0\$'), findsNWidgets(count));
      expect(
        find.bySemanticsLabel('Coût de la conversation : 0,082\u00A0\$'),
        findsNWidgets(count),
      );
      testRouter.go('/$other');
      await tester.pumpAndSettle();
      expect(find.text('coût inconnu'), findsNWidgets(count * 2));
      await app.close(tester);
    });
  }

  testWidgets('an answer whose end was not saved can be asked again', (
    tester,
  ) async {
    final app = TestApp(chat: ScriptedChat());
    final ids = await app.chats.addQuestion('Un ?');
    expect(
      (await app.chats.getMessages(ids.conversationId)).last.state,
      AnswerState.inProgress,
    );
    await app.open(tester, Routes.conversation(ids.conversationId));
    expect(find.text('Réponse interrompue'), findsOneWidget);
    await tester.tap(_retry);
    await pumpChat(tester);
    expect(_stop, findsOneWidget);
    await tester.tap(_stop);
    await settleChat(tester);
    await app.close(tester);
  });

  testWidgets('a cut answer that the launch could not end (phone full)', (
    tester,
  ) async {
    final chat = ScriptedChat();
    final app = TestApp(chat: chat);
    final ids = await app.chats.addQuestion('Un ?');
    await app.db.customStatement(
      'CREATE TRIGGER full BEFORE UPDATE ON messages '
      "BEGIN SELECT RAISE(ABORT, 'disk full'); END",
    );
    await cleanUpAtLaunch(generations: app.generations, chats: app.chats);
    // pumpAndSettle inside: it would fail if something turned forever.
    await app.open(tester, Routes.conversation(ids.conversationId));
    expect(find.text('Réponse interrompue'), findsOneWidget);

    // Still full: the user knows why, and nothing is sent.
    await tester.tap(_retry);
    await settleChat(tester);
    expect(find.textContaining('Impossible de réessayer.'), findsOneWidget);
    expect(find.text('Réponse interrompue'), findsOneWidget);
    expect(chat.calls, isEmpty);

    await app.db.customStatement('DROP TRIGGER full');
    await tester.tap(_retry);
    await pumpChat(tester);
    chat
      ..start()
      ..write('Voilà.')
      ..end();
    await settleChat(tester);
    expect(findMarkdown('Voilà.'), findsOneWidget);
    expect(find.text('Réponse interrompue'), findsNothing);
    expect(_retry, findsNothing);
    await app.close(tester);
  });

  testWidgets('"Réessayer" gives up the correction; the photo choices close '
      'when writing', (tester) async {
    final chat = ScriptedChat();
    final app = TestApp(chat: chat);
    final id = await addConversation(app);
    final last = await app.chats.addQuestion('Question 2', conversationId: id);
    await app.chats.endAnswer(last.answerId, AnswerState.stopped);
    await app.open(tester, Routes.conversation(id));
    String field() =>
        tester.widget<TextField>(find.byType(TextField)).controller!.text;

    await tester.enterText(find.byType(TextField), 'Brouillon');
    await tester.tap(find.byTooltip('Ajouter une photo'));
    await tester.pumpAndSettle();
    expect(find.text('Galerie'), findsOneWidget);
    await tester.tap(find.byType(TextField));
    await tester.pumpAndSettle();
    expect(find.text('Galerie'), findsNothing);

    await tester.tap(find.byTooltip('Ajouter une photo'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Modifier la question').last);
    await tester.pumpAndSettle();
    expect(find.text('Galerie'), findsNothing);
    expect(find.byTooltip('Annuler la modification'), findsOneWidget);

    await tester.ensureVisible(find.text('Réessayer'));
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('Réessayer'));
    await pumpChat(tester);
    expect(find.byTooltip('Arrêter'), findsOneWidget);
    expect(find.byTooltip('Annuler la modification'), findsNothing);
    expect(field(), 'Brouillon');
    chat
      ..start()
      ..write('Voilà.')
      ..end();
    await settleChat(tester);
    await app.close(tester);
  });
}
