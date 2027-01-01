import 'dart:io';

import 'package:flutter_math_fork/flutter_math.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:big_brain/ui/core/markdown/math_builder.dart';
import 'package:big_brain/ui/core/markdown/math_markdown.dart';
import 'package:big_brain/ui/core/theme.dart';

/// Shows [data] with MathMarkdown, in a scrolling page like the reader, on a
/// screen as narrow as a phone's (360 points wide).
Future<void> showMarkdown(WidgetTester tester, String data) {
  tester.view.physicalSize = const Size(1080, 2400);
  tester.view.devicePixelRatio = 3;
  addTearDown(tester.view.reset);
  return tester.pumpWidget(
    MaterialApp(
      home: Scaffold(body: SingleChildScrollView(child: MathMarkdown(data))),
    ),
  );
}

void main() {
  testWidgets('the LaTeX test file is drawn without any error', (
    WidgetTester tester,
  ) async {
    await showMarkdown(
      tester,
      File('assets/examples/latex.md').readAsStringSync(),
    );

    expect(find.byType(Math), findsWidgets);
    expect(find.byType(MathError), findsNothing);
    // No exception while drawing (for example, an overflow).
    expect(tester.takeException(), isNull);
  });

  testWidgets('the sample course is drawn without any error', (
    WidgetTester tester,
  ) async {
    await showMarkdown(
      tester,
      File('assets/examples/course.md').readAsStringSync(),
    );

    expect(find.byType(MathError), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('in dark mode, the text takes the light color of the theme', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: darkTheme,
        home: const Scaffold(body: MathMarkdown('Texte')),
      ),
    );

    final richText = tester.widget<RichText>(
      find.textContaining('Texte', findRichText: true),
    );
    expect(richText.text.style!.color, darkTheme.colorScheme.onSurface);
  });

  testWidgets('a broken formula shows its code, the rest stays visible', (
    WidgetTester tester,
  ) async {
    await showMarkdown(tester, r'Avant $\frac{1}$ après $x$.');

    expect(find.byType(MathError), findsOneWidget);
    expect(find.text(r'$\frac{1}$'), findsOneWidget);
    // The text around is still there, in the same paragraph.
    expect(find.textContaining('Avant', findRichText: true), findsOneWidget);
    expect(find.textContaining('après', findRichText: true), findsOneWidget);
  });

  testWidgets('the text after a closing \$\$ is shown, and its formula too', (
    WidgetTester tester,
  ) async {
    await showMarkdown(
      tester,
      '\$\$\nx^2\n\$\$.\nDonc la suite converge vers \$l\$.\n\nFin',
    );

    expect(find.byType(Math), findsNWidgets(2));
    expect(find.byType(MathError), findsNothing);
    expect(
      find.textContaining('Donc la suite converge vers', findRichText: true),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('an image is never loaded: only its text is shown', (
    WidgetTester tester,
  ) async {
    await showMarkdown(
      tester,
      '![Schéma du cercle](https://example.com/a.png)',
    );

    expect(find.byType(Image), findsNothing);
    expect(find.text('[Image : Schéma du cercle]'), findsOneWidget);
  });
}
