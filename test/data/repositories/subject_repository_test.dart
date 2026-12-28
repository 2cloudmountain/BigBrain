import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:big_brain/data/repositories/card_repository.dart';
import 'package:big_brain/data/repositories/course_repository.dart';
import 'package:big_brain/data/repositories/generation_repository.dart';
import 'package:big_brain/data/repositories/subject_repository.dart';
import 'package:big_brain/data/services/database/app_database.dart';
import 'package:big_brain/data/services/files/generation_files.dart';
import 'package:big_brain/domain/models/card_draft.dart';
import 'package:big_brain/domain/models/card_flag.dart';
import 'package:big_brain/domain/models/card_type.dart';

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

  test('watchSubjects returns Subject models sorted by name', () async {
    await repository.addSubject('Analyse');
    await repository.addSubject('Algèbre');

    final subjects = await repository.watchSubjects().first;

    expect(subjects.map((s) => s.name), ['Algèbre', 'Analyse']);
  });

  test('watchSubjects emits a new list when a subject is added', () async {
    final check = expectLater(
      repository.watchSubjects().map((list) => list.map((s) => s.name)),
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
    final renamed = await repository.watchSubjects().first;
    expect(renamed.map((s) => s.name), ['Analyse 1']);

    await repository.deleteSubject(id);
    expect(await repository.watchSubjects().first, isEmpty);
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
    final subjects = await repository.watchSubjects().first;
    expect(subjects.single.name, 'Analyse');
  });

  test('capitals are ignored when checking a name', () async {
    await repository.addSubject('Algèbre');
    await expectLater(
      repository.addSubject('ALGÈBRE'),
      throwsA(isA<SubjectNameTakenException>()),
    );
  });

  test('a subject can change only the capitals of its own name', () async {
    final id = await repository.addSubject('analyse');
    await repository.renameSubject(id, 'Analyse');
    final subjects = await repository.watchSubjects().first;
    expect(subjects.single.name, 'Analyse');
  });

  test('renaming changes only this subject', () async {
    final id = await repository.addSubject('Analyse');
    await repository.addSubject('Topologie');

    await repository.renameSubject(id, 'Algèbre');

    final subjects = await repository.watchSubjects().first;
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
      for (final s in await repository.watchChildren(id).first) s.name,
    ];
    Future<String> pathOf(int id) async =>
        [for (final s in await repository.watchPath(id).first) s.name]
            .join('/');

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
      expect(await pathOf(chapter), 'Semestre 1/Analyse/Chapitre 1');
      expect(await pathOf(year), 'Semestre 1');
      expect(await pathOf(999), isEmpty);
    });

    test('the path follows a renamed parent', () async {
      final check = expectLater(
        repository.watchPath(chapter).map((path) => path.first.name),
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
      expect(await pathOf(chapter), 'Semestre 1/Analyse/Chapitre 1');
    });

    test('moveSubject takes its content along, also to the root', () async {
      final other = await repository.addSubject('Semestre 2');
      await repository.moveSubject(analysis, parentId: other);
      expect(await pathOf(chapter), 'Semestre 2/Analyse/Chapitre 1');
      expect(await childrenOf(year), isEmpty);

      await repository.moveSubject(analysis, parentId: null);
      expect(await pathOf(chapter), 'Analyse/Chapitre 1');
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
      expect(await pathOf(chapter), 'Semestre 1/Analyse/Chapitre 1');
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

      expect(await repository.watchContents().first, {
        year: (subfolders: 2, courses: 3, cards: 5),
        analysis: (subfolders: 1, courses: 3, cards: 5),
        chapter: (subfolders: 0, courses: 2, cards: 3),
        kept: (subfolders: 0, courses: 0, cards: 0),
      });
      expect(await repository.getContents(analysis), (
        subfolders: 1,
        courses: 3,
        cards: 5,
      ));
      await expectLater(repository.getContents(999), throwsStateError);

      // Deleting the subject also updates the Streams of the other tables.
      final check = expectLater(
        courses.watchAllCourses().map((list) => list.length),
        emitsInOrder([3, 0]),
      );
      await pumpEventQueue();
      await repository.deleteSubject(year);
      await check;
      expect(await childrenOf(null), ['Vide']);
      expect(await db.select(db.subjects).get(), hasLength(1));
      expect(await db.select(db.cards).get(), isEmpty);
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
