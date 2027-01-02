import 'package:big_brain/domain/notes/obsidian_converter.dart';
import 'package:big_brain/domain/notes/obsidian_formulas.dart';
import 'package:flutter_test/flutter_test.dart';

/// Each formula of a note, and what the import makes of it.
const _adapted = {
  'align': (
    r'\begin{align}a &= b \\ c &= d\end{align}',
    r'\begin{aligned}a &= b \\ c &= d\end{aligned}',
  ),
  'align, without numbers': (
    r'\begin{align*}a &= b\end{align*}',
    r'\begin{aligned}a &= b\end{aligned}',
  ),
  'align, with two equations on a row': (
    r'\begin{align}a &= b & c &= d \\ e &= f && \text{car}\end{align}',
    r'\begin{aligned}a &= b \qquad & c &= d \\ e &= f \qquad && \text{car}'
        r'\end{aligned}',
  ),
  'align, with other environments inside': (
    r'\begin{align}A &= \begin{pmatrix}1 & 2 & 3 \\ 4 & 5 & 6\end{pmatrix} \\'
        r' f &= \begin{cases}0 & \text{si } a \\ 1\end{cases}\end{align}',
    r'\begin{aligned}A &= \begin{pmatrix}1 & 2 & 3 \\ 4 & 5 & 6\end{pmatrix} \\'
        r' f &= \begin{cases}0 & \text{si } a \\ 1\end{cases}\end{aligned}',
  ),
  'align, with spaces between the rows': (
    r'\begin{align}a &= b \\[5pt] c &= d \\* e &= f\end{align}',
    r'\begin{aligned}a &= b \\[5pt] c &= d \\ e &= f\end{aligned}',
  ),
  'align, starting with a bracket': (
    r'\begin{align} [0,1] &= I\end{align}',
    r'\begin{aligned} {}[0,1] &= I\end{aligned}',
  ),
  'align, without the number of a row': (
    r'\begin{align}a &= b \nonumber \\ c &= d \notag\end{align}',
    r'\begin{aligned}a &= b  \\ c &= d \end{aligned}',
  ),
  'alignat': (
    r'\begin{alignat*}{2}a &= b & c &= d\end{alignat*}',
    r'\begin{alignedat}{2}a &= b & c &= d\end{alignedat}',
  ),
  'split': (
    r'\begin{split}a &= b \\ &= c\end{split}',
    r'\begin{aligned}a &= b \\ &= c\end{aligned}',
  ),
  'gathered': (
    r'\begin{gathered}a \\ \frac{b}{c} \\[2pt] d \\ \end{gathered}',
    r'\begin{array}{c}\displaystyle a \\ \displaystyle \frac{b}{c} \\[2pt] '
        r'\displaystyle d \\ \end{array}',
  ),
  'gather': (
    r'\begin{gather*}a\\b\end{gather*}',
    r'\begin{array}{c}\displaystyle a\\\displaystyle b\end{array}',
  ),
  'equation': (r'\begin{equation}a = b\end{equation}', 'a = b'),
  'equation, without number': (
    r' \begin{equation*} a = b \end{equation*} ',
    '  a = b  ',
  ),
  'equation around another environment': (
    r'\begin{equation}\begin{split}a &= b \\ &= c\end{split}\tag{2}'
        r'\end{equation}',
    r'\begin{aligned}a &= b \\ &= c\end{aligned}\qquad (2)',
  ),
  'tag': (r'a = b \tag{1}', r'a = b \qquad (1)'),
  'tag, with a text': (r'a = b \tag{éq. 1}', r'a = b \qquad \text{(éq. 1)}'),
  'tag, without parentheses': (r'a = b \tag*{A} ', r'a = b \qquad \text{A} '),
  'several tags': (
    r'\begin{align}a &= b \tag{1} \\ c &= d \tag{2.1} \\ e &= f\end{align}',
    r'\begin{aligned}a &= b \qquad (1) \\ c &= d \qquad (2.1) \\ e &= f'
        r'\end{aligned}',
  ),
  'tag at the start of a row': (
    r'\begin{align}\tag{1}a &= b \\ \tag{2} c &= d\end{align}',
    r'\begin{aligned} a &= b \qquad (1)\\  c &= d\qquad (2)\end{aligned}',
  ),
  'tag after a command': (
    r'\begin{align}x &= \pi\tag{1}y\end{align}',
    r'\begin{aligned}x &= \pi y\qquad (1)\end{aligned}',
  ),
  'tag before a comment': (
    '\na = b \\tag{1} % à revoir\n',
    '\na = b \\qquad (1) % à revoir\n',
  ),
};

/// What cannot be rewritten without a doubt about the meaning.
const _unchanged = [
  r'\begin{aligned}a &= b & c &= d \\* e\end{aligned}',
  r'\begin{pmatrix}a & b & c\end{pmatrix}',
  r'x % \tag{1}',
  r'x % \begin{align}',
  r'\text{\$ 5 \%} \& \{ a \}',
  // Not complete, or crossed.
  r'\begin{align}a',
  r'a\end{align}',
  r'\begin{align}a\end{align*}',
  r'\begin{align}{a\end{align}}',
  r'\begin{align}\begin{cases}a\end{align}\end{cases}',
  r'{\begin{align}a\end{align}',
  // A tag that is not a simple text, or not at its place.
  r'a \tag{$x$}',
  r'a \tag{\ref{b}}',
  r'a \tag 1',
  r'\boxed{a \tag{1}}',
  // An equation with something around it, empty, or on several rows.
  r'x \begin{equation}a\end{equation}',
  r'\begin{equation}a\end{equation} x',
  r'\begin{equation}a\end{equation}\begin{equation}b\end{equation}',
  r'\begin{equation} \end{equation}',
  r'\begin{equation}a \\ b\end{equation}',
  // Columns in an environment that has none.
  r'\begin{gathered}a & b\end{gathered}',
  r'\begin{gathered}[t]a\end{gathered}',
  // Unknown.
  r'\begin{multline}a \\ b\end{multline}',
  r'\begin{align}\verb|a & b|\end{align}',
];

void main() {
  for (final MapEntry(key: name, value: (source, expected))
      in _adapted.entries) {
    test('$name is adapted', () {
      expect(adaptFormula(source), expected);
      // Nothing more to do on a second import.
      expect(adaptFormula(expected), expected);
    });
  }

  test('what is not sure is left as it is', () {
    for (final tex in _unchanged) {
      expect(adaptFormula(tex), tex);
    }
  });

  group('in a note', () {
    String body(String note) => convertObsidianNote(
      note,
      fileName: 'T.md',
    )!.content.substring('# T\n\n'.length);

    test('in all the ways to write a formula', () {
      expect(
        body('\$\$\n\\begin{equation}\na = b\n\\end{equation}\n\$\$'),
        '\$\$\na = b\n\$\$',
      );
      expect(body(r'$$\begin{equation}a\end{equation}$$'), r'$$a$$');
      // No space just inside the $: Obsidian would not see a formula.
      expect(
        body(r'Soit $\begin{equation} a \end{equation}$ et $\tag{1} a$.'),
        r'Soit $a$ et $a\qquad (1)$.',
      );
      expect(
        body('| a |\n|---|\n| \$|x| \\tag{1}\$ |'),
        '| a |\n|---|\n| \$\\|x\\| \\qquad (1)\$ |',
      );
    });

    test('in a quote', () {
      expect(
        body(
          '> [!info] A\n> \$\$\n> \\begin{equation}\n> a = b \\tag{1}\n'
          '> \\end{equation}\n> \$\$\n> [[b]]',
        ),
        '> [!info] A\n> \$\$\n> a = b \\qquad (1)\n> \$\$\n> b',
      );
      expect(
        body(
          '> \$\$\n> \\begin{align}\n> \\tag{1} a &= b \\\\\n> [0,1] &= c'
          ' \\tag{2}\n> \\end{align}\n> \$\$',
        ),
        '> \$\$\n> \\begin{aligned}\n>  a &= b \\qquad (1)\\\\\n> [0,1] &= c'
        ' \\qquad (2)\n> \\end{aligned}\n> \$\$',
      );
    });

    test('but not in a code', () {
      for (final text in [
        '```latex\n\$\$\\begin{align}a\\end{align}\$\$ \\tag{1}\n```',
        r'`$a \tag{1}$`',
        '    \$a \\tag{1}\$',
        r'\begin{align}a\end{align} \tag{1}',
      ]) {
        expect(body(text), text);
      }
    });
  });
}
