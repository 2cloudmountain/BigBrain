import 'dart:async';

import 'package:big_brain/data/repositories/browsing_memory_repository.dart';
import 'package:big_brain/data/repositories/course_repository.dart';
import 'package:big_brain/data/repositories/subject_repository.dart';
import 'package:big_brain/domain/models/course_summary.dart';
import 'package:big_brain/domain/models/document_kind.dart';
import 'package:big_brain/routing/router.dart';
import 'package:big_brain/ui/core/design/app_colors.dart';
import 'package:big_brain/ui/core/design/app_sizes.dart';
import 'package:big_brain/ui/core/design/art_panel.dart';
import 'package:big_brain/ui/core/design/colored_header.dart';
import 'package:big_brain/ui/core/design/poster_message.dart';
import 'package:big_brain/ui/core/design/reading_row.dart';
import 'package:big_brain/ui/core/design/status_line.dart';
import 'package:big_brain/ui/core/theme.dart';
import 'package:big_brain/ui/courses/course_kind_dialog.dart';
import 'package:big_brain/ui/courses/courses_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../helpers/test_app.dart';

void main() {
  testWidgets('loading and error states follow DESIGN.md', (tester) async {
    final controller = StreamController<List<CourseSummary>>();
    addTearDown(controller.close);
    final app = TestApp();
    final subjectId = await app.subjects.addSubject('Topologie');

    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<CourseRepository>.value(
            value: _FakeCourseRepository(controller.stream),
          ),
          Provider<SubjectRepository>.value(value: app.subjects),
          Provider<BrowsingMemoryRepository>.value(value: app.memory),
        ],
        child: MaterialApp(
          theme: lightTheme,
          home: CoursesScreen(subjectId: subjectId),
        ),
      ),
    );
    await tester.pump();

    // Subject id is known immediately: colored header + StatusRing on paper.
    final header = tester.widget<ColoredHeader>(find.byType(ColoredHeader));
    expect(header.artIndex, subjectId);
    expect(header.flatColor, ArtPanel.flatColorFor(subjectId));
    expect(find.byType(StatusRing), findsOneWidget);

    // Error state uses Template F PosterMessage with error frieze.
    controller.addError(Exception('boom'));
    await tester.pump();
    expect(find.byType(PosterMessage), findsOneWidget);
    expect(find.byType(ArtFrieze), findsOneWidget);
    expect(find.text('Impossible de lire les cours.'), findsOneWidget);

    await app.close(tester);
  });

  testWidgets('deletes a course only after confirmation', (tester) async {
    // Small phone, very large text.
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final app = TestApp();
    final subjectId = await app.subjects.addSubject('Analyse');
    await app.addCourse(subjectId, 'Suites', count: 2);
    await app.open(tester, Routes.subjectCourses(subjectId));

    Future<void> chooseDelete() async {
      await tester.ensureVisible(find.byTooltip('Options'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Options'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Supprimer'));
      await tester.pumpAndSettle();
    }

    await chooseDelete();
    expect(find.textContaining('Cette action est définitive'), findsOneWidget);
    await tester.tap(find.text('Annuler'));
    await tester.pumpAndSettle();
    expect(find.text('Suites'), findsOneWidget);

    await chooseDelete();
    await tester.tap(find.widgetWithText(FilledButton, 'Supprimer'));
    await tester.pumpAndSettle();
    expect(
      find.text('Ce dossier est vide.\nAjoutez un cours ou un dossier.'),
      findsOneWidget,
    );
    expect(await app.db.select(app.db.cards).get(), isEmpty);
    await app.close(tester);
  });

  testWidgets('renames a course from its menu, also in its text', (
    tester,
  ) async {
    final app = TestApp();
    final subject = await app.subjects.addSubject('Algèbre');
    await app.courses.addCourse(
      subjectId: subject,
      title: 'Groupes',
      content: '# Groupes\n\nTexte',
    );
    await app.open(tester, Routes.subjectCourses(subject));

    await tester.tap(find.byTooltip('Options'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Renommer'));
    await tester.pumpAndSettle();
    expect(find.text('Titre du cours'), findsOneWidget);

    await tester.enterText(find.byType(TextField), ' ');
    await tester.tap(find.widgetWithText(FilledButton, 'Renommer'));
    await tester.pumpAndSettle();
    expect(find.text('Le titre ne peut pas être vide.'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'Anneaux');
    await tester.tap(find.widgetWithText(FilledButton, 'Renommer'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('Anneaux'), findsOneWidget);
    expect(
      (await app.db.select(app.db.courses).get()).single.content,
      '# Anneaux\n\nTexte',
    );
    await app.close(tester);
  });

  for (final (label, size, textScale) in [
    ('phone', const Size(393, 852), 1.0),
    ('small phone, very large text', const Size(320, 568), 2.0),
    ('landscape', const Size(740, 360), 1.0),
  ]) {
    testWidgets('type of a document, from its menu: $label', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = textScale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final app = TestApp();
      final subject = await app.subjects.addSubject('Analyse');
      final id = await app.addCourse(subject, 'Examen de janvier', count: 1);
      await app.open(tester, Routes.subjectCourses(subject));
      final row = find.widgetWithText(ReadingRow, 'Examen de janvier');
      Finder inRow(String text) =>
          find.descendant(of: row, matching: find.text(text));

      Future<void> openDialog() async {
        await tester.ensureVisible(find.byTooltip('Options'));
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Options'));
        await tester.pumpAndSettle();
        await tester.ensureVisible(find.text('Changer le type'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Changer le type'));
        await tester.pumpAndSettle();
      }

      Finder choice(String name) => find.descendant(
        of: find.byType(CourseKindDialog),
        matching: find.widgetWithText(ReadingRow, name),
      );
      void expectChecked(String name) {
        expect(find.byIcon(Icons.check), findsOneWidget);
        expect(
          find.descendant(of: choice(name), matching: find.byIcon(Icons.check)),
          findsOneWidget,
        );
      }

      Future<void> choose(String name) async {
        await tester.ensureVisible(choice(name));
        await tester.pumpAndSettle();
        await tester.tap(choice(name));
        await tester.pumpAndSettle();
      }

      // A course does not say what it is.
      expect(inRow('Cours'), findsNothing);
      await openDialog();
      expect(find.text('Type de document'), findsOneWidget);
      expect(
        find.text(
          'Le texte et les fiches de «\u00A0Examen de janvier\u00A0» ne '
          'changent pas.',
        ),
        findsOneWidget,
      );
      expectChecked('Cours');
      await choose('Annale');
      expect(find.byType(CourseKindDialog), findsNothing);
      expect(inRow('Annale'), findsOneWidget);
      expect((await app.courses.getCourse(id)).kind, DocumentKind.exam);

      await openDialog();
      expectChecked('Annale');
      await choose('TD');
      expect(inRow('TD'), findsOneWidget);
      expect(inRow('Annale'), findsNothing);

      // Given up, then a course again.
      await openDialog();
      await tester.ensureVisible(find.text('Annuler'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Annuler'));
      await tester.pumpAndSettle();
      expect(inRow('TD'), findsOneWidget);
      await openDialog();
      await choose('Cours');
      expect(inRow('TD'), findsNothing);
      expect(inRow('Cours'), findsNothing);
      expect(await app.db.select(app.db.cards).get(), hasLength(1));
      expect(tester.takeException(), isNull);
      await app.close(tester);
    });
  }

  testWidgets('type of a document: a screen reader says which one is chosen', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      MaterialApp(
        theme: lightTheme,
        home: const CourseKindDialog(
          CourseSummary(
            id: 1,
            subjectId: 1,
            title: 'Examen',
            kind: DocumentKind.exam,
          ),
        ),
      ),
    );
    for (final (name, isSelected) in [
      ('Cours', false),
      ('Annale', true),
      ('TD', false),
    ]) {
      expect(
        tester.getSemantics(find.text(name)),
        isSemantics(isSelected: isSelected, hasTapAction: true),
      );
    }
    semantics.dispose();
  });

  testWidgets('empty state keeps subject header and shows message on paper', (
    tester,
  ) async {
    final app = TestApp();
    final subjectId = await app.subjects.addSubject('Probabilités');
    await app.open(tester, Routes.subjectCourses(subjectId));

    final header = tester.widget<ColoredHeader>(find.byType(ColoredHeader));
    expect(header.title, 'Probabilités');
    expect(header.artIndex, subjectId);
    expect(header.flatColor, ArtPanel.flatColorFor(subjectId));
    expect(
      find.text('Ce dossier est vide.\nAjoutez un cours ou un dossier.'),
      findsOneWidget,
    );

    await app.close(tester);
  });

  testWidgets('wide window uses 380 dp left header column', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final app = TestApp();
    final subjectId = await app.subjects.addSubject('Algèbre linéaire');
    await app.addCourse(subjectId, 'Espaces vectoriels');
    await app.addCourse(subjectId, 'Applications linéaires');
    await app.open(tester, Routes.subjectCourses(subjectId));

    final header = tester.widget<ColoredHeader>(find.byType(ColoredHeader));
    expect(header.isWideColumn, isTrue);
    expect(
      tester.getSize(find.byType(ColoredHeader)).width,
      AppSizes.wideHeaderWidth,
    );
    expect(
      tester.getSize(find.byType(ArtPanel)),
      const Size(AppSizes.wideHeaderWidth, AppSizes.wideHeaderWidth),
    );
    expect(find.byType(ReadingRow), findsNWidgets(2));

    await app.close(tester);
  });

  for (final (label, size, textScale, brightness) in [
    ('320x568 @ 200% light', const Size(320, 568), 2.0, Brightness.light),
    ('320x568 @ 200% dark', const Size(320, 568), 2.0, Brightness.dark),
    ('740x360 landscape light', const Size(740, 360), 1.0, Brightness.light),
    ('393x852 phone dark', const Size(393, 852), 1.0, Brightness.dark),
    ('1280x800 wide dark', const Size(1280, 800), 1.0, Brightness.dark),
  ]) {
    testWidgets('courses screen fits without overflow: $label', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = textScale;
      tester.platformDispatcher.platformBrightnessTestValue = brightness;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);

      final app = TestApp();
      final subjectId = await app.subjects.addSubject(
        'Topologie et géométrie différentielle',
      );
      await app.addCourse(subjectId, 'Espaces métriques et topologiques');
      await app.addCourse(subjectId, 'Compacité et connexité');
      await app.open(tester, Routes.subjectCourses(subjectId));

      final expectedColors = brightness == Brightness.dark
          ? AppColors.dark
          : AppColors.light;
      final scaffold = tester.widget<Scaffold>(find.byType(Scaffold).last);
      expect(scaffold.backgroundColor, expectedColors.paper);
      expect(find.byType(ColoredHeader), findsOneWidget);
      // On a small screen, the second course is further down the list.
      final list = find
          .ancestor(
            of: find.byType(ReadingRow).first,
            matching: find.byType(Scrollable),
          )
          .first;
      for (final title in [
        'Compacité et connexité',
        'Espaces métriques et topologiques',
      ]) {
        final row = find.widgetWithText(ReadingRow, title);
        await tester.scrollUntilVisible(row, 100, scrollable: list);
        expect(row, findsOneWidget);
      }
      expect(tester.takeException(), isNull);

      await app.close(tester);
    });
  }
}

class _FakeCourseRepository implements CourseRepository {
  _FakeCourseRepository(this._stream);

  final Stream<List<CourseSummary>> _stream;

  @override
  Stream<List<CourseSummary>> watchAllCourses() => _stream;

  @override
  Stream<Set<int>> watchCoursesWithCards() => const Stream.empty();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
