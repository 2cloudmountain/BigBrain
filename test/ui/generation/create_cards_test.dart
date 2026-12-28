import 'package:big_brain/domain/models/ai_exception.dart';
import 'package:big_brain/domain/models/ai_request.dart';
import 'package:big_brain/routing/router.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/test_app.dart';
import '../../helpers/test_files.dart';

void main() {
  testWidgets('from the empty cards screen: confirmation, then the cards', (
    tester,
  ) async {
    final asked = <AiTask>[];
    final app = TestApp(
      ask: (request) {
        asked.add(request.task);
        return exampleAi.ask(request);
      },
    );
    final subject = await app.subjects.addSubject('Analyse');
    final course = await app.addCourse(subject, 'Suites');
    await app.open(tester, Routes.courseCards(subject, course));

    await tester.tap(find.text('Créer les fiches'));
    await tester.pumpAndSettle();
    expect(find.textContaining('un seul appel payant'), findsOneWidget);
    await tester.tap(find.text('Annuler'));
    await tester.pumpAndSettle();
    expect(asked, isEmpty);

    await tester.tap(find.text('Créer les fiches'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.widgetWithText(FilledButton, 'Créer les fiches').last,
    );
    await tester.pumpAndSettle();
    expect(asked, [AiTask.cards]);
    // Only the two useful steps, and no title to choose.
    expect(find.text('Fait'), findsNWidgets(2));
    expect(find.text('Relecture'), findsNothing);
    expect(find.byType(TextField), findsNothing);

    await tester.tap(find.text('Voir les fiches'));
    await tester.pumpAndSettle();
    expect(find.text('Créer les fiches'), findsNothing);
    expect(find.textContaining('1 / '), findsOneWidget);
    await app.close(tester);
  });

  testWidgets('from the menu, only without cards; after an error', (
    tester,
  ) async {
    final app = TestApp(
      ask: (_) async => throw const AiException(AiErrorKind.truncated),
    );
    final subject = await app.subjects.addSubject('Analyse');
    await app.addCourse(subject, 'Avec', count: 1);
    final course = await app.addCourse(subject, 'Sans');
    await app.open(tester, Routes.subjectCourses(subject));

    await tester.tap(find.byTooltip('Options').first);
    await tester.pumpAndSettle();
    expect(find.text('Renommer'), findsOneWidget);
    expect(find.text('Créer les fiches'), findsNothing);
    await tester.tapAt(Offset.zero);
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Options').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Créer les fiches'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Créer les fiches'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Importez ce cours'), findsOneWidget);
    expect(find.text('Réessayer'), findsOneWidget);

    // The failed attempt is announced, and opened instead of a new one.
    await app.open(tester, Routes.courses);
    expect(find.text('Fiches à reprendre'), findsOneWidget);
    await app.open(tester, Routes.courseCards(subject, course));
    await tester.tap(find.text('Voir la préparation'));
    await tester.pumpAndSettle();
    expect(find.text('Réessayer'), findsOneWidget);

    await tester.tap(find.byTooltip('Abandonner ces fiches'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Abandonner'));
    await tester.pumpAndSettle();
    expect(await app.db.select(app.db.generations).get(), isEmpty);
    expect(await app.db.select(app.db.courses).get(), hasLength(2));
    await app.close(tester);
  });
}
