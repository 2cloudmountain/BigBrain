import 'dart:math';

import 'package:big_brain/data/repositories/card_repository.dart';
import 'package:big_brain/data/repositories/course_repository.dart';
import 'package:big_brain/data/repositories/subject_repository.dart';
import 'package:big_brain/data/services/database/app_database.dart';
import 'package:big_brain/domain/models/card_draft.dart';
import 'package:big_brain/domain/models/card_type.dart';
import 'package:big_brain/domain/models/subject.dart';
import 'package:big_brain/domain/models/subject_tree.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

const _oneByOneSeed = 20261228;
const _togetherSeed = 20261229;

/// The names given to the folders, in the French order. Those of one group are
/// the same name for the user. Written by hand: nothing here comes from the
/// code tested.
const _nameGroups = [
  ['Algebre', 'algebre'],
  ['Algèbre', 'ALGÈBRE', 'Alge\u0300bre', 'alge\u0300bre'],
  ['Analyse', 'analyse', 'ANALYSE'],
  ['Chapitre 2', 'chapitre 2'],
  ['Chapitre 10', 'CHAPITRE 10'],
  ['Ête', 'E\u0302te'],
  ['Été', 'E\u0301te\u0301', 'ÉTÉ', 'E\u0301té'],
  ['Français', 'Franc\u0327ais'],
  ['Zoé 🔥', 'ZOE\u0301 🔥'],
];

/// The groups that only differ by their accents: compared letter by letter.
const _sameLetters = {1: 0, 6: 5};

int _groupOf(String name) =>
    _nameGroups.indexWhere((group) => group.contains(name));

int _rankOf(String name) {
  final group = _groupOf(name);
  return _sameLetters[group] ?? group;
}

int _compareNames(String a, String b) {
  final byRank = _rankOf(a).compareTo(_rankOf(b));
  return byRank != 0 ? byRank : a.compareTo(b);
}

enum _Refusal { nameTaken, intoItself, other }

/// What an operation gives: its refusal, or the id that it returned.
typedef _Outcome = ({_Refusal? refusal, int? id});

const _Outcome _done = (refusal: null, id: null);
_Outcome _refused(_Refusal refusal) => (refusal: refusal, id: null);

/// One operation: on the real repositories, then on the model, which receives
/// the real outcome only to learn the id of what was created.
typedef _Operation = ({
  String label,
  Future<_Outcome> Function() run,
  _Outcome Function(_Outcome actual) expect,
});

class _Folder {
  _Folder(this.name, this.parentId);
  String name;
  int? parentId;
}

class _Course {
  _Course(this.folderId, this.cards);
  int folderId;
  final int cards;
}

class _Generation {
  _Generation(this.folderId, {this.courseId, this.cardsForId});
  int folderId;
  final int? courseId;
  final int? cardsForId;
}

/// The same tree, written as simply as possible, without the code tested.
class _Model {
  final folders = <int, _Folder>{};
  final courses = <int, _Course>{};
  final generations = <int, _Generation>{};

  /// Two folders called the same, made by an older version of the app.
  final twins = <int>{};
  int lastFolderId = 0;

  Iterable<int> childrenOf(int? id) =>
      folders.keys.where((other) => folders[other]!.parentId == id);

  bool isInside(int? id, int ancestorId) {
    for (var steps = 0; id != null; id = folders[id]!.parentId) {
      if (id == ancestorId) return true;
      if (steps++ > folders.length) fail('cycle in the model');
    }
    return false;
  }

  Set<int> inside(int id) => {
    for (final other in folders.keys)
      if (isInside(other, id)) other,
  };

  bool isTaken(String name, int? parentId, {int? exceptId}) =>
      childrenOf(parentId).any(
        (id) => id != exceptId && _groupOf(folders[id]!.name) == _groupOf(name),
      );

  List<int> sortedChildrenOf(int? id) =>
      childrenOf(id).toList()
        ..sort((a, b) => _compareNames(folders[a]!.name, folders[b]!.name));

  void insert(int id, String name, int? parentId) {
    expect(id, greaterThan(lastFolderId), reason: 'an id is never used again');
    lastFolderId = id;
    folders[id] = _Folder(name, parentId);
  }

  _Outcome add(String name, int? parentId, _Outcome actual) {
    if (isTaken(name, parentId)) return _refused(_Refusal.nameTaken);
    if (parentId != null && !folders.containsKey(parentId)) {
      return _refused(_Refusal.other);
    }
    insert(actual.id!, name, parentId);
    return actual;
  }

  _Outcome findOrAdd(String name, int? parentId, _Outcome actual) {
    final same = sortedChildrenOf(parentId)
        .where((id) => _groupOf(folders[id]!.name) == _groupOf(name));
    if (same.isEmpty) return add(name, parentId, actual);
    final exact = same.where((id) => folders[id]!.name == name);
    return (refusal: null, id: exact.firstOrNull ?? same.first);
  }

  _Outcome rename(int id, String name) {
    final folder = folders[id];
    if (folder == null) return _refused(_Refusal.other);
    if (folder.name == name) return _done;
    if (isTaken(name, folder.parentId, exceptId: id)) {
      return _refused(_Refusal.nameTaken);
    }
    folder.name = name;
    return _done;
  }

  _Outcome move(int id, int? parentId) {
    final folder = folders[id];
    if (folder == null) return _refused(_Refusal.other);
    if (folder.parentId == parentId) return _done;
    if (parentId != null) {
      if (!folders.containsKey(parentId)) return _refused(_Refusal.other);
      if (isInside(parentId, id)) return _refused(_Refusal.intoItself);
    }
    if (isTaken(folder.name, parentId, exceptId: id)) {
      return _refused(_Refusal.nameTaken);
    }
    folder.parentId = parentId;
    return _done;
  }

  _Outcome delete(int id) {
    if (!folders.containsKey(id)) return _done;
    final deleted = inside(id);
    folders.removeWhere((id, _) => deleted.contains(id));
    courses.removeWhere((_, course) => deleted.contains(course.folderId));
    generations.removeWhere(
      (_, generation) => deleted.contains(generation.folderId),
    );
    _dropGenerationsWithoutCourse();
    return _done;
  }

  _Outcome moveCourse(int id, int folderId) {
    if (!folders.containsKey(folderId)) return _refused(_Refusal.other);
    courses[id]?.folderId = folderId;
    for (final generation in generations.values) {
      if (generation.courseId == id || generation.cardsForId == id) {
        generation.folderId = folderId;
      }
    }
    return _done;
  }

  _Outcome deleteCourse(int id) {
    courses.remove(id);
    _dropGenerationsWithoutCourse();
    return _done;
  }

  void _dropGenerationsWithoutCourse() => generations.removeWhere(
    (_, g) => [
      g.courseId,
      g.cardsForId,
    ].nonNulls.any((id) => !courses.containsKey(id)),
  );
}

/// The real database, next to its model.
class _Fuzz {
  _Fuzz(this.rng);

  final Random rng;
  final db = AppDatabase(NativeDatabase.memory());
  late final subjects = SubjectRepository(db);
  late final courses = CourseRepository(db);
  late final cards = CardRepository(db);
  final model = _Model();

  T _oneOf<T>(Iterable<T> values) =>
      values.elementAt(rng.nextInt(values.length));

  String _name() => _oneOf(_oneOf(_nameGroups));

  /// Sometimes a folder that was deleted, as on a screen that is late, or that
  /// never existed.
  int _folder() {
    if (model.folders.isNotEmpty && rng.nextInt(25) > 0) {
      return _oneOf(model.folders.keys);
    }
    final id = rng.nextInt(model.lastFolderId + 1);
    return id == 0 ? 999999 : id;
  }

  int? _parent() => rng.nextInt(4) == 0 ? null : _folder();

  /// Two folders that look the same, as an old import could leave them.
  Future<void> insertTwins() async {
    final parentId = _parent();
    if (parentId != null && !model.folders.containsKey(parentId)) return;
    if (model.isTaken('Algèbre', parentId)) return;
    for (final name in ['Algèbre', 'Alge\u0300bre']) {
      final id = await db
          .into(db.subjects)
          .insert(
            SubjectsCompanion.insert(name: name, parentId: Value(parentId)),
          );
      model.insert(id, name, parentId);
      model.twins.add(id);
    }
  }

  static Future<_Outcome> _try(Future<int?> Function() action) async {
    try {
      return (refusal: null, id: await action());
    } on SubjectNameTakenException {
      return _refused(_Refusal.nameTaken);
    } on SubjectMovedIntoItselfException {
      return _refused(_Refusal.intoItself);
    } catch (_) {
      return _refused(_Refusal.other);
    }
  }

  static Future<_Outcome> _tryVoid(Future<void> Function() action) =>
      _try(() async {
        await action();
        return null;
      });

  _Operation folderOperation() {
    final id = _folder();
    final parentId = _parent();
    final name = _name();
    switch (rng.nextInt(12)) {
      case < 3:
        return (
          label: 'add "$name" in $parentId',
          run: () => _try(() => subjects.addSubject(name, parentId: parentId)),
          expect: (actual) => model.add(name, parentId, actual),
        );
      case 3:
        return (
          label: 'findOrAdd "$name" in $parentId',
          run: () =>
              _try(() => subjects.findOrAddSubject(name, parentId: parentId)),
          expect: (actual) => model.findOrAdd(name, parentId, actual),
        );
      case < 6:
        return (
          label: 'rename $id to "$name"',
          run: () => _tryVoid(() => subjects.renameSubject(id, name)),
          expect: (_) => model.rename(id, name),
        );
      case < 11:
        return (
          label: 'move $id into $parentId',
          run: () =>
              _tryVoid(() => subjects.moveSubject(id, parentId: parentId)),
          expect: (_) => model.move(id, parentId),
        );
      default:
        return (
          label: 'delete $id',
          run: () => _tryVoid(() => subjects.deleteSubject(id)),
          expect: (_) => model.delete(id),
        );
    }
  }

  _Operation courseOperation() {
    final folderId = _folder();
    final courseId = model.courses.isEmpty ? null : _oneOf(model.courses.keys);
    switch (courseId == null ? 0 : rng.nextInt(6)) {
      case < 3:
        final count = rng.nextInt(4);
        return (
          label: 'add a course with $count cards in $folderId',
          run: () => _try(() async {
            final id = await courses.addCourse(
              subjectId: folderId,
              title: 'T',
              content: '',
            );
            await cards.addCards(id, [
              for (var i = 0; i < count; i++)
                const CardDraft(
                  type: CardType.memorize,
                  context: 'c',
                  front: 'f',
                  back: 'b',
                ),
            ]);
            return id;
          }),
          expect: (actual) {
            if (!model.folders.containsKey(folderId)) {
              return _refused(_Refusal.other);
            }
            model.courses[actual.id!] = _Course(folderId, count);
            return actual;
          },
        );
      case 3:
        return (
          label: 'move the course $courseId into $folderId',
          run: () => _tryVoid(() => courses.moveCourse(courseId!, folderId)),
          expect: (_) => model.moveCourse(courseId!, folderId),
        );
      case 4:
        return (
          label: 'delete the course $courseId',
          run: () => _tryVoid(() => courses.deleteCourse(courseId!)),
          expect: (_) => model.deleteCourse(courseId!),
        );
      default:
        // Not finished, finished, or only making cards.
        final kind = rng.nextInt(3);
        final inFolder = kind == 0
            ? folderId
            : model.courses[courseId]!.folderId;
        final done = kind == 1 ? courseId : null;
        final cardsFor = kind == 2 ? courseId : null;
        return (
          label: 'add a generation of kind $kind in $inFolder',
          run: () => _try(
            () => db
                .into(db.generations)
                .insert(
                  GenerationsCompanion.insert(
                    subjectId: inFolder,
                    files: const [],
                    createdAt: DateTime.utc(2026, 12, 28),
                    courseId: Value(done),
                    cardsForCourseId: Value(cardsFor),
                  ),
                ),
          ),
          expect: (actual) {
            if (!model.folders.containsKey(inFolder)) {
              return _refused(_Refusal.other);
            }
            model.generations[actual.id!] = _Generation(
              inFolder,
              courseId: done,
              cardsForId: cardsFor,
            );
            return actual;
          },
        );
    }
  }

  /// Everything in the database is in the model, and the other way round. After
  /// a refusal, this proves that nothing was changed.
  Future<void> checkDatabase() async {
    final rows = await db.select(db.subjects).get();
    expect(
      {for (final row in rows) row.id: (row.name, row.parentId)},
      {
        for (final MapEntry(key: id, value: folder) in model.folders.entries)
          id: (folder.name, folder.parentId),
      },
    );
    expect(
      {
        for (final row in await db.select(db.courses).get())
          row.id: row.subjectId,
      },
      {
        for (final MapEntry(key: id, value: course) in model.courses.entries)
          id: course.folderId,
      },
    );
    final cardRows = await db.select(db.cards).get();
    expect(
      cardRows,
      hasLength(model.courses.values.fold<int>(0, (sum, c) => sum + c.cards)),
    );
    expect(
      cardRows.every((c) => model.courses.containsKey(c.courseId)),
      isTrue,
    );
    expect(
      {
        for (final row in await db.select(db.generations).get())
          row.id: row.subjectId,
      },
      {
        for (final MapEntry(key: id, value: generation)
            in model.generations.entries)
          id: generation.folderId,
      },
    );
  }

  void checkTree(SubjectTree tree) {
    List<int> ids(Iterable<Subject> subjects) => [
      for (final subject in subjects) subject.id,
    ];
    for (final parentId in [null, ...model.folders.keys]) {
      final children = model.sortedChildrenOf(parentId);
      expect(ids(tree.childrenOf(parentId)), children);
      // Never two of the same name, except those of the start.
      for (final id in children) {
        if (model.isTaken(model.folders[id]!.name, parentId, exceptId: id)) {
          expect(model.twins, contains(id));
        }
      }
    }
    for (final id in model.folders.keys) {
      final path = ids(tree.pathTo(id));
      expect(path.last, id);
      expect(model.folders[path.first]!.parentId, isNull);
      expect(path.toSet(), {
        for (final other in model.folders.keys)
          if (model.isInside(id, other)) other,
      });
      for (final other in model.folders.keys) {
        expect(tree.isInside(id, other), model.isInside(id, other));
      }
    }

    // All of them, once: no cycle, no orphan.
    List<int> walk(int? id, {required bool folderFirst}) => [
      for (final child in model.sortedChildrenOf(id)) ...[
        if (folderFirst) child,
        ...walk(child, folderFirst: folderFirst),
        if (!folderFirst) child,
      ],
    ];
    expect(ids(tree.inOrder), walk(null, folderFirst: true));
    expect(ids(tree.inCourseOrder), walk(null, folderFirst: false));
    expect(tree.inOrder, hasLength(model.folders.length));
  }

  Future<void> checkContents() async {
    for (final id in model.folders.keys) {
      final inside = model.inside(id);
      final inFolder = model.courses.entries.where(
        (entry) => inside.contains(entry.value.folderId),
      );
      expect(await subjects.getContents(id), (
        subfolders: inside.length - 1,
        courses: inFolder.length,
        cards: inFolder.fold<int>(0, (sum, entry) => sum + entry.value.cards),
        unfinishedCourses: model.generations.values
            .where(
              (g) =>
                  inside.contains(g.folderId) &&
                  g.courseId == null &&
                  g.cardsForId == null,
            )
            .length,
      ));
      final list = await courses.watchCoursesInSubtree(id).first;
      expect(
        {for (final course in list) course.id},
        {for (final entry in inFolder) entry.key},
      );
    }
  }
}

void main() {
  /// Random operations, [atOnce] by [atOnce]: with more than one, each starts
  /// before the end of the others, as a double tap would do.
  Future<void> fuzz({
    required int seed,
    required int rounds,
    required int atOnce,
  }) async {
    final outcomes = <_Refusal?, int>{};
    for (var round = 0; round < rounds; round++) {
      final fuzz = _Fuzz(Random(seed + round));
      final labels = <String>[];
      SubjectTree? shown;
      final subscription = fuzz.subjects.watchTree().listen(
        (tree) => shown = tree,
      );
      try {
        for (var step = 0; step < 50; step++) {
          if (step == 10 && round.isEven) {
            await fuzz.insertTwins();
            labels.add('twins');
          }
          final operations = [
            for (var i = 0; i < atOnce; i++)
              fuzz.rng.nextInt(4) == 0 && atOnce == 1
                  ? fuzz.courseOperation()
                  : fuzz.folderOperation(),
          ];
          labels.add(operations.map((o) => o.label).join(' & '));
          final actual = await Future.wait([
            for (final operation in operations) operation.run(),
          ]);
          for (final (index, operation) in operations.indexed) {
            expect(actual[index], operation.expect(actual[index]));
            outcomes.update(
              actual[index].refusal,
              (count) => count + 1,
              ifAbsent: () => 1,
            );
          }
          await fuzz.checkDatabase();
          fuzz.checkTree(await fuzz.subjects.watchTree().first);
          if (step % 10 == 9) await fuzz.checkContents();
        }
        // The Stream of the screens ends with the last state.
        await pumpEventQueue();
        fuzz.checkTree(shown!);
      } catch (error) {
        fail(
          'seed=$seed, round=$round\n  ${labels.join('\n  ')}\n'
          '  problem at the last one: $error',
        );
      } finally {
        await subscription.cancel();
        await fuzz.db.close();
      }
    }
    // The operations were neither all accepted nor all refused.
    for (final refusal in [null, ..._Refusal.values]) {
      expect(outcomes[refusal] ?? 0, greaterThan(rounds ~/ 2));
    }
  }

  test(
    'random operations, one by one: the database follows the model',
    () => fuzz(seed: _oneByOneSeed, rounds: 40, atOnce: 1),
  );

  test(
    'random operations started together: as if one after the other',
    () => fuzz(seed: _togetherSeed, rounds: 30, atOnce: 3),
  );
}
