import 'dart:async';
import 'dart:io';

import 'package:big_brain/data/repositories/note_export_repository.dart';
import 'package:big_brain/routing/router.dart';
import 'package:big_brain/ui/core/design/app_colors.dart';
import 'package:big_brain/ui/core/design/colored_header.dart';
import 'package:big_brain/ui/core/design/reading_row.dart';
import 'package:big_brain/ui/core/design/status_line.dart';
import 'package:big_brain/ui/courses/courses_screen.dart';
import 'package:big_brain/ui/note_export/note_export_screen.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/test_app.dart';
import '../../helpers/test_files.dart';

const _longFolder =
    'Mathématiques fondamentales et applications : premier semestre '
    'intercontinental';
const _longCourse =
    'Suites / séries numériques, anticonstitutionnellement convergentes '
    'et autres développements asymptotiques généralisés du programme';

/// An overflow fails the test by itself.
void main() {
  late TestApp app;
  late MemoryFolder phone;
  setUp(() {
    app = TestApp();
    app.noteWriter.folder = phone = MemoryFolder(
      'Documents personnels de l’université',
    );
  });

  void setWindow(
    WidgetTester tester,
    Size size,
    double scale,
    Brightness brightness,
  ) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = scale;
    tester.platformDispatcher.platformBrightnessTestValue = brightness;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
  }

  /// While the ring turns, pumpAndSettle would never end.
  Future<void> pumpRing(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
  }

  /// Scrolls the list of [area] first: only what is near the window is drawn.
  Future<void> tap(WidgetTester tester, Finder target, {Finder? area}) async {
    if (area != null) {
      await tester.scrollUntilVisible(
        target,
        100,
        scrollable: find
            .descendant(of: area, matching: find.byType(Scrollable))
            .first,
        maxScrolls: 200,
      );
    }
    await tester.ensureVisible(target);
    await tester.pumpAndSettle();
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  /// The colors of the theme, large enough buttons with a name.
  Future<void> check(WidgetTester tester, AppColors colors) async {
    for (final scaffold in tester.widgetList<Scaffold>(
      find.byType(Scaffold).hitTestable(),
    )) {
      expect(
        scaffold.backgroundColor,
        anyOf(colors.paper, colors.page, isNull),
      );
    }
    // Not the texts on a colored block: they have their own colors.
    final onBlocks = find
        .descendant(
          of: find.byWidgetPredicate(
            (widget) =>
                widget is ColoredHeader ||
                widget is StatusErrorBadge ||
                widget is FilledButton ||
                widget is SnackBar ||
                // The navigation of a wide window.
                (widget is Material && widget.shape is StadiumBorder),
          ),
          matching: find.byType(RichText),
        )
        .evaluate()
        .toSet();
    for (final element in find.byType(RichText).evaluate()) {
      if (onBlocks.contains(element)) continue;
      final text = (element.widget as RichText).text;
      expect(
        text.style?.color,
        anyOf(colors.ink, colors.inkSoft, colors.error),
        reason: '${text.toPlainText()} $element',
      );
    }
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
  }

  for (final brightness in Brightness.values) {
    final colors = brightness == Brightness.dark
        ? AppColors.dark
        : AppColors.light;

    for (final (name, size, scale) in [
      ('small phone, large text', const Size(320, 568), 2.0),
      ('landscape', const Size(740, 360), 1.0),
      ('landscape, large text', const Size(740, 360), 2.0),
      ('wide window', const Size(1200, 800), 1.0),
    ]) {
      final window = '$name, ${brightness.name}';

      testWidgets('every stage fits: $window', (tester) async {
        final semantics = tester.ensureSemantics();
        setWindow(tester, size, scale, brightness);
        final folder = await app.subjects.addSubject(_longFolder);
        final inside = await app.subjects.addSubject(
          'Topologie différentielle et géométrie',
          parentId: folder,
        );
        final empty = await app.subjects.addSubject(
          'Dossier vide $_longFolder',
        );
        for (var i = 0; i < 6; i++) {
          await app.addCourse(folder, '$_longCourse $i');
        }
        await app.addCourse(inside, 'Variétés');

        await app.open(tester, Routes.settings);
        // The reading waits for the end of this transaction.
        final reading = Completer<void>();
        final busy = app.db.transaction(() => reading.future);
        router.push(Routes.exportNotesOf(folder));
        await pumpRing(tester);
        expect(find.text('Choisir où exporter'), findsOneWidget);
        expect(find.text('7 cours'), findsNothing);
        await check(tester, colors);
        reading.complete();
        await busy;
        await tester.pumpAndSettle();

        await check(tester, colors);
        for (final row in ['7 cours', '2 dossiers', '7 noms adaptés']) {
          await tap(tester, find.text(row));
          await check(tester, colors);
          await tap(tester, find.text('Fermer'), area: find.byType(Dialog));
        }
        // The end of the text can be read, above the action.
        final end = find.textContaining('dans la sauvegarde des réglages');
        final screen = tester.getRect(find.byType(NoteExportScreen));
        for (var i = 0; i < 100; i++) {
          final before = tester.getRect(end).bottom;
          // By hand: the header scrolls away first, then the text.
          await tester.dragFrom(
            Offset(screen.right - 10, 100),
            const Offset(0, -300),
          );
          await tester.pumpAndSettle();
          if (tester.getRect(end).bottom == before) break;
        }
        expect(
          tester.getRect(end).bottom,
          lessThanOrEqualTo(tester.getRect(find.byType(FilledButton)).top),
        );
        await check(tester, colors);

        // An error, with its message above the action.
        phone
          ..deleteError = StateError('test')
          ..beforeWriting = (_) async =>
              throw const NoteWriteException(NoteWriteProblem.refused);
        await tap(tester, find.text('Choisir où exporter'));
        expect(find.byType(SnackBar), findsOneWidget);
        await check(tester, colors);
        await tester.pump(const Duration(seconds: 10));
        await tester.pumpAndSettle();
        phone.deleteError = null;

        final gate = Completer<void>();
        phone.beforeWriting = (name) =>
            name.endsWith('.md') ? gate.future : Future.value();
        await tester.tap(find.text('Choisir où exporter'));
        await pumpRing(tester);
        expect(find.text('Écriture des notes'), findsOneWidget);
        await check(tester, colors);

        await tester.binding.handlePopRoute();
        await pumpRing(tester);
        await check(tester, colors);
        final stay = find.text('Continuer');
        await tester.ensureVisible(stay);
        await pumpRing(tester);
        await tester.tap(stay);
        await pumpRing(tester);

        await tester.tap(find.text('Annuler'));
        await pumpRing(tester);
        expect(find.text('Annulation...'), findsOneWidget);
        await check(tester, colors);
        gate.complete();
        await tester.pumpAndSettle();

        await tap(tester, find.text('Choisir où exporter'));
        expect(find.text('Export terminé'), findsOneWidget);
        await check(tester, colors);
        await tester.ensureVisible(find.textContaining('dans le vôtre.'));
        await tester.pumpAndSettle();
        await tap(tester, find.text('Fermer'));

        router.push(Routes.exportNotesOf(empty));
        await tester.pumpAndSettle();
        expect(find.textContaining('ne contient aucun cours'), findsOneWidget);
        await check(tester, colors);
        router.pop();
        await tester.pumpAndSettle();

        router.push(Routes.exportNotesOf(999));
        await tester.pumpAndSettle();
        expect(find.text('Ce dossier n’existe pas.'), findsOneWidget);
        await check(tester, colors);
        await app.close(tester);
        semantics.dispose();
      });

      testWidgets('the export of a course fits: $window', (tester) async {
        final semantics = tester.ensureSemantics();
        setWindow(tester, size, scale, brightness);
        final folder = await app.subjects.addSubject(_longFolder);
        final course = await app.addCourse(folder, _longCourse);
        await app.open(tester, Routes.courseReader(folder, course));
        await check(tester, colors);

        await tap(tester, find.byTooltip('Exporter en Markdown'));
        await check(tester, colors);
        await tap(tester, find.text('Annuler'));

        await app.open(tester, Routes.subjectCourses(folder));
        await tap(
          tester,
          find.descendant(
            of: find.widgetWithText(ReadingRow, _longCourse),
            matching: find.byTooltip('Options'),
          ),
          area: find.byType(CoursesScreen),
        );
        await check(tester, colors);
        await tap(tester, find.text('Exporter en Markdown'));
        await tap(tester, find.text('Partager'));
        expect(app.noteWriter.shared, hasLength(1));
        await app.close(tester);
        semantics.dispose();
      });
    }

    testWidgets('the settings fit: small phone, large text, '
        '${brightness.name}', (tester) async {
      setWindow(tester, const Size(320, 568), 2, brightness);
      await app.open(tester, Routes.settings);
      final row = find.widgetWithText(ReadingRow, 'Exporter vers Obsidian');
      await tester.scrollUntilVisible(
        row,
        100,
        scrollable: find.byType(Scrollable).first,
      );
      expect(tester.widget<ReadingRow>(row).backgroundColor, colors.paper);
      await tap(tester, find.text('Exporter vers Obsidian'));
      expect(find.text('Choisir où exporter'), findsOneWidget);
      await app.close(tester);
    });
  }

  testWidgets('the title is not cut on a usual phone', (tester) async {
    // The real font: the one of the tests has much wider letters.
    await tester.runAsync(() async {
      final font = FontLoader('Outfit');
      for (final weight in [400, 500, 600]) {
        final bytes = File('assets/fonts/Outfit-$weight.ttf').readAsBytesSync();
        font.addFont(Future.value(ByteData.sublistView(bytes)));
      }
      await font.load();
    });
    setWindow(tester, const Size(390, 844), 1, Brightness.light);
    await app.open(tester, Routes.exportNotes);
    final title = tester.renderObject<RenderParagraph>(
      find.descendant(
        of: find.byType(ColoredHeader),
        matching: find.text('Export Obsidian'),
      ),
    );
    expect(title.didExceedMaxLines, isFalse);
    await app.close(tester);
  });
}
