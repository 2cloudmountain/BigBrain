import 'dart:math';

import 'package:big_brain/domain/generation/ai_answers.dart';
import 'package:big_brain/domain/notes/obsidian_converter.dart';
import 'package:flutter_test/flutter_test.dart';

ConvertedNote convert(String text, {String fileName = 'Note.md'}) =>
    convertObsidianNote(text, fileName: fileName)!;

/// The text of a converted note, without the title added at the top.
String body(String text) {
  const start = '# Note\n\n';
  final content = convert(text).content;
  expect(content, startsWith(start));
  return content.substring(start.length);
}

void main() {
  test('a formula right after a quote does not enter it', () {
    expect(body('> a\n\$\$\nx\n\$\$'), '> a\n\$\$\nx\n\$\$');
  });

  test('a highlight after an address', () {
    expect(
      body('[x](https://a.fr)==mot== et https://a.fr/?b==c==d'),
      '[x](https://a.fr)**mot** et https://a.fr/?b==c==d',
    );
  });

  group('title', () {
    test('comes from the properties first', () {
      final note = convert('---\ntitle: Suites\ntags: [a]\n---\nTexte');
      expect(note.title, 'Suites');
      expect(note.content, '# Suites\n\nTexte');
    });

    test('then from the heading at the top', () {
      final note = convert('\n# Les **suites** #\n\nTexte');
      expect(note.title, 'Les suites');
      expect(note.content, '# Les suites\n\nTexte');
    });

    test('then from the name of the file', () {
      final note = convert('Texte\n\n# Partie', fileName: 'Chapitre 1.2.MD');
      expect(note.title, 'Chapitre 1.2');
      expect(note.content, '# Chapitre 1.2\n\nTexte\n\n# Partie');
    });

    test('a heading different from the property is kept', () {
      expect(
        convert('---\ntitle: Suites\n---\n# Introduction\nTexte').content,
        '# Suites\n\n# Introduction\nTexte',
      );
    });

    test('a heading equal to the property is not repeated', () {
      expect(
        convert('---\ntitle: Suites\n---\n# suites\nTexte').content,
        '# Suites\nTexte',
      );
    });

    test('nor if its accents are stored in another way', () {
      expect(
        convert('---\ntitle: \u00C9t\u00E9\n---\n# E\u0301te\u0301\nTexte')
            .content,
        '# \u00C9t\u00E9\nTexte',
      );
    });

    test('is always the first line of the content', () {
      for (final text in [
        'Texte',
        '# A ==b== [[c|d]] \$x\$\nTexte',
        '#\nTexte',
        '---\ntitle: "A: \\"b\\""\n---\nTexte',
        '# \nTexte',
      ]) {
        final note = convert(text);
        expect(courseTitle(note.content), note.title, reason: text);
      }
    });

    test('is read in all the ways to write it in YAML', () {
      String? title(String line) => convert('---\n$line\n---\nTexte').title;
      expect(title("title: 'L''analyse'"), "L'analyse");
      expect(title('title: "Suites" # note'), 'Suites');
      expect(title('title: Suites # note'), 'Suites');
      expect(title('Title:  C#  et  Dart'), 'C# et Dart');
      expect(title('title: >-\n  Un titre\n  long'), 'Un titre long');
      expect(title('title:'), 'Note');
    });
  });

  group('properties', () {
    test('two lines around a text are not properties', () {
      expect(body('---\nUn texte.\n---\nSuite'), '---\nUn texte.\n---\nSuite');
    });

    test('can have a : in their name', () {
      final note = convert('---\ndg:publish: true\ntitle: A\n---\nTexte');
      expect(note.content, '# A\n\nTexte');
    });

    test('never closed: kept', () {
      expect(body('---\ntitle: A\n\nTexte'), '---\ntitle: A\n\nTexte');
    });
  });

  test('nothing to read gives null', () {
    for (final text in ['', '  \n\n', '---\na: b\n---\n', '%%caché%%\n']) {
      expect(convertObsidianNote(text, fileName: 'a.md'), isNull);
    }
  });

  test('Windows line ends and invisible first character', () {
    expect(
      convert('\uFEFF---\r\ntitle: A\r\n---\r\nun\r\ndeux').content,
      '# A\n\nun\ndeux',
    );
  });

  group('comments', () {
    test('are removed, on one line or several', () {
      expect(body('a %%b%% c'), 'a  c');
      expect(body('a\n%%b\n\nc%%\nd'), 'a\nd');
    });

    test('never closed: kept', () => expect(body('a %% b'), 'a %% b'));

    test('are not looked for in a code or a formula', () {
      const text = '`%%a%%` et \$x %%y%%\$\n\n```\n%%b%%\n```';
      expect(body(text), text);
    });
  });

  group('links', () {
    test('to a note', () {
      expect(body('[[Suites]]'), 'Suites');
      expect(body('[[Suites|les suites]]'), 'les suites');
      expect(body('[[Analyse/Suites.md]]'), 'Suites');
      expect(body('[[Suites#Limite]]'), 'Suites > Limite');
      expect(body('[[#Limite]]'), 'Limite');
      expect(body('[[Suites#^4f2a]]'), 'Suites');
      expect(body('[[Suites#Limite|voir]]'), 'voir');
      expect(body('[[]]'), '[[]]');
    });

    test('in a table', () {
      expect(
        body('| a | b |\n|---|---|\n| [[Suites\\|s]] | c |'),
        '| a | b |\n|---|---|\n| s | c |',
      );
    });

    test('with a formula as label', () {
      expect(body(r'[[Suites|$u_n$]]'), r'$u_n$');
    });

    test('written the Markdown way', () {
      expect(body('[voir](Ma%20note.md)'), 'voir');
      expect(body('[site](https://a.fr/b_(c))'), '[site](https://a.fr/b_(c))');
      expect(body('[note](obsidian://open?a=b)'), 'note');
    });

    test('to the content of another note', () {
      expect(body('![[Suites#Limite]]'), 'Voir la note : Suites > Limite');
      expect(body('![[td.pdf]]'), 'Fichier non importé : td.pdf');
    });
  });

  group('images', () {
    test('are replaced by their name', () {
      final note = convert('![[img/a b.png|300]]\n![x](img/c%20d.jpg "t")');
      expect(
        note.content,
        '# Note\n\nImage non importée : a b.png\n'
        'Image non importée : c d.jpg (x)',
      );
      expect(note.missingImages, ['a b.png', 'c d.jpg']);
    });

    test('have a readable name, whatever the way it is encoded', () {
      // Obsidian only encodes the spaces: the accents stay as they are.
      expect(convert('![](img/schéma%201.png)').missingImages, [
        'schéma 1.png',
      ]);
      expect(convert('![](sch%C3%A9ma.png)').missingImages, ['schéma.png']);
      // An old encoding, and a % that is not a code.
      expect(convert('![](caf%E9%20a.png)').missingImages, ['caf%E9 a.png']);
      expect(convert('![](100%.png)').missingImages, ['100%.png']);
    });

    test('inside a link are found too', () {
      final note = convert('[![x](a.png)](https://a.fr) [![](b.png)](c.md)');
      expect(
        note.content,
        endsWith(
          '[Image non importée : a.png (x)](https://a.fr) '
          'Image non importée : b.png',
        ),
      );
      expect(note.missingImages, ['a.png', 'b.png']);
    });

    test('of a website are left to the reader', () {
      final note = convert('![x](https://a.fr/b.png)');
      expect(note.content, endsWith('![x](https://a.fr/b.png)'));
      expect(note.missingImages, isEmpty);
    });
  });

  group('highlights', () {
    test('become bold', () {
      expect(
        body('un ==mot== et ==deux mots=='),
        'un **mot** et **deux mots**',
      );
      expect(body(r'==soit $x==1$ ici=='), r'**soit $x==1$ ici**');
    });

    test('do not break the bold around or inside', () {
      expect(body('==a **b** c=='), '**a b c**');
      expect(body('**a ==b== c**'), '**a b c**');
    });

    test('leave the other = signs', () {
      for (final text in [
        'a == b == c',
        'Titre\n=====',
        '==a\n\nb==',
        '====',
      ]) {
        expect(body(text), text);
      }
    });
  });

  group('callouts', () {
    test('of an unknown type take the closest one', () {
      expect(body('> [!faq]- Pourquoi\n> a'), '> [!question]- Pourquoi\n> a');
      expect(body('> [!DANGER]\n> a'), '> [!warning] Danger\n> a');
      expect(body('> [!Ma-règle|x]\n> a'), '> [!note] Ma-règle\n> a');
      expect(body('> [!tip]+\n> a'), '> [!tip]+\n> a');
    });

    test('one inside another', () {
      expect(
        body('> [!info] A\n> > [!bug] B\n> > c'),
        '> [!info] A\n> > [!warning] B\n> > c',
      );
    });

    test('get back a forgotten >', () {
      expect(body('> [!info] A\nb\nc\n\nd'), '> [!info] A\n> b\n> c\n\nd');
    });

    test('without a type stay a quote', () {
      expect(body('> [! ] A\n> a'), '> [! ] A\n> a');
    });

    test('one in each element of a list', () {
      expect(
        body('- > [!faq] A\n- > [!bug] B\n  > b'),
        '- > [!question] A\n- > [!warning] B\n  > b',
      );
    });

    test('get back a forgotten > at each line of a formula or a code', () {
      expect(
        body('> [!info] A\n> a\nb \$\$\nx\n\$\$\nc'),
        '> [!info] A\n> a\n> b \$\$\n> x\n> \$\$\n> c',
      );
      expect(body('> a\nb `c\nd` e'), '> a\n> b `c\n> d` e');
    });

    test('end before a heading, a list or a code', () {
      for (final next in ['# B', '- b', '1. b', '---', '```\nb\n```']) {
        expect(body('> [!info] A\n> a\n$next'), '> [!info] A\n> a\n$next');
      }
    });

    test('only on the first line of a quote', () {
      expect(body('> a\n> [!bug] b'), '> a\n> [!bug] b');
    });
  });

  test('block numbers are removed, powers are not', () {
    expect(body('Un texte. ^4f2a\n\n^b-1\n\nx ^2'), 'Un texte.\n\n\n\nx ^2');
  });

  test('footnotes become text', () {
    expect(
      body(
        'Un mot[^1], un autre^[ici] et [^x].\n\n[^1]: Suite\n    de la note',
      ),
      'Un mot (note 1), un autre (ici) et [^x].\n\nNote 1 : Suite\nde la note',
    );
  });

  test('footnotes in a callout or after a few spaces become text too', () {
    expect(
      body('> [!info] A\n> Un mot[^1].\n>\n> [^1]: Suite'),
      '> [!info] A\n> Un mot (note 1).\n>\n> Note 1 : Suite',
    );
    // The reader of the app cannot open this one.
    expect(body('a[^1]\n\n [^1]: - b'), 'a (note 1)\n\n Note 1 : - b');
    expect(
      body('- a[^1]\n\n  [^1]: b\n\n  c'),
      '- a (note 1)\n\n  Note 1 : b\n\n  c',
    );
  });

  test('the next paragraphs of a footnote are not code', () {
    expect(
      body('a[^1]\n\n[^1]: un\n\n    deux [[b]]\n\n\ttrois ==c==\n\nfin'),
      'a (note 1)\n\nNote 1 : un\n\ndeux b\n\ntrois **c**\n\nfin',
    );
    expect(
      body('a[^1]\n\n[^1]: un\n\n    - [[b]]\n        - \$|x|\$'),
      'a (note 1)\n\nNote 1 : un\n\n- b\n    - \$|x|\$',
    );
    expect(
      body('> a[^1]\n>\n> [^1]: un\n>\n>     deux [[b]]\n\n    [[c]]'),
      '> a (note 1)\n>\n> Note 1 : un\n>\n> deux b\n\n    [[c]]',
    );
    expect(
      body('- a[^1]\n\n  [^1]: un\n\n      deux [[b]]'),
      '- a (note 1)\n\n  Note 1 : un\n\n  deux b',
    );
  });

  test('the code of a footnote is not changed', () {
    expect(
      body('[^1]: un\n\n    ```\n    [[a]]\n      ==b==\n\n    ```\n\n[[c]]'),
      'Note 1 : un\n\n```\n[[a]]\n  ==b==\n\n```\n\nc',
    );
    expect(
      body('[^1]: un\n\n  ```\n      a\n  ```\n'),
      'Note 1 : un\n\n```\n    a\n```',
    );
    expect(
      body('[^1]: un\n\n        [[a]]\n\n    b'),
      'Note 1 : un\n\n    [[a]]\n\nb',
    );
    // What looks like a footnote in a code is not one.
    for (final text in [
      '```\n[^1]: un\n\n    deux [[b]]\n```',
      '> ```\n> [^1]: un\n>\n>     deux\n> ```',
      '    [^1]: un\n\n        deux',
    ]) {
      expect(body(text), text);
    }
  });

  test('a footnote in the text can contain links', () {
    expect(
      body('Un mot^[voir [[Suites]] et [ce site](https://a.fr/b)].'),
      'Un mot (voir Suites et [ce site](https://a.fr/b)).',
    );
  });

  group('formulas', () {
    test('are not changed', () {
      const text = r'$a==b==c$, $[[x]]$, $$\text{%%}$$ et $x^{**}$ ^2';
      expect(body(text), text);
    });

    test('lose their blank lines', () {
      expect(body('\$\$\na\n\n\nb\n\$\$'), '\$\$\na\nb\n\$\$');
      expect(
        body('> [!info] A\n> \$\$\n> a\n>\n> b\n> \$\$'),
        '> [!info] A\n> \$\$\n> a\n> b\n> \$\$',
      );
    });

    test('a forgotten \$\$ does not swallow the text', () {
      const text = '\$\$\na\n\ntexte ==b==\n\n\$\$\nc\n\$\$';
      expect(body(text), text.replaceAll('==', '**'));
    });

    test(r'the $$ of a code are not counted', () {
      const code = '```bash\necho \$\$ > pid\n```';
      expect(
        body('\$\$\na==b\n\nc\n\$\$\n\n[[d]]\n\n$code'),
        '\$\$\na==b\nc\n\$\$\n\nd\n\n$code',
      );
    });

    test('the text after a closing \$\$ goes on with the next lines', () {
      expect(
        body('\$\$\na==b\n\$\$ où\n    [[c]] ==d=='),
        '\$\$\na==b\n\$\$ où\n    c **d**',
      );
      // Nothing after it: the next line can be a code.
      const code = '\$\$\na\n\$\$\n    [[c]]';
      expect(body(code), code);
    });

    test('keep their | in a table', () {
      expect(
        body('| a | b |\n|---|---|\n| \$|x|\$ | \$\\|y\\|\$ |\n\n\$|z|\$'),
        '| a | b |\n|---|---|\n| \$\\|x\\|\$ | \$\\|y\\|\$ |\n\n\$|z|\$',
      );
    });

    test('keep their | in the block stuck under a table', () {
      const table = '| a | b |\n|---|---|\n| 1 | 2 |';
      for (final under in [
        '- Soit \$|x|\$',
        '- a | \$|x|\$',
        '* \$|x|\$\n* \$|y|\$',
        '1. Soit \$|x|\$\n2. Soit \$|y|\$',
        '## Norme \$|x|\$',
        '> Soit \$|x|\$',
        '---\nSoit \$|x|\$',
        '```\na\n```\nSoit \$|x|\$',
        '\$\$\n|x|\n\$\$\nSoit \$|x|\$',
        '\$\$\nx\n\$\$ où \$|x|\$',
        '<p>\$|x|\$</p>',
      ]) {
        expect(body('$table\n$under'), '$table\n$under');
      }
      const quoted = '> [!info] A\n> | a |\n> |---|\n> | 1 |';
      expect(body('$quoted\n> - \$|x|\$'), '$quoted\n> - \$|x|\$');
      expect(body('$quoted\n- \$|x|\$'), '$quoted\n- \$|x|\$');
      expect(body('$quoted\n\$|x|\$'), '$quoted\n\$|x|\$');
      const inList = '- a\n\n  | a |\n  |---|\n  | 1 |';
      expect(body('$inList\n- \$|x|\$'), '$inList\n- \$|x|\$');
      // A new table right under the first one.
      expect(
        body('$table\n# b\n| \$|x|\$ |\n|---|\n| \$|y|\$ |'),
        '$table\n# b\n| \$\\|x\\|\$ |\n|---|\n| \$\\|y\\|\$ |',
      );
    });

    test('keep their | in a last row without any other |', () {
      // For Markdown, this line is still a row.
      const table = '| a | b |\n|---|---|\n| 1 | 2 |';
      expect(
        body('$table\nSoit \$|x|\$\n| \$|y|\$ |'),
        '$table\nSoit \$\\|x\\|\$\n| \$\\|y\\|\$ |',
      );
    });

    test('prices are not formulas', () {
      expect(body(r'5 $ et 10 $'), r'5 \$ et 10 $');
      expect(body(r'coûte 5 $.'), r'coûte 5 $.');
    });
  });

  group('code', () {
    test('is not changed', () {
      for (final text in [
        '```\n[[a]] ==b== \$c\$\n\n%%d%%\n```',
        '```\n> ```\n[[a]] ==b==\n```',
        '> ```\n> > ```\n> [[a]]\n> ```',
        '~~~dart\n```\n[[a]]\n~~~',
        '`[[a]]` et ``b ` ==c==``',
        '> ```\n> [[a]]\n> ```',
        '- ```\n  [[a]]\n  ```',
        'Texte\n\n    [[a]]\n    ==b==',
        '    [[a]]\n\nTexte',
        '```\n[[a]] jamais fermé',
      ]) {
        expect(body(text), text);
      }
    });

    test('with only spaces is found in a quote or a list', () {
      for (final text in [
        '- a\n\n      x = t[[0]]',
        '> [!info] A\n>     a==b==c; t[[0]]\n>     %%d%% \$|x|\$',
        '> [!info] A\n> a\n>\n>     t[[0]]\n>\n>     %%d%%\n>\n> a',
        '> a\n>\n>     t[[0]]',
        '> # a\n>     t[[0]]',
        '> \$\$\n> x\n> \$\$\n>     t[[0]]',
        '> [!info] A\n> > [!tip] B\n> >     t[[0]]',
        '>     t[[0]]',
        '1. a\n\n       t[[0]]\n\n2. b',
        '10. a\n\n        t[[0]]',
        '- a\n  - b\n\n        t[[0]]',
        '-     t[[0]]',
        '- > a\n  >\n  >     t[[0]]',
        '> - a\n>\n>       t[[0]]',
        '- a\n\n\t\tt[[0]]',
        '-\n\n    t[[0]]',
        '```\na\n```\n    t[[0]]',
      ]) {
        expect(body(text), text);
      }
    });

    test('with only spaces is not a text with a few spaces', () {
      for (final text in [
        '- a\n\n    [[b]]',
        '- a\n      [[b]]',
        '1. a\n\n      [[b]]',
        '- a\n  - b\n\n      [[b]]',
        '- a\n\n\t- b\n\n\t\t[[b]]',
        '> [!info] A\n> a\n>     [[b]]',
        '> [!info] A\n>    [[b]]',
        '> - a\n>\n>     - [[b]]',
        '| a |\n|---|\n    [[b]]',
      ]) {
        expect(body(text), text.replaceAll('[[b]]', 'b'));
      }
      // The quote goes on: Obsidian accepts to forget the ">".
      expect(body('> a\n    [[b]]'), '> a\n> b');
      expect(body('> [!tip] a\n    [[b]]'), '> [!tip] a\n> b');
    });

    test('ends where it must', () {
      expect(body('```\na\n```\n[[b]]'), '```\na\n```\nb');
      expect(body('> ```\n> a\n[[b]]'), '> ```\n> a\nb');
      expect(body('- a\n\n    - [[b]]'), '- a\n\n    - b');
      expect(body('un ` seul [[b]]'), 'un ` seul b');
      // Lists whose text is not indented, or that start with a code.
      expect(body('- a\nb\n\n    - [[c]]'), '- a\nb\n\n    - c');
      expect(
        body('- ```\n  a\n  ```\n\n    - [[b]]'),
        '- ```\n  a\n  ```\n\n    - b',
      );
    });
  });

  test('escaped signs stay escaped', () {
    const text = r'\[[a]] \==b\== \$5 et \$6 \`c\`';
    expect(body(text), text);
  });

  test('any text: no crash, no mark left, code and words kept', () {
    final random = Random(7);
    const pieces = [
      '[[', ']]', '|', '![', '](', ')', '==', '**', r'$', r'$$', '`', '```',
      '%%', '>', '> [!faq]', '\n', '\n\n', '- ', '    ', '# ', '---', '[^1]',
      '[^1]: ', '^a1', r'\', '|---|', ' ', 'é', '.png', //
    ];
    for (var i = 0; i < 4000; i++) {
      final text = StringBuffer('```\n[[code]] ==x==\n```\n');
      final hasComment = random.nextBool();
      for (var j = 0; j < random.nextInt(30); j++) {
        final piece = pieces[random.nextInt(pieces.length)];
        text.write(piece == '%%' && !hasComment ? 'mot' : piece);
        if (random.nextBool()) text.write('mot');
      }
      final note = convert(text.toString());
      expect(note.content, contains('```\n[[code]] ==x==\n```'));
      expect(note.content, isNot(contains(RegExp('[\uFDD0\uFDD1]'))));
      expect(courseTitle(note.content), note.title);
    }
  });

  test('a very long note is fast', () {
    for (final text in [
      'Un `code`, \$x\$, ==b== et [[c]].\n\n',
      // One long list: no blank line at all.
      '- Un `code`, \$x\$, \$\$y\$\$, ==b== et [[c]].\n',
      // A blank line in each formula.
      '\$\$\na\n\nb\n\$\$\n\n',
    ]) {
      final watch = Stopwatch()..start();
      convert(text * (700000 ~/ text.length));
      expect(
        watch.elapsed,
        lessThan(const Duration(seconds: 10)),
        reason: text,
      );
    }
  });
}
