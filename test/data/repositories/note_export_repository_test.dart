import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:big_brain/data/repositories/import_lock.dart';
import 'package:big_brain/data/repositories/note_export_repository.dart';
import 'package:big_brain/data/repositories/note_import_repository.dart';
import 'package:big_brain/data/services/database/app_database.dart';
import 'package:big_brain/data/services/database/subject_subtree.dart';
import 'package:big_brain/domain/notes/note_export.dart';
import 'package:big_brain/domain/notes/note_import.dart';
import 'package:drift/drift.dart' show Value, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:big_brain/domain/models/document_kind.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/test_files.dart';

const exportName = 'BigBrain-export-2026-12-28';
const noSpace = NoteWriteException(NoteWriteProblem.noSpace);

void main() {
  // The round trip needs a second database.
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late AppDatabase db;
  late FakeNoteWriter writer;
  late NoteExportRepository repository;
  late MemoryFolder destination;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    writer = FakeNoteWriter();
    // Just after midnight here, given in UTC: the local date must be used.
    repository = NoteExportRepository(
      db,
      writer,
      now: () => DateTime(2026, 12, 28, 0, 30).toUtc(),
    );
    // What the user already has there must never change.
    destination = MemoryFolder('Documents')
      ..files['liste.md'] = Uint8List.fromList([65]);
    destination.folders.add(
      MemoryFolder('Photos', parent: destination)
        ..files['a.md'] = Uint8List.fromList([66]),
    );
  });
  tearDown(() => db.close());

  Future<int> addFolder(String name, {int? parent}) => db
      .into(db.subjects)
      .insert(SubjectsCompanion.insert(name: name, parentId: Value(parent)));

  Future<int> addCourse(int folder, String title, {String? content}) => db
      .into(db.courses)
      .insert(
        CoursesCompanion.insert(
          subjectId: folder,
          title: title,
          content: content ?? '# $title\n\nTexte de $title',
          createdAt: DateTime.utc(2026),
        ),
      );

  Future<void> deleteCourse(int id) =>
      (db.delete(db.courses)..where((c) => c.id.equals(id))).go();

  /// S1 contains Analyse (2 courses), an empty folder and a course. Returns the
  /// ids of S1 and of Analyse.
  Future<(int, int)> fill() async {
    final s1 = await addFolder('S1');
    final analyse = await addFolder('Analyse', parent: s1);
    await addFolder('Vide', parent: s1);
    await addCourse(analyse, 'Suites');
    await addCourse(analyse, 'Limites');
    await addCourse(s1, 'Méthode');
    return (s1, analyse);
  }

  /// What [fill] becomes, inside the folder of the export.
  const filledNotes = {
    'S1/Méthode.md': '# Méthode\n\nTexte de Méthode\n',
    'S1/Analyse/Limites.md': '# Limites\n\nTexte de Limites\n',
    'S1/Analyse/Suites.md': '# Suites\n\nTexte de Suites\n',
  };

  /// Every folder, empty ones included: "S1/Analyse".
  List<String> foldersIn(MemoryFolder folder) => [
    for (final child in folder.folders) ...[
      child.name,
      for (final path in foldersIn(child)) '${child.name}/$path',
    ],
  ];

  MemoryFolder exported([String name = exportName]) =>
      destination.folders.singleWhere((folder) => folder.name == name);

  void expectNothingExported() {
    expect(foldersIn(destination), ['Photos']);
    expect(destination.notes, {'liste.md': 'A', 'Photos/a.md': 'B'});
  }

  Future<ExportResult> export({
    ExportPlan? plan,
    NoteExportRepository? from,
    bool Function()? isCancelled,
    void Function(int done)? onProgress,
  }) async => (from ?? repository).write(
    plan ?? await repository.plan(),
    destination,
    isCancelled: isCancelled ?? () => false,
    onProgress: onProgress,
  );

  /// Converts without a second thread, to go fast in the loops.
  NoteExportRepository fastRepository({void Function(int courses)? onConvert}) {
    return NoteExportRepository(
      db,
      writer,
      now: () => DateTime(2026, 12, 28),
      convertAll: (courses) async {
        onConvert?.call(courses.length);
        return convertCourses(courses);
      },
    );
  }

  test(
    'an exam says so in its note, exported with its folder or alone',
    () async {
      final folder = await addFolder('Analyse');
      final id = await addCourse(folder, 'Examen');
      await db
          .update(db.courses)
          .write(const CoursesCompanion(kind: Value(DocumentKind.exam)));
      const note =
          '---\nbigbrain-kind: exam\n---\n\n# Examen\n\nTexte de Examen\n';
      await export();
      expect(exported().notes, {'Analyse/Examen.md': note});
      await repository.saveCourse(id);
      expect(writer.saved, {'Examen.md': note});
    },
  );

  group('plan', () {
    List<String> notesOf(ExportPlan plan) => [
      for (final note in plan.notes) '${note.folder.label}: ${note.fileName}',
    ];

    test('everything, in the order of the app', () async {
      final s2 = await addFolder('Semestre 10');
      final s1 = await addFolder('Semestre 2');
      final algebra = await addFolder('Électronique', parent: s1);
      await addFolder('Topologie', parent: s1);
      await addCourse(s2, 'Chapitre 10');
      await addCourse(s2, 'chapitre 2');
      await addCourse(algebra, 'Ondes');
      final plan = await repository.plan();
      expect(plan.folders.map((folder) => folder.label), [
        'Semestre 2',
        'Semestre 10',
        'Semestre 2 / Électronique',
        'Semestre 2 / Topologie',
      ]);
      expect(notesOf(plan), [
        'Semestre 10: chapitre 2.md',
        'Semestre 10: Chapitre 10.md',
        'Semestre 2 / Électronique: Ondes.md',
      ]);
    });

    test('with the same title, the oldest course comes first', () async {
      final folder = await addFolder('Analyse');
      final first = await addCourse(folder, 'Suites');
      final second = await addCourse(folder, 'Suites');
      final plan = await repository.plan();
      expect(
        [for (final note in plan.notes) (note.courseId, note.fileName)],
        [(first, 'Suites.md'), (second, 'Suites (2).md')],
      );
    });

    test('one folder: it is at the top, without the others', () async {
      final (_, analyse) = await fill();
      final plan = await repository.plan(subjectId: analyse);
      expect(plan.folders.single.label, 'Analyse');
      expect(notesOf(plan), ['Analyse: Limites.md', 'Analyse: Suites.md']);
    });

    test('nothing in the app', () async {
      final plan = await repository.plan();
      expect([...plan.folders, ...plan.notes], isEmpty);
    });

    test('a folder that no longer exists', () async {
      await fill();
      await expectLater(
        repository.plan(subjectId: 99),
        throwsA(isA<ExportSourceGoneException>()),
      );
    });
  });

  test('chooseFolder gives the choice of the user', () async {
    expect(await repository.chooseFolder(), same(writer.folder));
    writer.folder = null;
    expect(await repository.chooseFolder(), isNull);
  });

  group('write', () {
    test('the folders, even empty, and the notes in UTF-8', () async {
      await fill();
      final done = <int>[];
      expect(await export(onProgress: done.add), (
        destination: 'Documents',
        folderName: exportName,
        notes: 3,
        folders: 3,
      ));
      expect(foldersIn(exported()), ['S1', 'S1/Analyse', 'S1/Vide']);
      expect(exported().notes, filledNotes);
      expect(
        exported().folders.single.files['Méthode.md'],
        utf8.encode('# Méthode\n\nTexte de Méthode\n'),
      );
      expect(done, [1, 2, 3]);
      // The rest of the destination did not change.
      expect(destination.files.keys, ['liste.md']);
      expect(destination.folders.first.notes, {'a.md': 'B'});
    });

    test('a second one the same day leaves the first one as it is', () async {
      final (_, analyse) = await fill();
      await export();
      await addCourse(analyse, 'Séries');
      final result = await export();
      expect(result.folderName, '$exportName (1)');
      expect(exported().notes, filledNotes);
      expect(exported('$exportName (1)').notes, hasLength(4));
    });

    test('many courses, converted by groups', () async {
      final folder = await addFolder('Analyse');
      for (var i = 1; i <= 60; i++) {
        await addCourse(folder, 'Cours $i');
      }
      final expected = {
        for (var i = 1; i <= 60; i++)
          'Analyse/Cours $i.md': '# Cours $i\n\nTexte de Cours $i\n',
      };
      // With the real thread.
      final done = <int>[];
      expect((await export(onProgress: done.add)).notes, 60);
      expect(exported().notes, expected);
      expect(done, [for (var i = 1; i <= 60; i++) i]);

      final batches = <int>[];
      await export(from: fastRepository(onConvert: batches.add));
      expect(batches, [25, 25, 10]);
      expect(exported('$exportName (1)').notes, expected);
    });

    test('a course deleted since the plan is left out', () async {
      final folder = await addFolder('Analyse');
      final ids = [
        for (var i = 1; i <= 3; i++) await addCourse(folder, 'Cours $i'),
      ];
      final plan = await repository.plan();
      await deleteCourse(ids[1]);
      final done = <int>[];
      expect((await export(plan: plan, onProgress: done.add)).notes, 2);
      // Each text is still in the right file.
      expect(exported().notes, {
        'Analyse/Cours 1.md': '# Cours 1\n\nTexte de Cours 1\n',
        'Analyse/Cours 3.md': '# Cours 3\n\nTexte de Cours 3\n',
      });
      expect(done, [1, 2]);
    });

    test('all the courses deleted since the plan', () async {
      final folder = await addFolder('Analyse');
      final id = await addCourse(folder, 'Suites');
      final plan = await repository.plan();
      await deleteCourse(id);
      expect((await export(plan: plan)).notes, 0);
      expect(foldersIn(exported()), ['Analyse']);
    });

    test('an error at any moment removes the whole export', () async {
      await fill();
      final fast = fastRepository();
      // The folder of the export, 3 folders and 3 notes.
      for (var failing = 1; failing <= 7; failing++) {
        var writes = 0;
        destination.beforeWriting = (_) async {
          if (++writes == failing) throw noSpace;
        };
        await expectLater(export(from: fast), throwsA(same(noSpace)));
        // It stopped at the first error.
        expect(writes, failing);
        expectNothingExported();
      }
      destination.beforeWriting = null;
      await export(from: fast);
      expect(exported().notes, filledNotes);
    });

    test('an error does not touch the export made before', () async {
      await fill();
      await export();
      destination.beforeWriting = (name) async {
        if (name == 'Suites.md') throw noSpace;
      };
      await expectLater(export(), throwsA(same(noSpace)));
      expect(foldersIn(destination), [
        'Photos',
        exportName,
        for (final path in ['S1', 'S1/Analyse', 'S1/Vide']) '$exportName/$path',
      ]);
      expect(exported().notes, filledNotes);
    });

    test('without the folder of the export, there is nothing to remove', () {
      // Even if removing cannot work.
      destination
        ..deleteError = StateError('refused')
        ..beforeWriting = (_) async => throw noSpace;
      return expectLater(
        export().whenComplete(expectNothingExported),
        throwsA(same(noSpace)),
      );
    });

    test('cancelled during any write, the last one included', () async {
      await fill();
      final fast = fastRepository();
      for (var last = 1; last <= 7; last++) {
        var writes = 0;
        destination.beforeWriting = (_) async => writes++;
        await expectLater(
          export(from: fast, isCancelled: () => writes >= last),
          throwsA(isA<NotesCancelledException>()),
        );
        // Nothing is written after the cancellation.
        expect(writes, last);
        expectNothingExported();
      }
    });

    test('cancelled during a conversion', () async {
      await fill();
      var isCancelled = false;
      final done = <int>[];
      await expectLater(
        export(
          from: fastRepository(onConvert: (_) => isCancelled = true),
          isCancelled: () => isCancelled,
          onProgress: done.add,
        ),
        throwsA(isA<NotesCancelledException>()),
      );
      expect(done, isEmpty);
      expectNothingExported();
    });

    test('an export that cannot be removed says so', () async {
      await fill();
      // There is already one: the name must be the real one.
      await export();
      destination.deleteError = StateError('refused');

      Matcher incomplete(Matcher cause) => throwsA(
        isA<IncompleteExportException>()
            .having((e) => e.folderName, 'folderName', '$exportName (1)')
            .having((e) => e.cause, 'cause', cause),
      );
      destination.beforeWriting = (name) async {
        if (name == 'Suites.md') throw noSpace;
      };
      await expectLater(export(), incomplete(same(noSpace)));
      expect(exported('$exportName (1)').notes, hasLength(2));

      destination
        ..folders.removeLast()
        ..beforeWriting = null;
      await expectLater(
        export(isCancelled: () => true),
        incomplete(isA<NotesCancelledException>()),
      );
    });
  });

  group('one course', () {
    late int id;
    setUp(() async {
      id = await addCourse(
        await addFolder('Algèbre'),
        r'Anneau $\mathbb{Z}$ : été/hiver',
        content: 'Énoncé 😀',
      );
    });
    // The whole title stays in the note.
    const note = {
      'Anneau mathbbZ - été-hiver.md':
          '# Anneau \$\\mathbb{Z}\$ : été/hiver\n\nÉnoncé 😀\n',
    };

    test('saved', () async {
      expect(await repository.saveCourse(id), isTrue);
      expect(writer.saved, note);
      expect(writer.shared, isEmpty);
    });

    test('the second course of a title has the name of the export', () async {
      final folder = await addFolder('Doubles');
      final first = await addCourse(folder, 'X');
      final second = await addCourse(folder, 'X');
      await repository.saveCourse(first);
      await repository.saveCourse(second);
      expect(writer.saved.keys, ['X.md', 'X (2).md']);
    });

    test('not saved: the user gives up', () async {
      writer.givesUpSaving = true;
      expect(await repository.saveCourse(id), isFalse);
      expect(writer.saved, isEmpty);
    });

    test('shared', () async {
      await repository.shareCourse(id);
      expect(writer.shared, note);
      expect(writer.saved, isEmpty);
    });

    test('a course that no longer exists', () async {
      await deleteCourse(id);
      for (final send in [repository.saveCourse, repository.shareCourse]) {
        await expectLater(send(id), throwsA(isA<ExportSourceGoneException>()));
      }
      expect({...writer.saved, ...writer.shared}, isEmpty);
    });

    test('an error of Android reaches the caller', () async {
      final error = writer.error = StateError('full');
      for (final send in [repository.saveCourse, repository.shareCourse]) {
        await expectLater(send(id), throwsA(same(error)));
      }
    });
  });

  group('exported, then imported', () {
    /// The notes of the export, as Android gives them to the import.
    List<NoteFile> filesIn(
      MemoryFolder folder, [
      List<String> path = const [],
    ]) {
      return [
        for (final MapEntry(key: name, value: bytes) in folder.files.entries)
          NoteFile(
            name: name,
            folders: path,
            size: bytes.length,
            read: () async => bytes,
          ),
        for (final child in folder.folders)
          ...filesIn(child, [...path, child.name]),
      ];
    }

    /// Every course of [db]: "S1/Analyse/Suites" and its text.
    Future<List<(String, String)>> coursesOf(AppDatabase db) async {
      final folders = {
        for (final s in await db.select(db.subjects).get()) s.id: s,
      };
      String path(int? id) => id == null
          ? ''
          : '${path(folders[id]!.parentId)}${folders[id]!.name}/';
      return [
        for (final course in await db.select(db.courses).get())
          ('${path(course.subjectId)}${course.title}', course.content),
      ];
    }

    /// Every folder of [db]: "S1 / Analyse".
    Future<List<String>> foldersOf(AppDatabase db) async {
      final tree = subjectTreeOf(await db.select(db.subjects).get());
      return [for (final folder in tree.inOrder) tree.pathLabel(folder.id)];
    }

    /// Exports [db], and reads the files with the real import.
    Future<List<ImportedNote>> exportAndRead(NoteImportRepository into) async {
      await export();
      final (:notes, :skipped) = await into.read(
        filesIn(exported()),
        isCancelled: () => false,
      );
      expect(skipped, isEmpty);
      return notes;
    }

    NoteImportRepository importInto(AppDatabase db) =>
        NoteImportRepository(db, FakeNotePicker(), ImportLock());

    /// Courses that use all that the app can show, more than one group.
    Future<void> fillWell() async {
      final s1 = await addFolder('Semestre 1');
      final analyse = await addFolder('Analyse', parent: s1);
      final algebra = await addFolder('Algèbre', parent: s1);
      // The same name in another place.
      final other = await addFolder('Analyse');
      String example(String name) =>
          File('assets/examples/$name.md').readAsStringSync().trimRight();
      await addCourse(
        algebra,
        'Test du lecteur LaTeX',
        content: example('latex'),
      );
      final course = example('course');
      await addCourse(
        algebra,
        course.split('\n').first.substring(2),
        content: course,
      );
      await addCourse(
        analyse,
        r'Suites : $u_n \to \ell$ / limites ?',
        content:
            '# Suites : \$u_n \\to \\ell\$ / limites ?\n\n'
            '> [!warning]- Piège\n> Le cas `[[a]]`, 5 % et 😀.\n\nAprès\n\n'
            '```c\nint t[2][2]; // ==a== ^x\n```',
      );
      await addCourse(
        analyse,
        'Langage C #',
        content: '# Langage C #\n\nTexte',
      );
      for (var i = 1; i <= 30; i++) {
        await addCourse(other, 'Chapitre $i');
      }
      await addCourse(s1, 'Méthode');
    }

    test('in an empty app: the same folders and courses', () async {
      await fillWell();
      final before = await coursesOf(db);
      final newDb = AppDatabase(NativeDatabase.memory());
      addTearDown(newDb.close);
      final import = importInto(newDb);
      final result = await import.save(
        await exportAndRead(import),
        destinationId: null,
      );
      expect(result, (added: 35, replaced: 0, skipped: 0, newFolders: 4));
      final after = Map.fromEntries([
        for (final (path, content) in await coursesOf(newDb))
          MapEntry(path, content),
      ]);
      expect(
        after.keys,
        unorderedEquals([for (final (path, _) in before) path]),
      );
      for (final (path, content) in before) {
        expect(after[path], content, reason: path);
      }
      expect(await foldersOf(newDb), await foldersOf(db));
      // The export changed nothing in the app.
      expect(await coursesOf(db), before);
    });

    test('in the same app: every course is found, no new folder', () async {
      await fillWell();
      final before = await coursesOf(db);
      final folders = await foldersOf(db);
      final import = importInto(db);
      final notes = await exportAndRead(import);
      final plan = await import.plan(notes, destinationId: null);
      expect(plan.newFolders, isEmpty);
      expect(plan.conflicts, hasLength(35));
      expect(
        await import.save(
          notes,
          destinationId: null,
          choice: ConflictChoice.replaceText,
        ),
        (added: 0, replaced: 35, skipped: 0, newFolders: 0),
      );
      expect(await coursesOf(db), before);
      expect(await foldersOf(db), folders);
    });

    test('signs that Obsidian would read are protected once', () async {
      final folder = await addFolder('Analyse');
      await addCourse(
        folder,
        'Suites',
        content: '# Suites\n\n> [!info] Rappel\n> Le cas [[a]] ==b==.\nAprès',
      );
      final import = importInto(db);
      // The reader of the app shows both texts the same way. The second time
      // changes nothing more.
      for (var i = 0; i < 2; i++) {
        await import.save(
          await exportAndRead(import),
          destinationId: null,
          choice: ConflictChoice.replaceText,
        );
        expect((await coursesOf(db)).single, (
          'Analyse/Suites',
          '# Suites\n\n> [!info] Rappel\n'
              r'> Le cas \[\[a]] \=\=b\=\=.'
              '\n\nAprès',
        ));
        destination.folders.removeLast();
      }
    });

    test('two courses of the same title are both found', () async {
      final folder = await addFolder('Analyse');
      await addCourse(folder, 'Suites', content: '# Suites\n\n1');
      await addCourse(folder, 'Suites', content: '# Suites\n\n2');
      final import = importInto(db);
      final plan = await import.plan(
        await exportAndRead(import),
        destinationId: null,
      );
      expect(plan.conflicts, hasLength(2));
    });

    test('three courses of the same title, the first one deleted since: no '
        'course receives the text of another one', () async {
      final folder = await addFolder('Analyse');
      final ids = [
        for (var i = 1; i <= 3; i++)
          await addCourse(folder, 'Suites', content: '# Suites\n\nTexte $i'),
      ];
      final import = importInto(db);
      final notes = await exportAndRead(import);
      await deleteCourse(ids.first);

      Future<Map<int, (String, String)>> courses() async => {
        for (final course in await db.select(db.courses).get())
          course.id: (course.title, course.content),
      };
      Future<ImportResult> replace(List<ImportedNote> notes) => import.save(
        notes,
        destinationId: null,
        choice: ConflictChoice.replaceText,
      );
      final kept = await courses();

      // One file alone, then all of them, twice.
      expect((await replace([notes[1]])).replaced, 1);
      expect(await courses(), kept);
      for (var number = 2; number <= 3; number++) {
        final result = await replace(notes);
        expect((result.added, result.replaced), (1, 2));
        kept[(await courses()).keys.last] = (
          'Suites ($number)',
          '# Suites ($number)\n\nTexte 1',
        );
        expect(await courses(), kept);
      }
    });
  });
}
