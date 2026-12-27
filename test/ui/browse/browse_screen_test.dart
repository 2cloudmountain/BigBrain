import 'package:drift/drift.dart' show DatabaseConnection;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'package:big_brain/app.dart';
import 'package:big_brain/data/repositories/card_repository.dart';
import 'package:big_brain/data/repositories/course_repository.dart';
import 'package:big_brain/data/repositories/subject_repository.dart';
import 'package:big_brain/data/services/database/app_database.dart';
import 'package:big_brain/domain/models/card_draft.dart';
import 'package:big_brain/domain/models/card_type.dart';
import 'package:big_brain/domain/scheduling/scheduler.dart';
import 'package:big_brain/domain/scheduling/fsrs_scheduler.dart';
import 'package:big_brain/routing/router.dart';
import 'package:big_brain/ui/core/design/colored_header.dart';

import '../../helpers/test_app.dart';

void main() {
  testWidgets(
    'Cards tab opens Browse screen, swipes, flips, and shuffle resets to page 1',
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
          context: 'Groupes – morphismes',
          front: 'Question 1',
          back: 'Réponse 1',
        ),
        CardDraft(
          type: CardType.understand,
          context: 'Groupes – noyau',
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

      // Expand the subject and open Browse mode for the course.
      await tester.tap(find.text('Algèbre'));
      await tester.pumpAndSettle();
      expect(find.text('Toutes les fiches de la matière'), findsOneWidget);

      await tester.tap(find.text('Groupes'));
      await tester.pumpAndSettle();

      expect(
        find.descendant(
          of: find.byType(ColoredHeader),
          matching: find.text('Groupes'),
        ),
        findsOneWidget,
      );
      expect(find.text('1 / 2'), findsOneWidget);
      expect(
        find.textContaining('Question 1', findRichText: true),
        findsOneWidget,
      );

      // Tap the card to flip it.
      await tester.tap(find.textContaining('Question 1', findRichText: true));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Réponse 1', findRichText: true),
        findsOneWidget,
      );

      // Swipe to the second card (default test viewport is 800px wide).
      await tester.drag(find.byType(PageView), const Offset(-600, 0));
      await tester.pumpAndSettle();
      expect(find.text('2 / 2'), findsOneWidget);

      // Shuffle returns to page 1 and toggles the icon/tooltip.
      await tester.tap(find.byTooltip('Mélanger'));
      await tester.pumpAndSettle();
      expect(find.text('1 / 2'), findsOneWidget);
      expect(find.byIcon(Icons.shuffle_on), findsOneWidget);
      expect(find.byTooltip("Remettre dans l'ordre"), findsOneWidget);

      // Clean up.
      await tester.pumpWidget(const SizedBox());
      await db.close();
    },
  );

  testWidgets('Browse screen shows empty state when a subject has no cards', (
    WidgetTester tester,
  ) async {
    final db = AppDatabase(
      DatabaseConnection(
        NativeDatabase.memory(),
        closeStreamsSynchronously: true,
      ),
    );
    final subjects = SubjectRepository(db);
    final courses = CourseRepository(db);
    final cards = CardRepository(db);
    final analysis = await subjects.addSubject('Analyse');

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

    router.go(Routes.browseSubject(analysis));
    await tester.pumpAndSettle();

    expect(find.text('Analyse'), findsOneWidget);
    expect(find.text("Aucune fiche pour l'instant."), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await db.close();
  });

  testWidgets('Browse menu suspends and reactivates without flipping card', (
    WidgetTester tester,
  ) async {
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

    router.go(Routes.browseCourse(groups));
    await tester.pumpAndSettle();

    // Flip card to its back, then open the menu: must not flip back to front.
    await tester.tap(find.textContaining('Question 1', findRichText: true));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Réponse 1', findRichText: true),
      findsOneWidget,
    );

    await tester.tap(find.byTooltip('Options'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Réponse 1', findRichText: true),
      findsOneWidget,
    );
    await tester.tap(find.text('Suspendre'));
    await tester.pumpAndSettle();

    // Card stays visible on its back and displays the Suspendue pill.
    expect(find.text('Suspendue'), findsOneWidget);
    expect(
      find.textContaining('Réponse 1', findRichText: true),
      findsOneWidget,
    );

    // Menu now proposes Réactiver, which removes the Suspendue pill.
    await tester.tap(find.byTooltip('Options'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Réactiver'));
    await tester.pumpAndSettle();
    expect(find.text('Suspendue'), findsNothing);

    await tester.pumpWidget(const SizedBox());
    await db.close();
  });

  testWidgets(
    'Browse delete confirmation cancelled keeps card; confirmed clamps last '
    'page and supports Undo with non-persistent SnackBar',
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

      router.go(Routes.browseCourse(groups));
      await tester.pumpAndSettle();

      // Swipe to the last page (page 2 of 2).
      await tester.drag(find.byType(PageView), const Offset(-600, 0));
      await tester.pumpAndSettle();
      expect(find.text('2 / 2'), findsOneWidget);

      // Delete -> Cancel keeps the card.
      await tester.tap(find.byTooltip('Options'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Supprimer'));
      await tester.pumpAndSettle();
      expect(find.text('Supprimer cette fiche\u00A0?'), findsOneWidget);
      expect(find.textContaining('historique'), findsOneWidget);
      await tester.tap(find.text('Annuler'));
      await tester.pumpAndSettle();
      expect(find.text('2 / 2'), findsOneWidget);

      // Delete -> Confirm removes the last page; counter clamps to 1 / 1.
      await tester.tap(find.byTooltip('Options'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Supprimer'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(FilledButton, 'Supprimer'));
      await tester.pumpAndSettle();

      expect(find.text('1 / 1'), findsOneWidget);
      expect(find.text('Fiche supprimée'), findsOneWidget);
      expect(tester.widget<SnackBar>(find.byType(SnackBar)).persist, isFalse);

      // Undo restores Question 2.
      await tester.tap(find.widgetWithText(SnackBarAction, 'Annuler'));
      await tester.pumpAndSettle();
      expect(find.text('1 / 2'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await db.close();
    },
  );

  testWidgets('Browse Undo still restores card after leaving the screen', (
    WidgetTester tester,
  ) async {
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

    router.go(Routes.browseCourse(groups));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Options'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Supprimer'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Supprimer'));
    await tester.pumpAndSettle();

    // Leave BrowseScreen before tapping Undo.
    router.go(Routes.cards);
    await tester.pumpAndSettle();
    expect(find.text('Fiche supprimée'), findsOneWidget);

    await tester.tap(find.widgetWithText(SnackBarAction, 'Annuler'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
    expect(await db.select(db.cards).get(), hasLength(2));

    await tester.pumpWidget(const SizedBox());
    await db.close();
  });

  testWidgets('deleting the only card in Browse shows the empty state', (
    WidgetTester tester,
  ) async {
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
        front: 'Unique',
        back: 'Réponse',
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

    router.go(Routes.browseCourse(groups));
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Options'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Supprimer'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Supprimer'));
    await tester.pumpAndSettle();

    expect(find.text("Aucune fiche pour l'instant."), findsOneWidget);

    // Let the non-persistent SnackBar auto-dismiss cleanly.
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(find.text('Fiche supprimée'), findsNothing);

    await tester.pumpWidget(const SizedBox());
    await db.close();
  });
}
