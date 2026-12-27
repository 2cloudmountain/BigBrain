import 'package:drift/drift.dart' show DatabaseConnection;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'package:big_brain/app.dart';
import 'package:big_brain/data/repositories/card_repository.dart';
import 'package:big_brain/data/repositories/settings_repository.dart';
import 'package:big_brain/data/repositories/course_repository.dart';
import 'package:big_brain/data/repositories/subject_repository.dart';
import 'package:big_brain/data/services/database/app_database.dart';
import 'package:big_brain/domain/models/card_draft.dart';
import 'package:big_brain/domain/models/card_type.dart';
import 'package:big_brain/domain/scheduling/scheduler.dart';
import 'package:big_brain/domain/scheduling/fsrs_scheduler.dart';
import 'package:big_brain/routing/router.dart';
import 'package:big_brain/ui/core/flash_card.dart';
import 'package:big_brain/ui/core/theme.dart';
import 'package:big_brain/ui/review/review_session_screen.dart';

import '../../helpers/test_app.dart';

void main() {
  testWidgets(
    'session screen flips card, shows two-line grade buttons with intervals, '
    'advances, repeats again, and displays the summary',
    (WidgetTester tester) async {
      final db = AppDatabase(
        DatabaseConnection(
          NativeDatabase.memory(),
          closeStreamsSynchronously: true,
        ),
      );
      final subjects = SubjectRepository(db);
      final courses = CourseRepository(db);
      final cards = CardRepository(db);

      final algebra = await subjects.addSubject('Algèbre');
      final groups = await courses.addCourse(
        subjectId: algebra,
        title: 'Groupes',
        content: '',
      );
      await cards.addCards(groups, const [
        CardDraft(
          type: CardType.memorize,
          context: 'Groupes – noyau',
          front: 'Question 1',
          back: 'Réponse 1',
        ),
        CardDraft(
          type: CardType.understand,
          context: 'Groupes – image',
          front: 'Question 2',
          back: 'Réponse 2',
        ),
      ]);

      final fixedNow = DateTime(2026, 12, 21, 10, 0);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            Provider<CardRepository>.value(value: cards),
            Provider<SettingsRepository>.value(value: SettingsRepository(db)),
            Provider<Scheduler>.value(value: const FsrsScheduler()),
          ],
          child: MaterialApp(
            theme: lightTheme,
            darkTheme: darkTheme,
            home: ReviewSessionScreen(clock: () => fixedNow),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // AppBar title and remaining counter.
      expect(find.text('Révision'), findsOneWidget);
      expect(find.text('2 restantes'), findsOneWidget);
      expect(
        find.textContaining('Question 1', findRichText: true),
        findsOneWidget,
      );
      expect(find.text('Afficher la réponse'), findsOneWidget);

      // Flip card using the button.
      await tester.tap(find.text('Afficher la réponse'));
      await tester.pumpAndSettle();

      expect(
        find.textContaining('Réponse 1', findRichText: true),
        findsOneWidget,
      );
      // Each grade button displays two lines: French label + delay.
      expect(find.text('À revoir'), findsOneWidget);
      expect(find.text('Difficile'), findsOneWidget);
      expect(find.text('Bien'), findsOneWidget);
      expect(find.text('Facile'), findsOneWidget);
      for (final delay in ['1 min', '6 min', '10 min']) {
        expect(find.text(delay), findsOneWidget);
      }
      // About 8 days: the exact number depends on the card.
      expect(find.textContaining(RegExp(r'^\d+ j$')), findsOneWidget);

      // Answer Card 1 with "À revoir": stays at 2 restantes, moves to Card 2.
      await tester.tap(find.text('À revoir'));
      await tester.pumpAndSettle();

      expect(find.text('2 restantes'), findsOneWidget);
      expect(
        find.textContaining('Question 2', findRichText: true),
        findsOneWidget,
      );

      // Flip Card 2 by tapping the FlashCard itself.
      await tester.tap(find.byType(FlashCard));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Réponse 2', findRichText: true),
        findsOneWidget,
      );

      // Answer Card 2 with "Facile": 1 restante, Card 1 comes back.
      await tester.tap(find.text('Facile'));
      await tester.pumpAndSettle();

      expect(find.text('1 restante'), findsOneWidget);
      expect(
        find.textContaining('Question 1', findRichText: true),
        findsOneWidget,
      );

      // Flip and answer Card 1 with "Facile": session ends with summary.
      await tester.tap(find.text('Afficher la réponse'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Facile'));
      await tester.pumpAndSettle();

      expect(find.text('Session terminée'), findsOneWidget);
      expect(find.text('2 fiches révisées'), findsOneWidget);
      expect(find.text('3 réponses'), findsOneWidget);
      expect(find.text('À revoir'), findsOneWidget);
      expect(find.text('Difficile'), findsOneWidget);
      expect(find.text('Bien'), findsOneWidget);
      expect(find.text('Facile'), findsOneWidget);
      expect(find.text('Terminer'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await db.close();
    },
  );

  testWidgets(
    'Cards tab opens full-screen review for all subjects and for one subject, '
    'and empty session returns cleanly',
    (WidgetTester tester) async {
      final db = AppDatabase(
        DatabaseConnection(
          NativeDatabase.memory(),
          closeStreamsSynchronously: true,
        ),
      );
      final subjects = SubjectRepository(db);
      final courses = CourseRepository(db);
      final cards = CardRepository(db);

      final algebra = await subjects.addSubject('Algèbre');
      await subjects.addSubject('Analyse');
      final groups = await courses.addCourse(
        subjectId: algebra,
        title: 'Groupes',
        content: '',
      );
      await cards.addCards(groups, const [
        CardDraft(
          type: CardType.memorize,
          context: 'G',
          front: 'Unique question',
          back: 'Unique réponse',
        ),
      ]);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            Provider<SubjectRepository>.value(value: subjects),
            Provider<CourseRepository>.value(value: courses),
            Provider<CardRepository>.value(value: cards),
            Provider<Scheduler>.value(value: const FsrsScheduler()),
            ...generationProviders(db),
          ],
          child: const BigBrainApp(),
        ),
      );

      router.go(Routes.cards);
      await tester.pumpAndSettle();

      // Entry point "Réviser tout" is visible at the top of the Cards tab.
      expect(find.text('Réviser tout'), findsOneWidget);

      // Open subject-specific review for Analyse (which has no cards -> empty).
      await tester.tap(find.text('Analyse'));
      await tester.pumpAndSettle();
      expect(find.text('Réviser cette matière'), findsOneWidget);

      await tester.tap(find.text('Réviser cette matière'));
      await tester.pumpAndSettle();

      // Outside the tab shell: bottom NavigationBar is hidden.
      expect(find.byType(NavigationBar), findsNothing);
      expect(find.text("Rien à réviser pour l'instant."), findsOneWidget);

      // "Retour" pops back to the Cards tab.
      await tester.tap(find.text('Retour'));
      await tester.pumpAndSettle();
      expect(find.text('Réviser tout'), findsOneWidget);
      expect(find.byType(NavigationBar), findsOneWidget);

      // Open "Réviser tout" -> finds the Algèbre card, answer it, and pop back.
      await tester.tap(find.text('Réviser tout'));
      await tester.pumpAndSettle();
      expect(find.byType(NavigationBar), findsNothing);
      expect(
        find.textContaining('Unique question', findRichText: true),
        findsOneWidget,
      );

      await tester.tap(find.text('Afficher la réponse'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Facile'));
      await tester.pumpAndSettle();

      expect(find.text('Session terminée'), findsOneWidget);
      expect(find.text('1 fiche révisée'), findsOneWidget);
      expect(find.text('1 réponse'), findsOneWidget);

      await tester.tap(find.text('Terminer'));
      await tester.pumpAndSettle();
      expect(find.text('Réviser tout'), findsOneWidget);
      expect(find.byType(NavigationBar), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await db.close();
    },
  );

  testWidgets('renders answer buttons without overflow on narrow dark screen', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(360, 640);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    final db = AppDatabase(
      DatabaseConnection(
        NativeDatabase.memory(),
        closeStreamsSynchronously: true,
      ),
    );
    final subjects = SubjectRepository(db);
    final courses = CourseRepository(db);
    final cards = CardRepository(db);

    final algebra = await subjects.addSubject('Algèbre');
    final groups = await courses.addCourse(
      subjectId: algebra,
      title: 'Groupes',
      content: '',
    );
    await cards.addCards(groups, const [
      CardDraft(
        type: CardType.memorize,
        context: 'Groupes',
        front: 'Question',
        back: 'Réponse',
      ),
    ]);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<CardRepository>.value(value: cards),
          Provider<SettingsRepository>.value(value: SettingsRepository(db)),
          Provider<Scheduler>.value(value: const FsrsScheduler()),
        ],
        child: MaterialApp(
          theme: darkTheme,
          home: ReviewSessionScreen(clock: () => DateTime(2026, 12, 21, 10, 0)),
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.text('Afficher la réponse'));
    await tester.pumpAndSettle();

    expect(find.text('À revoir'), findsOneWidget);
    expect(find.text('Difficile'), findsOneWidget);
    expect(find.text('Bien'), findsOneWidget);
    expect(find.text('Facile'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(const SizedBox());
    await db.close();
  });

  testWidgets('review menu does not flip card, suspends with Undo SnackBar above '
      'bottom buttons, deletes with confirmation and Undo, and Undo still '
      'restores after closing the screen', (WidgetTester tester) async {
    final db = AppDatabase(
      DatabaseConnection(
        NativeDatabase.memory(),
        closeStreamsSynchronously: true,
      ),
    );
    final subjects = SubjectRepository(db);
    final courses = CourseRepository(db);
    final cards = CardRepository(db);

    final algebra = await subjects.addSubject('Algèbre');
    final groups = await courses.addCourse(
      subjectId: algebra,
      title: 'Groupes',
      content: '',
    );
    await cards.addCards(groups, const [
      CardDraft(
        type: CardType.memorize,
        context: 'G',
        front: 'Question 1',
        back: 'Réponse 1',
      ),
      CardDraft(
        type: CardType.understand,
        context: 'G',
        front: 'Question 2',
        back: 'Réponse 2',
      ),
    ]);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<SubjectRepository>.value(value: subjects),
          Provider<CourseRepository>.value(value: courses),
          Provider<CardRepository>.value(value: cards),
          Provider<Scheduler>.value(value: const FsrsScheduler()),
          ...generationProviders(db),
        ],
        child: const BigBrainApp(),
      ),
    );

    router.go(Routes.cards);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Réviser tout'));
    await tester.pumpAndSettle();

    // Opening the menu on Question 1 must not flip it.
    await tester.tap(find.byTooltip('Options'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Question 1', findRichText: true),
      findsOneWidget,
    );
    expect(find.text('Afficher la réponse'), findsOneWidget);

    // Suspend Question 1: moves to Question 2, shows SnackBar above bottom bar.
    await tester.tap(find.text('Suspendre'));
    await tester.pumpAndSettle();
    expect(find.text('1 restante'), findsOneWidget);
    expect(
      find.textContaining('Question 2', findRichText: true),
      findsOneWidget,
    );
    expect(find.text('Fiche suspendue'), findsOneWidget);
    expect(tester.widget<SnackBar>(find.byType(SnackBar)).persist, isFalse);

    // The bottom button area is in Scaffold.bottomNavigationBar, below the SnackBar.
    final snackBarBottom = tester.getBottomLeft(find.byType(SnackBar)).dy;
    final buttonTop = tester.getTopLeft(find.text('Afficher la réponse')).dy;
    expect(snackBarBottom, lessThanOrEqualTo(buttonTop));

    // Undo suspend puts Question 1 back at the end (2 restantes, still on Question 2).
    await tester.tap(find.widgetWithText(SnackBarAction, 'Annuler'));
    await tester.pumpAndSettle();
    expect(find.text('2 restantes'), findsOneWidget);
    expect(
      find.textContaining('Question 2', findRichText: true),
      findsOneWidget,
    );

    // Delete Question 2 -> Cancel keeps it.
    await tester.tap(find.byTooltip('Options'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Supprimer'));
    await tester.pumpAndSettle();
    expect(find.text('Supprimer cette fiche\u00A0?'), findsOneWidget);
    await tester.tap(find.text('Annuler'));
    await tester.pumpAndSettle();
    expect(find.text('2 restantes'), findsOneWidget);

    // Delete Question 2 -> Confirm removes it and shows SnackBar.
    await tester.tap(find.byTooltip('Options'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Supprimer'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Supprimer'));
    await tester.pumpAndSettle();
    expect(find.text('1 restante'), findsOneWidget);
    expect(find.text('Fiche supprimée'), findsOneWidget);
    expect(
      find.textContaining('Question 1', findRichText: true),
      findsOneWidget,
    );

    // Close the review screen BEFORE tapping Annuler: Undo still restores in DB!
    await tester.tap(find.byTooltip('Retour'));
    await tester.pumpAndSettle();
    expect(find.text('Réviser tout'), findsOneWidget);
    expect(find.text('Fiche supprimée'), findsOneWidget);

    await tester.tap(find.widgetWithText(SnackBarAction, 'Annuler'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    // Use a Future query (not a Drift Stream) inside testWidgets' fake time.
    expect(await db.select(db.cards).get(), hasLength(2));

    await tester.pumpWidget(const SizedBox());
    await db.close();
  });
}
