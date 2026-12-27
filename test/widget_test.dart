import 'package:drift/drift.dart' show DatabaseConnection;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'package:big_brain/app.dart';
import 'package:big_brain/data/repositories/ai_repository.dart';
import 'package:big_brain/data/repositories/card_repository.dart';
import 'package:big_brain/data/repositories/course_repository.dart';
import 'package:big_brain/data/repositories/subject_repository.dart';
import 'package:big_brain/data/services/database/app_database.dart';
import 'package:big_brain/domain/scheduling/scheduler.dart';
import 'package:big_brain/domain/scheduling/fsrs_scheduler.dart';
import 'package:big_brain/routing/router.dart';

import 'helpers/test_app.dart';

import 'helpers/test_ai.dart';

/// Shows the whole app, as main.dart does, but with an empty database in
/// memory. Returns the database, to close at the end of the test.
Future<AppDatabase> pumpApp(WidgetTester tester) async {
  // closeStreamsSynchronously: in a widget test, time is simulated and
  // Drift's small cleanup timer would never fire, so db.close() would wait
  // forever. With this option, Drift cleans up its Streams immediately.
  final db = AppDatabase(
    DatabaseConnection(
      NativeDatabase.memory(),
      closeStreamsSynchronously: true,
    ),
  );
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        Provider<SubjectRepository>.value(value: SubjectRepository(db)),
        Provider<CourseRepository>.value(value: CourseRepository(db)),
        Provider<CardRepository>.value(value: CardRepository(db)),
        Provider<AiRepository>.value(value: testAiRepository()),
        Provider<Scheduler>.value(value: const FsrsScheduler()),
        ...generationProviders(db),
      ],
      child: const BigBrainApp(),
    ),
  );
  return db;
}

void main() {
  testWidgets('tabs and the New course button work', (
    WidgetTester tester,
  ) async {
    final db = await pumpApp(tester);
    // The router is shared by all the tests: start from the Courses tab.
    router.go(Routes.courses);
    await tester.pumpAndSettle();

    // At startup: the Courses tab, with no subject yet.
    expect(find.bySemanticsLabel('Matières'), findsOneWidget);
    expect(find.textContaining('Aucune matière'), findsOneWidget);
    expect(find.text('Nouveau cours'), findsOneWidget);

    // Tap the Cards tab.
    await tester.tap(find.byIcon(Icons.style_outlined));
    await tester.pumpAndSettle();
    expect(
      find.text("Aucune matière. Créez-en une dans l'onglet Cours."),
      findsOneWidget,
    );

    // Go back to Courses and open New course.
    await tester.tap(find.byIcon(Icons.menu_book_outlined));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Nouveau cours'));
    await tester.pumpAndSettle();
    expect(find.byType(NavigationBar), findsNothing);
    // Back returns to the Courses tab. The texts of Flutter itself are in
    // French (locale fr in app.dart), so the back button's tooltip is
    // "Retour" (tester.pageBack() would look for "Back").
    await tester.tap(find.byTooltip('Retour'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Aucune matière'), findsOneWidget);

    // Remove the app (its ViewModels are disposed), then close the database.
    await tester.pumpWidget(const SizedBox());
    await db.close();
  });

  testWidgets('a wrong address shows a page in French', (
    WidgetTester tester,
  ) async {
    final db = await pumpApp(tester);

    // Not a number: int.parse would have crashed here.
    router.go('/courses/subjects/abc');
    await tester.pumpAndSettle();
    expect(find.text('Page introuvable'), findsOneWidget);

    router.go('/cards/subjects/abc');
    await tester.pumpAndSettle();
    expect(find.text('Page introuvable'), findsOneWidget);

    router.go('/cards/courses/abc');
    await tester.pumpAndSettle();
    expect(find.text('Page introuvable'), findsOneWidget);

    router.go('/review/subjects/abc');
    await tester.pumpAndSettle();
    expect(find.text('Page introuvable'), findsOneWidget);

    // No route at all: the router's errorBuilder.
    router.go('/nowhere');
    await tester.pumpAndSettle();
    expect(find.text('Page introuvable'), findsOneWidget);

    // The button goes back to the subjects.
    await tester.tap(find.text('Retour aux matières'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Aucune matière'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await db.close();
  });
}
