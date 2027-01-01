import 'dart:async';

import 'package:big_brain/data/repositories/note_export_repository.dart';
import 'package:big_brain/data/services/notes/note_picker.dart';
import 'package:big_brain/domain/models/document_kind.dart';
import 'package:big_brain/routing/router.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/test_app.dart';
import '../../helpers/test_files.dart';

void main() {
  late TestApp app;
  setUp(() => app = TestApp());

  Future<List<String>> courseTitles() async => [
    for (final course in await app.db.select(app.db.courses).get())
      course.title,
  ];
  Future<List<String>> folderNames() async => [
    for (final folder in await app.db.select(app.db.subjects).get())
      folder.name,
  ];

  Future<void> tap(WidgetTester tester, String text) async {
    await tester.ensureVisible(find.text(text));
    await tester.pumpAndSettle();
    await tester.tap(find.text(text));
    await tester.pumpAndSettle();
  }

  testWidgets('a whole vault from the first screen', (tester) async {
    app.notePicker.folder = testNoteFolder('Coffre', {
      'Semestre 1/Suites.md': '![[a.png]]',
      'Semestre 2/Proba/Lois.md': 'Texte',
      'Semestre 2/vide.md': ' ',
    });
    await app.open(tester, Routes.courses);
    await tester.tap(find.byTooltip('Importer des notes'));
    await tester.pumpAndSettle();
    expect(find.text('Tout en haut'), findsOneWidget);
    await tap(tester, 'Un dossier');

    expect(find.text('3 dossiers à créer'), findsOneWidget);
    expect(find.text('2 cours'), findsOneWidget);
    expect(find.text('1 image non importée'), findsOneWidget);
    expect(find.text('1 fichier ne sera pas importé'), findsOneWidget);
    // Nothing is saved before the confirmation.
    expect(await folderNames(), isEmpty);

    // With the chosen folder: one more. Then without it again.
    await tap(tester, 'Le dossier aussi');
    expect(find.text('4 dossiers à créer'), findsOneWidget);
    await tap(tester, 'Seulement son contenu');

    await tap(tester, '3 dossiers à créer');
    expect(find.text('Semestre 2 / Proba'), findsOneWidget);
    await tap(tester, 'Fermer');

    await tap(tester, 'Importer');
    expect(find.text('Import terminé'), findsOneWidget);
    expect(find.textContaining('rien à lire'), findsOneWidget);
    expect(await courseTitles(), unorderedEquals(['Suites', 'Lois']));
    expect(await folderNames(), isNot(contains('Coffre')));

    await tap(tester, 'Voir les dossiers');
    expect(find.text('Semestre 1'), findsOneWidget);
    await app.close(tester);
  });

  testWidgets('notes directly in the folder: it must be created', (
    tester,
  ) async {
    app.notePicker.folder = testNoteFolder('Coffre', {'a.md': 'Texte'});
    await app.open(tester, Routes.importNotes);
    await tap(tester, 'Un dossier');
    expect(find.text('Seulement son contenu'), findsNothing);
    await tap(tester, 'Importer');
    expect(await folderNames(), ['Coffre']);
    await app.close(tester);
  });

  testWidgets('a note directly in the folder keeps its kind', (tester) async {
    app.notePicker.folder = testNoteFolder('Annales', {
      '2025.md': '---\nbigbrain-kind: exam\n---\n\n# Examen 2025\n\nTexte',
    });
    await app.open(tester, Routes.importNotes);
    await tap(tester, 'Un dossier');
    await tap(tester, 'Importer');
    final course = await app.db.select(app.db.courses).getSingle();
    expect((course.title, course.kind), ('Examen 2025', DocumentKind.exam));
    await app.close(tester);
  });

  testWidgets('an exported folder imported again: its courses of the same '
      'title are recognized', (tester) async {
    final subject = await app.subjects.addSubject('Analyse');
    for (final text in ['Premier', 'Second']) {
      await app.courses.addCourse(
        subjectId: subject,
        title: 'Suites',
        content: '# Suites\n\n$text',
      );
    }
    Future<List<(int, String, String)>> courses() async => [
      for (final course in await app.db.select(app.db.courses).get())
        (course.id, course.title, course.content),
    ];
    final before = await courses();
    final documents = MemoryFolder('Documents');
    final export = NoteExportRepository(
      app.db,
      app.noteWriter,
      convertAll: (courses) async => convertCourses(courses),
    );
    await export.write(
      await export.plan(subjectId: subject),
      documents,
      isCancelled: () => false,
    );
    final exported = documents.folders.single.folders.single;
    expect(exported.name, 'Analyse');
    app.notePicker.folder = testNoteFolder(exported.name, exported.notes);

    await app.open(tester, Routes.importNotes);
    await tap(tester, 'Un dossier');
    expect(find.text('dont 2 déjà présents'), findsOneWidget);
    await tap(tester, 'Importer');
    expect(find.text('2 cours existent déjà'), findsOneWidget);
    await tap(tester, 'Remplacer leur texte');
    expect(find.text('Import terminé'), findsOneWidget);
    expect(await courses(), before);
    expect(await folderNames(), ['Analyse']);
    await app.close(tester);
  });

  testWidgets('files, from the menu of the open folder, with a conflict', (
    tester,
  ) async {
    final subject = await app.subjects.addSubject('Analyse');
    await app.addCourse(subject, 'Suites', count: 1);
    app.notePicker.files = [
      testNote('Suites.md', 'Nouveau'),
      testNote('b.txt', 'x'),
    ];
    await app.open(tester, Routes.subjectCourses(subject));
    // No third icon next to the path: the import is in the menu.
    expect(find.byTooltip('Importer des notes'), findsNothing);
    await tester.tap(find.byTooltip('Options du dossier'));
    await tester.pumpAndSettle();
    await tap(tester, 'Importer des notes');
    expect(find.text('Dossiers / Analyse'), findsOneWidget);
    await tap(tester, 'Des fichiers');
    expect(find.text('dont 1 déjà présent'), findsOneWidget);

    await tap(tester, 'Importer');
    expect(find.text('1 cours existe déjà'), findsOneWidget);
    await tap(tester, 'Annuler');
    expect(await courseTitles(), ['Suites']);

    await tap(tester, 'Importer');
    await tap(tester, 'Remplacer son texte');
    expect(find.text('Import terminé'), findsOneWidget);
    expect(
      (await app.db.select(app.db.courses).getSingle()).content,
      '# Suites\n\nNouveau',
    );
    expect(await app.db.select(app.db.cards).get(), hasLength(1));
    await tap(tester, 'Voir les dossiers');
    expect(find.text('Suites'), findsOneWidget);
    await app.close(tester);
  });

  testWidgets('files from the first screen: a folder is asked for', (
    tester,
  ) async {
    await app.subjects.addSubject('Analyse');
    app.notePicker.files = [testNote('Suites.md', 'Texte')];
    await app.open(tester, Routes.importNotes);
    await tap(tester, 'Des fichiers');
    await tap(tester, 'Analyse');
    await tap(tester, 'Choisir ce dossier');
    await tap(tester, 'Importer');
    expect(await courseTitles(), ['Suites']);
    await app.close(tester);
  });

  testWidgets('the reading can be cancelled, then started again', (
    tester,
  ) async {
    final answer = Completer<Never>();
    app.notePicker.folder = NoteFolder(name: 'X', list: () => answer.future);
    await app.open(tester, Routes.importNotes);
    await tester.tap(find.text('Un dossier'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Lecture des notes'), findsOneWidget);
    await tester.tap(find.text('Annuler'));
    await tester.pumpAndSettle();
    expect(app.notePicker.cancels, 1);
    expect(find.text('Un dossier'), findsOneWidget);
    app.notePicker.folder = testNoteFolder('Y', {'a/b.md': 'Texte'});
    await tap(tester, 'Un dossier');
    expect(find.text('1 cours'), findsOneWidget);

    // The first exploration ends late: it changes nothing.
    answer.completeError(const NotesCancelledException());
    await tester.pumpAndSettle();
    expect(find.text('1 cours'), findsOneWidget);

    // Leaving now would forget the notes: the app asks.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Quitter sans importer\u00A0?'), findsOneWidget);
    await app.close(tester);
  });

  testWidgets('nothing to import, too many notes', (tester) async {
    await app.open(tester, Routes.importNotes);
    app.notePicker.folder = testNoteFolder('X', {});
    await tap(tester, 'Un dossier');
    expect(find.text('Aucune note .md dans ce dossier.'), findsOneWidget);
    app.notePicker.folder = NoteFolder(
      name: 'X',
      list: () async => throw const TooManyNotesException(),
    );
    await tap(tester, 'Un dossier');
    expect(find.textContaining('trop de notes'), findsOneWidget);
    await app.close(tester);
  });

  for (final (name, size, scale) in [
    ('small phone, large text', const Size(320, 568), 2.0),
    ('landscape', const Size(740, 360), 1.0),
    ('landscape, large text', const Size(740, 360), 2.0),
    ('wide window', const Size(1200, 800), 1.0),
  ]) {
    // An overflow fails the test by itself.
    testWidgets('every step fits: $name', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final subject = await app.subjects.addSubject('Semestre 1');
      await app.addCourse(subject, 'Suites');
      app.notePicker.folder = testNoteFolder('Coffre de cours', {
        'Semestre 1/Suites.md': '![[a.png]]',
        'Semestre 1/vide.md': '',
      });
      await app.open(tester, Routes.courses);
      await tester.tap(find.byTooltip('Importer des notes').first);
      await tester.pumpAndSettle();
      await tap(tester, 'Un dossier');
      await tap(tester, 'Importer');
      await tap(tester, 'Garder les deux');
      expect(await courseTitles(), ['Suites', 'Suites (2)']);
      await tap(tester, 'Voir les dossiers');
      await app.close(tester);
    });
  }
}
