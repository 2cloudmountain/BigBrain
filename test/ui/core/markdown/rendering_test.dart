import 'package:big_brain/ui/core/design/app_text.dart';
import 'package:big_brain/ui/core/markdown/callout_builder.dart';
import 'package:big_brain/ui/core/markdown/math_builder.dart';
import 'package:big_brain/ui/core/markdown/math_markdown.dart';
import 'package:flutter/services.dart';
import 'package:flutter_math_fork/flutter_math.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/test_app.dart';

/// What the reader sees. The fuzz tests check that nothing crashes; here, that
/// nothing disappears, overlaps or has the wrong size.
void main() {
  // The real font: the one of the tests is much wider.
  setUpAll(() async {
    final loader = FontLoader(AppText.fontFamily)
      ..addFont(rootBundle.load('assets/fonts/Outfit-400.ttf'));
    await loader.load();
  });

  Future<void> show(
    WidgetTester tester,
    String data, {
    double textScale = 1,
  }) async {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: MediaQueryData(
            size: const Size(360, 800),
            textScaler: TextScaler.linear(textScale),
          ),
          child: Scaffold(
            body: SingleChildScrollView(child: MathMarkdown(data)),
          ),
        ),
      ),
    );
    expect(tester.takeException(), isNull);
  }

  testWidgets('a tall inline formula does not cover the lines around', (
    tester,
  ) async {
    await show(tester, r'Avant $\dfrac{a}{b}$ après.');
    final formula = tester.getRect(find.byType(Math));
    final paragraph = tester.getRect(findMarkdown('Avant').first);
    expect(formula.top, greaterThanOrEqualTo(paragraph.top - 1));
    expect(formula.bottom, lessThanOrEqualTo(paragraph.bottom + 1));
  });

  for (final scale in [1.0, 1.3, 2.0]) {
    testWidgets('the number of a list item stays on one line, left of its text '
        '(text x $scale)', (tester) async {
      await show(
        tester,
        [for (var i = 1; i <= 12; i++) '$i. Point $i'].join('\n'),
        textScale: scale,
      );
      final Rect(height: lineHeight, :right) = tester.getRect(find.text('1.'));
      for (var i = 1; i <= 12; i++) {
        final number = tester.getRect(find.text('$i.'));
        expect(number.height, lineHeight, reason: '$i.');
        // Aligned on the dot, as wide as the number only.
        expect(number.right, closeTo(right, 0.1), reason: '$i.');
        expect(number.width, i < 10 ? lessThan(20 * scale) : anything);
        expect(
          number.right,
          lessThanOrEqualTo(
            tester.getRect(findMarkdown('Point $i').first).left,
          ),
          reason: '$i.',
        );
      }
    });
  }

  testWidgets('a larger font enlarges inline and display formulas alike', (
    tester,
  ) async {
    const text = '\$x\$ texte\n\n\$\$\nx\n\$\$';
    await show(tester, text);
    final normal = tester.getRect(find.byType(Math).last).height;
    await show(tester, text, textScale: 2);
    // getRect and not getSize: it includes the enlargement made by the
    // paragraph around an inline formula.
    for (final formula in [find.byType(Math).first, find.byType(Math).last]) {
      expect(tester.getRect(formula).height, closeTo(normal * 2, 0.5));
    }
  });

  testWidgets('an inline formula keeps the spaces around its signs', (
    tester,
  ) async {
    Future<double> widthOf(String data) async {
      await show(tester, data);
      var width = 0.0;
      for (final piece in find.byType(Math).evaluate()) {
        width += (piece.renderObject! as RenderBox).size.width;
      }
      return width;
    }

    // Cut after = and + when inline, in one piece when alone on its line.
    final inline = await widthOf(r'Soit $a = b + c$ ici.');
    final display = await widthOf('\$\$\na = b + c\n\$\$');
    expect(inline, closeTo(display, 1));
  });

  testWidgets('a line break in the text is shown', (tester) async {
    await show(tester, 'Conditions :\n(1) stable ;\n(2) inverse.');
    expect(findMarkdown('Conditions :\n(1) stable ;\n(2)'), findsOneWidget);
  });

  testWidgets('a line starting with an HTML tag stays visible', (tester) async {
    for (final data in [
      '<p> VISIBLE',
      '<details>\n<summary>Titre</summary>\nVISIBLE\n</details>',
      '<br>\nVISIBLE',
      '<!-- oubli\n\nVISIBLE',
      "<?php echo 1;\n\nVISIBLE",
      'Texte\n<div>VISIBLE',
    ]) {
      await show(tester, data);
      expect(findMarkdown('VISIBLE'), findsWidgets, reason: data);
    }
  });

  testWidgets(r'a $$ opened after some text is a formula', (tester) async {
    await show(
      tester,
      'On a : \$\$\nx = 1\n\$\$\n\n## Titre\n\nTexte \$y\$.\n\n'
      '> [!info] Encadré\n> Corps\n\n\$\$\nz\n\$\$\n\nFin.',
    );
    expect(find.byType(Math), findsNWidgets(3));
    expect(find.byType(MathError), findsNothing);
    expect(find.byType(Callout), findsOneWidget);
    expect(findMarkdown('Titre'), findsOneWidget);
    expect(findMarkdown('Fin.'), findsOneWidget);
  });

  testWidgets(r'a missing closing $$ does not swallow the rest', (
    tester,
  ) async {
    await show(tester, '\$\$\nx = 1\n\n## Titre\n\nFin.');
    expect(find.byType(Math), findsOneWidget);
    expect(find.byType(MathError), findsNothing);
    expect(findMarkdown('Titre'), findsOneWidget);
    expect(findMarkdown('Fin.'), findsOneWidget);
  });

  testWidgets('the folding sign of a callout is not in its title', (
    tester,
  ) async {
    await show(tester, '> [!success]- Réponses\n> Corps');
    expect(tester.widget<Callout>(find.byType(Callout)).title, 'Réponses');
  });

  testWidgets('the code of a long unreadable formula is not shrunk', (
    tester,
  ) async {
    await show(tester, 'Avant \$\\inconnue{${'abc ' * 40}}\$ après.');
    expect(find.byType(MathError), findsOneWidget);
    expect(
      find.ancestor(
        of: find.byType(MathError),
        matching: find.byType(FittedBox),
      ),
      findsNothing,
    );
  });
}
