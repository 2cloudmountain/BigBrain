import 'package:flutter_test/flutter_test.dart';
import 'package:markdown/markdown.dart' as md;
import 'package:big_brain/ui/core/markdown/math_syntax.dart';

/// Parses [text] with the same rules as the app (GitHub Markdown + our two
/// syntaxes) and returns the result as HTML, easy to read in a test.
/// A formula becomes `<math>...</math>`, or `<math display="true">...</math>`.
String toHtml(String text) {
  return md
      .markdownToHtml(
        text,
        extensionSet: md.ExtensionSet.gitHubFlavored,
        blockSyntaxes: [MathBlockSyntax()],
        inlineSyntaxes: [MathInlineSyntax()],
      )
      .trim()
      // Seen by the reader after the formula.
      .replaceAllMapped(
        RegExp('<math punctuation="(.*?)">(.*?)</math>'),
        (match) => '<math>${match[2]}</math>${match[1]}',
      );
}

void main() {
  group('inline formulas', () {
    test('in the middle of a sentence', () {
      expect(
        toHtml(r'Soit $x \in G$ un élément.'),
        r'<p>Soit <math>x \in G</math> un élément.</p>',
      );
    });

    test('inside bold text', () {
      expect(
        toHtml(r'calculé **dans $G$**'),
        r'<p>calculé <strong>dans <math>G</math></strong></p>',
      );
    });

    test('followed by ), ;, - or /', () {
      expect(
        toHtml(r'($a$) $b$; $c$-module $d$/2'),
        '<p>(<math>a</math>) <math>b</math>; '
        '<math>c</math>-module <math>d</math>/2</p>',
      );
    });

    test('_ and * inside formulas are not Markdown', () {
      expect(
        toHtml(r'$e_G$ et $e_H$, $a * b$ et $c * d$'),
        r'<p><math>e_G</math> et <math>e_H</math>, '
        r'<math>a * b</math> et <math>c * d</math></p>',
      );
    });

    test('backslashes are kept as they are', () {
      expect(
        toHtml(r'$\lbrace 1 \rbrace$ $\{ 2 \}$ $a \\ b$ $a \, b$'),
        r'<p><math>\lbrace 1 \rbrace</math> <math>\{ 2 \}</math> '
        r'<math>a \\ b</math> <math>a \, b</math></p>',
      );
    });

    test(r'an escaped \$ inside a formula does not end it', () {
      expect(toHtml(r'$a \$ b$'), r'<p><math>a \$ b</math></p>');
    });

    test(r'$$...$$ on one line is a display formula', () {
      expect(
        toHtml(r'Voici $$\int f$$ ici'),
        r'<p>Voici <math display="true">\int f</math> ici</p>',
      );
    });

    test('in a table cell', () {
      expect(
        toHtml('| a | b |\n|---|---|\n| \$x\$ | \$\\lbrace 1 \\rbrace\$ |'),
        contains(r'<td><math>\lbrace 1 \rbrace</math></td>'),
      );
    });

    test(r'in a table, | cannot be used: \lvert and \rvert can', () {
      // The table is cut into cells at each |, before the formulas are
      // found: $|x|$ breaks the row.
      expect(
        toHtml('| a |\n|---|\n| \$|x|\$ |'),
        isNot(contains('<math>|x|</math>')),
      );
      expect(
        toHtml('| a |\n|---|\n| \$\\lvert x \\rvert\$ |'),
        contains(r'<td><math>\lvert x \rvert</math></td>'),
      );
    });
  });

  group('text that is not a formula', () {
    test(r'escaped dollars \$', () {
      expect(toHtml(r'5 \$ et 10 \$'), r'<p>5 $ et 10 $</p>');
    });

    test('a lone dollar', () {
      expect(toHtml(r'coûte 5 $ seulement'), r'<p>coûte 5 $ seulement</p>');
    });

    test('parentheses and brackets with spaces', () {
      expect(toHtml('( a + b ) et [ c ]'), '<p>( a + b ) et [ c ]</p>');
    });

    test(r'a lone $$ stays text and does not shift the next formulas', () {
      expect(toHtml(r'a $$ b $x$ c'), r'<p>a $$ b <math>x</math> c</p>');
    });
  });

  group('display formulas on several lines', () {
    test('between two lines of \$\$', () {
      expect(
        toHtml('Texte\n\n\$\$\na_1 * b_1 \\cr\nc\n\$\$\n\nSuite'),
        '<p>Texte</p>\n'
        '<p><math display="true">a_1 * b_1 \\cr\nc</math></p>\n'
        '<p>Suite</p>',
      );
    });

    // The most common way to write a display formula. The block syntax must
    // leave it alone: it would look for a closing $$ further down and take
    // the rest of the course.
    test(r'$$...$$ alone on its line does not take the text after it', () {
      expect(
        toHtml('\$\$x^2\$\$\n\nSuite'),
        '<p><math display="true">x^2</math></p>\n<p>Suite</p>',
      );
    });

    test('spaces before or after the \$\$ are accepted', () {
      expect(
        toHtml('  \$\$\nx\n  \$\$  \n\nSuite'),
        '<p><math display="true">x</math></p>\n<p>Suite</p>',
      );
    });

    test('inside a quote (callout)', () {
      expect(
        toHtml('> [!info] Titre\n> Texte\n>\n> \$\$\n> f(x)\n> \$\$'),
        contains('<p><math display="true">f(x)</math></p>'),
      );
    });

    test('a missing closing \$\$ takes the rest of the text', () {
      expect(toHtml('\$\$\nx\ny'), '<p><math display="true">x\ny</math></p>');
    });

    test('the closing \$\$ can follow the end of the formula', () {
      expect(
        toHtml('\$\$\nf(x) = x^2 \$\$\n\nSuite'),
        '<p><math display="true">f(x) = x^2</math></p>\n'
        '<p>Suite</p>',
      );
    });

    test('the formula can start on the line of the opening \$\$', () {
      expect(
        toHtml('\$\$ f(x)\n+ g(x) \$\$\n\nSuite'),
        '<p><math display="true">f(x)\n+ g(x)</math></p>\n'
        '<p>Suite</p>',
      );
    });

    test(r'an escaped \$$ does not close the formula', () {
      expect(
        toHtml('\$\$\na \\\$\$\nb\n\$\$'),
        '<p><math display="true">a \\\$\$\nb</math></p>',
      );
    });

    group('a closing \$\$ followed by something', () {
      test('punctuation, then another line', () {
        expect(
          toHtml('\$\$\nx^2\n\$\$.\nDonc la suite converge vers \$l\$.\n\nFin'),
          '<p><math display="true">x^2</math>.\n'
          'Donc la suite converge vers <math>l</math>.</p>\n'
          '<p>Fin</p>',
        );
        expect(
          toHtml('\$\$\nx\n\$\$,\n\nFin'),
          '<p><math display="true">x</math>,</p>\n<p>Fin</p>',
        );
      });

      test('text with its own formulas and styles', () {
        expect(
          toHtml('\$\$\nx\n\$\$ où \$x>0\$ et **\$y\$**'),
          '<p><math display="true">x</math>où <math>x>0</math> et '
          '<strong><math>y</math></strong></p>',
        );
        expect(
          toHtml('\$\$\nx\n\$\$ puis \$\$y\$\$ et \$\$\nz\n\$\$.'),
          '<p><math display="true">x</math>puis '
          '<math display="true">y</math> et '
          '<math display="true">z</math>.</p>',
        );
      });

      test('after the end of the formula', () {
        expect(
          toHtml('\$\$ f(x)\n+ g(x) \$\$ pour \$x\$'),
          '<p><math display="true">f(x)\n+ g(x)</math>pour '
          '<math>x</math></p>',
        );
      });

      test('the next block is not taken', () {
        expect(
          toHtml('\$\$\nx\n\$\$.\n- a'),
          '<p><math display="true">x</math>.</p>\n<ul>\n<li>a</li>\n</ul>',
        );
        expect(
          toHtml('\$\$\nx\n\$\$.\n\$\$\ny\n\$\$'),
          '<p><math display="true">x</math>.</p>\n'
          '<p><math display="true">y</math></p>',
        );
      });

      test('a formula that started in the middle of a line', () {
        expect(
          toHtml('On a \$\$\nx\n\$\$ où \$x>0\$.\nDonc \$y\$.'),
          '<p>On a <math display="true">x</math> où <math>x>0</math>.\n'
          'Donc <math>y</math>.</p>',
        );
        expect(
          toHtml('On a \$\$\nx\n\$\$\nDonc \$y\$.'),
          '<p>On a <math display="true">x</math>\nDonc <math>y</math>.</p>',
        );
      });

      test(r'an escaped \$$ is still a part of the formula', () {
        expect(
          toHtml('\$\$\na \\\$\$ b\nc\n\$\$.'),
          '<p><math display="true">a \\\$\$ b\nc</math>.</p>',
        );
        // Here, the \ is a part of the line break before it.
        expect(
          toHtml('\$\$\na \\\\\$\$\n\nFin'),
          '<p><math display="true">a \\\\</math></p>\n<p>Fin</p>',
        );
      });

      test(r'a $$ closed or hidden above does not stop a formula', () {
        for (final above in [
          r'On a $$a$$ :',
          r'Le code `$$` :',
          r'Un \$$ :',
          r'Deux $a$$b$ :',
        ]) {
          expect(
            toHtml('$above\n\$\$\nx\n- y\n\$\$'),
            endsWith('</p>\n<p><math display="true">x\n- y</math></p>'),
            reason: above,
          );
        }
      });
    });
  });
}
