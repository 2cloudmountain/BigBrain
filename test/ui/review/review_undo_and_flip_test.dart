import 'package:big_brain/routing/router.dart';
import 'package:big_brain/ui/core/flash_card.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/test_app.dart';

void main() {
  testWidgets('the question can be read again before grading', (tester) async {
    final app = TestApp();
    await app.addCourse(await app.subjects.addSubject('A'), 'C', count: 1);
    await app.open(tester, Routes.review);
    await tester.tap(find.text('Afficher la réponse'));
    await tester.pumpAndSettle();
    expect(findMarkdown('Réponse 1'), findsOneWidget);

    await tester.tap(find.byType(FlashCard));
    await tester.pumpAndSettle();
    expect(findMarkdown('Question 1'), findsOneWidget);
    expect(find.text('Bien'), findsOneWidget); // Still possible to grade.

    await tester.tap(find.byType(FlashCard));
    await tester.pumpAndSettle();
    expect(findMarkdown('Réponse 1'), findsOneWidget);
    await app.close(tester);
  });

  testWidgets('the last grade can be cancelled, even on the summary', (
    tester,
  ) async {
    final app = TestApp();
    await app.addCourse(await app.subjects.addSubject('A'), 'C', count: 1);
    await app.open(tester, Routes.review);
    await tester.tap(find.text('Afficher la réponse'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Facile'));
    await tester.pumpAndSettle();
    expect(find.text('Session terminée'), findsOneWidget);

    await tester.tap(find.byTooltip('Annuler la dernière note'));
    await tester.pumpAndSettle();

    expect(findMarkdown('Réponse 1'), findsOneWidget);
    expect(find.text('1 restante'), findsOneWidget);
    expect(await app.db.select(app.db.reviews).get(), isEmpty);

    await tester.tap(find.text('Facile'));
    await tester.pumpAndSettle();
    expect(find.text('Session terminée'), findsOneWidget);
    await app.close(tester);
  });
}
