import 'dart:io';

import 'package:flutter_math_fork/flutter_math.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:big_brain/ui/core/design/app_colors.dart';
import 'package:big_brain/ui/core/design/app_sizes.dart';
import 'package:big_brain/ui/core/markdown/callout_builder.dart';
import 'package:big_brain/ui/core/markdown/callout_type.dart';
import 'package:big_brain/ui/core/markdown/math_builder.dart';
import 'package:big_brain/ui/core/markdown/math_markdown.dart';
import 'package:big_brain/ui/core/theme.dart';

/// Shows [data] with MathMarkdown, in a scrolling page like the reader, on a
/// screen as narrow as a phone's (360 points wide).
Future<void> showMarkdown(
  WidgetTester tester,
  String data, {
  ThemeData? theme,
}) {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  return tester.pumpWidget(
    MaterialApp(
      theme: theme,
      home: Scaffold(body: SingleChildScrollView(child: MathMarkdown(data))),
    ),
  );
}

/// Finds a text that contains [text], even inside a Text.rich (the text of
/// a paragraph with formulas is one).
Finder findText(String text) => find.textContaining(text, findRichText: true);

void main() {
  testWidgets('a callout is drawn as a Callout, with its title and body', (
    WidgetTester tester,
  ) async {
    await showMarkdown(tester, '> [!info] Définition 10\n> Le corps.');

    expect(find.byType(Callout), findsOneWidget);
    final callout = tester.widget<Callout>(find.byType(Callout));
    expect(callout.type, CalloutType.info);
    expect(callout.title, 'Définition 10');
    expect(callout.body, 'Le corps.');
    expect(findText('Définition 10'), findsOneWidget);
    expect(findText('Le corps.'), findsOneWidget);
  });

  testWidgets('the formulas of the title and body are drawn', (
    WidgetTester tester,
  ) async {
    await showMarkdown(
      tester,
      '> [!warning] Piège : \$a \\neq b\$\n'
      '> Soit \$x \\in G\$.\n'
      '>\n'
      '> \$\$\n'
      '> f(x) = x^2\n'
      '> \$\$',
    );

    final formulas = find.descendant(
      of: find.byType(Callout),
      matching: find.byType(Math),
    );
    // Inline formulas are cut into pieces (texBreak): at least 3 widgets.
    expect(formulas, findsAtLeastNWidgets(3));
    expect(find.byType(MathError), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('a normal quote is not a Callout', (WidgetTester tester) async {
    await showMarkdown(tester, '> Une citation.');

    expect(find.byType(Callout), findsNothing);
    expect(findText('Une citation.'), findsOneWidget);
  });

  for (final (name, theme) in [('light', lightTheme), ('dark', darkTheme)]) {
    testWidgets('the 8 types are drawn without error ($name theme)', (
      WidgetTester tester,
    ) async {
      final text = [
        for (final type in CalloutType.values)
          '> [!${type.name}]\n> Corps de ${type.name}.',
      ].join('\n\n');
      await showMarkdown(tester, text, theme: theme);

      expect(find.byType(Callout), findsNWidgets(CalloutType.values.length));
      for (final type in CalloutType.values) {
        expect(findText(type.defaultTitle), findsOneWidget);
      }
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('the sample course shows its 21 callouts', (
    WidgetTester tester,
  ) async {
    await showMarkdown(
      tester,
      File('assets/examples/course.md').readAsStringSync(),
    );

    expect(find.byType(Callout, skipOffstage: false), findsNWidgets(21));
    expect(find.byType(MathError), findsNothing);
    expect(tester.takeException(), isNull);
  });

  for (final name in ['exam', 'exercises']) {
    testWidgets('$name.md: the solutions are hidden, then drawn entirely', (
      WidgetTester tester,
    ) async {
      final text = File('assets/examples/$name.md').readAsStringSync();
      await showMarkdown(tester, text);
      Finder corrections() => find.byWidgetPredicate(
        (widget) => widget is Callout && widget.title == 'Correction',
        skipOffstage: false,
      );
      final count = '> [!success]- Correction'.allMatches(text).length;
      expect(corrections(), findsNWidgets(count));
      final formulas = find.byType(Math, skipOffstage: false);
      final hidden = tester.widgetList(formulas).length;
      expect(findText('On raisonne'), findsNothing);
      expect(findText('Initialisation'), findsNothing);

      for (var i = 0; i < count; i++) {
        final title = find.descendant(
          of: corrections().at(i),
          matching: find.text('Correction', skipOffstage: false),
        );
        await tester.ensureVisible(title);
        await tester.pumpAndSettle();
        await tester.tap(title, warnIfMissed: false);
        await tester.pumpAndSettle();
      }
      expect(tester.widgetList(formulas).length, greaterThan(hidden + 20));
      expect(find.byType(MathError, skipOffstage: false), findsNothing);
      if (name == 'exam') {
        // A list, and a callout inside the solution.
        expect(
          find.textContaining(
            'Initialisation',
            findRichText: true,
            skipOffstage: false,
          ),
          findsWidgets,
        );
        expect(
          find.descendant(
            of: corrections().last,
            matching: find.byType(Callout, skipOffstage: false),
          ),
          findsOneWidget,
        );
      }
      expect(tester.takeException(), isNull);
    });
  }

  for (final (name, theme, expectedInk) in [
    ('light', lightTheme, AppColors.light.ink),
    ('dark', darkTheme, AppColors.dark.ink),
  ]) {
    testWidgets(
      'callout uses 8 dp flat left bar with no background or radius ($name)',
      (tester) async {
        final expectedBarColors = <CalloutType, Color>{
          CalloutType.info: AppColors.blue,
          CalloutType.abstract: AppColors.blue,
          CalloutType.important: AppColors.coral,
          CalloutType.warning: AppColors.coral,
          CalloutType.tip: AppColors.apricot,
          CalloutType.question: AppColors.apricot,
          CalloutType.note: expectedInk,
          CalloutType.success: expectedInk,
        };

        for (final entry in expectedBarColors.entries) {
          await showMarkdown(
            tester,
            '> [!${entry.key.name}] Titre\n> Corps',
            theme: theme,
          );
          final box = tester.widget<DecoratedBox>(
            find.descendant(
              of: find.byType(Callout),
              matching: find.byType(DecoratedBox),
            ),
          );
          final decoration = box.decoration as BoxDecoration;
          expect(decoration.color, isNull);
          expect(decoration.borderRadius, isNull);
          final border = decoration.border! as Border;
          expect(border.left.width, AppSizes.spaceS);
          expect(border.left.color, entry.value);
        }
      },
    );
  }

  group('foldable callout', () {
    final chevron = find.byIcon(Icons.expand_more);

    testWidgets('- is closed at first, and its title opens and closes it', (
      tester,
    ) async {
      await showMarkdown(tester, '> [!success]- Réponses\n> Le corps.\n\nFin.');
      expect(findText('Réponses'), findsOneWidget);
      expect(findText('Le corps.'), findsNothing);
      expect(chevron, findsOneWidget);
      final closedEnd = tester.getTopLeft(findText('Fin.')).dy;

      await tester.tap(findText('Réponses'), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(findText('Le corps.'), findsOneWidget);
      expect(tester.getTopLeft(findText('Fin.')).dy, greaterThan(closedEnd));

      await tester.tap(findText('Réponses'), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(findText('Le corps.'), findsNothing);
      expect(tester.getTopLeft(findText('Fin.')).dy, closedEnd);
    });

    testWidgets('+ is open at first, and the whole title line closes it', (
      tester,
    ) async {
      await showMarkdown(tester, '> [!tip]+ Titre\n> Le corps.');
      expect(findText('Le corps.'), findsOneWidget);

      await tester.tap(chevron, warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(findText('Le corps.'), findsNothing);
    });

    testWidgets('no sign, or nothing to open: no button', (tester) async {
      await showMarkdown(
        tester,
        '> [!info] Titre\n> Le corps.\n\n> [!info]- Sans corps',
      );
      expect(chevron, findsNothing);
      expect(
        find.descendant(
          of: find.byType(Callout),
          matching: find.byType(InkWell),
        ),
        findsNothing,
      );
      expect(findText('Le corps.'), findsOneWidget);
      expect(findText('Sans corps'), findsOneWidget);
    });

    testWidgets('a link in the title does not take the tap', (tester) async {
      await showMarkdown(
        tester,
        '> [!info]- [Lien](https://example.com)\n> Le corps.',
      );
      await tester.tap(findText('Lien'), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(findText('Le corps.'), findsOneWidget);
    });

    testWidgets('the title is a big enough button that says its state', (
      tester,
    ) async {
      final semantics = tester.ensureSemantics();
      await showMarkdown(tester, '> [!success]- Réponses\n> Le corps.');
      final title = find.semantics.byLabel('Réponses');
      Matcher button({required bool isExpanded}) => isSemantics(
        label: 'Réponses',
        isButton: true,
        hasTapAction: true,
        hasExpandedState: true,
        isExpanded: isExpanded,
      );
      expect(title, button(isExpanded: false));
      expect(find.semantics.byLabel('Le corps.'), findsNothing);
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));

      tester.semantics.tap(title);
      await tester.pumpAndSettle();
      expect(title, button(isExpanded: true));
      expect(find.semantics.byLabel('Le corps.'), findsOne);
      semantics.dispose();
    });

    testWidgets('no animation when the phone asks for none', (tester) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      await showMarkdown(tester, '> [!tip]- Titre\n> Le corps.\n\nFin.');
      await tester.tap(findText('Titre'), warnIfMissed: false);
      await tester.pump();
      await tester.pump();
      final end = tester.getTopLeft(findText('Fin.')).dy;
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(findText('Fin.')).dy, end);
    });

    testWidgets('nested callouts fold on their own, and the inner one is '
        'found again as it was left', (tester) async {
      await showMarkdown(
        tester,
        '> [!note]- Dehors\n> Corps A.\n>\n> > [!tip]- Dedans\n> > Corps B.',
      );
      await tester.tap(findText('Dehors'), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(findText('Corps A.'), findsOneWidget);
      expect(findText('Corps B.'), findsNothing);

      await tester.tap(findText('Dedans'), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(findText('Corps A.'), findsOneWidget);
      expect(findText('Corps B.'), findsOneWidget);

      await tester.tap(findText('Dehors'), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(findText('Dedans'), findsNothing);

      await tester.tap(findText('Dehors'), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(findText('Corps B.'), findsOneWidget);
    });

    testWidgets('another text at the same place starts in its own state', (
      tester,
    ) async {
      await showMarkdown(tester, '> [!tip]- Un\n> Corps A.');
      await tester.tap(findText('Un'), warnIfMissed: false);
      await tester.pumpAndSettle();

      await showMarkdown(tester, '> [!tip]- Deux\n> Corps B.');
      await tester.pumpAndSettle();
      expect(findText('Deux'), findsOneWidget);
      expect(findText('Corps B.'), findsNothing);
    });

    for (final data in ['> [!tip]- Titre\n>\n>', '> [!tip]- Titre\n>   ']) {
      testWidgets('nothing to open when the body is blank: '
          '${data.replaceAll('\n', r'\n')}', (tester) async {
        await showMarkdown(tester, data);
        expect(findText('Titre'), findsOneWidget);
        expect(find.byIcon(Icons.expand_more), findsNothing);
      });
    }

    testWidgets('fits a small screen with a text twice as big', (tester) async {
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await showMarkdown(
        tester,
        '> [!success]- Réponses de l\'exercice sur les groupes\n> Corps.',
      );
      tester.view.physicalSize = const Size(960, 1704); // 320 x 568
      await tester.pump();
      await tester.tap(findText('Réponses'), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(findText('Corps.'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });
}
