import 'package:big_brain/routing/router.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/test_app.dart';

/// Phone held sideways and large text. An overflow fails the test by itself.
void main() {
  for (final (name, size, textScale) in [
    ('landscape', const Size(740, 360), 1.0),
    ('landscape, large text', const Size(740, 360), 2.0),
    ('small phone, large text', const Size(320, 568), 2.0),
  ]) {
    testWidgets('the card can be read: $name', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = textScale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

      final app = TestApp();
      final subject = await app.subjects.addSubject('A');
      await app.addCourse(subject, 'Cours', count: 1);

      for (final location in [Routes.browseSubject(subject), Routes.review]) {
        await app.open(tester, location);
        // The text may be further down the card: scroll to it, then check
        // that it is really inside the screen.
        await tester.ensureVisible(findMarkdown('Question 1'));
        await tester.pumpAndSettle();
        expect(findMarkdown('Question 1').hitTestable(), findsOneWidget);
      }
      await app.close(tester);
    });
  }

  testWidgets('the name of a subject can be typed in landscape', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(740, 360);
    tester.view.devicePixelRatio = 1;
    tester.view.viewInsets = const FakeViewPadding(bottom: 180); // Keyboard.
    addTearDown(tester.view.reset);
    final app = TestApp();
    await app.open(tester, Routes.courses);
    await tester.tap(find.byTooltip('Nouvelle matière'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Analyse');
    await tester.tap(find.text('Créer'));
    await tester.pumpAndSettle();
    expect((await app.db.select(app.db.subjects).get()).single.name, 'Analyse');
    await app.close(tester);
  });
}
