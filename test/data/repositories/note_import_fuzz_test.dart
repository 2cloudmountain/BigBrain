import 'dart:convert';
import 'dart:math';

import 'package:big_brain/data/repositories/import_lock.dart';
import 'package:big_brain/data/repositories/note_import_repository.dart';
import 'package:big_brain/data/services/database/app_database.dart';
import 'package:big_brain/domain/generation/ai_answers.dart';
import 'package:big_brain/domain/notes/note_import.dart';
import 'package:big_brain/domain/text/name_key.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/test_files.dart';

const _importSeed = 20270101;
const _failureSeed = 20270102;

const _names = [
  'A', 'a', 'A (2)', 'a (3)', 'B', '\u00C9t\u00E9', 'E\u0301te\u0301', '..',
  ' A', '\uFEFFB', 'C#', '🔥', "l'été", '100%', //
];

/// The rows of the app: they must be the same after a failure.
typedef _Content = ({List<SubjectRow> folders, List<CourseRow> courses});

void main() {
  late AppDatabase db;
  late NoteImportRepository repository;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repository = NoteImportRepository(
      db,
      FakeNotePicker(),
      ImportLock(),
      convertAll: (files) async => convertNotes(files),
    );
  });
  tearDown(() => db.close());

  Future<_Content> content() async => (
    folders: await db.select(db.subjects).get(),
    courses: await db.select(db.courses).get(),
  );

  /// Files with random paths: the same one can come back.
  List<(String, String)> randomFiles(Random rng, {required bool isAtRoot}) {
    String name() => _names[rng.nextInt(_names.length)];
    return [
      for (var i = 0, last = rng.nextInt(12); i < last; i++)
        (
          [
            if (isAtRoot) name(),
            for (var j = 0, depth = max(0, rng.nextInt(4) - 1); j < depth; j++)
              name(),
            '${name()}${rng.nextInt(6) == 0 ? '.txt' : '.md'}',
          ].join('/'),
          switch (rng.nextInt(6)) {
            0 => '# ${name()}\ntexte $i',
            1 => '---\ntitle: ${name()}\n---\ntexte $i',
            2 => ' \n',
            _ => 'texte $i',
          },
        ),
    ];
  }

  Future<ReadNotes> read(List<(String, String)> files) => repository.read([
    for (final (path, text) in files) testNote(path, text),
  ], isCancelled: () => false);

  test('150 imports, one after the other in the same app', () async {
    final rng = Random(_importSeed);
    final asked = {for (final choice in ConflictChoice.values) choice: 0};
    for (var i = 0; i < 150; i++) {
      final before = await content();
      final destination = before.folders.isEmpty || rng.nextInt(3) == 0
          ? null
          // The first ones: they fill up, so the titles are often taken.
          : before.folders[rng.nextInt(min(3, before.folders.length))].id;
      final files = randomFiles(rng, isAtRoot: destination == null);
      final choice =
          ConflictChoice.values[rng.nextInt(ConflictChoice.values.length)];
      final reason =
          'seed=$_importSeed, iteration=$i, destination=$destination, '
          'choice=$choice, files=${jsonEncode([
            for (final (path, text) in files) [path, text],
          ])}';

      final (:notes, :skipped) = await read(files);
      expect(notes.length + skipped.length, files.length, reason: reason);
      final plan = await repository.plan(notes, destinationId: destination);
      final conflicts = plan.conflicts.length;
      if (conflicts > 0) {
        asked[choice] = asked[choice]! + 1;
        // Without an answer, nothing changes.
        await expectLater(
          repository.save(notes, destinationId: destination),
          throwsA(isA<UnansweredConflictsException>()),
          reason: reason,
        );
        expect((await content()).courses, before.courses, reason: reason);
        expect((await content()).folders, before.folders, reason: reason);
      }
      final result = await repository.save(
        notes,
        destinationId: destination,
        choice: choice,
      );
      final after = await content();

      // The summary says what happened.
      expect(
        after.courses.length - before.courses.length,
        result.added,
        reason: reason,
      );
      expect(
        after.folders.length - before.folders.length,
        result.newFolders,
        reason: reason,
      );
      expect(result.newFolders, plan.newFolders.length, reason: reason);
      expect(
        result.added + result.replaced + result.skipped,
        notes.length,
        reason: reason,
      );
      final texts = {for (final c in before.courses) c.id: c};
      var changed = 0;
      for (final course in after.courses) {
        if (texts[course.id] case final old?) {
          expect(course.title, old.title, reason: reason);
          if (course.content != old.content) changed++;
        }
        expect(courseTitle(course.content), course.title, reason: reason);
      }
      expect(changed, lessThanOrEqualTo(result.replaced), reason: reason);
      if (choice != ConflictChoice.replaceText) {
        expect(changed, 0, reason: reason);
      }
      if (choice == ConflictChoice.keepBoth) {
        expect(result.added, notes.length, reason: reason);
      }

      // Never two names that look the same in one folder.
      final folderNames = {
        for (final f in after.folders) (f.parentId, nameKey(f.name)),
      };
      expect(folderNames, hasLength(after.folders.length), reason: reason);
      final titles = {
        for (final c in after.courses) (c.subjectId, nameKey(c.title)),
      };
      expect(titles, hasLength(after.courses.length), reason: reason);
      expect(
        after.folders.map((f) => f.name.trim()),
        after.folders.map((f) => f.name),
        reason: reason,
      );

      // The same notes again: all of them are found, in the same courses.
      if (choice != ConflictChoice.keepBoth || conflicts == 0) {
        final again = await repository.plan(notes, destinationId: destination);
        expect(again.newFolders, isEmpty, reason: reason);
        expect(again.conflicts, hasLength(notes.length), reason: reason);
      }

      // A small app again from time to time.
      if (after.folders.length > 60) {
        await db.delete(db.subjects).go();
      }
    }
    // The random notes are only useful if they often meet the same titles.
    expect(asked.values, everyElement(greaterThan(10)));
  });

  test('60 imports that fail at any moment change nothing', () async {
    final rng = Random(_failureSeed);
    final root = await db
        .into(db.subjects)
        .insert(SubjectsCompanion.insert(name: 'Dossier'));
    for (final title in ['A', 'B', '..']) {
      await db
          .into(db.courses)
          .insert(
            CoursesCompanion.insert(
              subjectId: root,
              title: title,
              content: '# $title\nancien',
              createdAt: DateTime.utc(2026),
            ),
          );
    }
    await db
        .into(db.subjects)
        .insert(SubjectsCompanion.insert(name: 'B', parentId: Value(root)));
    final before = await content();
    for (var i = 0; i < 60; i++) {
      final files = randomFiles(rng, isAtRoot: false);
      final (:notes, skipped: _) = await read(files);
      if (notes.isEmpty) continue;
      // One of the notes cannot be written: a full disk, for example.
      final broken = notes[rng.nextInt(notes.length)].content.split('\n').last;
      for (final (name, event) in [
        ('i', 'INSERT ON courses'),
        ('u', 'UPDATE ON courses'),
      ]) {
        await db.customStatement(
          'CREATE TRIGGER broken_$name BEFORE $event '
          "WHEN NEW.content LIKE '%$broken' "
          "BEGIN SELECT RAISE(ABORT, 'full'); END",
        );
      }
      final choice = rng.nextBool()
          ? ConflictChoice.keepBoth
          : ConflictChoice.replaceText;
      final reason =
          'seed=$_failureSeed, iteration=$i, choice=$choice, broken=$broken, '
          'files=${jsonEncode([
            for (final (path, text) in files) [path, text],
          ])}';
      await expectLater(
        repository.save(notes, destinationId: root, choice: choice),
        throwsA(anything),
        reason: reason,
      );
      expect((await content()).folders, before.folders, reason: reason);
      expect((await content()).courses, before.courses, reason: reason);
      await db.customStatement('DROP TRIGGER broken_i');
      await db.customStatement('DROP TRIGGER broken_u');
    }
  });
}
