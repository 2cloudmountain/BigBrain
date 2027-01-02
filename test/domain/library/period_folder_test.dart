import 'package:big_brain/domain/library/period_folder.dart';
import 'package:big_brain/domain/models/subject.dart';
import 'package:big_brain/domain/models/subject_tree.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('isPeriodName', () {
    for (final name in [
      'L1', 'L2', 'L3', 'M1', 'M2', 'l1', ' L1 ', 'L1 Maths', 'L1 - Info', //
      'L1 : S2', 'L1S1', 'L1/S1', 'L1 (2026-2027)', 'Licence 1', 'LICENCE 3',
      'Licence 2 Maths-Info', 'Master 2', 'Master 1 MEEF', 'Bachelor 1',
      '1re année', '1ère année', '2e année', '2ème année', '3e annee',
      '1ere  année', '2\u00A0e année', 'Première année', 'Deuxième année',
      // "é" in two characters, as in the names of the files of a Mac.
      '1re anne\u0301e', 'Anne\u0301e 1', 'Année 1', 'ANNÉE 2', 'Année 2026',
      'Année 2026-2027', 'Année universitaire 2026-2027', '2A',
      'S1', 'S2', 'S9', 'S10', 's 3', 'S1 2026', 'S1 - Automne',
      'Semestre 1', 'semestre 2', 'Semestre 2 2026', 'Semestre', '1er semestre',
      'Second semestre', 'Semestre d’automne', 'Trimestre 1', '3e trimestre',
      '2026', '2026-2027', '2026/2027', '2026 - 2027', '2026–2027', '2026-27',
      '2026-2027 L2', '2026-2027 : Terminale',
      'Seconde', 'Première', 'Terminale', 'Tle', '2nde', '1re', 'Seconde 4',
      'Terminale S', 'Première générale', 'Terminale 2026-2027', 'Première A',
      'B1', 'B2', 'B3', 'B1 2026', 'BUT 1', 'BUT1', 'BTS 2', 'BTS SIO 1',
      'BUT 2 Informatique', 'MPSI', 'MP2I', 'PCSI', 'PTSI', 'BCPST', 'MP',
      'MP*', 'PSI', 'PC', 'PC*', 'PT', 'MPI', 'MPSI 2', 'PCSI 831',
      'MP 2026-2027', 'Maths sup', 'Math spé', 'Khâgne',
    ]) {
      test('"$name" is a period', () => expect(isPeriodName(name), isTrue));
    }

    for (final name in [
      '', ' ', 'Séries entières', 'S-expressions', 'Seconde Guerre mondiale', //
      'Première Guerre mondiale', 'Seconde loi de Newton', 'Mécanique 1',
      'Analyse 2', 'Chapitre 2', 'Chapitre 2026', 'M', 'L', 'S', 'B', 'A',
      'PC et réseaux', 'PSI et conscience', 'L4', 'M3', 'S0', 'S11', 'S100',
      'B4', 'B2 First', 'Anglais B2', 'Maths L1', 'Master', 'Licences libres',
      'Maths', 'Mathématiques', 'Mathématiques spéciales', 'Info 1', 'TD 1',
      'CM1', 'Terminaisons nerveuses', 'Terminal Linux', 'Années 1930',
      'Première partie', 'Seconde partie', 'Semestriel', '1914-1918',
      '1789', '2001-2010', '2027-2026', '2001 : l’Odyssée', '12', '20', '202',
      '20266', '2026-2027 : la crise', 'MPEG', 'MP3', 'Ptolémée', 'Buts',
      'But de la dissertation', 'L1norme', 'Suites', '1re loi de Kepler',
    ]) {
      test('"$name" is not', () => expect(isPeriodName(name), isFalse));
    }
  });

  test('how each folder opens', () {
    final tree = SubjectTree(const [
      Subject(id: 1, name: 'L1'),
      Subject(id: 2, name: 'Semestre 1', parentId: 1),
      Subject(id: 3, name: 'Analyse', parentId: 2),
      Subject(id: 4, name: 'Chapitre 1', parentId: 3),
      Subject(id: 5, name: 'Projet', parentId: 1),
      Subject(id: 6, name: 'L2'),
      Subject(id: 7, name: 'Topologie', parentId: 6),
      Subject(id: 8, name: 'L3'),
      Subject(id: 9, name: 'Culture générale'),
      Subject(id: 10, name: '2026', parentId: 9),
    ]);
    final withScreen = [
      for (final folder in tree.inOrder)
        if (tree.hasOwnScreen(folder)) folder.name,
    ];
    // Not L1, which contains a semester. L2 contains a subject, L3 is empty.
    expect(withScreen, unorderedEquals(['Semestre 1', 'L2', 'L3', '2026']));

    expect(tree.closestWithScreen(4)?.id, 2);
    expect(tree.closestWithScreen(2)?.id, 2);
    expect(tree.closestWithScreen(5), isNull);
    expect(tree.closestWithScreen(1), isNull);
    expect(tree.closestWithScreen(99), isNull);
    expect(tree.closestWithScreen(null), isNull);
  });
}
