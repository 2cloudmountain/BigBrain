import 'package:big_brain/domain/models/memory_state.dart';
import 'package:big_brain/domain/models/card_phase.dart';
import 'package:big_brain/app.dart';
import 'package:big_brain/data/repositories/card_repository.dart';
import 'package:big_brain/data/repositories/settings_repository.dart';
import 'package:big_brain/data/repositories/course_repository.dart';
import 'package:big_brain/data/repositories/subject_repository.dart';
import 'package:big_brain/data/services/database/app_database.dart';
import 'package:big_brain/domain/models/card_draft.dart';
import 'package:big_brain/domain/models/card_type.dart';
import 'package:big_brain/domain/models/review_grade.dart';
import 'package:big_brain/domain/models/review_state.dart';
import 'package:big_brain/domain/scheduling/scheduler.dart';
import 'package:big_brain/domain/scheduling/fsrs_scheduler.dart';
import 'package:big_brain/routing/router.dart';
import 'package:big_brain/ui/core/shell_screen.dart';
import 'package:big_brain/ui/core/theme.dart';
import 'package:drift/drift.dart' show DatabaseConnection;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../helpers/test_app.dart';

void main() {
  testWidgets(
    'Fiches badge hides at 0, shows count on unselected and selected tab, '
    'and goes down after answering a card',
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

      router.go(Routes.courses);
      await tester.pumpAndSettle();

      // At 0 cards, the Badge exists on the Fiches destination but is hidden.
      Badge fichesBadge() => tester.widget<Badge>(find.byType(Badge));
      expect(fichesBadge().isLabelVisible, isFalse);

      // Add 2 cards -> badge appears with "2" while on the Cours tab.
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
          front: 'Q1',
          back: 'A1',
        ),
        CardDraft(
          type: CardType.memorize,
          context: 'G',
          front: 'Q2',
          back: 'A2',
        ),
      ]);
      await tester.pumpAndSettle();

      expect(fichesBadge().isLabelVisible, isTrue);
      expect(
        find.descendant(of: find.byType(Badge), matching: find.text('2')),
        findsOneWidget,
      );

      // Switch to Fiches tab: selected icon also carries the visible Badge.
      await tester.tap(find.byIcon(Icons.style_outlined));
      await tester.pumpAndSettle();
      expect(fichesBadge().isLabelVisible, isTrue);
      expect(
        find.descendant(of: find.byType(Badge), matching: find.text('2')),
        findsOneWidget,
      );

      // Open "Réviser tout", answer one card, then pop back: badge is now 1.
      await tester.tap(find.text('Réviser tout'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Afficher la réponse'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Facile'));
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Retour'));
      await tester.pumpAndSettle();

      expect(fichesBadge().isLabelVisible, isTrue);
      expect(
        find.descendant(of: find.byType(Badge), matching: find.text('1')),
        findsOneWidget,
      );

      await tester.pumpWidget(const SizedBox());
      await db.close();
    },
  );

  testWidgets('Fiches badge refreshes on app resume the next morning', (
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

    var now = DateTime(2026, 12, 21, 10, 0);
    final algebra = await subjects.addSubject('Algèbre');
    final groups = await courses.addCourse(
      subjectId: algebra,
      title: 'Groupes',
      content: '',
    );
    await cards.addCards(groups, const [
      CardDraft(type: CardType.memorize, context: 'G', front: 'Q1', back: 'A1'),
    ]);
    // Use a Future query (not a Drift Stream) inside testWidgets' fake time.
    final card = (await cards.getNewCards(limit: 1)).single;
    // Mark card reviewed today so it is due tomorrow (0 due today).
    await cards.saveReview(
      card: card,
      newState: ReviewState(
        phase: CardPhase.review,
        intervalDays: 1,
        memory: const MemoryState(stability: 1, difficulty: 5),
        dueAt: DateTime(2026, 12, 22, 10, 0).toUtc(),
      ),
      grade: ReviewGrade.good,
      reviewedAt: now.toUtc(),
    );

    final testRouter = GoRouter(
      initialLocation: '/a',
      routes: [
        StatefulShellRoute.indexedStack(
          builder: (context, state, shell) =>
              ShellScreen(navigationShell: shell, clock: () => now),
          branches: [
            StatefulShellBranch(
              routes: [
                GoRoute(path: '/a', builder: (_, _) => const SizedBox()),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(path: '/b', builder: (_, _) => const SizedBox()),
              ],
            ),
            StatefulShellBranch(
              routes: [
                GoRoute(path: '/c', builder: (_, _) => const SizedBox()),
              ],
            ),
          ],
        ),
      ],
    );
    addTearDown(testRouter.dispose);

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<CardRepository>.value(value: cards),
          Provider<SettingsRepository>.value(value: SettingsRepository(db)),
        ],
        child: MaterialApp.router(theme: lightTheme, routerConfig: testRouter),
      ),
    );
    await tester.pumpAndSettle();

    expect(tester.widget<Badge>(find.byType(Badge)).isLabelVisible, isFalse);

    // Simulate app going to background, a night going by, then resuming.
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    now = DateTime(2026, 12, 22, 8, 0);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();

    expect(tester.widget<Badge>(find.byType(Badge)).isLabelVisible, isTrue);
    expect(
      find.descendant(of: find.byType(Badge), matching: find.text('1')),
      findsOneWidget,
    );

    await tester.pumpWidget(const SizedBox());
    await db.close();
  });

  testWidgets(
    'wide window shows centered pill navigation and switches all 4 tabs',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1200, 760);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final app = TestApp();
      final algebra = await app.subjects.addSubject('Algèbre');
      await app.addCourse(algebra, 'Groupes', count: 2);
      await app.open(tester, Routes.courses);

      // Wide navigation replaces bottom NavigationBar with centered pill.
      expect(find.byType(NavigationBar), findsNothing);
      expect(find.byType(Badge), findsOneWidget);
      expect(
        find.descendant(of: find.byType(Badge), matching: find.text('2')),
        findsOneWidget,
      );

      // Switch to Fiches and verify it displays and works.
      await tester.tap(find.text('Fiches'));
      await tester.pumpAndSettle();
      expect(find.text('Réviser tout'), findsOneWidget);

      // Switch to Tchat and verify it displays and works.
      await tester.tap(find.text('Tchat'));
      await tester.pumpAndSettle();
      expect(find.text('Nouvelle conversation'), findsOneWidget);

      // Switch to Réglages and verify it displays and works.
      await tester.tap(find.text('Réglages'));
      await tester.pumpAndSettle();
      expect(find.text('Clé API Claude'), findsOneWidget);

      // Switch back to Cours.
      await tester.tap(find.text('Cours'));
      await tester.pumpAndSettle();
      expect(find.bySemanticsLabel('Dossiers'), findsOneWidget);

      await app.close(tester);
    },
  );
}
