import '../text/french_order.dart';
import 'subject.dart';

/// All the folders, arranged as a tree. Immutable.
///
/// The database only knows the parent of each folder. There are a few dozen of
/// them at most, so they are all read at once and arranged here.
class SubjectTree {
  SubjectTree(Iterable<Subject> subjects)
    : _byId = {for (final subject in subjects) subject.id: subject} {
    for (final subject in _byId.values) {
      _children.putIfAbsent(subject.parentId, () => []).add(subject);
    }
    for (final siblings in _children.values) {
      siblings.sort((a, b) => compareFrench(a.name, b.name));
    }
  }

  final Map<int, Subject> _byId;

  /// Children by id of the parent; the key null gives the roots.
  final Map<int?, List<Subject>> _children = {};

  /// The folders directly inside [parentId] (null: the roots), in the French
  /// order.
  List<Subject> childrenOf(int? parentId) =>
      List.unmodifiable(_children[parentId] ?? const []);

  /// From the root to the folder [id], both included. Empty if this folder
  /// does not exist.
  List<Subject> pathTo(int id) {
    final path = <Subject>[];
    for (
      var subject = _byId[id];
      subject != null;
      subject = _byId[subject.parentId]
    ) {
      path.add(subject);
    }
    return path.reversed.toList();
  }

  /// The path as text, e.g. "Semestre 1 / Analyse".
  String pathLabel(int id) =>
      pathTo(id).map((subject) => subject.name).join(' / ');

  /// True if [id] is the folder [ancestorId] or is inside it, at any depth.
  bool isInside(int id, int ancestorId) =>
      pathTo(id).any((subject) => subject.id == ancestorId);

  /// Every folder in reading order: each one is followed by everything it
  /// contains, then comes its next sibling.
  late final List<Subject> inOrder = List.unmodifiable(_withContents(null));

  /// Every folder in the order of their courses: the folders inside come first,
  /// then the folder itself, as on the screen of a folder (subfolders, then
  /// courses).
  late final List<Subject> inCourseOrder = List.unmodifiable(
    _contentsFirst(null),
  );

  Iterable<Subject> _contentsFirst(int? parentId) sync* {
    for (final child in childrenOf(parentId)) {
      yield* _contentsFirst(child.id);
      yield child;
    }
  }

  Iterable<Subject> _withContents(int? parentId) sync* {
    for (final child in childrenOf(parentId)) {
      yield child;
      yield* _withContents(child.id);
    }
  }
}
