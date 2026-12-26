import 'dart:convert';

import 'package:big_brain/data/repositories/backup_repository.dart';
import 'package:big_brain/data/repositories/settings_repository.dart';
import 'package:big_brain/data/services/database/app_database.dart';
import 'package:big_brain/domain/models/card_flag.dart';
import 'package:big_brain/domain/models/card_type.dart';
import 'package:drift/drift.dart' show Value, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/test_files.dart';

typedef Json = Map<String, dynamic>;

void main() {
  // The second database plays the role of a new phone.
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late AppDatabase db;
  late FakeBackupFiles files;
  late BackupRepository backups;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    files = FakeBackupFiles();
    backups = BackupRepository(
      db,
      files,
      now: () => DateTime(2026, 12, 26, 0, 30),
    );
  });
  tearDown(() => db.close());

  /// Two subjects, a course, two cards (one with every field changed) and a
  /// review, with gaps in the ids.
  Future<void> fill() => db.batch((batch) {
    batch
      ..insertAll(db.subjects, const [
        SubjectRow(id: 3, name: 'Algèbre'),
        SubjectRow(id: 9, name: 'Vide'),
      ])
      ..insert(
        db.courses,
        CourseRow(
          id: 5,
          subjectId: 3,
          title: 'Anneaux « A »',
          content: '# Anneaux\n\$\\mathbb{Z}\$ – é 😀',
          createdAt: DateTime.utc(2026, 12, 25, 17, 54, 34, 791, 951),
        ),
      )
      ..insertAll(db.cards, [
        CardRow(
          id: 7,
          courseId: 5,
          type: CardType.understand,
          context: 'c',
          front: r'$a \times b$',
          back: 'b\n"x"',
          flag: CardFlag.uncertain,
          suspended: true,
          repetitions: 3,
          intervalDays: 15,
          easeFactor: 2.3600000000000003,
          dueAt: DateTime.utc(2027, 1, 9),
        ),
        CardRow(
          id: 8,
          courseId: 5,
          type: CardType.memorize,
          context: '',
          front: 'f',
          back: 'b',
          flag: CardFlag.none,
          suspended: false,
          repetitions: 0,
          intervalDays: 0,
          easeFactor: 2.5,
          dueAt: DateTime.utc(2026, 12, 25),
        ),
      ])
      ..insert(
        db.reviews,
        ReviewRow(
          id: 11,
          cardId: 7,
          reviewedAt: DateTime.utc(2026, 12, 25, 10),
          grade: 4,
          intervalBeforeDays: 6,
          intervalAfterDays: 15,
        ),
      );
  });

  Future<List<Object>> contentOf(AppDatabase db) async => [
    ...await db.select(db.subjects).get(),
    ...await db.select(db.courses).get(),
    ...await db.select(db.cards).get(),
    ...await db.select(db.reviews).get(),
  ];

  /// A valid backup, after [change].
  Future<void> chooseChanged(void Function(Json json) change) async {
    await backups.export(BackupDestination.otherApp);
    final json = jsonDecode(utf8.decode(files.shared!)) as Json;
    change(json);
    files.toChoose = utf8.encode(jsonEncode(json));
  }

  Matcher throwsProblem(BackupProblem problem) => throwsA(
    isA<BackupException>().having((e) => e.problem, 'problem', problem),
  );

  test('export, new phone, import: everything is identical', () async {
    await fill();
    final before = await contentOf(db);
    await backups.export(BackupDestination.otherApp);
    expect(files.sharedName, 'bigbrain-sauvegarde-2026-12-26.json');

    final newDb = AppDatabase(NativeDatabase.memory());
    addTearDown(newDb.close);
    final newBackups = BackupRepository(newDb, files);
    files.toChoose = files.shared;
    await newBackups.restore((await newBackups.choose())!);
    expect(await contentOf(newDb), before);
    // A new row does not take the id of a restored one.
    expect(
      await newDb
          .into(newDb.subjects)
          .insert(SubjectsCompanion.insert(name: 'Analyse')),
      10,
    );
  });

  test('saved in a folder: the same file as the shared one', () async {
    await fill();
    expect(await backups.export(BackupDestination.otherApp), isFalse);
    expect(files.saved, isNull);
    expect(await backups.export(BackupDestination.phone), isTrue);
    expect(files.savedName, files.sharedName);
    expect(files.saved, files.shared);

    files.givesUpSaving = true;
    expect(await backups.export(BackupDestination.phone), isFalse);
  });

  test('importing replaces what was there, and the screens know it', () async {
    await fill();
    await backups.export(BackupDestination.otherApp);
    files.toChoose = files.shared;
    final before = await contentOf(db);
    await db.delete(db.subjects).go();
    final other = await db
        .into(db.subjects)
        .insert(SubjectsCompanion.insert(name: 'Autre'));
    final course = await db
        .into(db.courses)
        .insert(
          CoursesCompanion.insert(
            subjectId: other,
            title: 't',
            content: 'c',
            createdAt: DateTime.utc(2026),
          ),
        );
    // A finished generation: it goes away with its course.
    await db
        .into(db.generations)
        .insert(
          GenerationsCompanion.insert(
            subjectId: other,
            files: const [],
            createdAt: DateTime.utc(2026),
            courseId: Value(course),
          ),
        );
    await db
        .into(db.aiExpenses)
        .insert(
          AiExpensesCompanion.insert(
            spentAt: DateTime.utc(2026),
            model: 'test',
            inputTokens: 1,
            outputTokens: 1,
          ),
        );
    await SettingsRepository(db).setNewCardsPerDay(7);
    final cardCounts = db.select(db.cards).watch().map((cards) => cards.length);
    final seen = expectLater(cardCounts, emitsInOrder([0, 2]));
    await pumpEventQueue();

    await backups.restore((await backups.choose())!);
    expect(await contentOf(db), before);
    expect(await db.select(db.generations).get(), isEmpty);
    // The money spent and the settings are not replaced.
    expect(await db.select(db.aiExpenses).get(), hasLength(1));
    expect(await SettingsRepository(db).getNewCardsPerDay(), 7);
    await seen;
  });

  test('a failure in the middle of the import changes nothing', () async {
    await fill();
    final before = await contentOf(db);
    // Refused by the database, only once everything was deleted.
    final impossible = Backup(
      exportedAt: DateTime.utc(2026),
      subjects: const [],
      courses: [
        CourseRow(
          id: 1,
          subjectId: 99,
          title: 't',
          content: 'c',
          createdAt: DateTime.utc(2026),
        ),
      ],
      cards: const [],
      reviews: const [],
    );
    await expectLater(backups.restore(impossible), throwsA(anything));
    expect(await contentOf(db), before);
  });

  test('refused while a course is being prepared', () async {
    await fill();
    await backups.export(BackupDestination.otherApp);
    files.toChoose = files.shared;
    final backup = (await backups.choose())!;
    await db
        .into(db.generations)
        .insert(
          GenerationsCompanion.insert(
            subjectId: 3,
            files: const [],
            createdAt: DateTime.utc(2026),
          ),
        );
    final refused = throwsA(isA<CourseInPreparationException>());
    await expectLater(backups.choose(), refused);
    await expectLater(backups.restore(backup), refused);
    expect(await db.select(db.generations).get(), hasLength(1));
  });

  test('nothing chosen; an empty app can be exported', () async {
    expect(await backups.choose(), isNull);
    await backups.export(BackupDestination.otherApp);
    files.toChoose = files.shared;
    expect((await backups.choose())!.subjects, isEmpty);
  });

  group('unreadable:', () {
    for (final (name, bytes) in [
      ('empty', <int>[]),
      ('an image', [0x89, 0x50, 0xFF, 0xD8]),
      ('another JSON', utf8.encode('{"cards": []}')),
      ('a list', utf8.encode('[]')),
    ]) {
      test(name, () {
        files.toChoose = bytes;
        expect(backups.choose(), throwsProblem(BackupProblem.unreadable));
      });
    }

    test('cut in the middle', () async {
      await fill();
      await backups.export(BackupDestination.otherApp);
      files.toChoose = files.shared!.sublist(0, files.shared!.length ~/ 2);
      await expectLater(
        backups.choose(),
        throwsProblem(BackupProblem.unreadable),
      );
    });
  });

  test('made by a more recent version', () async {
    await chooseChanged((json) => json['format'] = 2);
    await expectLater(backups.choose(), throwsProblem(BackupProblem.tooRecent));
  });

  group('damaged:', () {
    final changes = <String, void Function(Json json)>{
      'no format': (j) => j.remove('format'),
      'no export date': (j) => j.remove('exportedAt'),
      'missing list': (j) => j.remove('reviews'),
      'list of texts': (j) => j['cards'] = ['x'],
      'missing field': (j) => (j['cards'][0] as Json).remove('front'),
      'wrong type': (j) => j['cards'][0]['front'] = 3,
      'unknown card type': (j) => j['cards'][0]['type'] = 'other',
      'negative interval': (j) => j['cards'][0]['intervalDays'] = -1,
      'null ease factor': (j) => j['cards'][0]['easeFactor'] = 0,
      'unknown grade': (j) => j['reviews'][0]['grade'] = 2,
      'date without Z': (j) =>
          j['courses'][0]['createdAt'] = '2026-12-25T10:00:00',
      'not a date': (j) => j['cards'][0]['dueAt'] = 'demain',
      'blank subject': (j) => j['subjects'][0]['name'] = ' ',
      'same subject name': (j) => j['subjects'][1]['name'] = 'Algèbre',
      'same id': (j) => j['cards'][1]['id'] = 7,
      'course without subject': (j) => j['courses'][0]['subjectId'] = 4,
      'card without course': (j) => j['cards'][0]['courseId'] = 6,
      'review without card': (j) => j['reviews'][0]['cardId'] = 6,
    };
    for (final MapEntry(key: name, value: change) in changes.entries) {
      test(name, () async {
        await fill();
        await chooseChanged(change);
        await expectLater(
          backups.choose(),
          throwsProblem(BackupProblem.damaged),
        );
      });
    }

    test('infinite ease factor', () async {
      await fill();
      await backups.export(BackupDestination.otherApp);
      files.toChoose = utf8.encode(
        utf8
            .decode(files.shared!)
            .replaceFirst('"easeFactor":2.5', '"easeFactor":1e999'),
      );
      await expectLater(backups.choose(), throwsProblem(BackupProblem.damaged));
    });
  });
}
