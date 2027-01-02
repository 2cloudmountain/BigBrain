import 'package:big_brain/domain/notes/obsidian_converter.dart';
import 'package:big_brain/ui/core/markdown/callout_builder.dart';
import 'package:big_brain/ui/core/markdown/markdown_blocks.dart';
import 'package:big_brain/ui/core/markdown/math_builder.dart';
import 'package:big_brain/ui/core/markdown/math_markdown.dart';
import 'package:big_brain/ui/core/theme.dart';
import 'package:flutter_math_fork/flutter_math.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// An Obsidian note, converted, then drawn by the real reader.
void main() {
  testWidgets('the reader shows everything a note contains', (tester) async {
    const note = r'''
---
tags: [test]
---
# Normes

> [!faq] Une question
ligne sans signe

$$
a

+ b
$$

| Nom | Formule |
|-----|---------|
| [[Norme\|norme]] | $|x|$ |

Un prix de 5 $ ou 10 $, un ==mot==[^1].

[^1]: La note.

![[schéma.png]]
''';
    final converted = convertObsidianNote(note, fileName: 'x.md')!;
    // Without footnotes, the course is cut into blocks: fast to scroll.
    final blocks = splitMarkdownBlocks(converted.content);
    expect(blocks.length, greaterThan(5));
    await tester.pumpWidget(
      MaterialApp(
        theme: lightTheme,
        home: Scaffold(
          body: SingleChildScrollView(
            child: Column(
              children: [for (final block in blocks) MathMarkdown(block)],
            ),
          ),
        ),
      ),
    );
    Finder text(String text) => find.textContaining(text, findRichText: true);
    expect(
      find.descendant(
        of: find.byType(Callout),
        matching: text('ligne sans signe'),
      ),
      findsWidgets,
    );
    // The formula with a blank line, and the one with | in the table.
    final formulas = tester.widgetList<Math>(find.byType(Math));
    expect(formulas, hasLength(2));
    expect(formulas.map((math) => math.parseError), everyElement(isNull));
    expect(text('norme'), findsWidgets);
    expect(text(r'5 $ ou 10 $'), findsWidgets);
    expect(text('La note.'), findsWidgets);
    expect(text('Image non importée : schéma.png'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  // Obsidian knows them, flutter_math_fork does not.
  for (final tex in [
    r'\begin{align}a &= b & c &= d \\ e &= f & g &= h\end{align}',
    r'\begin{align*}[0,1] &= a \nonumber \\*[5pt] b &= c\end{align*}',
    r'\begin{alignat}{2}a &= b & c &= d\end{alignat}',
    r'\begin{equation}a = b \tag{1}\end{equation}',
    r'\begin{equation}\begin{split}a &= b \\ &= c\end{split}\end{equation}',
    r'\begin{gathered}a \\ \sum_{i=0}^n \frac{1}{i}\end{gathered}',
    r'\begin{gather}a \tag{éq. 1} \\ b \tag*{B}\end{gather}',
    r'\begin{align}a &= b \tag{1} \\ \tag{2} c &= d\end{align}',
    r'a = b \tag{1}',
  ]) {
    testWidgets('the formula of a note is readable: $tex', (tester) async {
      for (final note in [
        '\$\$$tex\$\$',
        '> [!info] A\n> \$\$\n> $tex\n> \$\$',
      ]) {
        final converted = convertObsidianNote(note, fileName: 'x.md')!;
        await tester.pumpWidget(
          MaterialApp(
            theme: lightTheme,
            home: Scaffold(
              body: SingleChildScrollView(
                child: MathMarkdown(converted.content),
              ),
            ),
          ),
        );
        expect(tester.takeException(), isNull);
        expect(find.byType(Math), findsOneWidget);
        expect(find.byType(MathError), findsNothing);
      }
    });
  }
}
