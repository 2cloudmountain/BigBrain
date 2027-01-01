import 'package:big_brain/ui/core/markdown/markdown_blocks.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('cuts headings, paragraphs and formulas into blocks', () {
    expect(splitMarkdownBlocks('# Titre\nTexte\nsuite\n\n\nAutre \$x\$\n---'), [
      '# Titre',
      'Texte\nsuite',
      // Right under a paragraph, --- makes it a heading (setext).
      'Autre \$x\$\n---',
    ]);
  });

  test('an empty or blank text has no block', () {
    expect(splitMarkdownBlocks(''), isEmpty);
    expect(splitMarkdownBlocks('\n  \n\n'), isEmpty);
  });

  for (final (name, block) in [
    (
      'code block',
      '```dart\nfinal a = 1;\n\n# pas un titre\n\n> [!info] x\n```',
    ),
    ('unclosed code block', '```\na\n\nb'),
    ('display formula', '\$\$\na = b\n# c\n- d\n\$\$'),
    ('display formula with text', '\$\$\na\n- b\n\$\$.\nDonc \$c\$\nsuite'),
    ('formula in a text', 'On a \$\$\na\n\$\$ où \$c\$\nsuite'),
    ('callout', '> [!info] Titre\n> Texte\n>\n> \$\$\n> x\n> \$\$\n>\n> - a'),
    (
      'closed callout',
      '> [!success]- Réponses\n> Texte\n>\n> \$\$\n> x\n> \$\$\n>\n> - a',
    ),
    ('open callout', '> [!tip]+\n> Texte\n>\n> > [!note]- Dedans\n> > a'),
    ('quote', '> un\n>\n> deux'),
    ('table', '| A | B |\n|---|---|\n| 1 | 2 |\n| 3 | 4 |'),
    (
      'numbered list',
      '1. un\n\n2. deux\n\n   suite\n\n3. trois\n   - a\n   - b',
    ),
  ]) {
    test('never cuts a $name', () {
      final isUnclosed = name.startsWith('unclosed');
      final text = isUnclosed
          ? 'Avant\n\n$block'
          : 'Avant\n\n$block\n\n# Après';
      final blocks = splitMarkdownBlocks(text);
      expect(blocks, hasLength(isUnclosed ? 2 : 3));
      expect(blocks[1].trimRight(), block);
    });
  }

  test('two foldable callouts are two blocks, even under a paragraph', () {
    expect(
      splitMarkdownBlocks('Avant\n> [!info]- A\n> a\n\n> [!info]+ B\n> b'),
      ['Avant', '> [!info]- A\n> a', '> [!info]+ B\n> b'],
    );
  });

  test('link definitions and footnotes keep the text in one piece', () {
    const link = 'Voir [ici][a].\n\n[a]: https://example.com';
    const note = 'Texte[^1].\n\n[^1]: La note.';
    expect(splitMarkdownBlocks(link), [link]);
    expect(splitMarkdownBlocks(note), [note]);
  });
}
