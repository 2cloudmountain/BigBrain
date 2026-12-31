import 'package:big_brain/domain/library/library_search.dart';
import 'package:big_brain/domain/models/document_kind.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  var nextId = 1;
  setUp(() => nextId = 1);

  LibraryDocument document(
    String title,
    String content, {
    DocumentKind kind = DocumentKind.course,
    String folder = 'S1 / Algèbre',
  }) => LibraryDocument(
    id: nextId++,
    title: title,
    kind: kind,
    folder: folder,
    content: content,
  );

  LibraryResults search(
    List<LibraryDocument> documents,
    String words, {
    DocumentKind? kind,
    String? folder,
  }) =>
      searchLibrary(documents, LibraryQuery(words, kind: kind, folder: folder));

  List<String> titles(LibraryResults results) => [
    for (final match in results.matches) match.document.title,
  ];

  test('accents, case and plurals are ignored', () {
    final documents = [
      document('Anneaux', 'Les idéaux sont…'),
      document('Groupes', 'Un sous-groupe DISTINGUÉ est stable.'),
    ];
    expect(titles(search(documents, 'distingues')), ['Groupes']);
    expect(titles(search(documents, 'Sous-Groupes')), ['Groupes']);
    expect(titles(search(documents, 'anneau')), ['Anneaux']);
    expect(titles(search(documents, 'idéal')), isEmpty);
    expect(titles(search(documents, 'ideaux')), ['Anneaux']);
  });

  test('a title comes before a heading, which comes before the text', () {
    final documents = [
      document('A', '# A\n\nLe noyau est cité ici.'),
      document('B', '# B\n\n## Noyau\n\nTexte.'),
      document('Noyau', '# Noyau\n\nTexte.'),
      document('C', 'Rien.'),
    ];
    final results = search(documents, 'noyau');
    expect(titles(results), ['Noyau', 'B', 'A']);
    expect(results.total, 3);
    expect(results.searched, 4);
  });

  test('all the words are better than one word repeated', () {
    final documents = [
      document('Répétition', 'noyau ' * 200),
      document('Les deux', 'Le noyau d’un morphisme est un sous-groupe.'),
    ];
    expect(titles(search(documents, 'noyau morphisme')), [
      'Les deux',
      'Répétition',
    ]);
  });

  test('small words are ignored, unless there is nothing else', () {
    final documents = [
      document('A', 'le la les de du'),
      document('B', 'Le noyau.'),
    ];
    expect(titles(search(documents, 'qu’est-ce que le noyau de')), ['B']);
    expect(titles(search(documents, 'les')), ['A']);
    expect(search(documents, '?!').matches, isEmpty);
  });

  test('a one-letter word is not the start of all the others', () {
    final documents = [
      document('A', 'nombre'),
      document('B', r'Dans $\mathbb{Z}/n\mathbb{Z}$, on calcule.'),
    ];
    expect(titles(search(documents, 'n')), isEmpty);
    expect(titles(search(documents, 'Z/nZ')), ['B']);
  });

  test('filters: kind, and folder with all it contains', () {
    final documents = [
      document('Cours', 'noyau'),
      document('Annale', 'noyau', kind: DocumentKind.exam),
      document(
        'TD',
        'noyau',
        kind: DocumentKind.exercises,
        folder: 'S2 / Analyse / TD',
      ),
    ];
    expect(titles(search(documents, 'noyau', kind: DocumentKind.exam)), [
      'Annale',
    ]);
    expect(titles(search(documents, 'noyau', folder: 'analyse')), ['TD']);
    expect(titles(search(documents, 'noyau', folder: 's1/algebre')), [
      'Cours',
      'Annale',
    ]);
    final none = search(documents, 'noyau', folder: 'Alg');
    expect(none.searched, 0);
  });

  test('passages: the best sections, with their path and a clean line', () {
    final results = search([
      document('Morphismes', '''
# Morphismes

Introduction sans rien.

## Noyau et image

### Définition

> [!info] Définition (noyau)
> Le **noyau** de \$f\$ est l'ensemble \$\\ker(f)\$ du morphisme.

## Autre

Un morphisme.
'''),
    ], 'noyau morphisme');
    final [first, second] = results.matches.single.passages;
    expect(first.section, 'Noyau et image > Définition');
    expect(
      first.excerpt,
      r"Le noyau de $f$ est l'ensemble $\ker(f)$ du morphisme.",
    );
    expect(second.section, isNot(first.section));
  });

  test('only the heading matches: the excerpt is the start of the section', () {
    final results = search([
      document('Cours', '## Noyau\n\n> Voici le texte.\n\nEt la suite.'),
    ], 'noyau');
    expect(
      results.matches.single.passages.single.excerpt,
      'Voici le texte. Et la suite.',
    );
  });

  test('limits: 8 documents, short excerpts around the word', () {
    final long = '${'avant ' * 300}le noyau ${'après ' * 300}';
    final results = search([
      for (var i = 0; i < 20; i++) document('D$i', long),
    ], 'noyau');
    expect(results.matches, hasLength(8));
    expect(results.total, 20);
    // Same score: always the same order.
    expect(titles(results).first, 'D0');
    final excerpt = results.matches.first.passages.single.excerpt;
    expect(excerpt, contains('noyau'));
    expect(excerpt.length, lessThan(250));
    expect(excerpt, startsWith('… avant'));
    expect(excerpt, endsWith('après …'));
  });

  test('an excerpt never cuts an emoji in two', () {
    for (var shift = 0; shift < 4; shift++) {
      final results = search([
        document('A', 'noyau ${'x' * shift}${'😀' * 400}'),
      ], 'noyau');
      final excerpt = results.matches.single.passages.single.excerpt;
      expect(excerpt.runes.any((r) => r >= 0xD800 && r <= 0xDFFF), isFalse);
    }
  });
}
