import 'package:big_brain/data/repositories/backup_repository.dart';
import 'package:big_brain/data/services/background/generation_background.dart';
import 'package:big_brain/routing/notification_taps.dart';
import 'package:big_brain/routing/router.dart';
import 'package:big_brain/ui/core/design/app_colors.dart';
import 'package:big_brain/ui/core/design/colored_header.dart';
import 'package:big_brain/ui/core/design/folder_row.dart';
import 'package:big_brain/ui/core/design/giant_word.dart';
import 'package:big_brain/ui/core/design/subject_band.dart';
import 'package:big_brain/ui/courses/resume_row.dart';
import 'package:big_brain/ui/subjects/subject_options_menu.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/test_app.dart';

/// The folders that unfold in place, and what the app remembers.
void main() {
  late TestApp app;
  late int year;
  late int semester;
  late int analysis;
  late int chapter;
  late int limits;
  late int drawing;

  /// L1 / S1 / Analyse / Chapitre 1 / Limites, and Dessin, an empty subject.
  Future<void> fill() async {
    app = TestApp();
    year = await app.subjects.addSubject('L1');
    semester = await app.subjects.addSubject('S1', parentId: year);
    analysis = await app.subjects.addSubject('Analyse', parentId: semester);
    chapter = await app.subjects.addSubject('Chapitre 1', parentId: analysis);
    drawing = await app.subjects.addSubject('Dessin');
    limits = await app.addCourse(chapter, 'Limites');
  }

  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Future<void> back(WidgetTester tester) async {
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
  }

  final root = find.byType(GiantWord);
  Finder screenOf(String name) => find.widgetWithText(ColoredHeader, name);

  /// The title in the "Reprendre" row, or null if it is hidden.
  String? resumed(WidgetTester tester) {
    final rows = tester.widgetList<ResumeRow>(find.byType(ResumeRow));
    return rows.isEmpty ? null : rows.single.course.title;
  }

  Finder menuOf(String folder) => find.byWidgetPredicate(
    (widget) => widget is SubjectOptionsMenu && widget.subject.name == folder,
  );

  List<String> choices(WidgetTester tester) => [
    for (final item in tester.widgetList<PopupMenuItem<Object?>>(
      find.byWidgetPredicate((widget) => widget is PopupMenuItem),
    ))
      (item.child! as Text).data!,
  ];

  testWidgets('a year unfolds, its semester opens its screen, the rest '
      'unfolds there', (tester) async {
    await fill();
    await app.open(tester, Routes.courses);
    expect(find.text('S1'), findsNothing);
    await tap(tester, find.text('L1'));
    expect(root, findsOneWidget);
    expect(find.byIcon(Icons.chevron_right), findsOneWidget);

    await tap(tester, find.text('S1'));
    expect(screenOf('S1'), findsOneWidget);
    await tap(tester, find.text('Analyse'));
    await tap(tester, find.text('Chapitre 1'));
    expect(screenOf('S1'), findsOneWidget);
    await tap(tester, find.text('Limites'));
    expect(findMarkdown('Texte de Limites'), findsOneWidget);

    await back(tester);
    expect(screenOf('S1'), findsOneWidget);
    // Folds again.
    await tap(tester, find.text('Analyse'));
    expect(find.text('Chapitre 1'), findsNothing);
    await back(tester);
    expect(root, findsOneWidget);
    expect(find.text('S1'), findsOneWidget);
    await app.close(tester);
  });

  testWidgets('a semester at the root opens its screen', (tester) async {
    app = TestApp();
    await app.subjects.addSubject('Semestre 1');
    await app.open(tester, Routes.courses);
    expect(find.byIcon(Icons.expand_more), findsNothing);
    await tap(tester, find.byType(SubjectBand));
    expect(screenOf('Semestre 1'), findsOneWidget);
    await app.close(tester);
  });

  testWidgets('an empty subject says it; a course of the root returns to it', (
    tester,
  ) async {
    await fill();
    await app.open(tester, Routes.courses);
    await tap(tester, find.text('Dessin'));
    expect(find.text('Ce dossier est vide.'), findsOneWidget);

    await app.addCourse(drawing, 'Perspective');
    await tester.pumpAndSettle();
    expect(find.text('Ce dossier est vide.'), findsNothing);
    await tap(tester, find.text('Perspective'));
    // Its cards open under it: back to the course, then to the root.
    await tap(tester, find.byTooltip('Fiches de ce cours'));
    expect(findMarkdown('Texte de Perspective'), findsNothing);
    await back(tester);
    expect(findMarkdown('Texte de Perspective'), findsOneWidget);
    await back(tester);
    expect(root, findsOneWidget);
    await app.close(tester);
  });

  testWidgets('the menus: everything in each folder, at each level', (
    tester,
  ) async {
    await fill();
    for (final id in [year, analysis, chapter]) {
      app.memory.setFolderOpen(id, isOpen: true);
    }
    const all = [
      'Nouveau cours ici',
      'Nouveau dossier',
      'Importer des notes',
      'Réviser',
      'Exporter vers Obsidian',
      'Renommer',
      'Déplacer',
      'Supprimer',
    ];
    for (final (location, names) in [
      (Routes.courses, ['L1', 'S1']),
      (Routes.subjectCourses(semester), ['Analyse', 'Chapitre 1']),
    ]) {
      await app.open(tester, location);
      for (final name in names) {
        await tap(tester, menuOf(name));
        expect(choices(tester), all, reason: name);
        await back(tester);
      }
    }
    // The course, deep inside the folder.
    await tap(tester, find.byTooltip('Options').last);
    expect(choices(tester), [
      'Réviser',
      'Créer les fiches',
      'Exporter en Markdown',
      'Renommer',
      'Déplacer',
      'Changer le type',
      'Supprimer',
    ]);
    await tap(tester, find.text('Renommer'));
    await tester.enterText(find.byType(TextField), 'Limites finies');
    await tap(tester, find.widgetWithText(FilledButton, 'Renommer'));
    expect(find.text('Limites finies'), findsOneWidget);
    await app.close(tester);
  });

  testWidgets('adds a folder and a course in a folder that only unfolds', (
    tester,
  ) async {
    await fill();
    await app.open(tester, Routes.courses);
    await tap(tester, menuOf('Dessin'));
    await tap(tester, find.text('Nouveau dossier'));
    await tester.enterText(find.byType(TextField), 'Croquis');
    await tap(tester, find.text('Créer'));
    // Unfolded, to show it.
    expect(find.text('Croquis'), findsOneWidget);

    await tap(tester, menuOf('Croquis'));
    await tap(tester, find.text('Nouveau cours ici'));
    expect(find.text('Croquis'), findsOneWidget);
    expect(find.text('Dessin'), findsOneWidget);
    await back(tester);
    await tap(tester, menuOf('Croquis'));
    await tap(tester, find.text('Importer des notes'));
    expect(root, findsNothing);
    await back(tester);
    expect(root, findsOneWidget);
    await app.close(tester);
  });

  testWidgets('a part of the path that only unfolds is shown unfolded', (
    tester,
  ) async {
    await fill();
    await app.open(tester, Routes.subjectCourses(semester));
    await tap(tester, find.widgetWithText(TextButton, 'L1'));
    expect(root, findsOneWidget);
    expect(find.text('S1'), findsOneWidget);

    await app.open(tester, Routes.subjectCourses(chapter));
    await tap(tester, find.widgetWithText(TextButton, 'Analyse'));
    expect(screenOf('S1'), findsOneWidget);
    expect(find.text('Chapitre 1'), findsOneWidget);
    await app.close(tester);
  });

  testWidgets('Reprendre: hidden, then follows the course, from both screens', (
    tester,
  ) async {
    await fill();
    await app.open(tester, Routes.courses);
    expect(resumed(tester), isNull);
    await app.open(tester, Routes.courseReader(semester, limits));
    await back(tester);
    expect(resumed(tester), 'Limites');
    final row = tester.getRect(find.byType(ResumeRow));
    expect(row.top, tester.getRect(find.byType(ColoredHeader)).bottom);
    expect(row.bottom, tester.getRect(find.byType(FolderRow)).top);

    // From the screen of the folder, then from the root.
    await tap(tester, find.byType(ResumeRow));
    expect(findMarkdown('Texte de Limites'), findsOneWidget);
    await back(tester);
    expect(screenOf('S1'), findsOneWidget);
    await back(tester);
    expect(resumed(tester), 'Limites');
    await tap(tester, find.byType(ResumeRow));
    expect(findMarkdown('Texte de Limites'), findsOneWidget);
    await back(tester);
    expect(root, findsOneWidget);

    await app.courses.renameCourse(limits, 'Limites finies');
    await tester.pumpAndSettle();
    expect(resumed(tester), 'Limites finies');
    await app.courses.deleteCourse(limits);
    await tester.pumpAndSettle();
    expect(resumed(tester), isNull);
    await app.close(tester);
  });

  testWidgets('a cold start opens the last folder screen, as it was', (
    tester,
  ) async {
    await fill();
    await app.open(tester, Routes.courses);
    await tap(tester, find.text('L1'));
    await tap(tester, find.text('S1'));
    await tap(tester, find.text('Analyse'));
    await tap(tester, find.text('Chapitre 1'));
    await tap(tester, find.text('Limites'));

    await app.restart(tester);
    expect(screenOf('S1'), findsOneWidget);
    expect(resumed(tester), 'Limites');
    expect(find.text('Limites'), findsNWidgets(2));
    await back(tester);
    expect(root, findsOneWidget);
    expect(find.text('S1'), findsOneWidget);

    // Left from the root: starts on the root.
    await app.restart(tester);
    expect(root, findsOneWidget);
    await app.close(tester);
  });

  testWidgets('another tab does not change the remembered folder', (
    tester,
  ) async {
    await fill();
    await app.open(tester, Routes.subjectCourses(semester));
    await tap(tester, find.text('Réglages'));
    await tap(tester, find.text('Cours'));
    expect(screenOf('S1'), findsOneWidget);
    await tap(tester, find.text('Fiches'));
    await app.restart(tester);
    expect(screenOf('S1'), findsOneWidget);
    await app.close(tester);
  });

  testWidgets('a remembered folder that is gone, or only unfolds: the root', (
    tester,
  ) async {
    await fill();
    await app.open(tester, Routes.subjectCourses(semester));
    await app.subjects.renameSubject(semester, 'Algèbre');
    await app.restart(tester);
    expect(root, findsOneWidget);

    await app.subjects.renameSubject(semester, 'S1');
    await app.open(tester, Routes.subjectCourses(semester));
    await app.subjects.deleteSubject(semester);
    await app.restart(tester);
    expect(root, findsOneWidget);
    await app.close(tester);
  });

  testWidgets('a start from a notification goes before the remembered folder', (
    tester,
  ) async {
    await fill();
    await app.open(tester, Routes.subjectCourses(semester));
    await app.restart(tester);
    expect(screenOf('S1'), findsOneWidget);
    await NotificationTaps(
      router: router,
      generations: app.generations,
      courses: app.courses,
    ).open((target: GenerationTapTarget.courses, generationId: 0));
    await tester.pumpAndSettle();
    expect(root, findsOneWidget);
    await app.close(tester);
  });

  testWidgets('a restored backup clears the memory', (tester) async {
    await fill();
    await app.open(tester, Routes.courseReader(semester, limits));
    app.memory.setFolderOpen(analysis, isOpen: true);
    final backups = BackupRepository(
      app.db,
      app.backupFiles,
      memory: app.memory,
    );
    await backups.restore(
      Backup(
        exportedAt: DateTime.utc(2027),
        subjects: await app.db.select(app.db.subjects).get(),
        courses: const [],
        cards: const [],
        reviews: const [],
      ),
    );
    final memory = app.memory.current.value;
    expect(memory.openFolders, isEmpty);
    expect((memory.folderId, memory.courseId), (null, null));
    await app.close(tester);
  });

  testWidgets('wide window: a poster opens the screen, folders unfold in it', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await fill();
    app.memory.setLastCourse(limits);
    await app.open(tester, Routes.courses);
    expect(resumed(tester), 'Limites');
    await tap(tester, find.widgetWithText(SubjectPoster, 'L1'));
    expect(screenOf('L1'), findsOneWidget);
    await tap(tester, find.widgetWithText(FolderRow, 'S1'));
    expect(screenOf('S1'), findsOneWidget);
    await tap(tester, find.text('Analyse'));
    expect(find.text('Chapitre 1'), findsOneWidget);
    // The screen of L1 is skipped.
    await back(tester);
    expect(root, findsOneWidget);
    await app.close(tester);
  });

  testWidgets('screen readers know what unfolds, and what opens', (
    tester,
  ) async {
    await fill();
    final handle = tester.ensureSemantics();
    await app.open(tester, Routes.courses);
    expect(
      tester.getSemantics(find.text('L1')),
      isSemantics(
        label: 'L1',
        isButton: true,
        hasTapAction: true,
        hasExpandedState: true,
        isExpanded: false,
      ),
    );
    await tap(tester, find.text('L1'));
    expect(
      tester.getSemantics(find.text('L1')),
      isSemantics(hasExpandedState: true, isExpanded: true),
    );
    expect(
      tester.getSemantics(find.text('S1')),
      isSemantics(
        label: 'S1',
        isButton: true,
        hasTapAction: true,
        hasExpandedState: false,
      ),
    );
    await tap(tester, find.text('S1'));
    expect(
      tester.getSemantics(find.text('Analyse')),
      isSemantics(
        label: 'Analyse',
        isButton: true,
        hasTapAction: true,
        hasExpandedState: true,
        isExpanded: false,
      ),
    );
    handle.dispose();
    await app.close(tester);
  });

  for (final (size, textScale, brightness) in [
    (const Size(320, 568), 2.0, Brightness.dark),
    (const Size(740, 360), 1.0, Brightness.light),
    (const Size(360, 800), 1.0, Brightness.dark),
  ]) {
    testWidgets('fits, without animations: $size x$textScale $brightness', (
      tester,
    ) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = textScale;
      tester.platformDispatcher.platformBrightnessTestValue = brightness;
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearAllTestValues);
      await fill();
      app.memory.setLastCourse(limits);
      for (final id in [year, analysis, chapter]) {
        app.memory.setFolderOpen(id, isOpen: true);
      }
      await app.open(tester, Routes.courses);
      expect(tester.takeException(), isNull);
      await app.open(tester, Routes.subjectCourses(semester));
      await tester.scrollUntilVisible(
        find.byIcon(Icons.article_outlined).hitTestable(),
        60,
        scrollable: find.byType(Scrollable).first,
      );
      expect(tester.takeException(), isNull);
      // The unfolded part is on paper, in both themes.
      final colors = brightness == Brightness.dark
          ? AppColors.dark
          : AppColors.light;
      expect(
        tester.widget<Icon>(find.byIcon(Icons.article_outlined)).color,
        colors.ink,
      );
      await app.close(tester);
    });
  }
}
