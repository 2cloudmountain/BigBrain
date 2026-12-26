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
}
