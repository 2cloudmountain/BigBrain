import 'package:big_brain/domain/models/subject.dart';
import 'package:big_brain/domain/models/subject_tree.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // A child can have a smaller id than its parent, once moved.
  final tree = SubjectTree(const [
    Subject(id: 1, name: 'Chapitre 10', parentId: 5),
    Subject(id: 2, name: 'Semestre 1'),
    Subject(id: 3, name: 'Chapitre 2', parentId: 5),
    Subject(id: 4, name: 'Été'),
    Subject(id: 5, name: 'Analyse', parentId: 2),
    Subject(id: 6, name: 'Algèbre', parentId: 2),
  ]);

  test('inOrder: each folder is followed by its content', () {
    expect(tree.inOrder.map((s) => s.name), [
      'Été',
      'Semestre 1',
      'Algèbre',
      'Analyse',
      'Chapitre 2',
      'Chapitre 10',
    ]);
  });

  test('inCourseOrder: the folders inside come first', () {
    expect(tree.inCourseOrder.map((s) => s.name), [
      'Été',
      'Algèbre',
      'Chapitre 2',
      'Chapitre 10',
      'Analyse',
      'Semestre 1',
    ]);
  });

  test('isInside', () {
    expect(tree.isInside(1, 2), isTrue);
    expect(tree.isInside(2, 2), isTrue);
    expect(tree.isInside(2, 1), isFalse);
    expect(tree.isInside(6, 5), isFalse);
  });

  test('empty', () {
    final empty = SubjectTree(const []);
    expect(empty.childrenOf(null), isEmpty);
    expect(empty.inOrder, isEmpty);
    expect(empty.inCourseOrder, isEmpty);
    expect(empty.pathTo(1), isEmpty);
  });
}
