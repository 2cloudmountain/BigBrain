import 'package:big_brain/domain/models/card_type.dart';
import 'package:big_brain/routing/router.dart';
import 'package:big_brain/ui/card_editor/card_editor_screen.dart';
import 'package:big_brain/ui/core/flash_card.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/test_app.dart';

void main() {
  // Order of the fields in the form.
  final question = find.byType(TextField).at(0);
  final answer = find.byType(TextField).at(1);

  Future<void> openEditor(WidgetTester tester) async {
    await tester.tap(find.byTooltip('Options'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Modifier'));
    await tester.pumpAndSettle();
    expect(find.byType(CardEditorScreen), findsOneWidget);
  }

  Future<void> tapText(WidgetTester tester, String text) async {
    // skipOffstage: in a low window, it may be out of the scrolling screen.
    await tester.ensureVisible(find.text(text, skipOffstage: false));
    await tester.pumpAndSettle();
    await tester.tap(find.text(text));
    await tester.pumpAndSettle();
  }

  testWidgets('Browse: edits a card, with a preview', (tester) async {
    final app = TestApp();
    final subject = await app.subjects.addSubject('A');
    await app.addCourse(subject, 'C', count: 2);
    await app.open(tester, Routes.browseSubject(subject));
    // On the answer side of the second card: it must stay there.
    await tester.drag(find.byType(PageView), const Offset(-600, 0));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(FlashCard));
    await tester.pumpAndSettle();

    await openEditor(tester);
    await tester.enterText(answer, 'Réponse **neuve**');
    await tapText(tester, 'Compréhension');
    await tapText(tester, 'Lecture incertaine');
    await tapText(tester, 'Aperçu');
    expect(find.text('COMPRÉHENSION'), findsOneWidget);
    expect(find.text('Lecture incertaine'), findsOneWidget);
    expect(findMarkdown('Question 2'), findsOneWidget);
    expect(findMarkdown('Réponse neuve'), findsOneWidget);
    await tapText(tester, 'Enregistrer');

    expect(find.byType(CardEditorScreen), findsNothing);
    expect(find.text('Fiche modifiée'), findsOneWidget);
    expect(find.text('2 / 2'), findsOneWidget);
    expect(findMarkdown('Réponse neuve'), findsOneWidget);
    await app.close(tester);
  });

  testWidgets('a card becomes a method card, reviewed with its badge', (
    tester,
  ) async {
    final app = TestApp();
    await app.addCourse(await app.subjects.addSubject('A'), 'C', count: 1);
    await app.open(tester, Routes.review);
    expect(find.text('PAR CŒUR'), findsOneWidget);
    await openEditor(tester);
    await tapText(tester, 'Méthode');
    await tapText(tester, 'Aperçu');
    expect(find.text('MÉTHODE'), findsOneWidget);
    await tapText(tester, 'Enregistrer');

    expect(find.byType(CardEditorScreen), findsNothing);
    expect(find.text('MÉTHODE'), findsOneWidget);
    expect(
      (await app.db.select(app.db.cards).get()).single.type,
      CardType.method,
    );
    await app.close(tester);
  });

  testWidgets('Review: the card on screen changes, and undo still works', (
    tester,
  ) async {
    final app = TestApp();
    await app.addCourse(await app.subjects.addSubject('A'), 'C', count: 2);
    await app.open(tester, Routes.review);
    await tester.tap(find.text('Afficher la réponse'));
    await tester.pumpAndSettle();

    await openEditor(tester);
    await tester.enterText(answer, 'Réponse neuve');
    await tapText(tester, 'Enregistrer');

    expect(findMarkdown('Réponse neuve'), findsOneWidget);
    expect(find.text('2 restantes'), findsOneWidget);
    await tester.tap(find.text('Facile'));
    await tester.pumpAndSettle();
    expect(findMarkdown('Question 2'), findsOneWidget);
    await tester.tap(find.byTooltip('Annuler la dernière note'));
    await tester.pumpAndSettle();
    expect(findMarkdown('Réponse neuve'), findsOneWidget);
    expect(await app.db.select(app.db.reviews).get(), isEmpty);
    await app.close(tester);
  });

  testWidgets('leaving with changes asks first', (tester) async {
    final app = TestApp();
    final subject = await app.subjects.addSubject('A');
    await app.addCourse(subject, 'C', count: 1);
    await app.open(tester, Routes.browseSubject(subject));

    // Without changes: closes at once.
    await openEditor(tester);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(CardEditorScreen), findsNothing);

    await openEditor(tester);
    await tester.enterText(question, 'Autre');
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rester'));
    await tester.pumpAndSettle();
    expect(find.text('Autre'), findsOneWidget);

    await tester.tap(find.byTooltip('Retour'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Quitter'));
    await tester.pumpAndSettle();
    expect(find.byType(CardEditorScreen), findsNothing);
    expect(findMarkdown('Question 1'), findsOneWidget);
    expect(find.text('Fiche modifiée'), findsNothing);
    await app.close(tester);
  });

  testWidgets('an empty question brings back to the form', (tester) async {
    final app = TestApp();
    final subject = await app.subjects.addSubject('A');
    await app.addCourse(subject, 'C', count: 1);
    await app.open(tester, Routes.browseSubject(subject));
    await openEditor(tester);
    await tester.enterText(question, ' ');
    await tapText(tester, 'Aperçu');
    expect(find.text('La question est vide.'), findsOneWidget);

    await tapText(tester, 'Enregistrer');

    expect(find.text('La question ne peut pas être vide.'), findsOneWidget);
    expect(tester.widget<TextField>(question).focusNode!.hasFocus, isTrue);
    await app.close(tester);
  });

  testWidgets('a save that fails shows a message and keeps the text', (
    tester,
  ) async {
    final app = TestApp();
    final subject = await app.subjects.addSubject('A');
    await app.addCourse(subject, 'C', count: 1);
    await app.open(tester, Routes.browseSubject(subject));
    await openEditor(tester);
    await tester.enterText(question, 'Autre');
    await app.db.delete(app.db.cards).go();
    await tapText(tester, 'Enregistrer');

    expect(find.text('Impossible d’enregistrer la fiche.'), findsOneWidget);
    expect(find.text('Autre'), findsOneWidget);
    await app.close(tester);
  });

  testWidgets('unknown card: full screen message', (tester) async {
    final app = TestApp();
    await app.open(tester, Routes.editCard(99));
    expect(find.text('Impossible de lire cette fiche.'), findsOneWidget);
    await app.close(tester);
  });

  // An overflow fails the test by itself.
  for (final (name, size, textScale, keyboard) in [
    ('phone with keyboard', const Size(360, 780), 1.0, 300.0),
    ('landscape with keyboard', const Size(740, 360), 1.0, 180.0),
    ('small phone, large text', const Size(320, 568), 2.0, 0.0),
    ('landscape, large text', const Size(740, 360), 2.0, 0.0),
    ('wide', const Size(1200, 800), 1.0, 0.0),
  ]) {
    testWidgets('can be edited and saved: $name', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      tester.view.viewInsets = FakeViewPadding(bottom: keyboard);
      tester.platformDispatcher.textScaleFactorTestValue = textScale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final app = TestApp();
      final subject = await app.subjects.addSubject('A');
      await app.addCourse(subject, 'C', count: 1);
      await app.open(tester, Routes.browseSubject(subject));
      final cardId = (await app.db.select(app.db.cards).get()).single.id;
      router.push(Routes.editCard(cardId, subjectId: subject));
      await tester.pumpAndSettle();

      final field = find.byType(TextField, skipOffstage: false).at(1);
      await tester.ensureVisible(field);
      await tester.pumpAndSettle();
      await tester.enterText(field, 'Neuf');
      // The form scrolls to the cursor: let it finish.
      await tester.pumpAndSettle();
      await tapText(tester, 'Méthode');
      await tapText(tester, 'Aperçu');
      expect(find.text('MÉTHODE'), findsOneWidget);
      expect(findMarkdown('Neuf'), findsOneWidget);
      // In a low window, the button is at the end of the scrolling content.
      await tapText(tester, 'Enregistrer');

      expect(find.byType(CardEditorScreen), findsNothing);
      expect((await app.db.select(app.db.cards).get()).single.back, 'Neuf');
      await app.close(tester);
    });
  }
}
