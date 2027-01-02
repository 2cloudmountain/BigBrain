import 'dart:async';
import 'dart:io';

import 'package:big_brain/app.dart';
import 'package:big_brain/data/repositories/card_repository.dart';
import 'package:big_brain/data/repositories/course_repository.dart';
import 'package:big_brain/data/repositories/subject_repository.dart';
import 'package:big_brain/data/services/database/app_database.dart';
import 'package:big_brain/domain/models/card_draft.dart';
import 'package:big_brain/domain/models/card_type.dart';
import 'package:big_brain/domain/models/course.dart';
import 'package:big_brain/domain/scheduling/scheduler.dart';
import 'package:big_brain/domain/scheduling/fsrs_scheduler.dart';
import 'package:big_brain/routing/router.dart';
import 'package:big_brain/ui/core/design/app_sizes.dart';
import 'package:big_brain/ui/core/design/art_panel.dart';
import 'package:big_brain/ui/core/design/collapsed_bar.dart';
import 'package:big_brain/ui/core/design/colored_header.dart';
import 'package:big_brain/ui/core/design/poster_message.dart';
import 'package:big_brain/ui/core/design/status_line.dart';
import 'package:big_brain/ui/core/markdown/markdown_blocks.dart';
import 'package:big_brain/ui/core/markdown/math_markdown.dart';
import 'package:drift/drift.dart' show DatabaseConnection;
import 'package:drift/native.dart';
import 'package:flutter/rendering.dart' show RenderSliverList;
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
  testWidgets('only cards were made: says so, and opens them', (tester) async {
    final app = TestApp();
    final subject = await app.subjects.addSubject('Analyse');
    final course = await app.courses.addCourse(
      subjectId: subject,
      title: 'Suites',
      content: '',
    );
    await app.open(tester, Routes.courseReader(subject, course));
    expect(find.textContaining('Pas de texte ici'), findsOneWidget);
    await tester.tap(find.text('Voir les fiches'));
    await tester.pumpAndSettle();
    expect(router.state.uri.path, Routes.courseCards(subject, course));
    await app.close(tester);
  });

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
            Provider<Scheduler>.value(value: const FsrsScheduler()),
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

  testWidgets('loading hides colored header until subject id is known, '
      'and error shows Template F PosterMessage', (tester) async {
    final db = AppDatabase(
      DatabaseConnection(
        NativeDatabase.memory(),
        closeStreamsSynchronously: true,
      ),
    );
    final subjects = SubjectRepository(db);
    final courses = _DelayedCourseRepository(db);
    final cards = CardRepository(db);
    final subjectId = await subjects.addSubject('Algèbre');
    final courseId = await courses.addCourse(
      subjectId: subjectId,
      title: 'Groupes',
      content: 'Contenu.',
    );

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

    router.go(Routes.courseReader(subjectId, courseId));
    await tester.pump();
    await tester.pump();

    // No colored header before subjectId is loaded (prevents color flash).
    expect(find.byType(ColoredHeader), findsNothing);
    expect(find.byType(StatusRing), findsOneWidget);

    courses.gate.complete();
    await tester.pumpAndSettle();

    final header = tester.widget<ColoredHeader>(find.byType(ColoredHeader));
    expect(header.artIndex, subjectId);
    expect(header.flatColor, ArtPanel.flatColorFor(subjectId));

    // Missing course -> Template F error state with disabled cards button.
    router.go(Routes.courseReader(subjectId, 9999));
    await tester.pumpAndSettle();
    expect(find.byType(PosterMessage), findsOneWidget);
    expect(find.byType(ArtFrieze), findsOneWidget);
    expect(find.text('Impossible de lire ce cours.'), findsOneWidget);
    final disabledButton = tester.widget<IconButton>(
      find.ancestor(
        of: find.byTooltip('Fiches de ce cours'),
        matching: find.byType(IconButton),
      ),
    );
    expect(disabledButton.onPressed, isNull);

    await tester.pumpWidget(const SizedBox());
    await db.close();
  });

  testWidgets(
    'long course collapses colored header into 64 dp bar without jump',
    (tester) async {
      tester.view.physicalSize = const Size(393, 852);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final app = TestApp();
      final subjectId = await app.subjects.addSubject('Algèbre');
      final courseId = await app.courses.addCourse(
        subjectId: subjectId,
        title: 'Théorie des groupes',
        content: File('assets/examples/course.md').readAsStringSync(),
      );
      await app.open(tester, Routes.courseReader(subjectId, courseId));

      final scrollable = tester.state<ScrollableState>(
        find.byType(Scrollable).first,
      );
      final initialMaxExtent = scrollable.position.maxScrollExtent;

      expect(find.byType(CollapsedBar), findsNothing);

      // Scroll past the colored header: 64 dp CollapsedBar appears with the
      // same flat color and keeps maxScrollExtent constant.
      scrollable.position.jumpTo(400);
      await tester.pumpAndSettle();

      expect(scrollable.position.maxScrollExtent, initialMaxExtent);
      expect(find.byType(CollapsedBar), findsOneWidget);
      final bar = tester.widget<CollapsedBar>(find.byType(CollapsedBar));
      expect(bar.flatColor, ArtPanel.flatColorFor(subjectId));
      expect(bar.title, 'Théorie des groupes');
      expect(find.byTooltip('Fiches de ce cours'), findsOneWidget);

      // Scroll back to top: CollapsedBar disappears cleanly.
      scrollable.position.jumpTo(0);
      await tester.pumpAndSettle();
      expect(find.byType(CollapsedBar), findsNothing);

      await app.close(tester);
    },
  );

  testWidgets(
    'short course and short landscape viewport keep no collapsed bar',
    (tester) async {
      tester.view.physicalSize = const Size(740, 360);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);

      final app = TestApp();
      final subjectId = await app.subjects.addSubject('Algèbre');
      final courseId = await app.courses.addCourse(
        subjectId: subjectId,
        title: 'Théorie des groupes',
        content: File('assets/examples/course.md').readAsStringSync(),
      );
      await app.open(tester, Routes.courseReader(subjectId, courseId));

      final scrollable = tester.state<ScrollableState>(
        find.byType(Scrollable).first,
      );
      scrollable.position.jumpTo(400);
      await tester.pumpAndSettle();
      expect(find.byType(CollapsedBar), findsNothing);

      await app.close(tester);
    },
  );

  testWidgets('wide window uses 380 dp left column and fits sample course', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final app = TestApp();
    final subjectId = await app.subjects.addSubject('Algèbre');
    final courseId = await app.courses.addCourse(
      subjectId: subjectId,
      title: 'Théorie des groupes',
      content: File('assets/examples/course.md').readAsStringSync(),
    );
    await app.open(tester, Routes.courseReader(subjectId, courseId));

    final header = tester.widget<ColoredHeader>(find.byType(ColoredHeader));
    expect(header.isWideColumn, isTrue);
    expect(
      tester.getSize(find.byType(ColoredHeader)).width,
      AppSizes.wideHeaderWidth,
    );
    expect(find.byType(CollapsedBar), findsNothing);
    expect(tester.takeException(), isNull);

    await app.close(tester);
  });

  for (final (label, size, textScale, brightness) in [
    ('320x568 @ 200% light', const Size(320, 568), 2.0, Brightness.light),
    ('320x568 @ 200% dark', const Size(320, 568), 2.0, Brightness.dark),
    ('740x360 landscape dark', const Size(740, 360), 1.0, Brightness.dark),
    ('393x852 phone dark', const Size(393, 852), 1.0, Brightness.dark),
  ]) {
    testWidgets('course reader fits without overflow: $label', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = textScale;
      tester.platformDispatcher.platformBrightnessTestValue = brightness;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);

      final app = TestApp();
      final subjectId = await app.subjects.addSubject('Algèbre');
      final courseId = await app.courses.addCourse(
        subjectId: subjectId,
        title: 'Théorie des groupes',
        content: File('assets/examples/course.md').readAsStringSync(),
      );
      await app.open(tester, Routes.courseReader(subjectId, courseId));
      expect(tester.takeException(), isNull);
      await app.close(tester);
    });
  }

  testWidgets('scrolling never rebuilds the course text already drawn', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final content = File('assets/examples/course.md').readAsStringSync();
    final app = TestApp();
    final subjectId = await app.subjects.addSubject('Algèbre');
    final courseId = await app.courses.addCourse(
      subjectId: subjectId,
      title: 'Théorie des groupes',
      content: content,
    );
    await app.open(tester, Routes.courseReader(subjectId, courseId));

    // Only the blocks near the screen are drawn.
    final blocks = splitMarkdownBlocks(content);
    final texts = find.byType(MathMarkdown, skipOffstage: false);
    expect(
      tester.widgetList<MathMarkdown>(texts).map((text) => text.data),
      isNot(contains(blocks.last)),
    );

    // A rebuild would create a new MathMarkdown widget.
    final first = tester.widget(texts.first);
    final scrollable = tester.state<ScrollableState>(
      find.byType(Scrollable).first,
    );
    scrollable.position.jumpTo(400);
    await tester.pumpAndSettle();
    expect(find.byType(CollapsedBar), findsOneWidget);
    expect(identical(tester.widget(texts.first), first), isTrue);

    // The end of the course can be reached.
    for (var i = 0; i < 100 && scrollable.position.extentAfter > 0; i++) {
      scrollable.position.jumpTo(scrollable.position.maxScrollExtent);
      await tester.pump();
    }
    expect(
      tester.widgetList<MathMarkdown>(texts).map((text) => text.data),
      contains(blocks.last),
    );
    expect(tester.takeException(), isNull);

    await app.close(tester);
  });

  testWidgets('the course drawn by blocks has the height of the full text', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 60000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final content = File('assets/examples/course.md').readAsStringSync();
    final app = TestApp();
    final subjectId = await app.subjects.addSubject('Algèbre');
    final courseId = await app.courses.addCourse(
      subjectId: subjectId,
      title: 'Théorie des groupes',
      content: content,
    );
    // Tall window: every block is drawn.
    await app.open(tester, Routes.courseReader(subjectId, courseId));
    final list = find.byType(SliverList);
    final height = tester
        .renderObject<RenderSliverList>(list)
        .geometry!
        .scrollExtent;
    final theme = Theme.of(tester.element(list));
    await app.close(tester);

    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        home: Scaffold(
          body: SingleChildScrollView(
            child: Align(
              alignment: Alignment.topLeft,
              child: ConstrainedBox(
                constraints: const BoxConstraints(
                  maxWidth: AppSizes.maxReadingWidth,
                ),
                child: MathMarkdown(content),
              ),
            ),
          ),
        ),
      ),
    );
    expect(
      height,
      moreOrLessEquals(
        tester.getSize(find.byType(MathMarkdown).first).height,
        epsilon: 0.5,
      ),
    );
  });

  testWidgets('a callout opened by hand stays open far off screen, and the '
      'text does not jump on the way back', (tester) async {
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    Finder text(String text, {bool skipOffstage = true}) => find.textContaining(
      text,
      findRichText: true,
      skipOffstage: skipOffstage,
    );
    final app = TestApp();
    final subjectId = await app.subjects.addSubject('Algèbre');
    final courseId = await app.courses.addCourse(
      subjectId: subjectId,
      title: 'Groupes',
      content: [
        '> [!success]- Touché\n> Corps A.\n>\n${'> - ligne\n' * 10}',
        '> [!success]- Pas touché\n> Corps B.',
        for (var i = 0; i < 150; i++) 'Paragraphe $i.',
      ].join('\n\n'),
    );
    await app.open(tester, Routes.courseReader(subjectId, courseId));
    await tester.tap(text('Touché'), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(text('Corps A.'), findsOneWidget);

    final position = tester
        .state<ScrollableState>(find.byType(Scrollable).first)
        .position;
    position.jumpTo(5000);
    await tester.pumpAndSettle();
    // Only the callout that was touched is kept.
    expect(text('Corps A.', skipOffstage: false), findsOneWidget);
    expect(text('Pas touché', skipOffstage: false), findsNothing);

    // Back up step by step: each step moves the text by exactly that much.
    while (position.pixels > 0) {
      final before = position.pixels;
      final target = (before - 200).clamp(0.0, double.infinity);
      position.jumpTo(target);
      await tester.pump();
      expect(position.pixels, moreOrLessEquals(target, epsilon: 0.5));
    }
    await tester.pumpAndSettle();
    expect(text('Corps A.'), findsOneWidget);
    expect(text('Corps B.'), findsNothing);
    expect(tester.takeException(), isNull);

    await app.close(tester);
  });
}
