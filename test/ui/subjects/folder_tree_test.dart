import 'package:big_brain/routing/router.dart';
import 'package:big_brain/ui/core/design/check_row.dart';
import 'package:big_brain/ui/core/design/colored_header.dart';
import 'package:big_brain/ui/core/design/folder_row.dart';
import 'package:big_brain/ui/core/design/path_bar.dart';
import 'package:big_brain/ui/core/design/pick_field.dart';
import 'package:big_brain/ui/core/design/pick_row.dart';
import 'package:big_brain/ui/core/design/reading_row.dart';
import 'package:big_brain/ui/subjects/subject_options_menu.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/test_app.dart';
import '../../helpers/test_files.dart';

/// The folders inside other folders, on the real screens.
void main() {
  late TestApp app;
  late int year;
  late int analysis;
  late int sequences;

  /// Semestre 1 / Analyse / Suites, each with a course.
  Future<void> fill() async {
    app = TestApp();
    year = await app.subjects.addSubject('Semestre 1');
    analysis = await app.subjects.addSubject('Analyse', parentId: year);
    sequences = await app.subjects.addSubject('Suites', parentId: analysis);
    await app.addCourse(year, 'Programme');
    await app.addCourse(analysis, 'Limites', count: 2);
    await app.addCourse(sequences, 'Cauchy', count: 1);
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Finder title(String name) => find.widgetWithText(ColoredHeader, name);

  /// Name of the open folder (its path also contains names).
  String openFolder(WidgetTester tester) =>
      tester.widget<ColoredHeader>(find.byType(ColoredHeader)).title;

  List<String> pathOf(WidgetTester tester) => [
    for (final step in tester.widget<PathBar>(find.byType(PathBar)).steps)
      step.name,
  ];

  Finder inMenu(String choice) => find.descendant(
    of: find.byWidgetPredicate((widget) => widget is PopupMenuItem),
    matching: find.text(choice),
  );

  Future<void> choose(WidgetTester tester, Finder menu, String choice) async {
    await tap(tester, menu);
    // With a large text, the menu scrolls.
    await tester.ensureVisible(inMenu(choice));
    await tester.pumpAndSettle();
    await tap(tester, inMenu(choice));
  }

  final folderMenu = find.byTooltip('Options du dossier');

  testWidgets('down the tree, then back to each parent', (tester) async {
    await fill();
    await app.open(tester, Routes.courses);
    // Only the root is on the first screen.
    expect(find.text('Analyse'), findsNothing);

    await tap(tester, find.text('Semestre 1'));
    expect(pathOf(tester), ['Dossiers']);
    // The folders come before the courses.
    expect(
      tester.getTopLeft(find.byType(FolderRow)).dy,
      lessThan(tester.getTopLeft(find.byType(ReadingRow)).dy),
    );
    // The subjects and the chapters unfold in this screen.
    await tap(tester, find.text('Analyse'));
    await tap(tester, find.text('Suites'));
    expect(openFolder(tester), 'Semestre 1');

    // A course returns to this screen, still unfolded.
    await tap(tester, find.text('Cauchy'));
    expect(findMarkdown('Texte de Cauchy'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(openFolder(tester), 'Semestre 1');
    expect(find.text('Cauchy'), findsNWidgets(2)); // Also in "Reprendre".

    await tap(tester, find.byType(BackButton));
    expect(find.bySemanticsLabel('Dossiers'), findsOneWidget);

    // The screen of a chapter, opened by its address: the back button of
    // Android skips its subject, which only unfolds.
    await app.open(tester, Routes.subjectCourses(sequences));
    expect(openFolder(tester), 'Suites');
    expect(pathOf(tester), ['Dossiers', 'Semestre 1', 'Analyse']);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(openFolder(tester), 'Semestre 1');
    await app.close(tester);
  });

  testWidgets('each part of the path opens its folder', (tester) async {
    await fill();
    await app.open(tester, Routes.subjectCourses(sequences));
    await tap(tester, find.widgetWithText(TextButton, 'Semestre 1'));
    expect(openFolder(tester), 'Semestre 1');
    await tap(tester, find.widgetWithText(TextButton, 'Dossiers'));
    expect(title('Semestre 1'), findsNothing);
    expect(find.text('Semestre 1'), findsOneWidget);
    await app.close(tester);
  });

  testWidgets('creates and renames inside the open folder', (tester) async {
    await fill();
    await app.open(tester, Routes.subjectCourses(year));
    await tap(tester, find.byTooltip('Nouveau dossier'));
    await tester.enterText(find.byType(TextField), 'analyse');
    await tap(tester, find.text('Créer'));
    expect(
      find.text('Un dossier s’appelle déjà « analyse » ici.'),
      findsOneWidget,
    );
    await tester.enterText(find.byType(TextField), 'Algèbre');
    await tap(tester, find.text('Créer'));
    expect(find.widgetWithText(FolderRow, 'Algèbre'), findsOneWidget);

    await choose(tester, folderMenu, 'Renommer');
    await tester.enterText(find.byType(TextField), 'S1');
    await tap(tester, find.widgetWithText(FilledButton, 'Renommer'));
    expect(openFolder(tester), 'S1');
    await app.close(tester);
  });

  testWidgets('deleting the open folder says what is lost, then opens its '
      'parent', (tester) async {
    await fill();
    await app.open(tester, Routes.subjectCourses(analysis));
    await choose(tester, folderMenu, 'Supprimer');
    expect(
      find.text(
        '1 dossier, 2 cours et 3 fiches seront supprimés aussi. '
        'Cette action est définitive.',
      ),
      findsOneWidget,
    );
    await tap(tester, find.widgetWithText(FilledButton, 'Supprimer'));

    expect(openFolder(tester), 'Semestre 1');
    expect(find.byType(FolderRow), findsNothing);
    expect(find.text('Programme'), findsOneWidget);
    expect(await app.db.select(app.db.cards).get(), isEmpty);
    await app.close(tester);
  });

  testWidgets('moving a folder: never into itself or its content', (
    tester,
  ) async {
    await fill();
    final other = await app.subjects.addSubject('Semestre 2');
    await app.subjects.addSubject('analyse', parentId: other);
    await app.open(tester, Routes.subjectCourses(year));
    await choose(tester, find.byTooltip('Options').first, 'Déplacer');

    List<String> choices() => [
      for (final row in tester.widgetList<PickRow>(find.byType(PickRow)))
        row.title,
    ];
    expect(choices(), [
      'Aucun dossier parent',
      'Semestre 1',
      'Semestre 2',
      'analyse',
    ]);
    // It is already in Semestre 1: nothing to confirm yet.
    FilledButton confirm() => tester.widget(find.byType(FilledButton));
    expect(confirm().onPressed, isNull);

    // The name is taken there: the screen stays open.
    await tap(tester, find.text('Semestre 2'));
    await tap(tester, find.text('Déplacer ici'));
    expect(
      find.text('Un dossier s’appelle déjà « Analyse » ici.'),
      findsOneWidget,
    );
    await tap(tester, find.text('Aucun dossier parent'));
    await tap(tester, find.text('Déplacer ici'));

    expect(find.byType(PickRow), findsNothing);
    expect(find.byType(FolderRow), findsNothing);
    await tap(tester, find.byType(BackButton));
    expect(find.text('Analyse'), findsOneWidget);
    await app.close(tester);
  });

  testWidgets('moves a course; the root is not proposed', (tester) async {
    await fill();
    await app.open(tester, Routes.subjectCourses(analysis));
    await choose(tester, find.byTooltip('Options').last, 'Déplacer');
    expect(find.text('Aucun dossier parent'), findsNothing);
    await tap(tester, find.widgetWithText(PickRow, 'Suites'));
    await tap(tester, find.text('Déplacer ici'));
    expect(find.text('Limites'), findsNothing);
    await tap(tester, find.text('Suites'));
    expect(find.text('Limites'), findsOneWidget);
    await app.close(tester);
  });

  testWidgets('a new course goes into the open folder, or into another one', (
    tester,
  ) async {
    // High enough to show the whole form.
    tester.view.physicalSize = const Size(800, 1060);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await fill();
    app.picker.photos = [testPhoto(1)];
    await app.open(tester, Routes.subjectCourses(analysis));
    await tap(tester, find.text('Nouveau cours'));
    PickField field() => tester.widget(find.byType(PickField));
    expect((field().value, field().detail), ('Analyse', 'Semestre 1'));

    // A folder created in the picker goes into the selected one.
    await tap(tester, find.byType(PickField));
    await tap(tester, find.widgetWithText(PickRow, 'Suites'));
    await tap(tester, find.byTooltip('Nouveau dossier'));
    await tester.enterText(find.byType(TextField), 'Séries');
    await tap(tester, find.text('Créer'));
    await tap(tester, find.text('Choisir ce dossier'));
    expect(
      (field().value, field().detail),
      ('Séries', 'Semestre 1 / Analyse / Suites'),
    );

    await tap(tester, find.text('Galerie'));
    await tap(tester, find.text('Envoyer'));
    final generation = await app.db.select(app.db.generations).getSingle();
    final folder = await app.subjects.getSubject(generation.subjectId);
    expect((folder.name, folder.parentId), ('Séries', sequences));
    await app.close(tester);
  });

  testWidgets('Fiches tab: the folders unfold in place', (tester) async {
    await fill();
    await app.open(tester, Routes.cards);
    expect(find.text('Analyse'), findsNothing);
    await tap(tester, find.text('Semestre 1'));
    expect(find.text('Limites'), findsNothing);
    await tap(tester, find.text('Analyse'));
    expect(find.text('Limites'), findsOneWidget);
    expect(find.text('Cauchy'), findsNothing);
    // Once for the whole band.
    expect(find.text('Choisir des cours à réviser'), findsOneWidget);

    // The inner folder, with what it contains: 2 cards and 1 card.
    await tap(tester, find.byTooltip('Réviser ce dossier').first);
    expect(find.text('3 restantes'), findsOneWidget);
    await app.close(tester);
  });

  testWidgets('choosing courses: folder by folder, with their paths', (
    tester,
  ) async {
    await fill();
    await app.open(tester, Routes.chooseCoursesToReview(year));
    expect(
      [
        for (final row in tester.widgetList<CheckRow>(find.byType(CheckRow)))
          row.title,
      ],
      ['Cauchy', 'Limites', 'Programme'],
    );
    expect(find.text('Semestre 1 / Analyse / Suites'), findsOneWidget);
    await tester.ensureVisible(find.text('Cauchy'));
    await tester.pumpAndSettle();
    await tap(tester, find.text('Cauchy'));
    await tap(tester, find.text('Réviser 1 fiche'));
    expect(find.text('1 restante'), findsOneWidget);

    // Without folders inside, no path is needed.
    await app.open(tester, Routes.chooseCoursesToReview(sequences));
    expect(find.text('Semestre 1 / Analyse / Suites'), findsNothing);
    await app.close(tester);
  });

  testWidgets('a folder that does not exist: nothing can be done in it', (
    tester,
  ) async {
    app = TestApp();
    await app.open(tester, Routes.subjectCourses(999));
    expect(find.text('Ce dossier n’existe pas.'), findsOneWidget);
    expect(folderMenu, findsNothing);
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );
    await app.close(tester);
  });

  for (final (size, textScale) in [
    (const Size(320, 568), 2.0),
    (const Size(320, 568), 1.0),
    (const Size(740, 360), 1.0),
    (const Size(740, 360), 2.0),
    (const Size(1280, 800), 1.0),
  ]) {
    testWidgets('seven levels with long names fit: $size x$textScale', (
      tester,
    ) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = textScale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      app = TestApp();
      int? parentId;
      final ids = <int>[];
      for (var level = 1; level <= 7; level++) {
        parentId = await app.subjects.addSubject(
          'Géométrie différentielle et topologie, partie $level',
          parentId: parentId,
        );
        ids.add(parentId);
      }
      await app.addCourse(ids[5], 'Difféomorphismes locaux et globaux');

      // The folder screen, with a folder and a course.
      await app.open(tester, Routes.subjectCourses(ids[5]));
      expect(tester.takeException(), isNull);
      expect(find.byType(FolderRow, skipOffstage: false), findsOneWidget);
      // The path shows its end first: the parent can be tapped.
      final parent = find.widgetWithText(
        TextButton,
        'Géométrie différentielle et topologie, partie 5',
      );
      await tester.tapAt(
        tester.getRect(parent).centerRight - const Offset(20, 0),
      );
      await tester.pumpAndSettle();
      // No folder above has a screen: the root, unfolded down to this one.
      expect(find.byType(ColoredHeader), findsNothing);
      expect(app.memory.current.value.openFolders, ids.take(5).toSet());
      expect(tester.takeException(), isNull);

      // The first folder on its screen, unfolded down to the course.
      app.memory.setFolderOpen(ids[5], isOpen: true);
      await app.open(tester, Routes.subjectCourses(ids[0]));
      // On a small screen, the rows are below the header: scroll to the last.
      await tester.scrollUntilVisible(
        find.text('Difféomorphismes locaux et globaux').hitTestable(),
        80,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await app.open(tester, Routes.subjectCourses(ids[5]));
      expect(openFolder(tester), endsWith('partie 6'));

      // The picker, scrolled to the current folder.
      await choose(tester, folderMenu, 'Déplacer');
      expect(tester.takeException(), isNull);
      expect(find.byType(PickRow), findsNWidgets(6));
      expect(
        find
            .widgetWithText(
              PickRow,
              'Géométrie différentielle et topologie, partie 5',
            )
            .hitTestable(),
        findsOneWidget,
      );
      // The system back button: the header may have scrolled away.
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.byType(PickRow), findsNothing);

      // The Fiches tab, unfolded down to the third level.
      await app.open(tester, Routes.cards);
      for (var level = 1; level <= 3; level++) {
        final name = find.text(
          'Géométrie différentielle et topologie, partie $level',
        );
        await tester.ensureVisible(name);
        await tester.pumpAndSettle();
        await tap(tester, name);
      }
      expect(tester.takeException(), isNull);
      await app.close(tester);
    });
  }

  test('deletionWarning only mentions what exists', () {
    const end = 'Cette action est définitive.';
    for (final (subfolders, courses, cards, unfinishedCourses, text) in [
      (0, 0, 0, 0, end),
      (0, 1, 0, 0, '1 cours sera supprimé aussi. $end'),
      (0, 0, 0, 1, '1 cours en préparation sera supprimé aussi. $end'),
      (0, 0, 0, 2, '2 cours en préparation seront supprimés aussi. $end'),
      (0, 1, 1, 0, '1 cours et 1 fiche seront supprimés aussi. $end'),
      (
        2,
        7,
        84,
        1,
        '2 dossiers, 7 cours, 84 fiches et 1 cours en préparation seront '
            'supprimés aussi. $end',
      ),
    ]) {
      expect(
        deletionWarning((
          subfolders: subfolders,
          courses: courses,
          cards: cards,
          unfinishedCourses: unfinishedCourses,
        )),
        text,
      );
    }
  });

  testWidgets('"back" returns to the same place in the list', (tester) async {
    tester.view.physicalSize = const Size(400, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    app = TestApp();
    final year = await app.subjects.addSubject('Licence 1');
    for (var i = 10; i < 40; i++) {
      await app.subjects.addSubject('Semestre 1 ($i)', parentId: year);
    }
    double position() => Scrollable.of(
      tester.element(find.textContaining('Semestre 1 (').hitTestable().first),
    ).position.pixels;

    await app.open(tester, Routes.courses);
    await tester.pumpAndSettle();
    await tap(tester, find.text('Licence 1'));
    await tester.dragFrom(const Offset(390, 500), const Offset(0, -1200));
    await tester.pumpAndSettle();
    final before = position();
    expect(before, greaterThan(800));

    await tap(tester, find.textContaining('Semestre 1 (').hitTestable().first);
    expect(router.state.uri.path, isNot(Routes.courses));
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(router.state.uri.path, Routes.courses);
    expect(position(), before);
    await app.close(tester);
  });
}
