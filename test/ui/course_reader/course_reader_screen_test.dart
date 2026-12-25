import 'dart:async';

import 'package:big_brain/app.dart';
import 'package:big_brain/data/repositories/card_repository.dart';
import 'package:big_brain/data/repositories/course_repository.dart';
import 'package:big_brain/data/repositories/subject_repository.dart';
import 'package:big_brain/data/services/database/app_database.dart';
import 'package:big_brain/domain/models/card_draft.dart';
import 'package:big_brain/domain/models/card_type.dart';
import 'package:big_brain/domain/models/course.dart';
import 'package:big_brain/domain/scheduling/scheduler.dart';
import 'package:big_brain/domain/scheduling/sm2_scheduler.dart';
import 'package:big_brain/routing/router.dart';
import 'package:drift/drift.dart' show DatabaseConnection;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../helpers/test_app.dart';

class _DelayedCourseRepository extends CourseRepository {
  _DelayedCourseRepository(super.db);

  final Completer<void> gate = Completer<void>();

  @override
  Future<Course> getCourse(int id) async {
    await gate.future;
    return super.getCourse(id);
  }
}

void main() {
  testWidgets(
    'course reader cards button is disabled until loaded, opens the course '
    'cards, and back returns to the course',
    (WidgetTester tester) async {
      final db = AppDatabase(
        DatabaseConnection(
          NativeDatabase.memory(),
          closeStreamsSynchronously: true,
        ),
      );
      final subjects = SubjectRepository(db);
      final courses = _DelayedCourseRepository(db);
      final cards = CardRepository(db);

      final algebra = await subjects.addSubject('Algèbre');
      final groups = await courses.addCourse(
        subjectId: algebra,
        title: 'Groupes',
        content: '# Théorie des groupes\n\nContenu du cours.',
      );
      await cards.addCards(groups, const [
        CardDraft(
          type: CardType.memorize,
          context: 'Groupes',
          front: 'Définition de groupe ?',
          back: 'Monoïde dont tout élément est inversible.',
        ),
      ]);

      await tester.pumpWidget(
        MultiProvider(
          providers: [
            Provider<SubjectRepository>.value(value: subjects),
            Provider<CourseRepository>.value(value: courses),
            Provider<CardRepository>.value(value: cards),
            Provider<Scheduler>.value(value: const Sm2Scheduler()),
            ...generationProviders(db),
          ],
          child: const BigBrainApp(),
        ),
      );

      router.go(Routes.courseReader(algebra, groups));
      // Two pumps: first notifies go_router, second builds CourseReaderScreen
      // while the course Future is still pending.
      await tester.pump();
      await tester.pump();

      // While loading, the "Fiches de ce cours" button exists and is disabled.
      final tooltipFinder = find.byTooltip('Fiches de ce cours');
      final buttonFinder = find.ancestor(
        of: tooltipFinder,
        matching: find.byType(IconButton),
      );
      expect(tooltipFinder, findsOneWidget);
      expect(buttonFinder, findsOneWidget);
      expect(tester.widget<IconButton>(buttonFinder).onPressed, isNull);

      // Finish loading the course: button becomes enabled.
      courses.gate.complete();
      await tester.pumpAndSettle();
      expect(tester.widget<IconButton>(buttonFinder).onPressed, isNotNull);
      expect(
        find.textContaining('Contenu du cours.', findRichText: true),
        findsOneWidget,
      );

      // Tap button -> opens BrowseScreen.course inside the Cours tab.
      await tester.tap(buttonFinder);
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Définition de groupe ?', findRichText: true),
        findsOneWidget,
      );
      expect(find.text('1 / 1'), findsOneWidget);
      expect(find.byType(NavigationBar), findsOneWidget);

      // Back returns straight to the course reader.
      await tester.tap(find.byTooltip('Retour'));
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Contenu du cours.', findRichText: true),
        findsOneWidget,
      );

      // Invalid ids on the new sub-route show NotFoundScreen.
      router.go('/courses/subjects/abc/courses/1/cards');
      await tester.pumpAndSettle();
      expect(find.text('Page introuvable'), findsOneWidget);

      router.go('/courses/subjects/1/courses/abc/cards');
      await tester.pumpAndSettle();
      expect(find.text('Page introuvable'), findsOneWidget);

      await tester.pumpWidget(const SizedBox());
      await db.close();
    },
  );
}
