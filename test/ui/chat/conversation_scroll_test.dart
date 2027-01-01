import 'package:big_brain/domain/models/ai_exception.dart';
import 'package:big_brain/domain/models/chat_message.dart';
import 'package:big_brain/domain/use_cases/chat_engine.dart';
import 'package:big_brain/routing/router.dart';
import 'package:big_brain/ui/chat/conversation_entries.dart';
import 'package:big_brain/ui/core/design/collapsed_bar.dart';
import 'package:big_brain/ui/core/design/colored_header.dart';
import 'package:big_brain/ui/core/markdown/math_markdown.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/scripted_chat.dart';
import '../../helpers/test_app.dart';

/// Six blocks, with formulas.
String _answer(int number) =>
    'Réponse $number, avec \$x_{$number} \\le \\frac{1}{2}\$.\n\n'
    '> [!info] Définition $number\n> Pour tout \$n\$.\n\n'
    '- un\n- deux\n\n'
    '\$\$\n\\sum_{k=$number}^{n} k = \\frac{n(n+1)}{2}\n\$\$\n\n'
    'Texte.\n\nFin $number.';

ScrollPosition _position(WidgetTester tester) => tester
    .state<ScrollableState>(
      find
          .descendant(
            of: find.byType(CustomScrollView),
            matching: find.byWidgetPredicate(
              (w) => w is Scrollable && w.axisDirection == AxisDirection.down,
            ),
          )
          .first,
    )
    .position;

double _toEnd(WidgetTester tester) =>
    _position(tester).maxScrollExtent - _position(tester).pixels;

/// The Markdown texts built during [action].
Future<List<String>> _builtDuring(Future<void> Function() action) async {
  final built = <String>[];
  debugOnRebuildDirtyWidget = (element, _) {
    final widget = element.widget;
    if (widget is MathMarkdown) built.add(widget.data);
    if (widget is ColoredHeader) built.add('header');
  };
  try {
    await action();
  } finally {
    debugOnRebuildDirtyWidget = null;
  }
  return built;
}

void main() {
  void usePhone(WidgetTester tester) {
    tester.view.physicalSize = const Size(400, 850);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
  }

  testWidgets('100 messages: opens at the end, draws little, scrolls to the '
      'top', (tester) async {
    usePhone(tester);
    final app = TestApp();
    final id = await addConversation(app, count: 50, answer: _answer);
    final opening = Stopwatch();
    final built = await _builtDuring(() async {
      opening.start();
      await app.open(tester, Routes.conversation(id));
      opening.stop();
    });
    expect(findMarkdown('Fin 50.').hitTestable(), findsOneWidget);
    expect(_toEnd(tester), lessThan(1));
    // 300 blocks in the conversation, more with the titles of the callouts.
    expect(built.length, lessThan(90));
    expect(find.byType(CollapsedBar), findsOneWidget);

    final frames = <int>[];
    final position = _position(tester);
    var total = 0.0;
    while (position.pixels > position.minScrollExtent && frames.length < 2000) {
      final before = position.pixels;
      final watch = Stopwatch()..start();
      position.jumpTo(
        (before - 60).clamp(position.minScrollExtent, double.infinity),
      );
      await tester.pump(const Duration(milliseconds: 16));
      frames.add(watch.elapsedMicroseconds);
      total += before - position.pixels;
    }
    frames.sort();
    // For the report: they depend on the computer, so they are not checked.
    // ignore: avoid_print
    print(
      'opening ${opening.elapsedMilliseconds} ms, ${built.length} texts built; '
      '${frames.length} frames over ${total.round()} px, median '
      '${frames[frames.length ~/ 2]} us, 99 % '
      '${frames[frames.length * 99 ~/ 100]} us, max ${frames.last} us',
    );
    await tester.pumpAndSettle();
    expect(find.text('Question 1').hitTestable(), findsOneWidget);
    expect(find.byType(ColoredHeader), findsOneWidget);
    expect(find.byType(CollapsedBar), findsNothing);
    await app.close(tester);
  });

  testWidgets('while the text arrives, only its last block is drawn again', (
    tester,
  ) async {
    usePhone(tester);
    final chat = ScriptedChat();
    final app = TestApp(chat: chat);
    final id = await addConversation(app, count: 50, answer: _answer);
    await app.open(tester, Routes.conversation(id));
    await tester.enterText(find.byType(TextField), 'Encore ?');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byTooltip('Envoyer'));
    await pumpChat(tester);
    chat
      ..start()
      ..write('Premier bloc.\n\nDeuxième');
    await pumpChat(tester);
    expect(findMarkdown('Deuxième').hitTestable(), findsOneWidget);

    final built = await _builtDuring(() async {
      for (var i = 1; i <= 10; i++) {
        chat.write(' mot$i');
        await pumpChat(tester);
      }
    });
    expect(built, isNotEmpty);
    expect(built, everyElement(startsWith('Deuxième mot1')));
    // ignore: avoid_print
    print('10 pieces of text: ${built.length} texts built');

    // The end of the answer draws nothing again. The bar at the bottom gets
    // lower: an older text may come near the screen, for the first time.
    final known = {
      for (final text in tester.widgetList<MathMarkdown>(
        find.byType(MathMarkdown, skipOffstage: false),
      ))
        text.data,
    };
    final atEnd = await _builtDuring(() async {
      chat.end();
      await settleChat(tester);
    });
    expect(atEnd.where(known.contains), isEmpty);
    expect(_toEnd(tester), lessThan(1));
    await app.close(tester);
  });

  test('a finished answer is cut into blocks once', () {
    final builder = ConversationEntriesBuilder(costText: null);
    ChatMessage message(int i, ChatRole role, String text, AnswerState state) =>
        ChatMessage(
          id: '$i',
          conversationId: 'c',
          role: role,
          text: text,
          createdAt: DateTime.utc(2027),
          state: state,
        );
    ConversationEntries build(String last, AnswerState state) => builder.build(
      [
        for (var i = 0; i < 99; i++)
          message(
            i,
            i.isEven ? ChatRole.user : ChatRole.assistant,
            i.isEven ? 'Question' : _answer(i),
            AnswerState.complete,
          ),
        message(99, ChatRole.assistant, last, state),
      ],
      status: state == AnswerState.inProgress ? const ChatWriting() : null,
      resolve: (document) => throw StateError('no document'),
      libraryVersion: 0,
    );
    final watch = Stopwatch()..start();
    final first = build('Un', AnswerState.inProgress);
    // ignore: avoid_print
    print('49 answers cut in ${watch.elapsedMilliseconds} ms');
    expect(builder.splitCount, 50);
    final next = build('Un.\n\nDeux', AnswerState.inProgress);
    expect(builder.splitCount, 51);
    expect(next.older.length, first.older.length);
    for (final (index, entry) in first.older.indexed) {
      expect(identical(entry, next.older[index]), isTrue);
    }
  });

  testWidgets('a button goes back to the end', (tester) async {
    usePhone(tester);
    final app = TestApp();
    final id = await addConversation(app, count: 50, answer: _answer);
    await app.open(tester, Routes.conversation(id));
    final button = find.byTooltip('Aller à la fin');
    expect(button, findsNothing);
    final position = _position(tester);
    position.jumpTo(position.pixels - 100);
    await tester.pumpAndSettle();
    expect(button, findsNothing, reason: 'still near');
    position.jumpTo(position.minScrollExtent);
    await tester.pumpAndSettle();
    expect(button.hitTestable(), findsOneWidget);
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(_toEnd(tester), lessThan(1));
    expect(findMarkdown('Fin 50.').hitTestable(), findsOneWidget);
    expect(button, findsNothing);
    await app.close(tester);
  });

  testWidgets('follows the text, but never against the user', (tester) async {
    usePhone(tester);
    final chat = ScriptedChat();
    final app = TestApp(chat: chat);
    final id = await addConversation(app, count: 3, answer: _answer);
    await app.open(tester, Routes.conversation(id));
    await tester.enterText(find.byType(TextField), 'Encore ?');
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byTooltip('Envoyer'));
    await pumpChat(tester);
    chat.start();
    var number = 0;
    Future<void> write() async {
      number++;
      chat.write('Ligne $number.\n\n');
      await pumpChat(tester);
    }

    for (var i = 0; i < 30; i++) {
      await write();
      expect(_toEnd(tester), lessThan(1), reason: 'line $number');
    }

    // A finger on the screen, even without moving: the list waits.
    final finger = await tester.startGesture(const Offset(200, 400));
    await finger.moveBy(const Offset(0, 20));
    await finger.moveBy(const Offset(0, 10));
    final held = _position(tester).pixels;
    await write();
    expect(_position(tester).pixels, held);
    await finger.moveBy(const Offset(0, 100));
    await finger.up();
    await pumpChat(tester);
    final read = _position(tester).pixels;
    for (var i = 0; i < 10; i++) {
      await write();
    }
    expect(_position(tester).pixels, read);

    // Back to the end: it follows again.
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -3000));
    await pumpChat(tester);
    await write();
    expect(_toEnd(tester), lessThan(1));

    // Reading higher when the answer ends: the text does not move.
    await tester.drag(find.byType(CustomScrollView), const Offset(0, 300));
    await pumpChat(tester);
    final last = findMarkdown('Ligne ${number - 20}.').first;
    await tester.ensureVisible(last);
    await pumpChat(tester);
    final y = tester.getTopLeft(last).dy;
    chat.fail(const AiException(AiErrorKind.network));
    await settleChat(tester);
    expect(tester.getTopLeft(last).dy, closeTo(y, 1));
    await app.close(tester);
  });

  testWidgets('a new attempt at a very long answer', (tester) async {
    usePhone(tester);
    final chat = ScriptedChat();
    final app = TestApp(chat: chat);
    final ids = await app.chats.addQuestion('Question');
    app.chats.appendText(
      ids.answerId,
      [for (var i = 1; i <= 80; i++) 'Ligne $i.'].join('\n\n'),
    );
    await app.chats.endAnswer(ids.answerId, AnswerState.stopped);
    await app.open(tester, Routes.conversation(ids.conversationId));
    await tester.tap(find.text('Réessayer'));
    await pumpChat(tester);
    expect(find.text('Question').hitTestable(), findsOneWidget);
    expect(find.text('Réflexion…').hitTestable(), findsOneWidget);
    chat
      ..start()
      ..write('Court.')
      ..end();
    await settleChat(tester);
    expect(findMarkdown('Court.').hitTestable(), findsOneWidget);
    await app.close(tester);
  });

  testWidgets('the keyboard keeps the end visible', (tester) async {
    usePhone(tester);
    final app = TestApp();
    final id = await addConversation(app, count: 5, answer: _answer);
    await app.open(tester, Routes.conversation(id));
    tester.view.viewInsets = const FakeViewPadding(bottom: 300);
    await tester.pumpAndSettle();
    expect(findMarkdown('Fin 5.').hitTestable(), findsOneWidget);
    await app.close(tester);
  });

  testWidgets('moved while it is placed at its end: never left hidden', (
    tester,
  ) async {
    usePhone(tester);
    final app = TestApp();
    final id = await addConversation(app, count: 20, answer: _answer);
    await app.open(tester, Routes.chat);
    router.go(Routes.conversation(id));
    bool isHidden() => tester
        .widgetList<Visibility>(
          find.ancestor(
            of: find.byType(CustomScrollView, skipOffstage: false).last,
            matching: find.byType(Visibility, skipOffstage: false),
          ),
        )
        .any((v) => !v.visible);
    // The list is there, but not at its end yet.
    final text = find.byType(MathMarkdown, skipOffstage: false);
    for (var i = 0; i < 50 && text.evaluate().isEmpty; i++) {
      await tester.pump();
    }
    expect(isHidden(), isTrue);
    await tester.dragFrom(const Offset(200, 400), const Offset(0, 60));
    await tester.pumpAndSettle();
    expect(isHidden(), isFalse);
    await app.close(tester);
  });
}
