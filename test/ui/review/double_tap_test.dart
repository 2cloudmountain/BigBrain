import 'package:big_brain/routing/router.dart';
import 'package:big_brain/ui/core/flash_card.dart';
import 'package:big_brain/ui/core/tap_guard.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/test_app.dart';

/// The answer button and the 4 grades take each other's place.
void main() {
  Future<void> doubleTap(WidgetTester tester, Offset position) async {
    await tester.tapAt(position);
    await tester.pump(const Duration(milliseconds: 150));
    await tester.tapAt(position);
    await tester.pumpAndSettle();
  }

  testWidgets('a double tap on "Afficher la réponse" does not grade the card', (
    tester,
  ) async {
    final app = TestApp();
    await app.addCourse(await app.subjects.addSubject('A'), 'C', count: 2);
    await app.open(tester, Routes.review);

    final center = tester.getCenter(find.text('Afficher la réponse'));
    await doubleTap(tester, center + const Offset(40, 0));

    expect(await app.db.select(app.db.reviews).get(), isEmpty);
    expect(findMarkdown('Réponse 1'), findsOneWidget);

    // A moment later, the grades work.
    await tester.tapAt(center + const Offset(40, 0));
    await tester.pumpAndSettle();
    expect(await app.db.select(app.db.reviews).get(), hasLength(1));
    await app.close(tester);
  });

  testWidgets('a double tap on the card shows its answer and keeps it', (
    tester,
  ) async {
    final app = TestApp();
    await app.addCourse(await app.subjects.addSubject('A'), 'C', count: 1);
    await app.open(tester, Routes.review);

    await doubleTap(tester, tester.getCenter(find.byType(FlashCard)));

    expect(findMarkdown('Réponse 1'), findsOneWidget);
    await app.close(tester);
  });

  testWidgets('a double tap on a grade does not show the next answer', (
    tester,
  ) async {
    final app = TestApp();
    await app.addCourse(await app.subjects.addSubject('A'), 'C', count: 2);
    await app.open(tester, Routes.review);
    await tester.tap(find.text('Afficher la réponse'));
    await tester.pumpAndSettle();

    await doubleTap(tester, tester.getCenter(find.text('Bien')));

    expect(await app.db.select(app.db.reviews).get(), hasLength(1));
    expect(findMarkdown('Question 2'), findsOneWidget);
    await app.close(tester);
  });

  testWidgets('a double tap on the last grade keeps the summary open', (
    tester,
  ) async {
    final app = TestApp();
    await app.addCourse(await app.subjects.addSubject('A'), 'C', count: 1);
    await app.open(tester, Routes.cards);
    await tester.tap(find.text('Réviser tout'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Afficher la réponse'));
    await tester.pumpAndSettle();

    await doubleTap(tester, tester.getCenter(find.text('Facile')));

    expect(find.text('Session terminée'), findsOneWidget);
    expect(find.byTooltip('Annuler la dernière note'), findsOneWidget);

    // A moment later, the button works.
    await tester.tap(find.text('Terminer'));
    await tester.pumpAndSettle();
    expect(find.text('Session terminée'), findsNothing);
    await app.close(tester);
  });

  testWidgets('TapGuard waits even when the animations are switched off', (
    tester,
  ) async {
    var taps = 0;
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    await tester.pumpWidget(
      MaterialApp(
        home: TapGuard(
          child: TextButton(onPressed: () => taps++, child: const Text('OK')),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tapAt(tester.getCenter(find.text('OK')));
    expect(taps, 0);
    await tester.pumpAndSettle();
    await tester.tapAt(tester.getCenter(find.text('OK')));
    expect(taps, 1);
  });
}
