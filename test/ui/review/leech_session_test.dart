import 'dart:io';

import 'package:big_brain/data/repositories/card_repository.dart';
import 'package:big_brain/data/repositories/settings_repository.dart';
import 'package:big_brain/domain/scheduling/fsrs_scheduler.dart';
import 'package:big_brain/domain/scheduling/scheduler.dart';
import 'package:big_brain/ui/core/design/app_text.dart';
import 'package:big_brain/ui/core/theme.dart';
import 'package:big_brain/ui/review/review_session_screen.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../helpers/lapses.dart';
import '../../helpers/test_app.dart';

void main() {
  final now = DateTime(2026, 12, 21, 10);
  const mark = 'Souvent oubliée';
  final notice = find.textContaining('Fiche précédente souvent oubliée');

  /// A session whose first card, known, was already forgotten [lapses] times.
  /// The [others] are new.
  Future<(TestApp, int)> start(
    WidgetTester tester, {
    required int lapses,
    int others = 1,
  }) async {
    final app = TestApp();
    await app.addCourse(
      await app.subjects.addSubject('A'),
      'C',
      count: 1 + others,
    );
    final id = (await app.db.select(app.db.cards).get()).first.id;
    await makeKnown(app.db, id, now);
    await addReviews(app.db, id, lapses);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<CardRepository>.value(value: app.cards),
          Provider<SettingsRepository>.value(value: app.settings),
          Provider<Scheduler>.value(value: const FsrsScheduler()),
        ],
        child: MaterialApp(
          theme: lightTheme,
          home: ReviewSessionScreen(clock: () => now),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(findMarkdown('Question 1'), findsOneWidget);
    return (app, id);
  }

  Future<void> grade(WidgetTester tester, String label) async {
    if (find.text('Afficher la réponse').evaluate().isNotEmpty) {
      await tester.tap(find.text('Afficher la réponse'));
      await tester.pumpAndSettle();
    }
    await tester.tap(find.text(label));
    await tester.pumpAndSettle();
  }

  for (final (before, isTold) in [
    (6, false),
    (7, true),
    (8, false),
    (10, false),
    (11, true),
    (15, true),
  ]) {
    testWidgets('lapse number ${before + 1}: '
        '${isTold ? 'told' : 'nothing said'}', (tester) async {
      final (app, _) = await start(tester, lapses: before);
      expect(find.text(mark), before >= 8 ? findsOneWidget : findsNothing);
      await grade(tester, 'À revoir');
      expect(notice, isTold ? findsOneWidget : findsNothing);
      if (isTold) {
        expect(find.textContaining('(${before + 1} fois)'), findsOneWidget);
      }
      await app.close(tester);
    });
  }

  testWidgets('another grade on a leech says nothing', (tester) async {
    final (app, _) = await start(tester, lapses: 8);
    await grade(tester, 'Difficile');
    expect(notice, findsNothing);
    await app.close(tester);
  });

  testWidgets('the mark shows when the card comes back; failing it again in '
      'its steps says nothing', (tester) async {
    final (app, id) = await start(tester, lapses: 7, others: 0);
    expect(find.text(mark), findsNothing);
    await grade(tester, 'À revoir');
    expect(find.text(mark), findsOneWidget);
    expect(notice, findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(notice, findsNothing);

    await grade(tester, 'À revoir');
    expect(notice, findsNothing);
    expect((await app.cards.getCard(id)).lapses, 8);
    await app.close(tester);
  });

  testWidgets('cancelling the grade removes the mark and the notice; the same '
      'grade tells it again', (tester) async {
    final (app, id) = await start(tester, lapses: 7);
    await grade(tester, 'À revoir');
    expect(notice, findsOneWidget);

    await tester.tap(find.byTooltip('Annuler la dernière note'));
    await tester.pumpAndSettle();
    expect(findMarkdown('Réponse 1'), findsOneWidget);
    expect(find.text(mark), findsNothing);
    expect(notice, findsNothing);
    expect((await app.cards.getCard(id)).lapses, 7);

    await grade(tester, 'À revoir');
    expect(find.textContaining('(8 fois)'), findsOneWidget);
    await app.close(tester);
  });

  testWidgets('"Suspendre" in the notice leaves the current card alone, and '
      'can be cancelled', (tester) async {
    final (app, id) = await start(tester, lapses: 7);
    await grade(tester, 'À revoir');
    await tester.tap(find.text('Afficher la réponse'));
    await tester.pumpAndSettle();
    expect(find.text('2 restantes'), findsOneWidget);

    await tester.tap(find.text('Suspendre'));
    await tester.pumpAndSettle();
    expect(find.text('Fiche suspendue'), findsOneWidget);
    expect((await app.cards.getCard(id)).suspended, isTrue);
    expect(find.text('1 restante'), findsOneWidget);
    expect(findMarkdown('Réponse 2'), findsOneWidget);

    await tester.tap(find.text('Annuler'));
    await tester.pumpAndSettle();
    expect((await app.cards.getCard(id)).suspended, isFalse);
    expect(find.text('2 restantes'), findsOneWidget);
    expect(findMarkdown('Réponse 2'), findsOneWidget);

    await grade(tester, 'Facile');
    expect(findMarkdown('Question 1'), findsOneWidget);
    expect(find.text(mark), findsOneWidget);
    await app.close(tester);
  });

  testWidgets('"Suspendre" when the card is already back on screen', (
    tester,
  ) async {
    final (app, id) = await start(tester, lapses: 7, others: 0);
    await grade(tester, 'À revoir');
    await tester.tap(find.text('Suspendre'));
    await tester.pumpAndSettle();
    expect(find.text('Session terminée'), findsOneWidget);
    expect((await app.cards.getCard(id)).suspended, isTrue);

    await tester.tap(find.text('Annuler'));
    await tester.pumpAndSettle();
    expect(findMarkdown('Question 1'), findsOneWidget);
    await app.close(tester);
  });

  testWidgets('"Suspendre" once the card has left the session: cancelling '
      'does not bring it back', (tester) async {
    final (app, id) = await start(tester, lapses: 7, others: 0);
    await grade(tester, 'À revoir');
    await grade(tester, 'Bien');
    expect(find.text('Session terminée'), findsOneWidget);
    await tester.tap(find.text('Suspendre'));
    await tester.pumpAndSettle();
    expect((await app.cards.getCard(id)).suspended, isTrue);
    await tester.tap(find.text('Annuler'));
    await tester.pumpAndSettle();
    expect((await app.cards.getCard(id)).suspended, isFalse);
    expect(find.text('Session terminée'), findsOneWidget);
    await app.close(tester);
  });

  testWidgets('"Suspendre" still works after the screen is closed', (
    tester,
  ) async {
    final (app, id) = await start(tester, lapses: 7);
    await grade(tester, 'À revoir');
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    navigator.pushReplacement(
      MaterialPageRoute<void>(builder: (_) => const Scaffold()),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Suspendre'));
    await tester.pumpAndSettle();
    expect((await app.cards.getCard(id)).suspended, isTrue);
    expect(tester.takeException(), isNull);
    await app.close(tester);
  });

  testWidgets('the notice of a closed session leaves when another one opens', (
    tester,
  ) async {
    final (app, id) = await start(tester, lapses: 7);
    await grade(tester, 'À revoir');
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    navigator.pushReplacement(
      MaterialPageRoute<void>(builder: (_) => const Scaffold()),
    );
    await tester.pumpAndSettle();
    expect(notice, findsOneWidget);

    navigator.pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => ReviewSessionScreen(clock: () => now),
      ),
    );
    await tester.pumpAndSettle();
    // Its button would suspend the card without telling the new session.
    expect(notice, findsNothing);
    expect(find.text('Suspendre'), findsNothing);
    expect(find.text('2 restantes'), findsOneWidget);
    expect((await app.cards.getCard(id)).suspended, isFalse);
    await app.close(tester);
  });

  testWidgets('another message stays when a session opens', (tester) async {
    final (app, _) = await start(tester, lapses: 0);
    await tester.tap(find.byTooltip('Options'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Suspendre'));
    await tester.pumpAndSettle();
    tester
        .state<NavigatorState>(find.byType(Navigator))
        .pushReplacement(
          MaterialPageRoute<void>(
            builder: (_) => ReviewSessionScreen(clock: () => now),
          ),
        );
    await tester.pumpAndSettle();
    expect(find.text('Fiche suspendue'), findsOneWidget);
    await app.close(tester);
  });

  for (final size in const [Size(320, 568), Size(740, 360)]) {
    testWidgets('mark and notice fit with a large text ($size)', (
      tester,
    ) async {
      // The letters of the default test font are far too wide.
      await tester.runAsync(() async {
        final font = FontLoader(AppText.fontFamily);
        for (final weight in [400, 500, 600]) {
          final file = File('assets/fonts/Outfit-$weight.ttf');
          final bytes = file.readAsBytesSync();
          font.addFont(Future.value(ByteData.sublistView(bytes)));
        }
        await font.load();
      });
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final (app, _) = await start(tester, lapses: 11, others: 0);
      expect(find.text(mark), findsOneWidget);
      await grade(tester, 'À revoir');
      expect(notice, findsOneWidget);
      expect(tester.takeException(), isNull);
      await app.close(tester);
    });
  }
}
