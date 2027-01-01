import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:big_brain/data/repositories/card_repository.dart';
import 'package:big_brain/data/repositories/course_repository.dart';
import 'package:big_brain/data/repositories/generation_repository.dart';
import 'package:big_brain/data/repositories/subject_repository.dart';
import 'package:big_brain/data/services/database/app_database.dart';
import 'package:big_brain/data/services/files/generation_files.dart';
import 'package:big_brain/domain/models/ai_exception.dart';
import 'package:big_brain/domain/models/card_draft.dart';
import 'package:big_brain/domain/models/card_flag.dart';
import 'package:big_brain/domain/models/card_type.dart';
import 'package:big_brain/domain/models/subject.dart';

void main() {
  late AppDatabase db;
  late SubjectRepository repository;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repository = SubjectRepository(db);
  });

  tearDown(() async {
    await db.close();
  });

  /// Every folder, in the order of the tree.
  Future<List<Subject>> allSubjects() async =>
      (await repository.watchTree().first).inOrder;

  test('watchTree gives Subject models sorted by name', () async {
    await repository.addSubject('Analyse');
    await repository.addSubject('Algèbre');

    expect((await allSubjects()).map((s) => s.name), ['Algèbre', 'Analyse']);
  });

  test('only a folder at the root has a color, chosen again there', () async {
    final a = await repository.addSubject('A');
    final c = await repository.addSubject('C');
    final inside = await repository.addSubject('B', parentId: a);
    expect((await repository.getSubject(inside)).bandColor, isNull);
    final before = [
      (await repository.getSubject(a)).bandColor,
      (await repository.getSubject(c)).bandColor,
    ];
    expect(before, everyElement(isNotNull));

    await repository.moveSubject(inside, parentId: null);
    final moved = (await repository.getSubject(inside)).bandColor;
    expect(moved, isNotNull);
    expect(before, isNot(contains(moved)));
    await repository.renameSubject(a, 'D');
    expect([
      (await repository.getSubject(a)).bandColor,
      (await repository.getSubject(c)).bandColor,
    ], before);

    await repository.moveSubject(inside, parentId: c);
    expect((await repository.getSubject(inside)).bandColor, isNull);
  });

  test('watchTree emits a new tree when a subject is added', () async {
    final check = expectLater(
      repository.watchTree().map((tree) => tree.inOrder.map((s) => s.name)),
      emitsInOrder([
        isEmpty,
        ['Analyse'],
      ]),
    );
    // Lets the first list arrive before the change (see below).
    await pumpEventQueue();
    await repository.addSubject('Analyse');
    await check;
  });

  // Not checked with emitsInOrder: when two changes follow each other very
  // quickly, Drift may read the table only once, after both, and skip the
  // list in between. So we read the current list after each change.
  test('renameSubject then deleteSubject', () async {
    final id = await repository.addSubject('Analyse');

    await repository.renameSubject(id, 'Analyse 1');
    final renamed = await allSubjects();
    expect(renamed.map((s) => s.name), ['Analyse 1']);

    await repository.deleteSubject(id);
    expect(await allSubjects(), isEmpty);
  });

  test('getSubject returns the subject with this id', () async {
    await repository.addSubject('Analyse');
    final id = await repository.addSubject('Algèbre');

    final subject = await repository.getSubject(id);

    expect(subject.id, id);
    expect(subject.name, 'Algèbre');
  });

  test('hasSubjects is false then true', () async {
    expect(await repository.hasSubjects(), isFalse);
    await repository.addSubject('Analyse');
    expect(await repository.hasSubjects(), isTrue);
  });

  test('adding a name that exists throws SubjectNameTakenException', () async {
    await repository.addSubject('Analyse');
    expect(
      repository.addSubject('Analyse'),
      throwsA(isA<SubjectNameTakenException>()),
    );
  });

  test('renaming to the name of another subject throws', () async {
    await repository.addSubject('Analyse');
    final id = await repository.addSubject('Algèbre');
    expect(
      repository.renameSubject(id, 'Analyse'),
      throwsA(isA<SubjectNameTakenException>()),
    );
  });

  test('renaming a subject to its own name is allowed', () async {
    final id = await repository.addSubject('Analyse');
    await repository.renameSubject(id, 'Analyse');
    final subjects = await allSubjects();
    expect(subjects.single.name, 'Analyse');
  });

  test('capitals are ignored when checking a name', () async {
    await repository.addSubject('Algèbre');
    await expectLater(
      repository.addSubject('ALGÈBRE'),
      throwsA(isA<SubjectNameTakenException>()),
    );
  });

  test('an accent stored apart from its letter is the same accent', () async {
    // "è" in two characters, as in a text copied from a PDF.
    const pasted = 'alge\u0300bre';
    final taken = throwsA(isA<SubjectNameTakenException>());
    final id = await repository.addSubject('Algèbre');
    await expectLater(repository.addSubject(pasted), taken);
    expect(await repository.findOrAddSubject(pasted), id);

    final folder = await repository.addSubject('Semestre 1');
    final inside = await repository.addSubject(pasted, parentId: folder);
    await expectLater(repository.moveSubject(inside, parentId: null), taken);
    // Without the accent, it is another name.
    await repository.renameSubject(inside, 'Algebre');
    await repository.moveSubject(inside, parentId: null);
  });

  test('two folders already called the same still work', () async {
    // Made by an older version, which did not see that they look the same.
    const apart = 'Alge\u0300bre';
    const together = 'Algèbre';
    Future<int> insert(String name, int? parentId) => db
        .into(db.subjects)
        .insert(
          SubjectsCompanion.insert(name: name, parentId: Value(parentId)),
        );
    final typed = await insert(together, null);
    final imported = await insert(apart, null);
    final other = await insert('Semestre 1', null);

    expect(await allSubjects(), hasLength(3));
    expect(await repository.findOrAddSubject(together), typed);
    expect(await repository.findOrAddSubject(apart), imported);
    final first = await repository.findOrAddSubject('ALGÈBRE');
    expect(await repository.findOrAddSubject('ALGÈBRE'), first);

    // Keeping its name or its place is not refused.
    for (final id in [typed, imported]) {
      await repository.renameSubject(id, id == typed ? together : apart);
      await repository.moveSubject(id, parentId: null);
    }
    // The way out: move one of them, rename it, or delete it.
    await repository.moveSubject(imported, parentId: other);
    await repository.renameSubject(imported, 'Algèbre 2');
    await repository.moveSubject(imported, parentId: null);
    await repository.deleteSubject(typed);
    expect((await allSubjects()).map((s) => s.id), [imported, other]);
  });

  test('a subject can change only the capitals of its own name', () async {
    final id = await repository.addSubject('analyse');
    await repository.renameSubject(id, 'Analyse');
    final subjects = await allSubjects();
    expect(subjects.single.name, 'Analyse');
  });

  test('renaming changes only this subject', () async {
    final id = await repository.addSubject('Analyse');
    await repository.addSubject('Topologie');

    await repository.renameSubject(id, 'Algèbre');

    final subjects = await allSubjects();
    expect(subjects.map((s) => s.name), ['Algèbre', 'Topologie']);
  });

  group('folders:', () {
    late int year;
    late int analysis;
    late int chapter;

    /// Semestre 1 / Analyse / Chapitre 1
    setUp(() async {
      year = await repository.addSubject('Semestre 1');
      analysis = await repository.addSubject('Analyse', parentId: year);
      chapter = await repository.addSubject('Chapitre 1', parentId: analysis);
    });

    Future<List<String>> childrenOf(int? id) async => [
      for (final s in (await repository.watchTree().first).childrenOf(id))
        s.name,
    ];
    Future<String> pathOf(int id) async =>
        (await repository.watchTree().first).pathLabel(id);

    test('children in the French order, and path', () async {
      await repository.addSubject('Chapitre 10', parentId: analysis);
      await repository.addSubject('Chapitre 2', parentId: analysis);
      await repository.addSubject('Été');
      await repository.addSubject('Zéro');

      expect(await childrenOf(null), ['Été', 'Semestre 1', 'Zéro']);
      expect(await childrenOf(year), ['Analyse']);
      expect(await childrenOf(analysis), [
        'Chapitre 1',
        'Chapitre 2',
        'Chapitre 10',
      ]);
      expect(await childrenOf(chapter), isEmpty);
      expect(await pathOf(chapter), 'Semestre 1 / Analyse / Chapitre 1');
      expect(await pathOf(year), 'Semestre 1');
      expect(await pathOf(999), isEmpty);
    });

    test('the path follows a renamed parent', () async {
      final check = expectLater(
        repository.watchTree().map((tree) => tree.pathTo(chapter).first.name),
        emitsInOrder(['Semestre 1', 'S1']),
      );
      await pumpEventQueue();
      await repository.renameSubject(year, 'S1');
      await check;
    });

    test('a name is only taken inside the same folder', () async {
      await repository.addSubject('Analyse');
      final other = await repository.addSubject('Semestre 2');
      await repository.addSubject('Analyse', parentId: other);

      final taken = throwsA(isA<SubjectNameTakenException>());
      await expectLater(
        repository.addSubject('ANALYSE', parentId: year),
        taken,
      );
      final algebra = await repository.addSubject('Algèbre', parentId: year);
      await expectLater(repository.renameSubject(algebra, 'analyse'), taken);
      // Used in another folder, but free here.
      await repository.renameSubject(algebra, 'Semestre 2');
    });

    test('a folder that does not exist cannot receive a folder', () async {
      await expectLater(
        repository.addSubject('A', parentId: 999),
        throwsA(anything),
      );
      await expectLater(
        repository.moveSubject(chapter, parentId: 999),
        throwsA(anything),
      );
      expect(await pathOf(chapter), 'Semestre 1 / Analyse / Chapitre 1');
    });

    test('moveSubject takes its content along, also to the root', () async {
      final other = await repository.addSubject('Semestre 2');
      await repository.moveSubject(analysis, parentId: other);
      expect(await pathOf(chapter), 'Semestre 2 / Analyse / Chapitre 1');
      expect(await childrenOf(year), isEmpty);

      await repository.moveSubject(analysis, parentId: null);
      expect(await pathOf(chapter), 'Analyse / Chapitre 1');
      // Already there: nothing changes.
      await repository.moveSubject(analysis, parentId: null);
      expect(await childrenOf(null), ['Analyse', 'Semestre 1', 'Semestre 2']);
    });

    test('moveSubject refuses itself, its content and a taken name', () async {
      for (final target in [year, analysis, chapter]) {
        await expectLater(
          repository.moveSubject(year, parentId: target),
          throwsA(isA<SubjectMovedIntoItselfException>()),
        );
      }
      await repository.addSubject('analyse');
      await expectLater(
        repository.moveSubject(analysis, parentId: null),
        throwsA(isA<SubjectNameTakenException>()),
      );
      expect(await pathOf(chapter), 'Semestre 1 / Analyse / Chapitre 1');
    });

    test('findOrAddSubject', () async {
      expect(
        await repository.findOrAddSubject('ANALYSE', parentId: year),
        analysis,
      );
      final created = await repository.findOrAddSubject('Analyse');
      expect(created, isNot(analysis));
      expect(await childrenOf(null), ['Analyse', 'Semestre 1']);
    });

    test('contents, then deletion of everything inside', () async {
      final courses = CourseRepository(db);
      final cards = CardRepository(db);
      final kept = await repository.addSubject('Vide');
      Future<int> addCourse(int subjectId, int cardCount) async {
        final id = await courses.addCourse(
          subjectId: subjectId,
          title: 'T',
          content: '',
        );
        await cards.addCards(id, [
          for (var i = 0; i < cardCount; i++)
            const CardDraft(
              type: CardType.memorize,
              context: '',
              front: 'f',
              back: 'b',
              flag: CardFlag.none,
            ),
        ]);
        return id;
      }

      await addCourse(analysis, 2);
      await addCourse(chapter, 3);
      await addCourse(chapter, 0);

      final finished = await addCourse(chapter, 0);
      // The cards of an existing course: this one is already counted.
      await db
          .into(db.generations)
          .insert(
            GenerationsCompanion.insert(
              subjectId: chapter,
              files: const [],
              createdAt: DateTime.utc(2026, 12, 28),
              cardsForCourseId: Value(finished),
            ),
          );

      // Two courses not finished, one of them stopped by an error, and one
      // finished: it already counts as a course.
      for (final (courseId, error) in [
        (null, null),
        (null, AiErrorKind.network),
        (finished, null),
      ]) {
        await db
            .into(db.generations)
            .insert(
              GenerationsCompanion.insert(
                subjectId: chapter,
                files: const [],
                createdAt: DateTime.utc(2026, 12, 28),
                courseId: Value(courseId),
                errorKind: Value(error),
              ),
            );
      }

      for (final (id, contents) in [
        (year, (subfolders: 2, courses: 4, cards: 5, unfinishedCourses: 2)),
        (analysis, (subfolders: 1, courses: 4, cards: 5, unfinishedCourses: 2)),
        (chapter, (subfolders: 0, courses: 3, cards: 3, unfinishedCourses: 2)),
        (kept, (subfolders: 0, courses: 0, cards: 0, unfinishedCourses: 0)),
      ]) {
        expect(await repository.getContents(id), contents);
      }
      await expectLater(repository.getContents(999), throwsStateError);

      // Deleting the subject also updates the Streams of the other tables.
      final check = expectLater(
        courses.watchAllCourses().map((list) => list.length),
        emitsInOrder([4, 0]),
      );
      await pumpEventQueue();
      await repository.deleteSubject(year);
      await check;
      expect(await childrenOf(null), ['Vide']);
      expect(await db.select(db.subjects).get(), hasLength(1));
      expect(await db.select(db.cards).get(), isEmpty);
      expect(await db.select(db.generations).get(), isEmpty);
    });

    test(
      'the photos of a deleted folder are deleted at the next launch',
      () async {
        final files = _RecordedFiles();
        final generations = GenerationRepository(
          db: db,
          files: files,
          courses: CourseRepository(db),
          cards: CardRepository(db),
        );
        final other = await repository.addSubject('Semestre 2');
        for (final (subjectId, file) in [
          (chapter, 'a.jpg'),
          (other, 'b.jpg'),
        ]) {
          await db
              .into(db.generations)
              .insert(
                GenerationsCompanion.insert(
                  subjectId: subjectId,
                  files: [file],
                  createdAt: DateTime.utc(2026, 12, 28),
                ),
              );
        }

        await repository.deleteSubject(year);
        await generations.deleteUnusedFiles();

        expect(files.kept, ['b.jpg']);
      },
    );
  });
}

/// Only remembers which files must be kept.
class _RecordedFiles extends Fake implements GenerationFiles {
  List<String>? kept;

  @override
  Future<void> deleteAllExcept(Iterable<String> paths) async =>
      kept = paths.toList();
}
