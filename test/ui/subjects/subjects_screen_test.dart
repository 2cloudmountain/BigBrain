import 'package:big_brain/routing/router.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/test_app.dart';

void main() {
  Future<List<String>> names(TestApp app) async => [
    for (final row in await app.db.select(app.db.subjects).get()) row.name,
  ];

  testWidgets('a refused name stays in the dialog and can be corrected', (
    tester,
  ) async {
    final app = TestApp();
    await app.subjects.addSubject('Analyse');
    await app.open(tester, Routes.courses);

    await tester.tap(find.byTooltip('Nouvelle matière'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'analyse');
    await tester.tap(find.text('Créer'));
    await tester.pumpAndSettle();

    expect(
      find.text('Une matière s’appelle déjà « analyse ».'),
      findsOneWidget,
    );
    expect(find.widgetWithText(TextField, 'analyse'), findsOneWidget);

    // Typing hides the message; a free name closes the dialog.
    await tester.enterText(find.byType(TextField), 'Analyse 2');
    await tester.pumpAndSettle();
    expect(find.textContaining('Une matière s’appelle'), findsNothing);
    await tester.tap(find.text('Créer'));
    await tester.pumpAndSettle();

    expect(find.byType(AlertDialog), findsNothing);
    expect(await names(app), ['Analyse', 'Analyse 2']);
    expect(find.text('Analyse 2'), findsOneWidget);
    await app.close(tester);
  });

  testWidgets('renames a subject, starting from its current name', (
    tester,
  ) async {
    final app = TestApp();
    await app.subjects.addSubject('Analyse');
    await app.open(tester, Routes.courses);

    await tester.tap(find.byTooltip('Options'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Renommer'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextField, 'Analyse'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Algèbre');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();

    expect(await names(app), ['Algèbre']);
    await app.close(tester);
  });

  testWidgets('deletes a subject only after confirmation', (tester) async {
    final app = TestApp();
    await app.subjects.addSubject('Analyse');
    await app.open(tester, Routes.courses);

    Future<void> choose(String button) async {
      await tester.tap(find.byTooltip('Options'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Supprimer'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(AlertDialog),
          matching: find.text(button),
        ),
      );
      await tester.pumpAndSettle();
    }

    await choose('Annuler');
    expect(await names(app), ['Analyse']);
    await choose('Supprimer');
    expect(await names(app), isEmpty);
    expect(find.textContaining('Aucune matière'), findsOneWidget);
    await app.close(tester);
  });
}
