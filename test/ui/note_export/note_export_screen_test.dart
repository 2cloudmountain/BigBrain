import 'dart:async';

import 'package:big_brain/data/repositories/note_export_repository.dart';
import 'package:big_brain/routing/router.dart';
import 'package:big_brain/ui/core/design/folder_row.dart';
import 'package:big_brain/ui/core/design/subject_band.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/test_app.dart';
import '../../helpers/test_files.dart';

void main() {
  const export = 'Exporter vers Obsidian';
  const choose = 'Choisir où exporter';
  const question = 'Arrêter l’export\u00A0?';
  const newFolder = 'BigBrain-export-2026-12-28';

  late TestApp app;
  late MemoryFolder phone;
  setUp(() {
    app = TestApp();
    app.noteWriter.folder = phone = MemoryFolder('Documents');
  });

  Future<void> tap(WidgetTester tester, String text) async {
    await tester.ensureVisible(find.text(text));
    await tester.pumpAndSettle();
    await tester.tap(find.text(text));
    await tester.pumpAndSettle();
  }

  /// While the ring turns, pumpAndSettle would never end.
  Future<void> pumpRing(WidgetTester tester) async {
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
  }

  Future<void> tapWithRing(WidgetTester tester, String text) async {
    await tester.tap(find.text(text));
    await pumpRing(tester);
  }

  /// Opens the export above another screen, to be able to go back.
  Future<void> openExport(WidgetTester tester, {int? subjectId}) async {
    await app.open(tester, Routes.settings);
    router.push(
      subjectId == null ? Routes.exportNotes : Routes.exportNotesOf(subjectId),
    );
    await tester.pumpAndSettle();
  }

  bool canExport(WidgetTester tester) =>
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, choose))
          .onPressed !=
      null;

  /// "Semestre 1" with "Analyse" and "Algèbre" inside, then "Semestre 2".
  Future<({int semester1, int analysis})> addFolders() async {
    final semester1 = await app.subjects.addSubject('Semestre 1');
    final analysis = await app.subjects.addSubject(
      'Analyse',
      parentId: semester1,
    );
    final series = await app.subjects.addSubject('Séries', parentId: analysis);
    final algebra = await app.subjects.addSubject(
      'Algèbre',
      parentId: semester1,
    );
    final semester2 = await app.subjects.addSubject('Semestre 2');
    await app.addCourse(semester1, 'Méthode');
    await app.addCourse(analysis, 'Suites', count: 2);
    await app.addCourse(series, 'Séries de Fourier');
    await app.addCourse(algebra, 'Groupes');
    await app.addCourse(semester2, 'Lois');
    return (semester1: semester1, analysis: analysis);
  }

  group('from', () {
    testWidgets('the settings: all the folders', (tester) async {
      await addFolders();
      await app.open(tester, Routes.settings);
      await tester.scrollUntilVisible(
        find.text(export),
        100,
        scrollable: find.byType(Scrollable).first,
      );
      await tap(tester, export);
      expect(find.text('5 cours'), findsOneWidget);
      expect(find.text('5 dossiers'), findsOneWidget);
      expect(find.textContaining('adapté'), findsNothing);
      expect(find.textContaining('«\u00A0$newFolder\u00A0»'), findsOneWidget);
      // Nothing is written before the choice of a folder.
      expect(phone.folders, isEmpty);

      await tap(tester, choose);
      expect(find.text('Export terminé'), findsOneWidget);
      expect(
        find.text(
          '5 cours exportés, 5 dossiers créés.\n\n'
          'Tout est dans «\u00A0Documents / $newFolder\u00A0». Pour le lire, '
          'ouvrez ce dossier comme coffre dans Obsidian, ou déplacez-le dans '
          'le vôtre.',
        ),
        findsOneWidget,
      );
      expect(phone.notes, {
        '$newFolder/Semestre 1/Méthode.md': '# Méthode\n\nTexte de Méthode\n',
        '$newFolder/Semestre 1/Analyse/Suites.md':
            '# Suites\n\nTexte de Suites\n',
        '$newFolder/Semestre 1/Analyse/Séries/Séries de Fourier.md':
            '# Séries de Fourier\n\nTexte de Séries de Fourier\n',
        '$newFolder/Semestre 1/Algèbre/Groupes.md':
            '# Groupes\n\nTexte de Groupes\n',
        '$newFolder/Semestre 2/Lois.md': '# Lois\n\nTexte de Lois\n',
      });

      await tap(tester, 'Fermer');
      expect(find.text('Exporter une sauvegarde'), findsOneWidget);
      await app.close(tester);
    });

    testWidgets('the band of a folder: with all it contains', (tester) async {
      await addFolders();
      await app.open(tester, Routes.courses);
      await tester.tap(
        find.descendant(
          of: find.widgetWithText(SubjectBand, 'Semestre 1'),
          matching: find.byTooltip('Options'),
        ),
      );
      await tester.pumpAndSettle();
      await tap(tester, export);
      expect(find.text('4 cours'), findsOneWidget);
      expect(find.text('4 dossiers'), findsOneWidget);
      await tap(tester, choose);
      expect(phone.notes.keys, [
        '$newFolder/Semestre 1/Méthode.md',
        '$newFolder/Semestre 1/Algèbre/Groupes.md',
        '$newFolder/Semestre 1/Analyse/Suites.md',
        '$newFolder/Semestre 1/Analyse/Séries/Séries de Fourier.md',
      ]);
      await tap(tester, 'Fermer');
      expect(find.byType(SubjectBand), findsNWidgets(2));
      await app.close(tester);
    });

    testWidgets('the row of a folder inside another', (tester) async {
      final (:semester1, analysis: _) = await addFolders();
      await app.open(tester, Routes.subjectCourses(semester1));
      await tester.tap(
        find.descendant(
          of: find.widgetWithText(FolderRow, 'Analyse'),
          matching: find.byTooltip('Options'),
        ),
      );
      await tester.pumpAndSettle();
      await tap(tester, export);
      await tap(tester, choose);
      // The exported folder is at the top, without the one that contains it.
      expect(phone.notes.keys, [
        '$newFolder/Analyse/Suites.md',
        '$newFolder/Analyse/Séries/Séries de Fourier.md',
      ]);
      expect(
        find.textContaining('2 cours exportés, 2 dossiers créés.'),
        findsOneWidget,
      );
      await tap(tester, 'Fermer');
      expect(find.widgetWithText(FolderRow, 'Analyse'), findsOneWidget);
      await app.close(tester);
    });

    testWidgets('the menu of the open folder', (tester) async {
      final (semester1: _, :analysis) = await addFolders();
      await app.open(tester, Routes.subjectCourses(analysis));
      await tester.tap(find.byTooltip('Options du dossier'));
      await tester.pumpAndSettle();
      await tap(tester, export);
      await tap(tester, choose);
      expect(phone.notes.keys, [
        '$newFolder/Analyse/Suites.md',
        '$newFolder/Analyse/Séries/Séries de Fourier.md',
      ]);
      await tap(tester, 'Fermer');
      expect(find.byTooltip('Options du dossier'), findsOneWidget);
      await app.close(tester);
    });
  });

  testWidgets('the rows of the summary give the whole lists', (tester) async {
    final subject = await app.subjects.addSubject('Analyse');
    final inside = await app.subjects.addSubject(
      'Suites et séries',
      parentId: subject,
    );
    for (final title in ['A', 'B', 'C']) {
      await app.addCourse(subject, title);
    }
    await app.addCourse(inside, 'D');
    await openExport(tester);
    expect(
      find.text('Analyse / A, Analyse / B, Analyse / C et 1 autre'),
      findsOneWidget,
    );
    await tap(tester, '4 cours');
    expect(find.text('Analyse / Suites et séries / D'), findsOneWidget);
    await tap(tester, 'Fermer');
    await tap(tester, '2 dossiers');
    expect(find.text('Analyse'), findsOneWidget);
    expect(find.text('Analyse / Suites et séries'), findsOneWidget);
    await tap(tester, 'Fermer');
    expect(find.text('Fermer'), findsNothing);
    await app.close(tester);
  });

  testWidgets('one course, one folder and one adapted name', (tester) async {
    final subject = await app.subjects.addSubject('Analyse');
    await app.addCourse(subject, 'Suites / séries');
    await openExport(tester);
    expect(find.text('1 cours'), findsOneWidget);
    expect(find.text('1 dossier'), findsOneWidget);
    await tap(tester, '1 nom adapté');
    expect(
      find.text(
        '«\u00A0Suites / séries\u00A0» devient '
        '«\u00A0Suites - séries.md\u00A0»',
      ),
      findsOneWidget,
    );
    await tap(tester, 'Fermer');
    await tap(tester, choose);
    expect(
      find.textContaining('1 cours exporté, 1 dossier créé.'),
      findsOneWidget,
    );
    // The full title is not lost.
    expect(phone.notes, {
      '$newFolder/Analyse/Suites - séries.md':
          '# Suites / séries\n\nTexte de Suites / séries\n',
    });
    await app.close(tester);
  });

  testWidgets('folders and courses with adapted names', (tester) async {
    final subject = await app.subjects.addSubject('Maths : L1');
    await app.addCourse(subject, 'Suites');
    await app.addCourse(subject, 'Suites');
    await openExport(tester);
    await tap(tester, '2 noms adaptés');
    expect(
      find.text('«\u00A0Maths : L1\u00A0» devient «\u00A0Maths - L1\u00A0»'),
      findsOneWidget,
    );
    expect(
      find.text('«\u00A0Suites\u00A0» devient «\u00A0Suites (2).md\u00A0»'),
      findsOneWidget,
    );
    await app.close(tester);
  });

  group('nothing to export:', () {
    testWidgets('no course in the app', (tester) async {
      await app.subjects.addSubject('Analyse');
      await openExport(tester);
      expect(
        find.text('Aucun cours à exporter.\nAjoutez d’abord un cours.'),
        findsOneWidget,
      );
      expect(canExport(tester), isFalse);
      await app.close(tester);
    });

    testWidgets('an empty folder', (tester) async {
      final empty = await app.subjects.addSubject('Analyse');
      await app.addCourse(await app.subjects.addSubject('Algèbre'), 'Groupes');
      await openExport(tester, subjectId: empty);
      expect(
        find.text(
          'Le dossier «\u00A0Analyse\u00A0» ne contient aucun cours.\n'
          'Ajoutez d’abord un cours.',
        ),
        findsOneWidget,
      );
      expect(canExport(tester), isFalse);
      await app.close(tester);
    });

    testWidgets('a folder that does not exist', (tester) async {
      await openExport(tester, subjectId: 99);
      expect(find.text('Ce dossier n’existe pas.'), findsOneWidget);
      expect(find.text(choose), findsNothing);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Ce dossier n’existe pas.'), findsNothing);
      await app.close(tester);
    });

    testWidgets('a wrong address never exports everything', (tester) async {
      await addFolders();
      for (final wrong in ['abc', '']) {
        await app.open(tester, '${Routes.exportNotes}?subject=$wrong');
        expect(find.text('Page introuvable'), findsOneWidget);
        expect(find.text(choose), findsNothing);
      }
      await app.close(tester);
    });

    testWidgets('a folder deleted since the summary', (tester) async {
      final subject = await app.subjects.addSubject('Analyse');
      await app.addCourse(subject, 'Suites');
      await openExport(tester, subjectId: subject);
      await app.subjects.deleteSubject(subject);
      await tap(tester, choose);
      expect(find.text('Ce dossier n’existe plus.'), findsOneWidget);
      expect(find.text(choose), findsNothing);
      expect(phone.folders, isEmpty);
      await app.close(tester);
    });
  });

  testWidgets('the user gives up in the window of Android', (tester) async {
    await addFolders();
    await openExport(tester);
    app.noteWriter.folder = null;
    await tap(tester, choose);
    expect(find.text('5 cours'), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);
    expect(canExport(tester), isTrue);

    app.noteWriter.folder = phone;
    await tap(tester, choose);
    expect(find.text('Export terminé'), findsOneWidget);
    await app.close(tester);
  });

  testWidgets('a double tap exports only once', (tester) async {
    await addFolders();
    await openExport(tester);
    await tester.tap(find.text(choose));
    await tester.tap(find.text(choose));
    await tester.pumpAndSettle();
    expect(find.text('Export terminé'), findsOneWidget);
    expect(phone.folders, hasLength(1));
    await app.close(tester);
  });

  group('during the writing', () {
    late Completer<void> gate;

    /// Two courses, and an export stopped just before the second one.
    Future<void> startWriting(WidgetTester tester) async {
      final subject = await app.subjects.addSubject('Analyse');
      await app.addCourse(subject, 'Intégrales');
      await app.addCourse(subject, 'Suites');
      gate = Completer();
      phone.beforeWriting = (name) async {
        if (name == 'Suites.md') await gate.future;
      };
      await openExport(tester);
      await tapWithRing(tester, choose);
      expect(find.text('Écriture des notes'), findsOneWidget);
      expect(find.text('1 sur 2'), findsOneWidget);
      expect(find.text(choose), findsNothing);
      expect(phone.notes, hasLength(1));
    }

    testWidgets('cancel: all is deleted, and it can start again', (
      tester,
    ) async {
      await startWriting(tester);
      await tapWithRing(tester, 'Annuler');
      final cancelling = find.widgetWithText(FilledButton, 'Annulation...');
      expect(tester.widget<FilledButton>(cancelling).onPressed, isNull);

      gate.complete();
      await tester.pumpAndSettle();
      expect(find.text('2 cours'), findsOneWidget);
      expect(find.byType(SnackBar), findsNothing);
      expect(phone.folders, isEmpty);

      await tap(tester, choose);
      expect(find.text('Export terminé'), findsOneWidget);
      expect(phone.notes, hasLength(2));
      await app.close(tester);
    });

    testWidgets('back asks a question: Continuer', (tester) async {
      await startWriting(tester);
      await tester.binding.handlePopRoute();
      await pumpRing(tester);
      expect(find.text(question), findsOneWidget);
      expect(find.text('Ce qui est déjà écrit sera supprimé.'), findsOneWidget);
      await tapWithRing(tester, 'Continuer');
      expect(find.text(question), findsNothing);
      expect(find.text('1 sur 2'), findsOneWidget);

      gate.complete();
      await tester.pumpAndSettle();
      expect(find.text('Export terminé'), findsOneWidget);
      expect(phone.notes, hasLength(2));
      await app.close(tester);
    });

    testWidgets('back asks a question: Arrêter', (tester) async {
      await startWriting(tester);
      await tester.binding.handlePopRoute();
      await pumpRing(tester);
      await tester.tap(find.text('Arrêter'));
      await tester.pumpAndSettle();
      expect(find.text('Écriture des notes'), findsNothing);
      expect(find.text('Version de l’app'), findsOneWidget);

      gate.complete();
      await tester.pumpAndSettle();
      expect(phone.folders, isEmpty);
      expect(find.byType(SnackBar), findsNothing);
      expect(tester.takeException(), isNull);
      await app.close(tester);
    });

    testWidgets('it ends while the question is open: the result is shown', (
      tester,
    ) async {
      await startWriting(tester);
      await tester.binding.handlePopRoute();
      await pumpRing(tester);
      gate.complete();
      await tester.pumpAndSettle();
      expect(find.text(question), findsOneWidget);
      await tap(tester, 'Arrêter');
      expect(find.text('Export terminé'), findsOneWidget);
      expect(phone.notes, hasLength(2));
      await tap(tester, 'Fermer');
      expect(find.text('Version de l’app'), findsOneWidget);
      await app.close(tester);
    });

    testWidgets('stopped: the folder is deleted, even if the last note is '
        'written while the screen closes', (tester) async {
      await startWriting(tester);
      await tester.binding.handlePopRoute();
      await pumpRing(tester);
      await tester.tap(find.text('Arrêter'));
      await tester.pump();
      gate.complete();
      await tester.pumpAndSettle();
      expect(find.text('Export terminé'), findsNothing);
      expect(phone.folders, isEmpty);
      await app.close(tester);
    });

    testWidgets('it fails while the question is open', (tester) async {
      await startWriting(tester);
      await tester.binding.handlePopRoute();
      await pumpRing(tester);
      gate.completeError(const NoteWriteException(NoteWriteProblem.noSpace));
      await tester.pumpAndSettle();
      await tap(tester, 'Continuer');
      expect(find.textContaining('plus assez de place'), findsOneWidget);
      expect(canExport(tester), isTrue);
      expect(phone.folders, isEmpty);
      await app.close(tester);
    });

    testWidgets('the screen is replaced: the folder is deleted', (
      tester,
    ) async {
      await startWriting(tester);
      router.go(Routes.courses);
      await tester.pumpAndSettle();
      gate.complete();
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(phone.folders, isEmpty);
      await app.close(tester);
    });

    testWidgets('the screen is left, then the removal fails: the user must '
        'know it', (tester) async {
      // The folders created by the export take it from here.
      phone.deleteError = StateError('deletion');
      await startWriting(tester);
      router.go(Routes.courses);
      await tester.pumpAndSettle();
      gate.complete();
      await tester.pumpAndSettle();
      expect(
        find.textContaining('Supprimez le dossier «\u00A0$newFolder\u00A0»'),
        findsOneWidget,
      );
      await app.close(tester);
    });
  });

  for (final (name, error, message) in <(String, Object, String)>[
    (
      'no room left',
      const NoteWriteException(NoteWriteProblem.noSpace),
      'Il n’y a plus assez de place. Rien n’a été exporté\u00A0: libérez de '
          'l’espace, puis recommencez.',
    ),
    (
      'Android refuses',
      const NoteWriteException(NoteWriteProblem.refused),
      'Android refuse d’écrire dans ce dossier. Rien n’a été exporté\u00A0: '
          'choisissez-en un autre.',
    ),
    (
      'other problem',
      const NoteWriteException(NoteWriteProblem.other),
      'L’export a échoué. Vérifiez qu’il reste de la place, puis réessayez ou '
          'choisissez un autre dossier.',
    ),
    (
      'unknown error',
      StateError('test'),
      'L’export a échoué. Vérifiez qu’il reste de la place, puis réessayez ou '
          'choisissez un autre dossier.',
    ),
  ]) {
    testWidgets('$name: a message, then it can start again', (tester) async {
      await addFolders();
      phone.beforeWriting = (name) async {
        if (name == 'Suites.md') throw error;
      };
      await openExport(tester);
      await tap(tester, choose);
      expect(find.text(message), findsOneWidget);
      expect(phone.folders, isEmpty);
      expect(find.text('5 cours'), findsOneWidget);

      phone.beforeWriting = null;
      await tap(tester, choose);
      expect(find.text('Export terminé'), findsOneWidget);
      expect(phone.notes, hasLength(5));
      await app.close(tester);
    });
  }

  testWidgets('the incomplete folder cannot be deleted: its name is given', (
    tester,
  ) async {
    await addFolders();
    phone
      ..beforeWriting = (name) async {
        if (name == 'Suites.md') throw StateError('test');
      }
      ..deleteError = StateError('deletion');
    await openExport(tester);
    await tap(tester, choose);
    expect(
      find.text(
        'L’export s’est arrêté et n’a pas pu être effacé. Supprimez le dossier '
        '«\u00A0$newFolder\u00A0», il est incomplet.',
      ),
      findsOneWidget,
    );

    // The next one gives the name that Android really chose.
    phone.beforeWriting = null;
    await tap(tester, choose);
    expect(
      find.textContaining('«\u00A0Documents / $newFolder (1)\u00A0»'),
      findsOneWidget,
    );
    await app.close(tester);
  });
}
