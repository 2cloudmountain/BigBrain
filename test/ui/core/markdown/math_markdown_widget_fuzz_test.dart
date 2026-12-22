import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:big_brain/ui/core/markdown/math_markdown.dart';
import 'package:big_brain/ui/core/theme.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _widgetGrammarSeed = 20260701;
const _invalidLatexSeed = 20260702;
const _widgetMutationSeed = 20260703;
const _widgetRawSeed = 20260704;

const _widgetFragments = <String>[
  r'Texte simple avec $x^2 + 1$ et accents été, cœur, naïve.',
  r'Formule bloc : $$\frac{a + b}{c + d}$$ en ligne.',
  '\$\$\n\\int_0^1 x^2 \\thinspace dx = \\frac{1}{3}\n\$\$',
  r'Dollars échappés 5 \$ et 10 \$ et $ seul et $$ seul.',
  '> [!info] Définition \$x \\in G\$\n> Corps avec **gras** et _italique_.',
  '> [!tip]\n> Encadré sans titre.\n>\n> \$\$\n> f(x) = x^2\n> \$\$',
  '> [!unknown] Type inconnu 🔥\n> Ligne 1\n>\n> Ligne 2',
  '> [!warning] **Titre gras** \$\\frac{1}\$',
  '> [!note] ***\n> Titre uniquement en étoiles',
  '> Citation simple\n> deuxième ligne.',
  '> [!note] Externe\n> > [!tip] Interne\n> > \$a + b\$',
  '| A | B |\n|---|---|\n| \$x\$ | \$\\lvert y \\rvert\$ |',
  '| c1 | c2 | c3 | c4 | c5 | c6 |\n|---|---|---|---|---|---|\n| \$x^2\$ | mot | \$\\frac{1}{n}\$ | a | b | c |',
  '- puce 1 \$a\$\n  - sous-puce\n1. un\n2. deux',
  '```text\n> [!info] code\n\$x + y\$\n```',
  '![Image test](https://example.com/a.png)',
  r'Formule invalide $\frac{1}$ et $\foo{x}$ et $x^$ dans texte.',
  '\$\$\n\\begin{pmatrix} 1 & 2\n\$\$',
  '\$\$\n\$\$',
  r'$unclosed formula with \frac{1}',
  '---\n### Titre 3',
];

/// Invalid or edge-case LaTeX payloads tested inside inline math, display
/// math, callouts, and tables.
///
/// Note: top-level `\\`, `\cr`, and `\newline` inside *inline* `$...$`
/// formulas are excluded here because they trigger a real crash in
/// `MathBuilder.visitElementAfterWithContext` (`math_builder.dart:49`:
/// `math.texBreak()` throws `UnsupportedError: Temporary node CrNode
/// encountered`). They are covered by a dedicated skipped regression test
/// below.
const _invalidLatexPayloads = <String>[
  r'\frac{1}',
  r'\frac{}{',
  r'x^',
  r'x_',
  r'x^1^2',
  r'\unknowncmd',
  r'\begin{pmatrix} 1 & 2',
  r'\end{pmatrix}',
  r'\left( x',
  r'\right)',
  r'\middle|',
  r'{ { {',
  r'} } }',
  r'\sqrt[',
  r'\operatorname{',
  r'\text{unclosed',
  r'\ ',
  ' ',
  r'\$',
  r'a & b & c',
  r'\color{notacolor}{x}',
  '🔥 + éàç',
  r'\frac{\frac{\frac{1}{2}}{3}}',
];

const _rawTokens = <String>[
  'a',
  'b',
  'x',
  '1',
  ' ',
  '\n',
  '\r\n',
  r'$',
  r'$$',
  r'\$',
  r'\',
  '>',
  '> ',
  '[!info] ',
  '[!bad] ',
  '{',
  '}',
  '*',
  '**',
  '_',
  '`',
  '```',
  '|',
  '-',
  '#',
  'é',
  'ç',
  '🔥',
];

/// Returns true if [doc] contains an inline formula whose body contains a
/// bare `\\`, `\cr`, or `\newline` (the known `MathBuilder` `texBreak()`
/// crash documented in the skipped regression test).
bool _containsKnownInlineCrCrash(String doc) {
  final inlineMath = RegExp(r'(?<!\$)\$(?!\$)((?:\\.|[^\\$\n])+)\$');
  for (final m in inlineMath.allMatches(doc)) {
    final tex = m[1]!;
    if (tex.contains(r'\\') ||
        tex.contains(r'\cr') ||
        tex.contains(r'\newline')) {
      return true;
    }
  }
  return false;
}

String _buildRawDoc(Random rng) {
  final len = 1 + rng.nextInt(80);
  final buf = StringBuffer();
  for (var i = 0; i < len; i++) {
    buf.write(_rawTokens[rng.nextInt(_rawTokens.length)]);
  }
  return buf.toString();
}

String _buildWidgetDoc(Random rng) {
  final count = 1 + rng.nextInt(6);
  final parts = <String>[
    for (var i = 0; i < count; i++)
      _widgetFragments[rng.nextInt(_widgetFragments.length)],
  ];
  return parts.join(rng.nextBool() ? '\n\n' : '\r\n\r\n');
}

String _buildInvalidLatexDoc(Random rng) {
  final parts = <String>[];
  final count = 1 + rng.nextInt(5);
  for (var i = 0; i < count; i++) {
    final tex =
        _invalidLatexPayloads[rng.nextInt(_invalidLatexPayloads.length)];
    switch (rng.nextInt(5)) {
      case 0:
        parts.add('Avant \$$tex\$ après.');
      case 1:
        parts.add('Avant \$\$$tex\$\$ après.');
      case 2:
        parts.add('\$\$\n$tex\n\$\$');
      case 3:
        parts.add('> [!warning] Titre \$$tex\$\n> Corps \$$tex\$');
      case 4:
        parts.add('| Col 1 | Col 2 |\n|---|---|\n| \$$tex\$ | texte |');
    }
  }
  return parts.join('\n\n');
}

String _mutateLines(Random rng, List<String> lines) {
  if (lines.isEmpty) return '';
  final start = rng.nextInt(lines.length);
  final len = 1 + rng.nextInt(min(30, lines.length - start));
  final slice = List<String>.of(lines.sublist(start, start + len));
  if (slice.length > 2 && rng.nextBool()) {
    slice.removeAt(rng.nextInt(slice.length));
  }
  if (slice.isNotEmpty && rng.nextBool()) {
    final idx = rng.nextInt(slice.length);
    final line = slice[idx];
    if (line.length > 1) {
      slice[idx] = line.substring(0, rng.nextInt(line.length));
    }
  }
  return slice.join('\n');
}

/// Distinguishes harmless Flutter layout overflows from real widget crashes.
///
/// Filtered (harmless layout overflow):
/// - `A RenderFlex overflowed by ...` (e.g., when deeply nested callouts or
///   an unusually wide unbreakable token exceed the 360pt phone viewport).
///
/// NOT filtered (real crashes):
/// - Any exception during build/parsing/math rendering (`UnsupportedError`,
///   `RangeError`, `AssertionError`, `StateError`, `TypeError`, unbounded
///   constraint errors, etc.).
bool _isHarmlessLayoutOverflow(FlutterErrorDetails details) {
  final message = details.exceptionAsString();
  return message.contains('A RenderFlex overflowed by');
}

/// Pumps [MathMarkdown] on a 360pt-wide phone screen and fails on any real
/// exception while tracking harmless layout overflows separately.
Future<int> _pumpAndCheck(
  WidgetTester tester,
  String data, {
  required ThemeData theme,
  required int seed,
  required int iteration,
}) async {
  final realErrors = <FlutterErrorDetails>[];
  var overflowCount = 0;

  final previousOnError = FlutterError.onError;
  FlutterError.onError = (FlutterErrorDetails details) {
    if (_isHarmlessLayoutOverflow(details)) {
      overflowCount++;
      return;
    }
    realErrors.add(details);
  };

  try {
    await tester.pumpWidget(
      MaterialApp(
        theme: theme,
        home: Scaffold(body: SingleChildScrollView(child: MathMarkdown(data))),
      ),
    );
    final pending = tester.takeException();
    if (pending != null) {
      final details = FlutterErrorDetails(exception: pending);
      if (_isHarmlessLayoutOverflow(details)) {
        overflowCount++;
      } else {
        realErrors.add(details);
      }
    }
  } finally {
    FlutterError.onError = previousOnError;
  }

  if (realErrors.isNotEmpty) {
    final rendered = realErrors
        .map((e) => '${e.exceptionAsString()}\n${e.stack ?? ''}')
        .join('\n---\n');
    fail(
      'Widget crash for seed=$seed, iteration=$iteration, '
      'theme=${theme.brightness.name}\n'
      'input=${jsonEncode(data)}\n'
      'errors:\n$rendered',
    );
  }

  return overflowCount;
}

void main() {
  void configurePhoneViewport(WidgetTester tester) {
    tester.view.physicalSize = const Size(1080, 2400);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);
  }

  group('MathMarkdown widget fuzz tests', () {
    testWidgets('25 generated Markdown documents render without crashes', (
      WidgetTester tester,
    ) async {
      configurePhoneViewport(tester);
      final rng = Random(_widgetGrammarSeed);

      for (var i = 0; i < 25; i++) {
        final doc = _buildWidgetDoc(rng);
        final theme = i.isEven ? lightTheme : darkTheme;
        await _pumpAndCheck(
          tester,
          doc,
          theme: theme,
          seed: _widgetGrammarSeed,
          iteration: i,
        );
      }
    });

    testWidgets('25 invalid LaTeX documents render without crashes', (
      WidgetTester tester,
    ) async {
      configurePhoneViewport(tester);
      final rng = Random(_invalidLatexSeed);

      for (var i = 0; i < 25; i++) {
        final doc = _buildInvalidLatexDoc(rng);
        final theme = i.isEven ? lightTheme : darkTheme;
        await _pumpAndCheck(
          tester,
          doc,
          theme: theme,
          seed: _invalidLatexSeed,
          iteration: i,
        );
      }
    });

    testWidgets('20 raw random documents render without crashes', (
      WidgetTester tester,
    ) async {
      configurePhoneViewport(tester);
      final rng = Random(_widgetRawSeed);

      for (var i = 0; i < 20; i++) {
        final doc = _buildRawDoc(rng);
        if (_containsKnownInlineCrCrash(doc)) continue;
        final theme = i.isEven ? lightTheme : darkTheme;
        await _pumpAndCheck(
          tester,
          doc,
          theme: theme,
          seed: _widgetRawSeed,
          iteration: i,
        );
      }
    });

    testWidgets(
      '16 mutated slices of course.md and latex.md render without crashes',
      (WidgetTester tester) async {
        configurePhoneViewport(tester);
        final rng = Random(_widgetMutationSeed);
        final courseLines = const LineSplitter().convert(
          File('assets/examples/course.md').readAsStringSync(),
        );
        final latexLines = const LineSplitter().convert(
          File('assets/examples/latex.md').readAsStringSync(),
        );

        for (var i = 0; i < 16; i++) {
          final source = i.isEven ? courseLines : latexLines;
          final doc = _mutateLines(rng, source);
          if (_containsKnownInlineCrCrash(doc)) continue;
          final theme = i.isEven ? lightTheme : darkTheme;
          await _pumpAndCheck(
            tester,
            doc,
            theme: theme,
            seed: _widgetMutationSeed,
            iteration: i,
          );
        }
      },
    );

    testWidgets('deeply nested callouts do not crash (layout overflow only)', (
      WidgetTester tester,
    ) async {
      configurePhoneViewport(tester);
      // 15 nested callouts consume more horizontal padding + icon width than
      // the 360pt phone viewport, exercising the RenderFlex overflow filter
      // without triggering any real widget crash.
      final nested = [
        for (var d = 0; d < 15; d++) '${'> ' * d}> [!info] Niveau $d',
        '${'> ' * 15}Corps \$x^2\$',
      ].join('\n');

      final overflows = await _pumpAndCheck(
        tester,
        nested,
        theme: lightTheme,
        seed: 0,
        iteration: 0,
      );
      expect(overflows, greaterThan(0));
    });

    group(
      'known bugs (skipped)',
      () {
        testWidgets(
          r'inline formula with bare \\ crashes MathBuilder.texBreak()',
          (WidgetTester tester) async {
            configurePhoneViewport(tester);
            // Minimal input: `$\\$` (also reproduces with `$\cr$` and
            // `$\newline$`). Math.tex() builds a SyntaxTree containing a
            // TemporaryNode (CrNode) without setting parseError;
            // MathBuilder.visitElementAfterWithContext
            // (lib/ui/core/markdown/math_builder.dart:49) then calls
            // `math.texBreak().parts` outside onErrorFallback, throwing an
            // uncaught UnsupportedError: Temporary node CrNode encountered.
            await _pumpAndCheck(
              tester,
              r'$\\$',
              theme: lightTheme,
              seed: 0,
              iteration: 0,
            );
          },
        );
      },
      skip:
          r'Bug at lib/ui/core/markdown/math_builder.dart:49: inline $\\$, '
          r'$\cr$, and $\newline$ throw uncaught UnsupportedError '
          '(Temporary node CrNode encountered) in math.texBreak().',
    );
  });
}
