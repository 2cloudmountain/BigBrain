import 'dart:io';

import 'package:big_brain/domain/generation/course_outline.dart';
import 'package:big_brain/domain/models/course.dart';
import 'package:flutter_test/flutter_test.dart';

Course course(String title, String content) => Course(
  id: 1,
  subjectId: 1,
  title: title,
  content: content,
  createdAt: DateTime.utc(2026),
);

/// The outline without its first line, which introduces it to the AI.
List<String> linesOf(List<Course> courses, {int? maxLength}) => courseOutline(
  courses,
  maxLength: maxLength ?? maxOutlineLength,
).split('\n').skip(1).toList();

void main() {
  test('no course: nothing to send', () {
    expect(courseOutline([]), '');
  });

  test('titles, headings and names of the results, in order', () {
    final lines = linesOf([
      course('Suites', r'''
# Suites

## 1. Convergence

Texte avec # un dièse et [!info] rien.

> [!info] Définition (**limite**)
> Corps
>
> > [!tip]- Méthode : encadrer $u_n$
> > Corps

### 1.1   Théorèmes
#### Exemple : une suite
> [!important] Théorème (limite monotone)
> ### Cas particulier
> [!theorem] Lemme de Cesàro
#pas un titre
'''),
      course('Fonctions', 'Seulement du texte'),
    ]);
    expect(lines, [
      '# Suites',
      '## 1. Convergence',
      '- Définition (limite)',
      r'- Méthode : encadrer $u_n$',
      '### 1.1 Théorèmes',
      '- Théorème (limite monotone)',
      '### Cas particulier',
      '- Lemme de Cesàro',
      '# Fonctions',
    ]);
  });

  test('what is in every course is left out', () {
    expect(
      linesOf([
        course('Suites', '''
## Récapitulatif
> [!important] Points de vigilance
> [!note] Remarque
> [!note]
> [!note] Complément (ajout)
> [!warning] À vérifier
> [!question] Que dire de la limite ?
> [!success]- Réponse
> [!abstract] Lecture du document
'''),
      ]),
      ['# Suites'],
    );
  });

  test('the comments of a code block are not headings', () {
    expect(
      linesOf([
        course('Python', '''
```python
# Un commentaire
~~~
## Un autre
```
## Boucles
> ~~~
> # Dans un encadré
> ~~~
## Fonctions
'''),
      ]),
      ['# Python', '## Boucles', '## Fonctions'],
    );
  });

  group('too long:', () {
    test('never longer than the limit, whatever it is', () {
      final courses = [
        for (var i = 0; i < 5; i++)
          course(
            'Cours $i',
            [for (var j = 0; j < 40; j++) '## Partie $j'].join('\n'),
          ),
      ];
      for (var max = 0; max < 3000; max += 7) {
        expect(
          courseOutline(courses, maxLength: max).length,
          lessThanOrEqualTo(max),
        );
      }
    });

    test('the default limit is about 6,000 characters', () {
      final outline = courseOutline([
        for (var i = 0; i < 500; i++) course('Cours $i', '## Partie'),
      ]);
      expect(outline.length, inInclusiveRange(5900, 6000));
    });

    test('each course keeps its first lines, under its title', () {
      final lines = linesOf([
        course('A', [for (var i = 0; i < 100; i++) '## a$i'].join('\n')),
        course('B', '## b0\n## b1'),
      ], maxLength: 120);
      expect(
        lines,
        containsAllInOrder(['# A', '## a0', '## a1', '# B', '## b0', '## b1']),
      );
      expect(lines, isNot(contains('## a99')));
    });

    test('a course whose title does not fit is left out entirely', () {
      final lines = linesOf([course('A' * 7000, '## a'), course('B', '## b')]);
      expect(lines, ['# B', '## b']);
    });
  });

  test('the example course', () {
    final content = File('assets/examples/course.md').readAsStringSync();
    final outline = courseOutline([course('Morphismes', content)]);
    expect(outline, contains('- Définition 10 (morphisme de groupes)'));
    expect(outline.length, lessThan(3000));
  });
}
