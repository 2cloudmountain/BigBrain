import 'package:big_brain/ui/core/markdown/arriving_markdown.dart';
import 'package:big_brain/ui/core/markdown/callout_builder.dart';
import 'package:big_brain/ui/core/markdown/math_builder.dart';
import 'package:big_brain/ui/core/markdown/math_markdown.dart';
import 'package:big_brain/ui/core/markdown/markdown_blocks.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _answer = r'''
# Suites

Voici **le point $\frac{1}{2}$ important** : $u_n \le M$, et le prix `a $ b`.

> [!info] Définition : suite $u$ majorée
> Il existe $M \in \mathbb{R}$ tel que :
> $$
> u_n \le \frac{M}{2}
> $$
> pour tout $n$.

- un
- deux avec $x$

| a | b |
|---|---|
| $1$ | 2 |

```
x = $1
```

On conclut : $$
\begin{cases} a \\ b \end{cases}
$$ où $a > 0$.

$$
\frac{x}{2}
$$.
Donc **la limite** est $l$.

Fin.
''';

void main() {
  test('what is not finished is left out, the rest is kept', () {
    for (final (text, shown) in [
      ('Soit x', 'Soit x'),
      (r'Soit $\frac{a', 'Soit '),
      (r'Soit $x$ et', r'Soit $x$ et'),
      ('Soit \$\$\n\\frac{a}', 'Soit '),
      ('Soit \$\$\nx\n\$', 'Soit '),
      ('Soit \$\$\nx\n\$\$', 'Soit \$\$\nx\n\$\$'),
      // Only a dollar: it cannot be a formula once the line has ended.
      ('Un prix de 5 \$ net\nsuite', 'Un prix de 5 \$ net\nsuite'),
      (r'Un prix de 5 \$ net', r'Un prix de 5 \$ net'),
      ('A\n\n> [!in', 'A\n\n'),
      ('A\n\n> [!info] Déf', 'A\n\n'),
      ('A\n\n> [!info] Déf\n> C', 'A\n\n> [!info] Déf\n> C'),
      ('Texte\n-', 'Texte\n'),
      ('Texte\n\n##', 'Texte\n\n'),
      ('- un\n- ', '- un\n'),
      ('Un **mot', 'Un **mot**'),
      ('Un **mot*', 'Un **mot**'),
      ('Un **', 'Un '),
      ('Un `mot', 'Un `mot`'),
      ('A\n\n| a | b |\n|--', 'A\n\n'),
      ('| a | b |\n|---|---|\n| 1', '| a | b |\n|---|---|\n| 1'),
      ('```\nx = \$1 **', '```\nx = \$1 **'),
    ]) {
      expect(arrivingMarkdown(text), shown, reason: text);
    }
  });

  test('a dollar alone does not hide a long text', () {
    final text = 'Un prix de 5 \$ ${'et encore ' * 80}';
    expect(arrivingMarkdown(text), text);
  });

  testWidgets('an answer cut anywhere: no error, no change of kind', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    var blockCount = 0;
    for (var end = 1; end <= _answer.length; end++) {
      final text = _answer.substring(0, end);
      final blocks = splitMarkdownBlocks(arrivingMarkdown(text));
      // A block never goes away once shown.
      expect(blocks.length, greaterThanOrEqualTo(blockCount), reason: text);
      blockCount = blocks.length;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(children: [for (final b in blocks) MathMarkdown(b)]),
          ),
        ),
      );
      expect(tester.takeException(), isNull, reason: text);
      expect(find.byType(MathError), findsNothing, reason: text);
      // Never the source of a callout or of a formula.
      final hasSource = find.textContaining(
        RegExp(r'\[!|\\frac|\*\*|\|'),
        findRichText: true,
      );
      expect(hasSource, findsNothing, reason: text);
    }
    expect(find.byType(Callout), findsOneWidget);
    expect(arrivingMarkdown(_answer), _answer);
  });

  test('bold or code over several lines, and a table in a callout', () {
    for (final (text, shown) in [
      ('a **b\nc**', 'a **b\nc**'),
      ('a **b\nc** d', 'a **b\nc** d'),
      ('a **b\nc', 'a **b\nc**'),
      ('a `b\nc` d', 'a `b\nc` d'),
      ('> a **b\n> c** d', '> a **b\n> c** d'),
      // Each item is a text of its own.
      ('- a ** b\n- c', '- a ** b\n- c'),
      ('- a\n- **b', '- a\n- **b**'),
      ('> [!info] T\n> | a | b |\n> |--', '> [!info] T\n'),
    ]) {
      expect(arrivingMarkdown(text), shown, reason: text);
    }
  });
}
