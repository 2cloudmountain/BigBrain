import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:big_brain/domain/generation/ai_answers.dart';
import 'package:big_brain/domain/models/course_summary.dart';
import 'package:big_brain/domain/models/document_kind.dart';
import 'package:big_brain/domain/models/subject.dart';
import 'package:big_brain/domain/models/subject_tree.dart';
import 'package:big_brain/domain/notes/note_export.dart';
import 'package:big_brain/domain/notes/note_import.dart';
import 'package:big_brain/domain/notes/obsidian_converter.dart';
import 'package:big_brain/domain/notes/obsidian_exporter.dart';
import 'package:big_brain/ui/core/markdown/callout_syntax.dart';
import 'package:big_brain/ui/core/markdown/markdown_blocks.dart';
import 'package:big_brain/ui/core/markdown/math_syntax.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:markdown/markdown.dart' as md;

String export(String content, {String title = 'T'}) =>
    exportObsidianNote(title: title, content: content);

/// The course that comes back after an export and an import.
String roundTrip(String content, {String title = 'T'}) {
  final note = convertObsidianNote(
    export(content, title: title),
    // A wrong name: the title must come from the note.
    fileName: 'Fichier.md',
  )!;
  expect(note.title, title, reason: jsonEncode(content));
  return note.content;
}

/// What the reader of the app shows for [course]: its blocks and their text,
/// with the inside of the callouts. The ways to write the same thing ("==" or
/// "\=\=") give the same result.
String meaningOf(String course) {
  final out = StringBuffer();
  final text = StringBuffer();
  void endText() {
    if (text.isEmpty) return;
    out.write(jsonEncode('$text'.replaceAll(RegExp(r'\s+'), ' ')));
    text.clear();
  }

  late final void Function(String) read;
  void write(List<md.Node> nodes) {
    for (final node in nodes) {
      if (node is! md.Element) {
        text.write(node.textContent);
        continue;
      }
      endText();
      final attributes = {...node.attributes};
      final title = attributes.remove(calloutTitleAttribute);
      final body = attributes.remove(calloutBodyAttribute);
      out.write('<${node.tag} $attributes>');
      if (node.tag == calloutTag) {
        read('**$title**');
        out.write('|');
        read(body!);
      }
      write(node.children ?? const []);
      endText();
      out.write('</>');
    }
  }

  // Same rules as MathMarkdown.
  read = (markdown) {
    write(
      md.Document(
        blockSyntaxes: appBlockSyntaxes,
        inlineSyntaxes: [MathInlineSyntax()],
        extensionSet: md.ExtensionSet.gitHubFlavored,
        encodeHtml: false,
      ).parseLines(const LineSplitter().convert(markdown)),
    );
    endText();
  };
  read(course);
  return '$out';
}

/// The letters and the digits, in order: what must never be lost.
String lettersOf(String text) =>
    text.replaceAll(RegExp(r'[^\p{L}\p{N}]', unicode: true), '');

void main() {
  /// The course is exported as it is, and comes back exactly.
  void expectUnchanged(String body) {
    final content = '# T\n\n$body';
    expect(export(content), '$content\n');
    expect(roundTrip(content), content);
  }

  /// The note says [exported], and the reader of the app shows the course that
  /// comes back like the first one.
  void expectAdapted(String body, String exported) {
    final content = '# T\n\n$body';
    expect(export(content), '# T\n\n$exported\n');
    expect(roundTrip(content), '# T\n\n$exported');
    expect(meaningOf(roundTrip(content)), meaningOf(content));
  }

  group('a normal course is not changed', () {
    for (final name in ['course', 'latex', 'exam', 'exercises']) {
      test('$name.md', () {
        final content = File('assets/examples/$name.md').readAsStringSync();
        final title = courseTitle(content);
        expect(export(content, title: title), content);
        expect(roundTrip(content, title: title), content.trimRight());
      });
    }

    test('callouts', () {
      for (final body in [
        '> [!info] Définition \$x\$\n> Corps\n>\n> - un\n> - deux',
        '> [!success]- Réponses\n> Fermé',
        '> [!question]+ Ouvert\n> Texte',
        '> [!tip]\n> Sans titre',
        '> [!info]- A\n> > [!tip]+ B\n> > b\n> >\n> > > [!note] C\n> > > c\n>\n> a',
        '> [!info] A\n> \$\$\n> x\n> \$\$\n> suite',
        '> [!info] A\n> ```\n> ==x==\n> ```',
        '> [!info] A\n> | a | b |\n> |---|---|\n> | \$x\$ | y |',
        '- un\n\n  > [!note] Dans une liste\n  > Texte',
        // What can follow without an empty line.
        '> [!info] A\n> a\n## Titre',
        '> [!info] A\n> a\n- un',
        '> [!info] A\n> a\n```\nx\n```',
        '> [!info] A\n> a\n---',
      ]) {
        expectUnchanged(body);
      }
    });

    test('tables with formulas', () {
      expectUnchanged(
        '| a | \$b\$ |\n|:--|--:|\n| \$\\frac{1}{x}\$ | \$\\lvert y \\rvert\$ |'
        '\n| \$\\|z\\|\$ | \$\$t\$\$ |',
      );
    });

    test('code', () {
      for (final body in [
        '```\n%%a%% ==b== [[c]] \$ d \$ e ^f\n^[g]\n> [!info] h\ni\n```',
        '~~~dart\n==a==\n\n[[b]]\n~~~',
        '`%%` `==a==` `[[b]]` `\$ c \$` ``d ` ==e==``',
        '    ==a== [[b]]\n\nTexte',
        '- un\n\n  ```\n  %%a%%\n  ```',
      ]) {
        expectUnchanged(body);
      }
    });

    test('other texts', () {
      for (final body in [
        r'$$\text{==a== [[b]] %%}$$',
        '\$\$\n==a\n%%\nb==\n\$\$',
        r'un \$ et \= et \[[a]] et \%% et \^[b]',
        'a == b, 100 %, x ^2, [1], a^b, i++ = ==',
        '[lien](https://exemple.fr) et ![image](https://exemple.fr/a.png)',
        '1. un\n   - deux\n     suite\n2. trois\n- [ ] à faire',
        'ligne  \nsuivante\\\nfin',
        '> citation\n> suite',
        '<p>balise</p> et <b>gras</b> &amp;',
        '---\na: b\n---',
      ]) {
        expectUnchanged(body);
      }
    });
  });

  group('what Obsidian would read in another way', () {
    test('formulas with spaces inside', () {
      expectAdapted(r'Soit $ x $ réel', r'Soit $x$ réel');
      expectAdapted(r'Soit $x $ et $ y$.', r'Soit $x$ et $y$.');
      expectAdapted('> [!info] A \$ x \$\n> b', '> [!info] A \$x\$\n> b');
      expectAdapted(
        '| a |\n|---|\n| \$ \\|x\\| \$ |',
        '| a |\n|---|\n| \$\\|x\\|\$ |',
      );
    });

    test('signs', () {
      expectAdapted('un %%texte%% ici', r'un \%\%texte\%\% ici');
      expectAdapted('un %% seul', r'un \%\% seul');
      expectAdapted('un ==texte== ici', r'un \=\=texte\=\= ici');
      expectAdapted('==deux\nlignes==', '\\=\\=deux\nlignes\\=\\=');
      expectAdapted('**==gras==**', r'**\=\=gras\=\=**');
      expectAdapted('[[texte]]', r'\[\[texte]]');
      expectAdapted('![[a.png]] [[b|c]]', r'!\[\[a.png]] \[\[b|c]]');
      expectAdapted('fin ^abc\nsuite', 'fin \\^abc\nsuite');
      expectAdapted('^abc', r'\^abc');
      expectAdapted('un mot^[note] ici', r'un mot\^[note] ici');
      expectAdapted('- [ ] ==a==', r'- [ ] \=\=a\=\=');
      expectAdapted(
        '> [!tip] ==a== ^bc\n> [[d]] %%',
        '> [!tip] \\=\\=a\\=\\= \\^bc\n> \\[\\[d]] \\%\\%',
      );
    });

    test('a text stuck under a callout', () {
      expectAdapted('> [!info] A\n> b\nsuite', '> [!info] A\n> b\n\nsuite');
      expectAdapted('> [!info] A\nsuite', '> [!info] A\n\nsuite');
      expectAdapted(
        '> [!info] A\n> b\n\$\$\nx\n\$\$',
        '> [!info] A\n> b\n\n\$\$\nx\n\$\$',
      );
    });

    test('a text stuck under a callout that is inside another one', () {
      // Obsidian needs an empty line there too: otherwise, "suite" goes on
      // with "b".
      expect(
        export('# T\n\n> [!info] A\n> > [!tip] B\n> > b\n> suite'),
        '# T\n\n> [!info] A\n> > [!tip] B\n> > b\n>\n> suite\n',
      );
    });

    test('a text stuck under a callout that is in a list', () {
      const content = '# T\n\n- > [!info] A\n  > b\nsuite';
      // "suite" must not enter the callout.
      expect(roundTrip(content), isNot(contains('> suite')));
    });

    test('a formula stuck under a quote', () {
      const content = '# T\n\n> a\n\$\$\nx\n+ y\n\$\$';
      expect(meaningOf(roundTrip(content)), contains('"x + y"'));
    });

    test('code stuck under a heading', () {
      expectUnchanged('## Titre\n    ==a==');
    });

    test('code stuck under a line, a formula or a callout', () {
      for (final above in ['---', '\$\$\nx\n\$\$', '> [!info] A']) {
        expect(
          roundTrip('# T\n\n$above\n    ==a=='),
          endsWith('    ==a=='),
          reason: above,
        );
      }
    });

    test('a quote that is not a callout, around a callout', () {
      // "suite" goes on with "c", for the app and for Obsidian.
      const content = '# T\n\n> a\n> > [!tip] B\n> > b\n> c\nsuite';
      expect(meaningOf(roundTrip(content)), meaningOf(content));
    });

    test('code after a list and a block of code', () {
      expectUnchanged('- a\n\n```\nb\n```\n\n    ==c==');
    });

    test('[[ twice before one ]]', () {
      // Read as the link "[[ ... |c]]", it would lose "a" and "b".
      expect(lettersOf(roundTrip('# T\n\n[[a [[b|c]]')), 'Tabc');
    });

    test('an address is not changed', () {
      expectUnchanged('https://exemple.fr/?a==b==c');
    });

    test('a formula with spaces after a digit', () {
      expectAdapted(
        r'On a 3 $ \times $ 4 et f(2) puis 2 $ x $ et $ y $.',
        r'On a 3 $\times$ 4 et f(2) puis 2 $x$ et $y$.',
      );
      // Obsidian needs something else than a digit after the $.
      expect(
        export('# T\n\n\$n\$2 et \$ n \$3'),
        '# T\n\n\$n\$2 et \$ n \$3\n',
      );
      // The $ of a price does not hide the formula that follows.
      const prices = '# T\n\n5 \$ et \$x\$, puis 5 \$ et \$\\pi\$';
      expect(export(prices), '$prices\n');
      expect(
        export('# T\n\n5 \$ et 10 \$ puis \$ x \$'),
        '# T\n\n5 \$ et 10 \$ puis \$x\$\n',
      );
    });

    test('a link whose text has brackets', () {
      expectAdapted('[[1]](https://a.fr/x)', r'[\[1\]](https://a.fr/x)');
      expectAdapted('[[1]] et [[2', r'\[\[1]] et [[2');
    });

    test('a footnote that contains brackets', () {
      final back = roundTrip('# T\n\na^[^[a[[]]');
      expect(roundTrip(back), back);
    });

    test('%% in an address', () {
      expect(
        export('# T\n\n<https://a.fr/%%b%%>'),
        '# T\n\n<https://a.fr/%25%25b%25%25>\n',
      );
    });

    test('an empty line in a formula', () {
      expect(roundTrip('# T\n\n\$\$\na\n\nb\n\$\$'), '# T\n\n\$\$\na\nb\n\$\$');
    });
  });

  // The app takes "$ et 10 $" for a formula, Obsidian does not. The import
  // chooses the text, which was the intention.
  test('prices', () {
    const content = '# T\n\n5 \$ et 10 \$';
    expect(export(content), '$content\n');
    expect(roundTrip(content), '# T\n\n5 \\\$ et 10 \$');
    expectUnchanged(r'5 \$ et 10 $');
    expectUnchanged(r'coûte 5 $.');
  });

  /// What the import gives for [note], after the title.
  String import(String note) => convertObsidianNote(
    note,
    fileName: 'T.md',
  )!.content.substring('# T\n\n'.length);

  /// Once imported, a note is exported and imported again without any change.
  void expectStable(String note) {
    final first = import(note);
    expect(export('# T\n\n$first'), '# T\n\n$first\n');
    expect(import(export('# T\n\n$first')), first);
  }

  test('a block stuck under a table, after an import', () {
    const table = '| a | b |\n|---|---|\n| 1 | \$|x|\$ |';
    for (final under in ['- Soit \$|x|\$', '# \$|x|\$', 'Soit \$|x|\$']) {
      expectStable('$table\n$under');
    }
  });

  test('code with only spaces in a quote or a list, after an import', () {
    for (final note in [
      '- a\n\n      x = t[[0]] ==b== %%c%%',
      '> [!info] A\n>     x = t[[0]] ==b== %%c%%\n>\n> a',
      '> a\n>\n>     x = t[[0]] \$ c \$',
      '> [!info] A\n> a\n\n    t[[0]]',
    ]) {
      expectStable(note);
      expect(import(note), note);
      expectUnchanged(note);
    }
  });

  test('a long footnote, after an import', () {
    expectStable('a[^1]\n\n[^1]: un\n\n    deux [[b]]\n\n        t[[0]]');
  });

  test('the formulas adapted by the import are not changed again', () {
    for (final note in [
      '\$\$\n\\begin{align}\na &= b \\tag{1} \\\\\nc &= d\n\\end{align}\n\$\$',
      '> [!info] A\n> \$\$\n> \\begin{equation}\n> x\n> \\end{equation}\n> \$\$',
      '\$\$\\begin{gathered}a \\\\ b\\end{gathered}\$\$ et \$x \\tag{1}\$',
    ]) {
      expect(import(note), isNot(note));
      expectStable(note);
    }
  });

  // What the import rewrites for the reader, in any note.
  test('what comes back written in another way', () {
    void expectBack(String body, String back) {
      expect(export('# T\n\n$body'), '# T\n\n$body\n');
      expect(roundTrip('# T\n\n$body'), '# T\n\n$back');
      expect(roundTrip('# T\n\n$back'), '# T\n\n$back');
    }

    expectBack('> [!INFO] a', '> [!info] a');
    expectBack('> [!faq] a', '> [!question] a');
    expectBack('> [!inconnu]- a', '> [!note]- a');
    expectBack('>[!info]a', '> [!info] a');
    expectBack('> a\nb', '> a\n> b');
    expectBack('Mot[^1]\n\n[^1]: Note', 'Mot (note 1)\n\nNote 1 : Note');
    expectBack('[texte](autre.md)', 'texte');
    // A | in a formula cuts the cell of the table: now repaired.
    expectBack('| a |\n|---|\n| \$|x|\$ |', '| a |\n|---|\n| \$\\|x\\|\$ |');
  });

  group('titles', () {
    /// With the heading, without it, and with another heading.
    void expectTitle(String title) {
      expect(roundTrip('# $title\n\ntexte', title: title), '# $title\n\ntexte');
      expect(roundTrip('texte', title: title), '# $title\n\ntexte');
      expect(
        roundTrip('# Autre\n\ntexte', title: title),
        '# $title\n\n# Autre\n\ntexte',
      );
    }

    test('that a heading can hold', () {
      for (final title in [
        'Suites',
        r'$x$',
        r'Le groupe $\mathbb{Z}/n\mathbb{Z}$',
        r'"A" \ b',
        r'a\"b\',
        '"A"',
        "l'été",
        'C#',
        '#',
        'A: b',
        'null',
        '---',
        '- a',
        '*a* `b`',
        'a [^1]',
        '> [!info] a',
        'Chapitre\u00A02 : a  b',
      ]) {
        expect(export('texte', title: title), '# $title\n\ntexte\n');
        expectTitle(title);
      }
    });

    test('that a heading cannot hold', () {
      for (final title in [
        'Langage C #',
        'C ##',
        '==a==',
        'a %% b',
        '%%a%%',
        '[[a]]',
        'a ^bc',
        'a^[b]',
        '[a](b)',
        r'$ x $',
        r'5 $ et 10 $',
        r'"a" \ b\\c "\" #',
        "'a' #",
        'a: b # c #',
        '--- #',
        'null #',
      ]) {
        expect(export('texte', title: title), startsWith('---\ntitle: "'));
        expectTitle(title);
      }
    });

    test('with **', () {
      expectTitle('Le **gras**');
    });

    test('with ** do not add a heading each time', () {
      const title = '2 ** 3';
      final first = roundTrip('texte', title: title);
      expect(roundTrip(first, title: title), first);
    });

    test('keep their spaces in the properties', () {
      expectTitle('Chapitre\u00A02 : langage C #');
      expectTitle('Langage  C #');
    });

    test('of an empty course', () {
      for (final title in ['Suites', r'$x$', 'C#']) {
        for (final content in ['', '# $title', '# $title\n\n']) {
          expect(export(content, title: title), '# $title\n');
          expect(roundTrip(content, title: title), '# $title');
        }
      }
    });

    test('of an empty course, that a heading cannot hold', () {
      for (final title in ['C #', 'a %% b']) {
        expect(roundTrip('# $title', title: title).trim(), '# $title');
      }
    });

    test('of an empty course, with signs that the import changes', () {
      for (final title in ['==a==', '[[a]]']) {
        expect(roundTrip('# $title', title: title).trim(), '# $title');
      }
    });

    test('code at the start stays code, whatever the title', () {
      for (final title in ['Langage C', 'Langage C #']) {
        final content = '# $title\n\n    int x;\n\nfin';
        expect(roundTrip(content, title: title), content);
      }
    });

    test('of a renamed course', () {
      for (final title in ['Nouveau', 'Langage C #', 'a %% b']) {
        final content = withTitle('# Ancien\n\ntexte', title);
        expect(roundTrip(content, title: title), content);
      }
    });

    test('the heading of a course', () {
      // Different by its capitals: it is another heading.
      expect(roundTrip('# suites\n\na', title: 'Suites'), startsWith('# Su'));
      expect(roundTrip('# **Suites**\na', title: 'Suites'), '# Suites\na');
      expect(roundTrip('\n\n# Suites\na', title: 'Suites'), '# Suites\na');
      expect(
        roundTrip('## Suites\na', title: 'Suites'),
        '# Suites\n\n## Suites\na',
      );
    });
  });

  test('a hostile text is not slow', () {
    final watch = Stopwatch()..start();
    for (final text in [
      'https://a.fr/${'x==y' * 10000}',
      'a==b' * 10000,
      '[[' * 20000,
      'a${' ' * 20000}x',
      r'$$a ' * 10000,
      '` `` ' * 5000,
      '> [!info] a\nb\n' * 5000,
    ]) {
      convertObsidianNote(export('# T\n\n$text'), fileName: '');
    }
    // Far less in fact, whatever the machine: some took minutes.
    expect(watch.elapsed, lessThan(const Duration(seconds: 20)));
  });

  test('the key of a course comes back, and changes nothing else', () {
    for (final (title, content) in [
      ('Suites', '# Suites\n\n---\na: b\n---\n\nTexte'),
      ('Langage C #', '# Langage C #\n\nTexte'),
      ('Vide', ''),
    ]) {
      final note = exportObsidianNote(
        title: title,
        content: content,
        courseKey: '12-1000',
      );
      final back = convertObsidianNote(note, fileName: 'x.md')!;
      final without = convertObsidianNote(
        exportObsidianNote(title: title, content: content),
        fileName: 'x.md',
      )!;
      expect(back.courseKey, '12-1000');
      expect(without.courseKey, isNull);
      expect(back.title, title);
      expect(back.content, without.content);
    }
  });

  test('the kind of a document comes back; a course says nothing', () {
    for (final title in ['Examen', 'Examen de C #']) {
      for (final kind in DocumentKind.values) {
        for (final key in [null, '12-1000']) {
          final note = exportObsidianNote(
            title: title,
            content: '# $title\n\nTexte',
            courseKey: key,
            kind: kind,
          );
          expect(note.contains('bigbrain-kind'), kind != DocumentKind.course);
          final back = convertObsidianNote(note, fileName: 'x.md')!;
          expect((back.kind, back.courseKey, back.title), (kind, key, title));
          expect(back.content, '# $title\n\nTexte');
        }
      }
    }
    // Written by hand, or by a more recent app.
    for (final (value, kind) in [
      ('"exercises"', DocumentKind.exercises),
      ('other', DocumentKind.course),
      ('', DocumentKind.course),
    ]) {
      final note = '---\nbigbrain-kind: $value\n---\n\n# T\n\nTexte';
      expect(convertObsidianNote(note, fileName: 'x.md')!.kind, kind);
    }
  });

  test('Windows line breaks and spaces at the end', () {
    expect(export('# T\r\n\r\na\r\nb\r\n \r\n'), '# T\n\na\nb\n');
  });

  group('a whole library', () {
    const subjects = [
      Subject(id: 1, name: 'Semestre 1'),
      Subject(id: 2, name: 'Analyse', parentId: 1),
      Subject(id: 3, name: 'Algèbre', parentId: 1),
      Subject(id: 4, name: 'Analyse'),
      Subject(id: 5, name: 'Suites.md', parentId: 2),
    ];
    final courses = {
      const CourseSummary(id: 1, subjectId: 2, title: 'Suites'):
          '# Suites\n\n==a== et \$x\$',
      const CourseSummary(id: 2, subjectId: 2, title: 'Suites ?'):
          '# Suites ?\n\n[[b]]',
      const CourseSummary(id: 3, subjectId: 2, title: 'Suites *'): 'c',
      const CourseSummary(id: 4, subjectId: 3, title: 'Langage C #'):
          '# Langage C #\n\nd',
      const CourseSummary(id: 5, subjectId: 1, title: r'Le corps $\mathbb{R}$'):
          'e',
      const CourseSummary(id: 6, subjectId: 4, title: 'Suites'): '# Suites',
      const CourseSummary(id: 7, subjectId: 5, title: 'con'): '# con\n\nf',
      CourseSummary(id: 8, subjectId: 5, title: 'long ' * 60 + 'fin'): 'g',
    };

    /// The files of an export, read by the import.
    List<ImportedNote> exportAll(
      List<Subject> subjects,
      Map<CourseSummary, String> courses,
    ) {
      final plan = ExportPlan.of(
        tree: SubjectTree(subjects),
        courses: courses.keys,
      );
      final contents = {
        for (final MapEntry(:key, :value) in courses.entries) key.id: value,
      };
      return [
        for (final note in plan.notes)
          ImportedNote.fromConverted(
            convertObsidianNote(
              export(contents[note.courseId]!, title: note.title),
              fileName: note.fileName,
            )!,
            folders: [
              for (ExportedFolder? f = note.folder; f != null; f = f.parent)
                f.name,
            ].reversed.toList(),
          ),
      ];
    }

    test('comes back the same in an empty app', () {
      final plan = ImportPlan.of(
        exportAll(subjects, courses),
        destinationId: null,
        tree: SubjectTree(const []),
        courses: const [],
      );
      final tree = SubjectTree(subjects);
      expect(
        plan.folders.map((folder) => folder.label.replaceAll(' / ', '/')),
        unorderedEquals([
          for (final subject in subjects)
            tree.pathLabel(subject.id).replaceAll(' / ', '/'),
        ]),
      );
      expect(plan.newFolders, hasLength(subjects.length));
      expect(
        plan.courses.map((course) => (course.folder.label, course.title)),
        unorderedEquals([
          for (final course in courses.keys)
            (tree.pathLabel(course.subjectId), course.title),
        ]),
      );
      expect(plan.conflicts, isEmpty);
    });

    test('is found again in the same app', () {
      final plan = ImportPlan.of(
        exportAll(subjects, courses),
        destinationId: null,
        tree: SubjectTree(subjects),
        courses: courses.keys,
      );
      expect(plan.newFolders, isEmpty);
      expect(
        plan.courses.map((course) => course.existing?.id),
        unorderedEquals([for (final course in courses.keys) course.id]),
      );
      for (final course in plan.courses) {
        expect(course.title, course.existing!.title);
        expect(course.folder.id, course.existing!.subjectId);
      }
    });

    test('courses of the same title get a number', () {
      final notes = exportAll(
        const [Subject(id: 1, name: 'A')],
        const {
          CourseSummary(id: 1, subjectId: 1, title: 'Suites'): 'a',
          CourseSummary(id: 2, subjectId: 1, title: 'Suites'): 'b',
        },
      );
      final plan = ImportPlan.of(
        notes,
        destinationId: null,
        tree: SubjectTree(const []),
        courses: const [],
      );
      expect(
        plan.courses.map((course) => (course.title, course.note.content)),
        [('Suites', '# Suites\n\na'), ('Suites (2)', '# Suites\n\nb')],
      );
    });

    test('a folder comes back with its adapted name', () {
      final notes = exportAll(
        const [Subject(id: 1, name: 'Maths : L1')],
        const {CourseSummary(id: 1, subjectId: 1, title: 'A : b'): 'a'},
      );
      expect(notes.single.folders, ['Maths - L1']);
      expect(notes.single.title, 'A : b');
    });
  });

  group('any course', () {
    const wellBehaved = [
      r'Un texte **gras**, _italique_ et $x^2$.',
      'Deux lignes\nliées',
      '\$\$\nf(x) = x^2\n\$\$',
      r'On a $$\int_0^1 x \thinspace dx$$ ici.',
      '> [!info] Définition \$x\$\n> Corps\n>\n> - un\n> - deux',
      '> [!tip]- Fermé\n> > [!note]+ Dedans\n> > texte\n>\n> fin',
      '> [!warning]\n> Sans titre\n>\n> \$\$\n> y\n> \$\$',
      '> citation\n> suite',
      '- un\n- deux\n  - trois\n\n    suite',
      '1. un\n2. \$a\$',
      '| a | b |\n|---|---|\n| \$x\$ | \$\\lvert y \\rvert\$ |',
      '```dart\n%%a%% ==b== [[c]] \$ d \$ ^e\n\nfin\n```',
      r'`==a== %%b%% [[c]]` et `$ y $`',
      '## Partie 📐',
      '---',
      '- élément\n\n  > [!note] Liste\n  > Contenu',
      r'Un \$, un \\, un \* et 5 $.',
    ];
    const adapted = [
      'Avec %%signes%% ici',
      'Un ==mot== clé',
      'Voir [[Suites]] et [[a|b]]',
      'fin de ligne ^abc',
      'mot^[note] fin',
      r'Une formule $ x $ large',
      '| a | b |\n|---|---|\n| \$ x \$ | ==c== |',
      '> [!success]- [[Réponses]]\n> 1. \$ a\$\n> 2. ==b==\n> %%c%%',
      '<b>x</b> ==y==',
      '==a\nb==',
      'Seuls : %%, [[, ==, ^[',
      '    code ==z==',
      '> [!info] A\n> b\nsuite',
      '> [!info] A\nsuite ^abc',
    ];

    String assemble(Random random, List<String> fragments) => [
      for (var i = 1 + random.nextInt(10); i > 0; i--)
        fragments[random.nextInt(fragments.length)],
    ].join('\n\n');

    test('made of normal blocks: exactly the same', () {
      final random = Random(1);
      for (var i = 0; i < 2000; i++) {
        expectUnchanged(assemble(random, wellBehaved));
      }
    });

    test('with signs to adapt: the reader shows the same', () {
      final random = Random(2);
      for (var i = 0; i < 2000; i++) {
        final content =
            '# T\n\n${assemble(random, [...wellBehaved, ...adapted])}';
        final back = roundTrip(content);
        expect(back, export(content).trimRight());
        expect(roundTrip(back), back);
        expect(meaningOf(back), meaningOf(content), reason: content);
      }
    });

    test('made of anything: nothing is lost, and then nothing changes', () {
      final random = Random(3);
      const pieces = [
        '[[', ']]', '[', ']', '|', '(', ')', '==', '**', '*', '_', r'$', //
        r'$$', '`', '```', '~~~', '%%', '>', '> ', '> [!info] ', '>> ', '\n',
        '\n', '\n\n', '\r\n', '- ', '1. ', '    ', '\t', '# ', '---', '^a1',
        '^[', r'\', '|---|', ' ', '<', '&amp;', '"', '{', '}', 'é', '😀',
      ];
      for (var i = 0; i < 8000; i++) {
        final content = StringBuffer(random.nextBool() ? '# T\n\n' : 'T');
        for (var j = random.nextInt(25); j > 0; j--) {
          content.write(pieces[random.nextInt(pieces.length)]);
          if (random.nextBool()) content.write('mot$j');
        }
        // A relative link would lose its address.
        final text = '$content'.replaceAll('](', '] (');
        final back = roundTrip(text);
        final reason = jsonEncode(text);
        expect(
          lettersOf(back),
          // The heading, added if there was none.
          anyOf(lettersOf(text), 'T${lettersOf(text)}'),
          reason: reason,
        );
        expect(back, isNot(contains(RegExp('[\uFDD0\uFDD1]'))), reason: reason);
        expect(roundTrip(back), back, reason: reason);
      }
    });

    test('with any title: the title comes back', () {
      final random = Random(4);
      const pieces = [
        '[[', ']]', '|', '![', '](', ')', '==', '*', '_', r'$', r'$$', '`', //
        '%%', '>', '[!info]', '- ', '#', ' #', '---', '...', '[^1]', '^a1',
        '^[', r'\', '"', "'", ':', ': ', '~', 'null', 'é', '😀', '<', '&amp;',
        '{', '}', 'mot', 'Suites', ' ', '2',
      ];
      for (var i = 0; i < 8000; i++) {
        final title = [
          for (var j = 1 + random.nextInt(8); j > 0; j--)
            pieces[random.nextInt(pieces.length)],
        ].join().replaceAll(RegExp(' +'), ' ').trim();
        if (title.isEmpty) continue;
        final content = random.nextBool() ? '# $title\n\ntexte' : 'texte';
        expect(roundTrip(content, title: title), '# $title\n\ntexte');
      }
    });
  });

  test('a very long course is fast', () {
    final content =
        '# T\n\n${'Un `code`, \$ x \$, ==b==, %% et [[c]].\n\n' * 5000}';
    final watch = Stopwatch()..start();
    roundTrip(content);
    expect(watch.elapsed, lessThan(const Duration(seconds: 10)));
  });
}
