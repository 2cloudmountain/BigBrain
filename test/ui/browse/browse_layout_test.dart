import 'package:big_brain/routing/router.dart';
import 'package:big_brain/ui/core/design/colored_header.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/lapses.dart';
import '../../helpers/test_app.dart';

void main() {
  testWidgets('a card that is always forgotten is marked', (tester) async {
    final app = TestApp();
    final subject = await app.subjects.addSubject('A');
    await app.addCourse(subject, 'C', count: 1);
    final card = (await app.db.select(app.db.cards).get()).single;
    await addReviews(app.db, card.id, 7);
    await app.open(tester, Routes.browseSubject(subject));
    expect(find.text('Souvent oubliée'), findsNothing);

    await addReviews(app.db, card.id, 1);
    await tester.pumpAndSettle();
    expect(find.text('Souvent oubliée'), findsOneWidget);
    await app.close(tester);
  });

  testWidgets('turning the phone keeps the card and its side', (tester) async {
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final app = TestApp();
    final subject = await app.subjects.addSubject('A');
    await app.addCourse(subject, 'C', count: 3);
    await app.open(tester, Routes.browseSubject(subject));
    await tester.fling(find.byType(PageView), const Offset(-300, 0), 1000);
    await tester.pumpAndSettle();
    await tester.tap(findMarkdown('Question 2'));
    await tester.pumpAndSettle();
    expect(findMarkdown('Réponse 2'), findsOneWidget);

    // Sideways, wide window, then back.
    for (final size in const [
      Size(852, 393),
      Size(1280, 800),
      Size(393, 852),
    ]) {
      tester.view.physicalSize = size;
      await tester.pumpAndSettle();
      expect(findMarkdown('Réponse 2'), findsOneWidget);
      expect(find.text('2 / 3'), findsOneWidget);
    }
    await app.close(tester);
  });

  testWidgets('in a low window, the header scrolls away for the text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(740, 360);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final app = TestApp();
    final subject = await app.subjects.addSubject('A');
    await app.addCourse(subject, 'C', count: 1);
    await app.open(tester, Routes.browseSubject(subject));
    expect(find.byType(ColoredHeader).hitTestable(), findsOneWidget);

    await tester.drag(find.text('PAR CŒUR'), const Offset(0, -250));
    await tester.pumpAndSettle();

    expect(find.byType(ColoredHeader).hitTestable(), findsNothing);
    expect(findMarkdown('Question 1').hitTestable(), findsOneWidget);
    await app.close(tester);
  });

  testWidgets('a long word of the title is made smaller, not cut', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final app = TestApp();
    const name = 'Suites';
    final subject = await app.subjects.addSubject(name);
    await app.addCourse(subject, 'C', count: 1);
    for (final size in const [Size(320, 568), Size(1280, 800)]) {
      tester.view.physicalSize = size;
      await app.open(tester, Routes.browseSubject(subject));
      final title = tester.widget<Text>(find.text(name));
      // One line only: the whole word fits.
      expect(
        tester.getSize(find.text(name)).height,
        lessThan(title.style!.fontSize! * 1.3 * 1.5),
      );
    }
    await app.close(tester);
  });
}
