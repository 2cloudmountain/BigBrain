import 'package:big_brain/routing/router.dart';
import 'package:big_brain/ui/core/design/colored_header.dart';
import 'package:big_brain/ui/core/not_found_screen.dart';
import 'package:big_brain/ui/course_reader/course_reader_screen.dart';
import 'package:big_brain/ui/courses/courses_screen.dart';
import 'package:big_brain/ui/review/review_session_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/test_app.dart';

const _limitReached = "Limite de nouvelles fiches atteinte pour aujourd'hui.";

void main() {
  Future<void> tapAndSettle(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  FilledButton mainAction(WidgetTester tester) =>
      tester.widget(find.byType(FilledButton));

  testWidgets('chooses several courses, reviews them and comes back', (
    tester,
  ) async {
    final app = TestApp();
    await app.subjects.addSubject('Autre');
    final subject = await app.subjects.addSubject('Algèbre');
    await app.addCourse(subject, 'Anneaux', count: 1);
    await app.addCourse(subject, 'Corps', count: 5);
    await app.addCourse(subject, 'Groupes', count: 1);
    await app.addCourse(subject, 'Vide');
    await app.open(tester, Routes.cards);

    await tapAndSettle(tester, find.text('Algèbre'));
    await tapAndSettle(tester, find.text('Choisir des cours à réviser'));
    expect(
      tester.widget<ColoredHeader>(find.byType(ColoredHeader)).artIndex,
      subject,
    );
    expect(find.text('1 nouvelle'), findsNWidgets(2));
    expect(find.text('5 nouvelles'), findsOneWidget);
    expect(find.text('Rien à réviser'), findsOneWidget);
    expect(mainAction(tester).onPressed, isNull);

    await tapAndSettle(tester, find.text('Vide'));
    expect(mainAction(tester).onPressed, isNull);
    await tapAndSettle(tester, find.text('Anneaux'));
    expect(find.text('Réviser 1 fiche'), findsOneWidget);
    await tapAndSettle(tester, find.text('Groupes'));
    await tapAndSettle(tester, find.text('Réviser 2 fiches'));

    expect(find.byType(ReviewSessionScreen), findsOneWidget);
    expect(find.text('2 restantes'), findsOneWidget);
    for (var i = 0; i < 2; i++) {
      await tapAndSettle(tester, find.text('Afficher la réponse'));
      await tapAndSettle(tester, find.text('Facile'));
    }
    expect(find.text('Session terminée'), findsOneWidget);
    await tapAndSettle(tester, find.text('Terminer'));

    // Back on the choice, with the counts of now.
    expect(find.text('Rien à réviser'), findsNWidgets(3));
    expect(mainAction(tester).onPressed, isNull);
    await app.close(tester);
  });

  testWidgets('reviews one course from the Fiches tab', (tester) async {
    final app = TestApp();
    final subject = await app.subjects.addSubject('Algèbre');
    await app.addCourse(subject, 'Groupes', count: 3);
    await app.open(tester, Routes.cards);
    await tapAndSettle(tester, find.text('Algèbre'));
    // Nothing to choose with a single course.
    expect(find.text('Choisir des cours à réviser'), findsNothing);
    await tapAndSettle(tester, find.byTooltip('Réviser ce cours'));
    expect(find.text('3 restantes'), findsOneWidget);
    await app.close(tester);
  });

  testWidgets('reviews one course from its menu, then from its reader', (
    tester,
  ) async {
    final app = TestApp();
    final subject = await app.subjects.addSubject('Algèbre');
    final course = await app.addCourse(subject, 'Groupes', count: 3);
    await app.addCourse(subject, 'Anneaux', count: 1);
    await app.open(tester, Routes.subjectCourses(subject));
    await tapAndSettle(tester, find.byTooltip('Options').last);
    await tapAndSettle(tester, find.text('Réviser'));
    expect(find.text('3 restantes'), findsOneWidget);
    await tapAndSettle(tester, find.byTooltip('Retour'));
    expect(find.byType(CoursesScreen), findsOneWidget);

    await app.open(tester, Routes.courseReader(subject, course));
    await tapAndSettle(tester, find.byTooltip('Réviser ce cours'));
    expect(find.text('3 restantes'), findsOneWidget);
    await tapAndSettle(tester, find.byTooltip('Retour'));
    expect(find.byType(CourseReaderScreen), findsOneWidget);
    await app.close(tester);
  });

  testWidgets('says that the daily limit is reached', (tester) async {
    final app = TestApp();
    final subject = await app.subjects.addSubject('Algèbre');
    final course = await app.addCourse(subject, 'Groupes', count: 3);
    await app.settings.setNewCardsPerDay(0);
    await app.open(tester, Routes.reviewCourses(subject, [course]));
    expect(find.text(_limitReached), findsOneWidget);
    expect(
      find.text('Vous pouvez la changer dans les Réglages.'),
      findsOneWidget,
    );

    await app.open(tester, Routes.chooseCoursesToReview(subject));
    expect(find.textContaining(_limitReached), findsOneWidget);
    await tapAndSettle(tester, find.text('Groupes'));
    expect(mainAction(tester).onPressed, isNull);
    await app.close(tester);
  });

  testWidgets('deleted courses and wrong addresses', (tester) async {
    final app = TestApp();
    final subject = await app.subjects.addSubject('Algèbre');
    final kept = await app.addCourse(subject, 'Groupes', count: 1);
    final deleted = await app.addCourse(subject, 'Anneaux', count: 1);
    await app.courses.deleteCourse(deleted);
    await app.open(tester, Routes.reviewCourses(subject, [kept, deleted]));
    expect(find.text('1 restante'), findsOneWidget);
    await app.open(tester, Routes.reviewCourses(subject, [deleted]));
    expect(find.text("Rien à réviser pour l'instant."), findsOneWidget);
    for (final path in ['courses/abc', 'courses/$kept,', 'courses/1,x']) {
      await app.open(tester, '${Routes.reviewSubject(subject)}/$path');
      expect(find.byType(NotFoundScreen), findsOneWidget);
    }
    await app.close(tester);
  });

  for (final (size, textScale, brightness) in [
    (const Size(393, 852), 1.0, Brightness.dark),
    (const Size(320, 568), 2.0, Brightness.light),
    (const Size(740, 360), 1.0, Brightness.light),
    (const Size(740, 360), 2.0, Brightness.light),
    (const Size(1280, 800), 1.0, Brightness.light),
  ]) {
    // An overflow fails the test by itself.
    testWidgets('fits in ${size.width} x ${size.height}, text x $textScale', (
      tester,
    ) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = textScale;
      tester.platformDispatcher.platformBrightnessTestValue = brightness;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      final app = TestApp();
      final subject = await app.subjects.addSubject('Algèbre linéaire');
      final course = await app.addCourse(
        subject,
        'Applications linéaires',
        count: 2,
      );
      await app.addCourse(subject, 'Espaces vectoriels', count: 2);

      await app.open(tester, Routes.chooseCoursesToReview(subject));
      // The list only builds the rows near the visible part.
      await tester.dragUntilVisible(
        find.text('Espaces vectoriels'),
        find.byType(CustomScrollView).last,
        const Offset(0, -60),
      );
      final handle = tester.ensureSemantics();
      await tapAndSettle(tester, find.text('Espaces vectoriels'));
      expect(
        tester.getSemantics(find.text('Espaces vectoriels')),
        isSemantics(isChecked: true, hasTapAction: true),
      );
      handle.dispose();
      expect(find.text('Réviser 2 fiches').hitTestable(), findsOneWidget);

      await app.open(tester, Routes.courseReader(subject, course));
      expect(find.byTooltip('Réviser ce cours'), findsOneWidget);

      await app.open(tester, Routes.cards);
      await tapAndSettle(tester, find.text('Algèbre linéaire'));
      final button = find.byTooltip('Réviser ce cours').last;
      await tester.ensureVisible(button);
      await tester.pumpAndSettle();
      expect(tester.getSize(button).shortestSide, greaterThanOrEqualTo(48));

      await app.settings.setNewCardsPerDay(0);
      await app.open(tester, Routes.reviewCourses(subject, [course]));
      expect(find.text(_limitReached), findsOneWidget);
      await app.close(tester);
    });
  }
}
