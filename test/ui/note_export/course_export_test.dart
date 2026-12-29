import 'dart:async';
import 'dart:io';

import 'package:big_brain/routing/router.dart';
import 'package:big_brain/ui/core/design/collapsed_bar.dart';
import 'package:big_brain/ui/core/design/reading_row.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/test_app.dart';

const _export = 'Exporter en Markdown';
const _save = 'Enregistrer sur le téléphone';
const _share = 'Partager';

void main() {
  late TestApp app;
  late int subject;
  late int course;

  Future<void> addCourse() async {
    app = TestApp();
    subject = await app.subjects.addSubject('Analyse');
    // The export must take the course that was touched.
    await app.addCourse(subject, 'Intégrales');
    course = await app.addCourse(subject, 'Suites / séries', count: 1);
  }

  Future<void> tap(WidgetTester tester, String text) async {
    await tester.ensureVisible(find.text(text));
    await tester.pumpAndSettle();
    await tester.tap(find.text(text));
    await tester.pumpAndSettle();
  }

  Future<void> openFromMenu(WidgetTester tester) async {
    await tester.tap(
      find.descendant(
        of: find.widgetWithText(ReadingRow, 'Suites / séries'),
        matching: find.byTooltip('Options'),
      ),
    );
    await tester.pumpAndSettle();
    await tap(tester, _export);
  }

  Future<void> openFromReader(WidgetTester tester) async {
    await tester.tap(find.byTooltip(_export));
    await tester.pumpAndSettle();
  }

  for (final (name, location, openDialog) in [
    ('menu of the course', () => Routes.subjectCourses(subject), openFromMenu),
    (
      'course reader',
      () => Routes.courseReader(subject, course),
      openFromReader,
    ),
  ]) {
    group('from the $name:', () {
      setUp(addCourse);

      const note = {
        'Suites - séries.md': '# Suites / séries\n\nTexte de Suites / séries\n',
      };

      testWidgets('save on the phone', (tester) async {
        await app.open(tester, location());
        await openDialog(tester);
        expect(find.text('Où mettre le fichier\u00A0?'), findsOneWidget);
        await tap(tester, _save);
        expect(find.text(_save), findsNothing);
        expect(find.text('Cours enregistré.'), findsOneWidget);
        expect(app.noteWriter.saved, note);
        expect(app.noteWriter.shared, isEmpty);
        await app.close(tester);
      });

      testWidgets('share: Android shows what it does, no message', (
        tester,
      ) async {
        await app.open(tester, location());
        await openDialog(tester);
        await tap(tester, _share);
        expect(app.noteWriter.shared, note);
        expect(app.noteWriter.saved, isEmpty);
        expect(find.byType(SnackBar), findsNothing);
        await app.close(tester);
      });

      testWidgets('the user gives up, in the dialog or in Android', (
        tester,
      ) async {
        await app.open(tester, location());
        await openDialog(tester);
        await tap(tester, 'Annuler');
        expect(find.text(_save), findsNothing);

        // A touch outside the dialog.
        await openDialog(tester);
        await tester.tapAt(const Offset(2, 2));
        await tester.pumpAndSettle();
        expect(find.text(_save), findsNothing);

        app.noteWriter.givesUpSaving = true;
        await openDialog(tester);
        await tap(tester, _save);
        expect(find.byType(SnackBar), findsNothing);
        expect(app.noteWriter.saved, isEmpty);
        expect(app.noteWriter.shared, isEmpty);
        await app.close(tester);
      });

      testWidgets('an error, then it can start again', (tester) async {
        await app.open(tester, location());
        for (final (error, choice, message) in <(Object, String, String)>[
          (
            StateError('test'),
            _save,
            'L’enregistrement a échoué. Si le fichier existe, il est '
                'peut-être incomplet\u00A0: supprimez-le, puis recommencez.',
          ),
          (StateError('test'), _share, 'Le partage a échoué. Réessayez.'),
        ]) {
          app.noteWriter.error = error;
          await openDialog(tester);
          await tap(tester, choice);
          expect(find.text(message), findsOneWidget);
        }
        app.noteWriter.error = null;
        await openDialog(tester);
        await tap(tester, _save);
        expect(find.text('Cours enregistré.'), findsOneWidget);
        expect(app.noteWriter.saved, note);
        await app.close(tester);
      });

      testWidgets('the course is deleted while the dialog is open', (
        tester,
      ) async {
        await app.open(tester, location());
        await openDialog(tester);
        await app.courses.deleteCourse(course);
        await tester.pumpAndSettle();
        await tap(tester, _share);
        expect(
          find.text(
            'Ce contenu n’existe plus dans l’app. Rien n’a été exporté.',
          ),
          findsOneWidget,
        );
        expect(app.noteWriter.shared, isEmpty);
        await app.close(tester);
      });
    });
  }

  group('action of the reader:', () {
    setUp(addCourse);

    VoidCallback? onPressed(WidgetTester tester) => tester
        .widget<IconButton>(
          find.ancestor(
            of: find.byTooltip(_export),
            matching: find.byType(IconButton),
          ),
        )
        .onPressed;

    testWidgets('disabled while the course is being read', (tester) async {
      await app.open(tester, Routes.settings);
      // The reading waits for the end of this transaction.
      final gate = Completer<void>();
      final busy = app.db.transaction(() => gate.future);
      router.go(Routes.courseReader(subject, course));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(onPressed(tester), isNull);

      gate.complete();
      await busy;
      await tester.pumpAndSettle();
      expect(onPressed(tester), isNotNull);
      await app.close(tester);
    });

    testWidgets('disabled if the course cannot be read', (tester) async {
      await app.open(tester, Routes.courseReader(subject, 999));
      expect(find.text('Impossible de lire ce cours.'), findsOneWidget);
      expect(onPressed(tester), isNull);
      await app.close(tester);
    });

    testWidgets('not in the bar shown after a scroll', (tester) async {
      tester.view.physicalSize = const Size(393, 852);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final long = await app.courses.addCourse(
        subjectId: subject,
        title: 'Groupes',
        content: File('assets/examples/course.md').readAsStringSync(),
      );
      await app.open(tester, Routes.courseReader(subject, long));
      expect(find.byTooltip(_export).hitTestable(), findsOneWidget);

      final position = tester
          .state<ScrollableState>(find.byType(Scrollable).first)
          .position;
      position.jumpTo(400);
      await tester.pumpAndSettle();
      Finder inBar(String tooltip) => find
          .descendant(
            of: find.byType(CollapsedBar),
            matching: find.byTooltip(tooltip),
          )
          .hitTestable();
      expect(inBar('Réviser ce cours'), findsOneWidget);
      expect(inBar('Fiches de ce cours'), findsOneWidget);
      expect(find.byTooltip(_export).hitTestable(), findsNothing);

      position.jumpTo(0);
      await tester.pumpAndSettle();
      expect(find.byTooltip(_export).hitTestable(), findsOneWidget);
      await app.close(tester);
    });
  });
}
