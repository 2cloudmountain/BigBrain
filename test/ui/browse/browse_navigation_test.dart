import 'package:big_brain/routing/router.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/test_app.dart';

void main() {
  testWidgets('going straight to another course shows that course', (
    tester,
  ) async {
    final app = TestApp();
    final subject = await app.subjects.addSubject('A');
    final first = await app.addCourse(subject, 'Premier');
    final second = await app.addCourse(subject, 'Second');

    for (final address in [Routes.courseReader, Routes.courseCards]) {
      await app.open(tester, address(subject, first));
      router.go(address(subject, second));
      await tester.pumpAndSettle();
      expect(find.text('Second'), findsOneWidget);
      expect(find.text('Premier'), findsNothing);
    }
    await app.close(tester);
  });

  testWidgets('"Annuler" keeps the card on screen', (tester) async {
    final app = TestApp();
    final subject = await app.subjects.addSubject('A');
    await app.addCourse(subject, 'Cours', count: 3);
    await app.open(tester, Routes.browseSubject(subject));

    // Delete card 1, go to card 3, then restore card 1.
    await tester.tap(find.byTooltip('Options'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Supprimer'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Supprimer'));
    await tester.pumpAndSettle();
    await tester.fling(find.byType(PageView), const Offset(-400, 0), 1000);
    await tester.pumpAndSettle();
    expect(findMarkdown('Question 3'), findsOneWidget);
    await tester.tap(find.text('Annuler'));
    await tester.pumpAndSettle();

    expect(findMarkdown('Question 3'), findsOneWidget);
    expect(find.text('3 / 3'), findsOneWidget);
    await app.close(tester);
  });

  testWidgets('the title follows the name of the subject', (tester) async {
    final app = TestApp();
    final subject = await app.subjects.addSubject('Ancien');
    await app.open(tester, Routes.browseSubject(subject));
    expect(find.text('Ancien'), findsOneWidget);

    await app.subjects.renameSubject(subject, 'Nouveau');
    await tester.pumpAndSettle();

    expect(find.text('Nouveau'), findsOneWidget);
    await app.close(tester);
  });
}
