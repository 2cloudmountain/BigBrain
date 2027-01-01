import 'package:big_brain/data/repositories/card_repository.dart';
import 'package:big_brain/data/repositories/course_repository.dart';
import 'package:big_brain/data/repositories/settings_repository.dart';
import 'package:big_brain/data/repositories/subject_repository.dart';
import 'package:big_brain/domain/models/card_phase.dart';
import 'package:big_brain/domain/models/memory_state.dart';
import 'package:big_brain/domain/models/review_grade.dart';
import 'package:big_brain/domain/models/review_state.dart';
import 'package:big_brain/domain/scheduling/fsrs_scheduler.dart';
import 'package:big_brain/domain/scheduling/scheduler.dart';
import 'package:big_brain/routing/router.dart';
import 'package:big_brain/ui/review/course_selection_screen.dart';
import 'package:big_brain/ui/review/review_session_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../helpers/test_app.dart';

void main() {
  testWidgets('a session that goes past 4 in the morning comes back to the '
      'counts of the new day', (tester) async {
    var now = DateTime(2026, 12, 21, 3, 50);
    final app = TestApp();
    final subject = await app.subjects.addSubject('Algèbre');
    final course = await app.addCourse(subject, 'Groupes', count: 2);
    // Due at 10 in the morning: not yet part of the day which is ending.
    final known = (await app.cards.getNewCards(limit: 2)).last;
    final lastReview = DateTime(2026, 12, 18, 10);
    await app.cards.saveReview(
      card: known,
      newState: ReviewState(
        phase: CardPhase.review,
        intervalDays: 3,
        memory: const MemoryState(stability: 3, difficulty: 5),
        lastReviewedAt: lastReview.toUtc(),
        dueAt: DateTime(2026, 12, 21, 10).toUtc(),
      ),
      grade: ReviewGrade.good,
      reviewedAt: lastReview,
    );

    final router = GoRouter(
      initialLocation: Routes.chooseCoursesToReview(subject),
      routes: [
        GoRoute(
          path: Routes.chooseCoursesToReview(subject),
          builder: (_, _) =>
              CourseSelectionScreen(subjectId: subject, clock: () => now),
        ),
        GoRoute(
          path: Routes.reviewCourses(subject, [course]),
          builder: (_, _) => ReviewSessionScreen(
            subjectId: subject,
            courseIds: [course],
            clock: () => now,
          ),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<SubjectRepository>.value(value: app.subjects),
          Provider<CourseRepository>.value(value: app.courses),
          Provider<CardRepository>.value(value: app.cards),
          Provider<SettingsRepository>.value(value: app.settings),
          Provider<Scheduler>.value(value: const FsrsScheduler()),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.pumpAndSettle();

    Future<void> tap(String text) async {
      await tester.tap(find.text(text));
      await tester.pumpAndSettle();
    }

    await tap('Groupes');
    await tap('Réviser 1 fiche');
    await tap('Afficher la réponse');
    now = DateTime(2026, 12, 21, 4, 10);
    await tap('Facile');
    // The session goes on with the card of the new day: leave it for later.
    expect(find.text('Session terminée'), findsNothing);
    await tester.pageBack();
    await tester.pumpAndSettle();

    expect(find.text('1 à revoir'), findsOneWidget);
    expect(find.text('Réviser 1 fiche'), findsOneWidget);
    await app.close(tester);
  });
}
