import 'dart:convert';
import 'dart:typed_data';

import 'package:big_brain/data/repositories/backup_repository.dart';
import 'package:big_brain/data/repositories/import_lock.dart';
import 'package:big_brain/data/repositories/note_import_repository.dart';
import 'package:big_brain/data/services/database/app_database.dart';
import 'package:big_brain/data/services/notes/note_picker.dart';
import 'package:big_brain/domain/notes/note_import.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:big_brain/domain/models/document_kind.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/test_files.dart';

void main() {
  late AppDatabase db;
  late ImportLock lock;
  late NoteImportRepository repository;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    lock = ImportLock();
    repository = NoteImportRepository(db, FakeNotePicker(), lock);
  });
  tearDown(() => db.close());

  /// The whole database: "Analyse/Suites: # Suites\n\ntexte".
  Future<List<String>> content() async {
    final subjects = {
      for (final s in await db.select(db.subjects).get()) s.id: s,
    };
    String path(int? id) => id == null
        ? ''
        : '${path(subjects[id]!.parentId)}${subjects[id]!.name}/';
    return [
      for (final course in await db.select(db.courses).get())
        '${path(course.subjectId)}${course.title}: ${course.content}',
    ];
  }

  Future<ReadNotes> read(Map<String, String> notes) => repository.read([
    for (final MapEntry(key: path, value: text) in notes.entries)
      testNote(path, text),
  ], isCancelled: () => false);

  Future<ImportResult> import(
    Map<String, String> notes, {
    int? to,
    ConflictChoice? choice,
  }) async => repository.save(
    (await read(notes)).notes,
    destinationId: to,
    choice: choice,
  );

  /// The folder "Analyse" with the course "Suites", which has a card.
  Future<(int, int)> addExisting() async {
    final subject = await db
        .into(db.subjects)
        .insert(SubjectsCompanion.insert(name: 'Analyse'));
    final course = await db
        .into(db.courses)
        .insert(
          CoursesCompanion.insert(
            subjectId: subject,
            title: 'Suites',
            content: '# Suites\n\nancien',
            createdAt: DateTime.utc(2026),
          ),
        );
    await db.customStatement(
      'INSERT INTO cards (course_id, type, context, front, back, due_at) '
      "VALUES ($course, 'memorize', '', 'f', 'b', '2026-01-01T00:00:00.000Z')",
    );
    return (subject, course);
  }

  test('unusable files are listed and do not stop the others', () async {
    NoteFile file(String name, List<int> bytes, {int? size}) => NoteFile(
      name: name,
      size: size,
      read: () async => Uint8List.fromList(bytes),
    );
    final done = <int>[];
    final (:notes, :skipped) = await repository.read(
      [
        file('b.md', [0xE9]),
        file('c.md', utf8.encode('---\na: b\n---\n')),
        file('d.md', const [], size: NotePicker.maxBytes + 1),
        file('e.md', List.filled(NotePicker.maxBytes + 1, 65)),
        file('f.pdf', const [65]),
        NoteFile(
          name: 'g.md',
          size: null,
          read: () async => throw StateError('deleted'),
        ),
        file('a.MD', utf8.encode('Texte')),
      ],
      isCancelled: () => false,
      onProgress: done.add,
    );
    expect(notes.single.title, 'a');
    expect(
      {for (final file in skipped) file.path: file.problem},
      {
        'b.md': NoteProblem.notUtf8,
        'c.md': NoteProblem.empty,
        'd.md': NoteProblem.tooLarge,
        'e.md': NoteProblem.tooLarge,
        'f.pdf': NoteProblem.notMarkdown,
        'g.md': NoteProblem.unreadable,
      },
    );
    expect(done, [7]);
  });

  test('can be cancelled', () async {
    var reads = 0;
    await expectLater(
      repository.read([
        for (var i = 0; i < 100; i++)
          NoteFile(
            name: '$i.md',
            size: 1,
            read: () async => Uint8List.fromList([65 + reads++ % 2]),
          ),
      ], isCancelled: () => reads >= 3),
      throwsA(isA<NotesCancelledException>()),
    );
    expect(reads, 3);
  });

  test('recreates the folders', () async {
    final result = await import({
      'S1/Analyse/Suites.md': 'a',
      'S1/Algèbre.md': 'b',
      'S1/Analyse/Limites.md': '# Limites\nc',
    });
    expect(result, (added: 3, replaced: 0, skipped: 0, newFolders: 2));
    expect(
      await content(),
      unorderedEquals([
        'S1/Algèbre: # Algèbre\n\nb',
        'S1/Analyse/Limites: # Limites\nc',
        'S1/Analyse/Suites: # Suites\n\na',
      ]),
    );
  });

  test(
    'invisible characters around the name of a folder are removed',
    () async {
      // SQLite loses the first one: two folders would have the same name.
      await import({'\uFEFFS1/ \u0085/A.md': 'a', 'S1/B.md': 'b'});
      final folders = await db.select(db.subjects).get();
      expect(folders.map((folder) => folder.name), ['S1']);
      expect(await content(), hasLength(2));
    },
  );

  group('a course that already exists', () {
    const notes = {'suites.md': 'nouveau', 'Limites.md': 'b'};

    test('without an answer, nothing is saved', () async {
      final (subject, _) = await addExisting();
      await expectLater(
        import(notes, to: subject),
        throwsA(isA<UnansweredConflictsException>()),
      );
      expect(await content(), hasLength(1));
    });

    test('skipped', () async {
      final (subject, _) = await addExisting();
      expect(await import(notes, to: subject, choice: ConflictChoice.skip), (
        added: 1,
        replaced: 0,
        skipped: 1,
        newFolders: 0,
      ));
      expect(await content(), [
        'Analyse/Suites: # Suites\n\nancien',
        'Analyse/Limites: # Limites\n\nb',
      ]);
    });

    test('replaced: same course, same title, same cards', () async {
      final (subject, course) = await addExisting();
      expect(
        await import(notes, to: subject, choice: ConflictChoice.replaceText),
        (added: 1, replaced: 1, skipped: 0, newFolders: 0),
      );
      expect((await content()).first, 'Analyse/Suites: # Suites\n\nnouveau');
      expect((await db.select(db.cards).getSingle()).courseId, course);
    });

    test('kept with the new one, as many times as needed', () async {
      final (subject, _) = await addExisting();
      for (var i = 0; i < 2; i++) {
        await import(
          {'Suites.md': 'n$i'},
          to: subject,
          choice: ConflictChoice.keepBoth,
        );
      }
      expect(await content(), [
        'Analyse/Suites: # Suites\n\nancien',
        'Analyse/Suites (2): # Suites (2)\n\nn0',
        'Analyse/Suites (3): # Suites (3)\n\nn1',
      ]);
    });

    test('kept with the new one: a copy whose accents are stored in another '
        'way counts too', () async {
      final (subject, _) = await addExisting();
      for (final title in ['Th\u00E9 (2)', 'Th\u00E9']) {
        await import({'$title.md': 'a'}, to: subject);
      }
      await import(
        {'The\u0301.md': 'b'},
        to: subject,
        choice: ConflictChoice.keepBoth,
      );
      expect(
        (await content()).last,
        'Analyse/The\u0301 (3): # The\u0301 (3)\n\nb',
      );
    });

    test('importing the same notes again finds them all', () async {
      const twins = {'x/a.md': '# T\n1', 'x/b.md': '# T\n2'};
      await import(twins);
      final before = await content();
      expect(await import(twins, choice: ConflictChoice.skip), (
        added: 0,
        replaced: 0,
        skipped: 2,
        newFolders: 0,
      ));
      expect(await content(), before);
    });
  });

  test('a note that says it is an exam creates one; an existing course keeps '
      'its kind', () async {
    const note = '---\nbigbrain-kind: exam\n---\n\n# Suites\n\nTexte';
    Future<List<DocumentKind>> kinds() async => [
      for (final course in await db.select(db.courses).get()) course.kind,
    ];
    final (subject, _) = await addExisting();
    for (final choice in [
      ConflictChoice.replaceText,
      ConflictChoice.keepBoth,
    ]) {
      await import({'Suites.md': note}, to: subject, choice: choice);
    }
    expect(await kinds(), [DocumentKind.course, DocumentKind.exam]);
  });

  test('all or nothing', () async {
    await db.customStatement(
      'CREATE TRIGGER broken BEFORE INSERT ON courses '
      "WHEN NEW.title = 'B' BEGIN SELECT RAISE(ABORT, 'full'); END",
    );
    await expectLater(
      import({'x/A.md': 'a', 'x/B.md': 'b'}),
      throwsA(anything),
    );
    expect(await content(), isEmpty);
    expect(await db.select(db.subjects).get(), isEmpty);
  });

  test('no import of a backup meanwhile, and the other way round', () async {
    await addExisting();
    final files = FakeBackupFiles();
    final backups = BackupRepository(db, files, lock: lock);
    await backups.export(BackupDestination.otherApp);
    files.toChoose = files.shared;
    final backup = (await backups.choose())!;

    final screen = Object();
    repository.start(screen);
    await expectLater(
      backups.restore(backup),
      throwsA(isA<ImportInProgressException>()),
    );
    repository.stop(screen);

    final restoring = backups.restore(backup);
    expect(
      () => repository.start(screen),
      throwsA(isA<ImportInProgressException>()),
    );
    await restoring;
    repository.start(screen);
  });

  test('a course being prepared is not disturbed', () async {
    final (subject, _) = await addExisting();
    final id = await db
        .into(db.generations)
        .insert(
          GenerationsCompanion.insert(
            subjectId: subject,
            files: const [],
            createdAt: DateTime.utc(2026),
            draft: const Value('# X'),
          ),
        );
    await import(
      {'Suites.md': 'n'},
      to: subject,
      choice: ConflictChoice.replaceText,
    );
    final generation = await db.select(db.generations).getSingle();
    expect((generation.id, generation.draft), (id, '# X'));
  });
}
