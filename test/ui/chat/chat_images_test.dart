import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:big_brain/domain/models/ai_choice.dart';
import 'package:big_brain/domain/models/ai_request.dart';
import 'package:big_brain/domain/models/ai_usage.dart';
import 'package:big_brain/domain/models/card_draft.dart';
import 'package:big_brain/domain/models/card_type.dart';
import 'package:big_brain/domain/models/chat_exchange.dart';
import 'package:big_brain/domain/models/chat_message.dart';
import 'package:big_brain/routing/router.dart';
import 'package:flutter/rendering.dart' show OffsetLayer;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart' show XFile;
import 'package:material_ui/material_ui.dart';

import '../../helpers/scripted_chat.dart';
import '../../helpers/test_ai.dart';
import '../../helpers/test_app.dart';

/// Draws the photos, the card, the summary and the trial of the chat in
/// build/chat_images/, to look at them. Compares nothing: the other tests do.
void main() {
  for (final (name, size, scale, brightness) in [
    ('light', const Size(392, 846), 1.0, Brightness.light),
    ('dark', const Size(392, 846), 1.0, Brightness.dark),
    ('small', const Size(320, 568), 2.0, Brightness.light),
    ('landscape', const Size(740, 360), 1.0, Brightness.dark),
  ]) {
    testWidgets('images: $name', (tester) async {
      await _loadFonts(tester);
      tester.view
        ..physicalSize = size * 2
        ..devicePixelRatio = 2;
      final platform = tester.platformDispatcher
        ..textScaleFactorTestValue = scale
        ..platformBrightnessTestValue = brightness;
      addTearDown(tester.view.reset);
      addTearDown(platform.clearAllTestValues);

      var number = 0;
      Future<void> draw(String state) async {
        await _loadImages(tester);
        number++;
        await _save(tester, '$name-$number-$state.png');
      }

      Future<void> send(String text) async {
        await tester.enterText(find.byType(TextField), text);
        await tester.pump(const Duration(milliseconds: 400));
        await tester.tap(find.byTooltip('Envoyer'));
        await pumpChat(tester);
      }

      final chat = ScriptedChat()..title = 'Limite d’une suite récurrente';
      final app = TestApp(chat: chat);
      final photos = [
        for (var i = 1; i <= 4; i++) (await tester.runAsync(() => _page(i)))!,
      ];
      await app.open(tester, Routes.chat);
      await _save(tester, '$name-tab-empty.png');
      for (final title in ['Suites monotones', 'Noyau et image']) {
        final id = await addConversation(app);
        await app.chats.renameConversation(id, title);
      }
      await tester.pumpAndSettle();
      await _save(tester, '$name-tab.png');
      router.push(Routes.newConversation);
      await tester.pumpAndSettle();
      await draw('intro');
      await tester.tap(find.byTooltip('Ajouter une photo'));
      await tester.pumpAndSettle();
      await draw('choice');
      app.picker.photos = [XFile.fromData(photos.first)];
      await tester.tap(find.text('Photo'));
      await tester.pumpAndSettle();
      await draw('one-photo');
      app.picker.photos = [for (final p in photos.skip(1)) XFile.fromData(p)];
      await tester.tap(find.byTooltip('Ajouter une photo'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Galerie'));
      await tester.pumpAndSettle();
      await draw('photos');
      for (var i = 0; i < 3; i++) {
        await tester.tap(find.byTooltip(RegExp('Supprimer la photo')).first);
        await tester.pumpAndSettle();
      }
      await send('Je bloque à la question 2. Comment commencer ?');
      await tester.pump(const Duration(milliseconds: 400));
      await _save(tester, '$name-answering.png');
      chat
        ..start()
        ..write(
          r'On montre d’abord que $u_n \ge 0$, par récurrence. '
          r'Alors, si $u_n \le 2$, la suite est majorée : elle converge vers '
          r'$\ell$, avec $\ell = \sqrt{2 + \ell}$.',
        )
        ..end();
      await settleChat(tester);
      _toStart(tester);
      await tester.pumpAndSettle();
      await draw('answer-to-photo');
      await tester.scrollUntilVisible(
        find.byTooltip('Modifier la question'),
        100,
        scrollable: find.byType(Scrollable).first,
      );
      await Scrollable.ensureVisible(
        tester.element(find.byTooltip('Modifier la question')),
        alignment: 0.5,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Modifier la question').first);
      await tester.pumpAndSettle();
      await _loadImages(tester);
      await _save(tester, '$name-editing.png');
      await tester.tap(find.byTooltip('Annuler la modification'));
      await tester.pumpAndSettle();
      _toStart(tester);
      await tester.pumpAndSettle();
      final photo = find.byType(Image).first;
      await Scrollable.ensureVisible(tester.element(photo), alignment: 0.5);
      await tester.pumpAndSettle();
      await tester.tap(photo);
      await tester.pumpAndSettle();
      await draw('photo-in-full');
      router.pop();
      await tester.pumpAndSettle();
      router.pop();
      await tester.pumpAndSettle();

      final long = await addConversation(app, count: 12);
      router.push(Routes.conversation(long));
      await tester.pumpAndSettle();
      _toStart(tester);
      await tester.pumpAndSettle();
      await _save(tester, '$name-return.png');
      router.pop();
      await tester.pumpAndSettle();
      await app.chats.deleteConversation(long);

      // Several photos, and some that are lost.
      for (final count in [2, 4]) {
        final ids = await app.chats.addQuestion(
          'Corrigez cette copie.',
          photos: [
            for (final photo in photos.take(count))
              AiFile(AiFileType.png, photo),
          ],
        );
        app.chats.appendText(ids.answerId, 'Voici la correction.');
        await app.chats.endAnswer(ids.answerId, AnswerState.complete);
        router.push(Routes.conversation(ids.conversationId));
        await tester.pumpAndSettle();
        _toStart(tester);
        await tester.pumpAndSettle();
        await draw('question-with-$count-photos');
        router.pop();
        await tester.pumpAndSettle();
      }

      // The card of a review.
      final subject = await app.subjects.addSubject('Analyse 1');
      final course = await app.courses.addCourse(
        subjectId: subject,
        title: 'Suites réelles',
        content: '# Suites réelles',
      );
      await app.cards.addCards(course, [
        const CardDraft(
          type: CardType.memorize,
          context: 'Suites réelles – convergence',
          front: r'Énoncez le théorème de la limite monotone pour $(u_n)$.',
          back: r'Toute suite croissante et majorée converge vers $\sup u_n$.',
        ),
      ]);
      router.push(Routes.review);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Afficher la réponse'));
      await tester.pumpAndSettle();
      await draw('review');
      await tester.tap(find.byTooltip('Poser une question'));
      await tester.pumpAndSettle();
      await draw('joined-card');
      await send('Pourquoi faut-il qu’elle soit majorée ?');
      chat
        ..start()
        ..write('Sinon, elle tend vers l’infini.')
        ..end();
      await settleChat(tester);
      _toStart(tester);
      await tester.pumpAndSettle();
      await draw('question-with-card');
      router.go(Routes.chat);
      await tester.pumpAndSettle();

      // The summary.
      final id = await addConversation(
        app,
        count: 4,
        question: (i) => 'Question $i sur les suites ?',
        answer: (i) => 'La réponse $i, en quelques mots.',
        usage: const [AiUsage(model: 'claude-sonnet-5-6', inputTokens: 60000)],
      );
      for (final message in await app.chats.getMessages(id)) {
        await app.chats.saveCall(
          message.id,
          history: [chat.encode(ChatTurn(message.role, message.text))],
        );
      }
      router.push(Routes.conversation(id));
      await tester.pumpAndSettle();
      await send('Et ensuite ?');
      await draw('summarizing');
      chat
        ..write('Résumé')
        ..end();
      await pumpChat(tester);
      chat
        ..start()
        ..write('Voilà.')
        ..end();
      await settleChat(tester);
      await tester.scrollUntilVisible(
        find.textContaining('sont résumés'),
        -40,
        scrollable: _list,
      );
      await tester.pumpAndSettle();
      await draw('summary-mark');
      await app.close(tester);

      final trial = TestApp(ai: testAiRepository(choice: AiChoice.trial));
      await trial.open(tester, Routes.newConversation);
      await draw('trial');
      await trial.close(tester);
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

Future<void> _loadImages(WidgetTester tester) async {
  for (var i = 0; i < 6; i++) {
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 15)),
    );
    await tester.pump(const Duration(milliseconds: 20));
  }
}

/// All the fonts of the app: texts, icons and formulas.
Future<void> _loadFonts(WidgetTester tester) => tester.runAsync(() async {
  final manifest =
      jsonDecode(await rootBundle.loadString('FontManifest.json')) as List;
  for (final family in manifest.cast<Map<String, Object?>>()) {
    final loader = FontLoader(family['family'] as String);
    for (final font in family['fonts'] as List) {
      loader.addFont(rootBundle.load((font as Map)['asset'] as String));
    }
    await loader.load();
  }
});

Future<void> _save(WidgetTester tester, String name) async {
  final view = tester.binding.renderViews.single;
  // ignore: invalid_use_of_protected_member
  final layer = view.layer! as OffsetLayer;
  await tester.runAsync(() async {
    // The layer is already in physical pixels.
    final image = await layer.toImage(Offset.zero & tester.view.physicalSize);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    final file = File('build/chat_images/$name');
    file.parent.createSync(recursive: true);
    file.writeAsBytesSync(Uint8List.sublistView(bytes!));
  });
}

/// The photo of a sheet of exercises.
Future<Uint8List> _page(int number) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder)..drawColor(const Color(0xFFF2EFE8), .src);
  void write(String text, double y, double size) {
    TextPainter(
        text: TextSpan(
          text: text,
          style: TextStyle(
            fontFamily: 'Outfit',
            fontSize: size,
            color: const Color(0xFF26262B),
          ),
        ),
        textDirection: TextDirection.ltr,
      )
      ..layout(maxWidth: 780)
      ..paint(canvas, Offset(60, y));
  }

  write('Exercice $number', 60, 48);
  for (var line = 1; line <= 16; line++) {
    write(
      '$line. Montrer que la suite est croissante et majorée.',
      100.0 + line * 60,
      30,
    );
  }
  final image = await recorder.endRecording().toImage(900, 1200);
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  return Uint8List.sublistView(bytes!);
}
