import 'dart:async';
import 'dart:convert';

import 'package:big_brain/data/repositories/chat_repository.dart';
import 'package:big_brain/data/services/background/generation_background.dart';
import 'package:big_brain/domain/models/ai_request.dart';
import 'package:big_brain/domain/models/chat_message.dart';
import 'package:big_brain/routing/notification_taps.dart';
import 'package:big_brain/routing/router.dart';
import 'package:big_brain/ui/generation/generation_screen.dart';
import 'package:big_brain/ui/new_course/new_course_screen.dart';
import 'package:flutter/services.dart';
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

/// Instead of pumpAndSettle while a ring turns, which would never end.
Future<void> pumpFrames(WidgetTester tester) async {
  for (var i = 0; i < 5; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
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

  /// Makes a backup of [app], and goes up to the confirmation of its import.
  Future<void> openConfirmation(WidgetTester tester, TestApp app) async {
    await app.open(tester, Routes.settings);
    await tapRow(tester, export);
    await tapChoice(tester, 'Partager');
    app.backupFiles.toChoose = app.backupFiles.shared;
    await tapRow(tester, import);
    expect(find.text('Remplacer'), findsOneWidget);
  }

  /// Confirms an import that lasts until the returned gate is completed.
  Future<Completer<void>> startSlowImport(
    WidgetTester tester,
    TestApp app,
  ) async {
    await openConfirmation(tester, app);
    final gate = Completer<void>();
    unawaited(app.db.transaction(() => gate.future));
    await tester.tap(find.text('Remplacer'));
    await pumpFrames(tester);
    return gate;
  }

  final progress = find.descendant(
    of: find.byType(Dialog),
    matching: find.text('Import en cours...'),
  );

  testWidgets('a slow import blocks the app until its end', (tester) async {
    final app = TestApp();
    await app.subjects.addSubject('Algèbre');
    final gate = await startSlowImport(tester, app);
    expect(progress, findsOneWidget);

    // Neither "back", nor a tap outside, nor the tabs.
    await tester.binding.handlePopRoute();
    await pumpFrames(tester);
    await tester.tapAt(const Offset(5, 5));
    await pumpFrames(tester);
    await tester.tap(find.text('Cours'), warnIfMissed: false);
    await pumpFrames(tester);
    expect(progress, findsOneWidget);
    expect(router.state.uri.path, Routes.settings);

    gate.complete();
    await tester.pumpAndSettle();
    expect(find.byType(Dialog), findsNothing);
    expect(router.state.uri.path, Routes.courses);
    expect(find.text('Algèbre'), findsWidgets);
    await app.close(tester);
  });

  testWidgets('a tap on a notification does not go around the block', (
    tester,
  ) async {
    final app = TestApp();
    final gate = await startSlowImport(tester, app);
    final taps = NotificationTaps(
      router: router,
      generations: app.generations,
      courses: app.courses,
    );
    for (final target in GenerationTapTarget.values) {
      unawaited(taps.open((target: target, generationId: 1)));
      await pumpFrames(tester);
      expect(find.byType(GenerationScreen), findsNothing);
      expect(progress, findsOneWidget);
    }
    gate.complete();
    await tester.pumpAndSettle();
    expect(find.byType(Dialog), findsNothing);
    expect(router.state.uri.path, Routes.courses);
    await app.close(tester);
  });

  testWidgets('an import that ends out of the app does not stay blocked', (
    tester,
  ) async {
    final app = TestApp();
    await app.subjects.addSubject('Algèbre');
    final gate = await startSlowImport(tester, app);
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    gate.complete();
    await pumpFrames(tester);
    for (final state in [
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.pumpAndSettle();
    expect(find.byType(Dialog), findsNothing);
    expect(router.state.uri.path, Routes.courses);
    await app.close(tester);
  });

  testWidgets('a refused or failed import gives the settings back', (
    tester,
  ) async {
    final app = TestApp();
    final id = await app.subjects.addSubject('Algèbre');
    await openConfirmation(tester, app);
    // Started since the choice of the file.
    await app.generations.addGeneration(
      subjectId: id,
      files: [AiFile(AiFileType.jpeg, Uint8List(1))],
    );
    await tester.tap(find.text('Remplacer'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Un cours est en préparation.'), findsOneWidget);
    expect(find.byType(Dialog), findsNothing);
    expect(router.state.uri.path, Routes.settings);

    await app.db.delete(app.db.generations).go();
    await tapRow(tester, import);
    await app.db.customStatement(
      'CREATE TRIGGER broken BEFORE DELETE ON subjects '
      "BEGIN SELECT RAISE(ABORT, 'broken'); END",
    );
    await tester.tap(find.text('Remplacer'));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Impossible d’importer ce fichier.'),
      findsOneWidget,
    );
    expect(find.byType(Dialog), findsNothing);
    expect(router.state.uri.path, Routes.settings);
    await app.close(tester);
  });

  testWidgets('pages added while the file is read are not lost', (
    tester,
  ) async {
    final app = TestApp();
    await app.subjects.addSubject('Algèbre');
    app.picker.photos = [testPhoto(1)];
    await openConfirmation(tester, app);
    await tester.tap(find.text('Annuler'));
    await tester.pumpAndSettle();

    for (final answer in ['Rester', 'Quitter']) {
      router.go(Routes.settings);
      await tester.pumpAndSettle();
      final gate = Completer<void>();
      app.backupFiles.beforeChoosing = () => gate.future;
      await tester.ensureVisible(find.text(import));
      await tester.pumpAndSettle();
      await tester.tap(find.text(import));
      await pumpFrames(tester);
      unawaited(router.push(Routes.newCourse));
      await pumpFrames(tester);
      await tester.ensureVisible(find.text('Galerie'));
      await pumpFrames(tester);
      await tester.tap(find.text('Galerie'));
      await pumpFrames(tester);
      gate.complete();
      await tester.pumpAndSettle();

      await tester.tap(find.text('Remplacer'));
      await tester.pumpAndSettle();
      expect(find.text('Quitter sans envoyer ?'), findsOneWidget);
      await tester.tap(find.text(answer));
      await tester.pumpAndSettle();
      final stays = answer == 'Rester';
      expect(
        find.byType(NewCourseScreen),
        stays ? findsOneWidget : findsNothing,
      );
      expect(
        find.text('Sauvegarde importée.'),
        stays ? findsNothing : findsOneWidget,
      );
    }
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

      final gate = Completer<void>();
      unawaited(app.db.transaction(() => gate.future));
      await tester.ensureVisible(find.text('Remplacer'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Remplacer'));
      await pumpFrames(tester);
      expect(progress, findsOneWidget);
      gate.complete();
      await tester.pumpAndSettle();
      await app.close(tester);
    });
  }
}
