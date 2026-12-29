import 'package:big_brain/domain/models/ai_exception.dart';
import 'package:big_brain/routing/router.dart';
import 'package:big_brain/ui/core/design/expandable_subject_band.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../helpers/test_app.dart';
import '../helpers/test_files.dart';

const _long = 'Géométrie différentielle et topologie algébrique, partie';
const _longWord = 'Anticonstitutionnellement-hydroélectrométallurgiques';
const _content =
    '# Difféomorphismes\n\n'
    '> [!info]- 1. Définition \$x \\in G\$ d’un difféomorphisme local\n'
    '> Le corps.\n>\n> > [!tip]- Dedans\n> > Suite.\n\n'
    '- liste\n\n  > [!note]+ Dans la liste\n  > Contenu';

/// The screens and the dialogs of folders, notes and cards, with long names,
/// on extreme screens. An overflow fails the test by itself; the buttons must
/// also be named, for a screen reader.
void main() {
  for (final (name, size, scale, brightness, still) in [
    ('small phone x2', const Size(320, 568), 2.0, Brightness.light, false),
    ('landscape x2', const Size(740, 360), 2.0, Brightness.dark, true),
    ('tablet', const Size(800, 1100), 1.0, Brightness.dark, true),
    ('wide', const Size(1280, 800), 1.0, Brightness.light, false),
  ]) {
    testWidgets('every new screen fits: $name', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      final platform = tester.platformDispatcher
        ..textScaleFactorTestValue = scale
        ..platformBrightnessTestValue = brightness
        ..accessibilityFeaturesTestValue = FakeAccessibilityFeatures(
          disableAnimations: still,
        );
      addTearDown(tester.view.reset);
      addTearDown(platform.clearAllTestValues);
      final semantics = tester.ensureSemantics();

      Future<void> check(String screen, {bool hasCard = false}) async {
        expect(tester.takeException(), isNull, reason: screen);
        // A card to turn is read by its text, which this rule does not see.
        if (hasCard) return;
        final result = await labeledTapTargetGuideline.evaluate(tester);
        expect(result.passed, isTrue, reason: '$screen: ${result.reason}');
      }

      Future<void> tap(Finder finder) async {
        await tester.ensureVisible(finder.last);
        await tester.pumpAndSettle();
        await tester.tap(finder.last);
        await tester.pumpAndSettle();
      }

      Future<void> back() async {
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
      }

      Finder text(String text) => find.text(text, skipOffstage: false);
      Finder tooltip(String text) => find.byTooltip(text, skipOffstage: false);

      final app = TestApp(
        ask: (_) async => throw const AiException(AiErrorKind.truncated),
      );
      final root = await app.subjects.addSubject('$_long 1');
      await app.subjects.addSubject(_longWord);
      final inner = await app.subjects.addSubject('$_long 2', parentId: root);
      final empty = await app.subjects.addSubject(_longWord, parentId: inner);
      await app.addCourse(root, _longWord, count: 25);
      await app.addCourse(inner, '$_long 3', count: 2);
      final reader = await app.courses.addCourse(
        subjectId: inner,
        title: '$_long 4',
        content: _content,
      );

      await app.open(tester, Routes.courses);
      await check('folders');
      await tap(tooltip('Nouveau dossier'));
      await tap(text('Créer'));
      await check('name of a folder, refused');
      await back();

      await app.open(tester, Routes.subjectCourses(inner));
      await check('folder');
      await tap(tooltip('Options du dossier'));
      await check('menu of a folder');
      await tap(text('Supprimer'));
      await check('deletion of a folder');
      await back();
      await tap(tooltip('Options du dossier'));
      await tap(text('Déplacer'));
      await check('move of a folder');
      await back();
      await app.open(tester, Routes.subjectCourses(empty));
      await check('empty folder');
      await app.open(tester, Routes.subjectCourses(999));
      await check('missing folder');

      await app.open(tester, Routes.courseReader(inner, reader));
      await check('course');

      await app.open(tester, Routes.cards);
      await check('cards');
      for (final name in ['$_long 1', '$_long 2']) {
        await tap(
          find.descendant(
            of: find.byType(ExpandableSubjectBand, skipOffstage: false),
            matching: text(name),
          ),
        );
      }
      expect(text('$_long 3'), findsWidgets);
      await check('cards of a folder in a folder');
      await app.open(tester, Routes.chooseCoursesToReview(root));
      await check('choice of courses');

      await app.open(tester, Routes.browseCourse(reader));
      await tap(text('Créer les fiches'));
      await check('creation of cards');
      await back();
      await app.open(tester, Routes.browseSubject(inner));
      await tap(tooltip('Options'));
      await check('menu of a card', hasCard: true);
      await tap(text('Modifier'));
      await check('card editor');
      await tap(text('Aperçu'));
      await check('preview of a card');
      await back();

      app.notePicker.folder = testNoteFolder('Coffre de cours', {
        '$_long 1/$_longWord.md': 'Texte ![[$_longWord.png]]',
        for (var i = 0; i < 30; i++) 'Semestre $i/Note.md': 'Texte',
        'Semestre 1/vide.md': '',
      });
      await app.open(tester, Routes.courses);
      router.push(Routes.importNotes);
      await tester.pumpAndSettle();
      await check('import');
      await tap(text('Un dossier'));
      await check('summary of the import');
      await tap(find.textContaining('dossiers à créer', skipOffstage: false));
      await check('list of names');
      await back();
      await tap(text('Importer'));
      await check('courses already there');
      await tap(text('L’ignorer'));
      await check('result of the import');

      semantics.dispose();
      await app.close(tester);
    });
  }
}
