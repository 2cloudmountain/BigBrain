import 'dart:async';
import 'dart:io';

import 'package:big_brain/app_version.dart';
import 'package:big_brain/data/services/database/app_database.dart';
import 'package:big_brain/domain/models/ai_choice.dart';
import 'package:big_brain/routing/router.dart';
import 'package:big_brain/ui/core/design/app_sizes.dart';
import 'package:big_brain/ui/core/design/giant_word.dart';
import 'package:big_brain/ui/core/design/reading_row.dart';
import 'package:big_brain/ui/settings/settings_view_model.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';

import '../../helpers/test_ai.dart';
import '../../helpers/test_app.dart';

/// Taps "Tester la clé" and waits for the result.
///
/// The time is simulated in a widget test, but the streams of the http package
/// need the real one: runAsync lets it pass for a moment.
Future<void> testTheKey(WidgetTester tester) async {
  await tester.tap(find.text('Tester la clé'));
  await tester.pump();
  expect(find.text('Test en cours...'), findsOneWidget);
  for (var i = 0; i < 50; i++) {
    if (find.text('Test en cours...').evaluate().isEmpty) break;
    await tester.runAsync(() => Future<void>.delayed(Duration.zero));
    await tester.pump();
  }
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('enter a key, test it, then delete it', (tester) async {
    final app = TestApp(
      ai: testAiRepository(onSend: (_) async => http.Response('{}', 200)),
    );
    await app.open(tester, Routes.settings);
    expect(find.text('Non configurée'), findsOneWidget);
    expect(find.text('Tester la clé'), findsNothing);

    await tester.tap(find.text('Clé API Claude'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<TextField>(find.byType(TextField)).obscureText,
      isTrue,
    );

    // A wrong text stays in the dialog, with an explanation.
    await tester.enterText(find.byType(TextField), 'bonjour');
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Ce n’est pas une clé Claude'), findsOneWidget);

    await tester.enterText(find.byType(TextField), testKey);
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('Enregistrée (se termine par WXYZ)'), findsOneWidget);
    expect(find.textContaining(testKey), findsNothing);

    await testTheKey(tester);
    expect(find.text('Clé valide'), findsOneWidget);

    await tester.tap(find.byTooltip('Supprimer la clé'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Supprimer'));
    await tester.pumpAndSettle();
    expect(find.text('Non configurée'), findsOneWidget);
    expect(find.text('Clé valide'), findsNothing);
    await app.close(tester);
  });

  testWidgets('a refused key: clear message, gone with a new key', (
    tester,
  ) async {
    final app = TestApp(
      ai: testAiRepository(
        onSend: (_) async => claudeError(401, 'authentication_error'),
        saved: {'claude_api_key': testKey},
      ),
    );
    await app.open(tester, Routes.settings);
    await testTheKey(tester);
    expect(find.textContaining('Clé refusée'), findsOneWidget);

    await tester.tap(find.text('Clé API Claude'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '${testKey}2');
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Clé refusée'), findsNothing);
    await app.close(tester);
  });

  testWidgets('choice of the AI: kept, and only in debug mode', (tester) async {
    final app = TestApp();
    await app.open(tester, Routes.settings);
    bool isOn() => tester.widget<Switch>(find.byType(Switch)).value;
    expect(isOn(), isTrue);
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(isOn(), isFalse);
    await app.close(tester);

    final release = TestApp(ai: testAiRepository(choice: AiChoice.none));
    await release.open(tester, Routes.settings);
    expect(find.byType(Switch), findsNothing);
    await release.close(tester);

    final trial = TestApp(ai: testAiRepository(choice: AiChoice.trial));
    await trial.open(tester, Routes.settings);
    expect(isOn(), isFalse);
    expect(find.textContaining('Version d’essai.'), findsOneWidget);
    await tester.tap(find.byType(Switch));
    await tester.pumpAndSettle();
    expect(isOn(), isTrue);
    await trial.close(tester);
  });

  testWidgets('a screen reader gets one element for the choice of the AI', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final app = TestApp();
    await app.open(tester, Routes.settings);
    Matcher isChoice({required bool isOn}) =>
        isSemantics(hasToggledState: true, isToggled: isOn, hasTapAction: true);
    final node = tester.getSemantics(find.byType(Switch));
    expect(node.label, contains('Utiliser la vraie IA'));
    expect(node, isChoice(isOn: true));
    expect(tester.getSemantics(find.text('Utiliser la vraie IA')), same(node));

    tester.semantics.tap(find.semantics.byLabel(RegExp('la vraie IA')));
    await tester.pumpAndSettle();
    expect(tester.getSemantics(find.byType(Switch)), isChoice(isOn: false));
    await app.close(tester);
    semantics.dispose();
  });

  testWidgets('new cards per day: refused if empty, then saved', (
    tester,
  ) async {
    final app = TestApp();
    await app.open(tester, Routes.settings);
    expect(find.text('20 au maximum'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.text('Nouvelles fiches par jour'),
      100,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Nouvelles fiches par jour'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '');
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();
    expect(find.textContaining('entre 0 et 999'), findsOneWidget);

    await tester.enterText(find.byType(TextField), '5');
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();
    expect(find.text('5 au maximum'), findsOneWidget);
    expect(await app.settings.getNewCardsPerDay(), 5);
    await app.close(tester);
  });

  testWidgets('money spent: updated while the screen is open', (tester) async {
    final app = TestApp();
    await app.open(tester, Routes.settings);
    expect(find.textContaining('Ce mois-ci : 0,000\u00A0\$'), findsOneWidget);
    Future<void> spend(DateTime date, int outputTokens) => app.db
        .into(app.db.aiExpenses)
        .insert(
          AiExpensesCompanion.insert(
            spentAt: date.toUtc(),
            model: 'claude-sonnet-5-6',
            inputTokens: 0,
            outputTokens: outputTokens,
          ),
        );
    await spend(DateTime.now(), 100000);
    await spend(DateTime(2020), 200000);
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Ce mois-ci : 1,000\u00A0\$\nTotal : 3,000\u00A0\$'),
      findsOneWidget,
    );
    await app.close(tester);
  });

  test('the version shown is the one of pubspec.yaml', () {
    expect(
      File('pubspec.yaml').readAsStringSync(),
      contains('\nversion: $appVersion+'),
    );
  });

  testWidgets('readable on a small phone with large text', (tester) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final app = TestApp(
      ai: testAiRepository(saved: {'claude_api_key': testKey}),
    );
    await app.open(tester, Routes.settings);
    await tester.tap(find.text('Clé API Claude'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'bonjour');
    await tester.tap(find.text('Enregistrer'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Ce n’est pas une clé Claude'), findsOneWidget);
    await app.close(tester);
  });

  test('a test that ends after the screen was closed', () async {
    final answer = Completer<http.Response>();
    var calls = 0;
    final app = TestApp();
    addTearDown(app.db.close);
    final viewModel = SettingsViewModel(
      testAiRepository(
        onSend: (_) {
          calls++;
          return answer.future;
        },
        saved: {'claude_api_key': testKey},
      ),
      app.settings,
      app.generations,
    );
    final first = viewModel.testKey();
    await viewModel.testKey(); // Double tap: ignored.
    viewModel.dispose();
    answer.complete(http.Response('{}', 200));
    await first; // notifyListeners after dispose would throw here.
    expect(calls, 1);
  });

  testWidgets('split title is exposed as one header word and badges appear', (
    tester,
  ) async {
    final app = TestApp(
      ai: testAiRepository(
        onSend: (_) async => http.Response('{}', 200),
        saved: {'claude_api_key': testKey},
      ),
    );
    await app.open(tester, Routes.settings);

    final semantics = tester.getSemantics(find.bySemanticsLabel('Réglages'));
    expect(semantics.label, 'Réglages');
    expect(semantics.flagsCollection.isHeader, isTrue);

    await testTheKey(tester);
    expect(find.byType(StatusDoneBadge), findsOneWidget);
    await app.close(tester);
  });

  for (final (label, size, textScale, brightness) in [
    ('320x568 @ 200% light', const Size(320, 568), 2.0, Brightness.light),
    ('320x568 @ 200% dark', const Size(320, 568), 2.0, Brightness.dark),
    ('740x360 landscape', const Size(740, 360), 1.0, Brightness.light),
    ('393x852 phone dark', const Size(393, 852), 1.0, Brightness.dark),
    ('1280x800 wide light', const Size(1280, 800), 1.0, Brightness.light),
    ('1280x800 wide dark', const Size(1280, 800), 1.0, Brightness.dark),
  ]) {
    testWidgets('settings screen fits without overflow: $label', (
      tester,
    ) async {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      tester.platformDispatcher.textScaleFactorTestValue = textScale;
      tester.platformDispatcher.platformBrightnessTestValue = brightness;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);

      final app = TestApp(
        ai: testAiRepository(
          onSend: (_) async => claudeError(401, 'authentication_error'),
          saved: {'claude_api_key': testKey},
        ),
      );
      await app.open(tester, Routes.settings);
      expect(
        find.descendant(
          of: find.byType(GiantWord),
          matching: find.bySemanticsLabel('Réglages'),
        ),
        findsOneWidget,
      );
      expect(find.textContaining(testKey), findsNothing);

      if (size.width >= AppSizes.wideBreakpoint) {
        final rowWidth = tester.getSize(find.byType(ReadingRow).first).width;
        expect(rowWidth, lessThanOrEqualTo(AppSizes.maxReadingWidth + 0.5));
      }

      // Open delete dialog and cancel to confirm dialog fits in this viewport.
      await tester.tap(find.byTooltip('Supprimer la clé'));
      await tester.pumpAndSettle();
      expect(find.text('Supprimer la clé ?'), findsOneWidget);
      await tester.tap(find.text('Annuler'));
      await tester.pumpAndSettle();

      await app.close(tester);
    });
  }
}
