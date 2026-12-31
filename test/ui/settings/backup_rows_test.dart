import 'dart:convert';

import 'package:big_brain/data/repositories/chat_repository.dart';
import 'package:big_brain/domain/models/chat_message.dart';
import 'package:big_brain/routing/router.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/test_app.dart';
import '../../helpers/test_files.dart';

Future<void> tapRow(WidgetTester tester, String title) async {
  await tester.scrollUntilVisible(
    find.text(title),
    100,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.ensureVisible(find.text(title));
  await tester.pumpAndSettle();
  await tester.tap(find.text(title));
  await tester.pumpAndSettle();
}

Future<void> tapChoice(WidgetTester tester, String title) async {
  await tester.ensureVisible(find.text(title));
  await tester.pumpAndSettle();
  await tester.tap(find.text(title));
  await tester.pumpAndSettle();
}

void main() {
  const export = 'Exporter une sauvegarde';
  const import = 'Importer une sauvegarde';

  testWidgets('export, then import after a confirmation', (tester) async {
    final app = TestApp();
    final id = await app.subjects.addSubject('Algèbre');
    await app.addCourse(id, 'Anneaux', count: 2);
    await app.open(tester, Routes.settings);
    await tester.scrollUntilVisible(
      find.text(export),
      100,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.textContaining('et conversations, sans les photos'), findsOne);
    await tapRow(tester, export);
    await tapChoice(tester, 'Partager');
    expect(app.backupFiles.sharedName, startsWith('bigbrain-sauvegarde-'));
    expect(utf8.decode(app.backupFiles.shared!), contains('Question 2'));

    await app.subjects.renameSubject(id, 'Autre nom');
    app.backupFiles.toChoose = app.backupFiles.shared;
    await tapRow(tester, import);
    expect(
      find.textContaining('1 dossier, 1 cours, 2 fiches, 0 révision.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Annuler'));
    await tester.pumpAndSettle();
    expect((await app.subjects.getSubject(id)).name, 'Autre nom');

    await tapRow(tester, import);
    await tester.tap(find.text('Remplacer'));
    await tester.pumpAndSettle();
    expect(find.text('Sauvegarde importée.'), findsOneWidget);
    // Back on the Courses tab, with the imported subject.
    expect(find.text('Algèbre'), findsWidgets);
    expect(find.text('Autre nom'), findsNothing);
    await app.close(tester);
  });

  testWidgets('import: the conversations are counted, if there are some', (
    tester,
  ) async {
    final app = TestApp();
    final chats = ChatRepository(db: app.db, files: MemoryFiles());
    final ids = await chats.addQuestion('Pourquoi ?');
    await chats.endAnswer(ids.answerId, AnswerState.complete);
    await app.open(tester, Routes.settings);
    await tapRow(tester, export);
    await tapChoice(tester, 'Partager');
    app.backupFiles.toChoose = app.backupFiles.shared;
    await tapRow(tester, import);
    expect(find.textContaining('0 révision, 1 conversation.'), findsOneWidget);
    await app.close(tester);
  });

  testWidgets('export to a folder of the phone', (tester) async {
    const save = 'Enregistrer sur le téléphone';
    final app = TestApp();
    await app.open(tester, Routes.settings);
    await tapRow(tester, export);
    await tapChoice(tester, 'Annuler');
    expect(find.text(save), findsNothing);

    app.backupFiles.givesUpSaving = true;
    await tapRow(tester, export);
    await tapChoice(tester, save);
    expect(find.byType(SnackBar), findsNothing);

    app.backupFiles.givesUpSaving = false;
    await tapRow(tester, export);
    await tapChoice(tester, save);
    expect(find.text('Sauvegarde enregistrée.'), findsOneWidget);
    expect(app.backupFiles.savedName, startsWith('bigbrain-sauvegarde-'));
    expect(app.backupFiles.shared, isNull);
    await app.close(tester);
  });

  testWidgets('another file: a clear message, no confirmation', (tester) async {
    final app = TestApp();
    await app.open(tester, Routes.settings);
    await tapRow(tester, import); // Nothing chosen.
    expect(find.byType(SnackBar), findsNothing);

    app.backupFiles.toChoose = utf8.encode('bonjour');
    await tapRow(tester, import);
    expect(
      find.textContaining('n’est pas une sauvegarde BigBrain'),
      findsOneWidget,
    );
    expect(find.byType(AlertDialog), findsNothing);
    await app.close(tester);
  });

  for (final (size, scale) in [
    (const Size(320, 568), 2.0),
    (const Size(740, 360), 1.0),
    (const Size(1200, 800), 1.0),
  ]) {
    testWidgets('fits in $size, text x$scale', (tester) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final app = TestApp();
      await app.open(tester, Routes.settings);
      await tapRow(tester, export);
      await tapChoice(tester, 'Partager');
      app.backupFiles.toChoose = app.backupFiles.shared;
      await tapRow(tester, import);
      expect(find.text('Remplacer toutes les données ?'), findsOneWidget);
      await app.close(tester);
    });
  }
}
