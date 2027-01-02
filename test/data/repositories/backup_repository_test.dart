import 'dart:convert';
import 'dart:typed_data';

import 'package:big_brain/data/repositories/card_repository.dart';
import 'package:big_brain/data/repositories/chat_repository.dart';
import 'package:big_brain/domain/models/band_color.dart';
import 'package:big_brain/domain/models/card_phase.dart';
import 'package:big_brain/data/repositories/backup_repository.dart';
import 'package:big_brain/data/repositories/import_lock.dart';
import 'package:big_brain/data/repositories/settings_repository.dart';
import 'package:big_brain/data/services/database/app_database.dart';
import 'package:big_brain/domain/models/card_flag.dart';
import 'package:big_brain/domain/models/card_type.dart';
import 'package:big_brain/domain/models/chat_message.dart';
import 'package:big_brain/domain/models/document_kind.dart';
import 'package:big_brain/domain/models/review_grade.dart';
import 'package:big_brain/domain/models/ai_exception.dart';
import 'package:big_brain/domain/models/ai_provider.dart';
import 'package:big_brain/domain/models/ai_usage.dart';
import 'package:drift/drift.dart' show Value, driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart' show XFile;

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

  /// Three subjects (one inside another), a course, two cards (one with every field changed) and a
  /// review, with gaps in the ids.
  Future<void> fill() => db.batch((batch) {
    batch
      ..insertAll(db.subjects, const [
        SubjectRow(id: 3, name: 'Algèbre', bandColor: BandColor.cream),
        SubjectRow(id: 9, name: 'Vide', bandColor: BandColor.coral),
        // Created before the folder that contains it, then moved into it.
        SubjectRow(id: 2, name: 'Anneaux', parentId: 9),
      ])
      ..insert(
        db.courses,
        CourseRow(
          id: 5,
          subjectId: 3,
          title: 'Anneaux « A »',
          content: '# Anneaux\n\$\\mathbb{Z}\$ – é 😀',
          kind: DocumentKind.exam,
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
          phase: CardPhase.relearning,
          step: 0,
          scheduledDays: 4,
          stability: 4.1000000000000005,
          difficulty: 6.25,
          lastReviewedAt: DateTime.utc(2026, 12, 25, 10, 0, 1, 2, 3),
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
          phase: CardPhase.newCard,
          step: 0,
          scheduledDays: 0,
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
          phaseBefore: CardPhase.review,
        ),
      )
      // Made with SM-2, before FSRS.
      ..insert(
        db.reviews,
        ReviewRow(
          id: 10,
          cardId: 7,
          reviewedAt: DateTime.utc(2026, 12, 19, 10),
          grade: 1,
          intervalBeforeDays: 0,
          intervalAfterDays: 1,
        ),
      )
      ..insertAll(db.conversations, [
        ConversationRow(
          id: _chat,
          title: 'Anneaux',
          titleAnswerId: _answer,
          createdAt: DateTime.utc(2026, 12, 25, 18),
          lastMessageAt: DateTime.utc(2026, 12, 25, 19),
          cardId: 7,
          cardContext: 'c',
          cardFront: 'f',
          cardBack: 'b',
          courseId: 5,
          courseTitle: 'Anneaux « A »',
          usage: const [AiUsage(model: 'm', inputTokens: 1, outputTokens: 2)],
        ),
        ConversationRow(
          id: _emptyChat,
          createdAt: DateTime.utc(2026, 12, 26),
          lastMessageAt: DateTime.utc(2026, 12, 26),
          usage: const [],
        ),
      ])
      ..insertAll(db.messages, [
        MessageRow(
          id: _question,
          conversationId: _chat,
          position: 0,
          role: ChatRole.user,
          content: r'Pourquoi $x$ ?',
          photos: const ['g1/1.jpeg', 'g1/2.jpeg'],
          photoCount: 2,
          createdAt: DateTime.utc(2026, 12, 25, 18),
          state: AnswerState.complete,
          usage: const [],
        ),
        MessageRow(
          id: _answer,
          conversationId: _chat,
          position: 1,
          role: ChatRole.assistant,
          content: 'Parce que',
          photos: const [],
          photoCount: 0,
          createdAt: DateTime.utc(2026, 12, 25, 18),
          state: AnswerState.failed,
          errorKind: AiErrorKind.network,
          usage: const [
            AiUsage(
              model: 'm',
              inputTokens: 1,
              outputTokens: 2,
              cacheWriteTokens: 3,
              cacheReadTokens: 4,
            ),
          ],
          summary: 'Résumé',
        ),
      ])
      ..insertAll(db.messageDocuments, const [
        MessageDocumentRow(
          messageId: _answer,
          position: 0,
          courseId: 5,
          title: 'Anneaux',
        ),
        MessageDocumentRow(messageId: _answer, position: 1, title: 'Supprimé'),
      ])
      ..insert(
        db.chatHistory,
        ChatHistoryCompanion.insert(
          conversationId: _chat,
          messageId: const Value(_answer),
          provider: AiProvider.claude,
          model: 'm',
          content: 'secret of the provider',
        ),
      );
  });

  Future<List<Object>> contentOf(AppDatabase db) async => [
    ...await db.select(db.subjects).get(),
    ...await db.select(db.courses).get(),
    ...await db.select(db.cards).get(),
    ...await db.select(db.reviews).get(),
    // Read apart from Drift: two lists with the same content are not equal in
    // Dart. The photos are not in a backup.
    for (final table in ['conversations', 'messages', 'message_documents'])
      for (final row
          in await db.customSelect('SELECT * FROM $table ORDER BY rowid').get())
        '${Map.of(row.data)..remove('photos')}',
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

  test('the new cards seen today still count after an import', () async {
    await fill();
    final today = DateTime.utc(2026, 12, 26);
    Future<int> count() => CardRepository(
      db,
    ).countNewCardsReviewedBetween(today, today.add(const Duration(days: 1)));
    final card = await CardRepository(db).getCard(7);
    await CardRepository(db).saveReview(
      card: card.copyWith(
        reviewState: card.reviewState.copyWith(phase: CardPhase.newCard),
      ),
      newState: card.reviewState,
      grade: ReviewGrade.good,
      reviewedAt: today.add(const Duration(hours: 10)),
    );
    expect(await count(), 1);
    await backups.export(BackupDestination.otherApp);
    files.toChoose = files.shared;
    final backup = (await backups.choose())!;
    await db.delete(db.cardIntroductions).go();
    await backups.restore(backup);
    expect(await count(), 1);
    // And not twice.
    await backups.restore(backup);
    expect(await count(), 1);
  });

  test('a file made before the origin of the titles was known', () async {
    await fill();
    await chooseChanged((json) {
      for (final conversation in json['conversations'] as List) {
        (conversation as Json).remove('titleAnswerId');
      }
    });
    await backups.restore((await backups.choose())!);
    final chats = await db.select(db.conversations).get();
    expect(chats.first.title, 'Anneaux');
    expect(chats.map((c) => c.titleAnswerId), everyElement(isNull));
  });

  test('names that differ only by the way their accents are stored', () async {
    // Two folders in the database, for example after an import of notes: the
    // backup must stay usable, even if the screens no longer allow it.
    await db.batch(
      (batch) => batch.insertAll(db.subjects, const [
        SubjectRow(id: 1, name: 'Électronique', bandColor: BandColor.cream),
        SubjectRow(
          id: 2,
          name: 'E\u0301lectronique',
          bandColor: BandColor.coral,
        ),
        SubjectRow(id: 3, name: 'é', parentId: 1),
        SubjectRow(id: 4, name: 'e\u0301', parentId: 1),
      ]),
    );
    final before = await contentOf(db);
    await backups.export(BackupDestination.otherApp);
    files.toChoose = files.shared;
    await backups.restore((await backups.choose())!);
    expect(await contentOf(db), before);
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
          kind: DocumentKind.course,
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

  test('refused while the AI answers in the chat, then accepted', () async {
    await fill();
    await backups.export(BackupDestination.otherApp);
    files.toChoose = files.shared;
    final backup = (await backups.choose())!;
    final chats = ChatRepository(db: db, files: MemoryFiles());
    final ids = await chats.addQuestion('Et ensuite ?');
    final refused = throwsA(isA<AnswerArrivingException>());
    await expectLater(backups.choose(), refused);
    await expectLater(backups.restore(backup), refused);
    expect(await chats.getMessages(ids.conversationId), hasLength(2));
    await chats.endAnswer(ids.answerId, AnswerState.stopped);
    await backups.restore(backup);
    expect(await chats.getMessages(ids.conversationId), isEmpty);
  });

  test('nothing chosen; an empty app can be exported', () async {
    expect(await backups.choose(), isNull);
    await backups.export(BackupDestination.otherApp);
    files.toChoose = files.shared;
    expect((await backups.choose())!.subjects, isEmpty);
  });

  test('the lock is released after a failure, and never taken from the '
      'notes', () async {
    final lock = ImportLock();
    final locked = BackupRepository(db, files, lock: lock);
    await fill();
    final before = await contentOf(db);
    await locked.export(BackupDestination.otherApp);
    files.toChoose = files.shared;
    final backup = (await locked.choose())!;

    final notes = Object();
    lock.take(notes);
    await expectLater(
      locked.restore(backup),
      throwsA(isA<ImportInProgressException>()),
    );
    // Still reserved for the notes.
    expect(
      () => lock.take(Object()),
      throwsA(isA<ImportInProgressException>()),
    );
    lock.release(notes);

    await db
        .into(db.generations)
        .insert(
          GenerationsCompanion.insert(
            subjectId: 3,
            files: const [],
            createdAt: DateTime.utc(2026),
          ),
        );
    await expectLater(
      locked.restore(backup),
      throwsA(isA<CourseInPreparationException>()),
    );
    await db.delete(db.generations).go();
    // Two at the same time: one is refused, the other one finishes.
    final other = (await locked.choose())!;
    final first = locked.restore(backup);
    await expectLater(
      locked.restore(other),
      throwsA(isA<ImportInProgressException>()),
    );
    await first;
    lock.take(notes);
    expect(await contentOf(db), before);
  });

  test('a very large file: only a backup is accepted', () async {
    await fill();
    final before = await contentOf(db);
    await backups.export(BackupDestination.otherApp);
    // Reachable with a few imports of notes, of 60 MB each.
    const size = 150 * 1024 * 1024;
    final large = BackupRepository(db, _LargeFile(files.shared!, size));
    await large.restore((await large.choose())!);
    expect(await contentOf(db), before);

    for (final bytes in [
      utf8.encode('{"cards": []}'),
      [0x89, 0x50, 0xFF, 0xD8],
      <int>[],
    ]) {
      final video = _LargeFile(bytes, size);
      await expectLater(
        BackupRepository(db, video).choose(),
        throwsProblem(BackupProblem.unreadable),
      );
      expect(video.wasRead, isFalse);
    }

    final tooLarge = _LargeFile(files.shared!, 501 * 1024 * 1024);
    await expectLater(
      BackupRepository(db, tooLarge).choose(),
      throwsProblem(BackupProblem.tooLarge),
    );
    expect(tooLarge.wasRead, isFalse);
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

  test('a file of format 1 (SM-2): everything is kept, and the cards are new '
      'again', () async {
    await fill();
    final before = await contentOf(db);
    await chooseChanged((json) {
      json['format'] = 1;
      _removeFolders(json);
      _removeChats(json);
      for (final card in json['cards'] as List) {
        for (final key in [
          'phase',
          'step',
          'scheduledDays',
          'stability',
          'difficulty',
          'lastReviewedAt',
        ]) {
          (card as Json).remove(key);
        }
      }
      for (final review in json['reviews'] as List) {
        (review as Json).remove('phaseBefore');
      }
    });

    await backups.restore((await backups.choose())!);

    expect(await contentOf(db), [
      for (final row in before)
        if (row is CardRow)
          row.copyWith(
            phase: CardPhase.newCard,
            step: 0,
            scheduledDays: 0,
            stability: const Value(null),
            difficulty: const Value(null),
            lastReviewedAt: const Value(null),
          )
        else if (row is ReviewRow)
          row.copyWith(phaseBefore: const Value(null))
        else if (row is SubjectRow)
          _atRootWithoutColor(row)
        else if (row is CourseRow)
          row.copyWith(kind: DocumentKind.course)
        else if (row is! String) // Not a conversation.
          row,
    ]);
    // Only the card which is not suspended.
    final cards = CardRepository(db);
    expect(await cards.getNewCards(limit: 10), hasLength(1));
    expect(await cards.getDueCards(before: DateTime.utc(2100)), isEmpty);
  });

  test('a file of format 2: the subjects are at the root, the cards keep their '
      'progress', () async {
    await fill();
    final before = await contentOf(db);
    await chooseChanged((json) {
      json['format'] = 2;
      _removeFolders(json);
      _removeChats(json);
    });

    await backups.restore((await backups.choose())!);

    expect(await contentOf(db), [
      for (final row in before)
        if (row is SubjectRow)
          _atRootWithoutColor(row)
        else if (row is CourseRow)
          row.copyWith(kind: DocumentKind.course)
        else if (row is! String) // Not a conversation.
          row,
    ]);
  });

  for (final format in [3, 4]) {
    test('a file of format $format: the same, with only ordinary courses and '
        'without conversations', () async {
      await fill();
      final before = await contentOf(db);
      await chooseChanged((json) {
        json['format'] = format;
        _removeChats(json);
      });

      await backups.restore((await backups.choose())!);

      expect(await contentOf(db), [
        for (final row in before)
          if (row is CourseRow)
            row.copyWith(kind: DocumentKind.course)
          else if (row is SubjectRow && row.parentId == null)
            _atRootWithoutColor(row)
          else if (row is! String)
            row,
      ]);
    });
  }

  test('conversations: without the photos, which are still announced, nor the '
      'history of the provider', () async {
    await fill();
    await backups.export(BackupDestination.otherApp);
    final text = utf8.decode(files.shared!);
    expect(text, isNot(contains('secret of the provider')));
    expect(text, isNot(contains('jpeg')));

    files.toChoose = files.shared;
    await backups.restore((await backups.choose())!);
    expect(await db.select(db.chatHistory).get(), isEmpty);
    final chats = ChatRepository(db: db, files: MemoryFiles());
    final [question, answer] = await chats.getMessages(_chat);
    expect(question.photos, isEmpty);
    expect(question.photoCount, 2);
    expect(question.hasLostPhotos, isTrue);
    expect(answer.hasLostPhotos, isFalse);
    expect(answer.error!.kind, AiErrorKind.network);
    expect(answer.summary, 'Résumé');
    expect(
      [for (final d in answer.documents) (d.courseId, d.title)],
      [(5, 'Anneaux'), (null, 'Supprimé')],
    );
    expect(answer.usage.single.cacheReadTokens, 4);
  });

  test(
    'an answer in progress when the backup was made is interrupted',
    () async {
      await fill();
      await chooseChanged((json) {
        json['messages'][1]
          ..['state'] = 'inProgress'
          ..['errorKind'] = null;
      });
      await backups.restore((await backups.choose())!);
      final row = (await db.select(db.messages).get()).last;
      expect((row.state, row.content), (AnswerState.interrupted, 'Parce que'));
    },
  );

  test('method cards come back; the format says that an older app cannot read '
      'them', () async {
    await fill();
    final card = (await db.select(db.cards).get()).first;
    await db.update(db.cards).replace(card.copyWith(type: CardType.method));
    final before = await contentOf(db);
    await backups.export(BackupDestination.otherApp);
    final json = jsonDecode(utf8.decode(files.shared!)) as Json;
    expect(json['format'], 5);
    expect([
      for (final card in json['cards'] as List) (card as Json)['type'],
    ], contains('method'));

    files.toChoose = files.shared;
    await backups.restore((await backups.choose())!);

    expect(await contentOf(db), before);
  });

  test('made by a more recent version', () async {
    await chooseChanged((json) => json['format'] = 6);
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
      'unknown phase': (j) => j['cards'][0]['phase'] = 'other',
      'phase missing': (j) => (j['cards'][0] as Json).remove('phase'),
      'negative step': (j) => j['cards'][0]['step'] = -1,
      'reviewed without stability': (j) => j['cards'][0]['stability'] = null,
      'null stability': (j) => j['cards'][0]['stability'] = 0,
      'difficulty above 10': (j) => j['cards'][0]['difficulty'] = 10.5,
      'reviewed without a date': (j) => j['cards'][0]['lastReviewedAt'] = null,
      'unknown phase in history': (j) =>
          j['reviews'][0]['phaseBefore'] = 'other',
      'format 0': (j) => j['format'] = 0,
      'unknown grade': (j) => j['reviews'][0]['grade'] = 2,
      'date without Z': (j) =>
          j['courses'][0]['createdAt'] = '2026-12-25T10:00:00',
      'not a date': (j) => j['cards'][0]['dueAt'] = 'demain',
      'unknown color': (j) => j['subjects'][1]['bandColor'] = 'pink',
      'blank subject': (j) => j['subjects'][0]['name'] = ' ',
      'same subject name': (j) => j['subjects'][2]['name'] = 'Algèbre',
      'same name in a folder, other capitals': (j) => (j['subjects'] as List)
          .add({'id': 20, 'name': 'ANNEAUX', 'parentId': 9}),
      'parent of the wrong type': (j) => j['subjects'][0]['parentId'] = '9',
      'missing parent': (j) => j['subjects'][0]['parentId'] = 4,
      'folder inside itself': (j) => j['subjects'][0]['parentId'] = 2,
      'two folders inside each other': (j) {
        final [first, second, ...] = j['subjects'] as List;
        first['parentId'] = second['id'];
        second['parentId'] = first['id'];
      },
      'same id': (j) => j['cards'][1]['id'] = 7,
      // SQLite would refuse every new course, even after another import.
      'largest possible id': (j) =>
          j['courses'].add({...j['courses'][0], 'id': 0x7fffffffffffffff}),
      // SQLite cannot compare these dates: the card would never be due.
      'date after year 9999': (j) =>
          j['cards'][0]['dueAt'] = '+275760-09-13T00:00:00.000Z',
      'date before year 0': (j) =>
          j['cards'][0]['dueAt'] = '-000001-01-01T00:00:00.000Z',
      'course without subject': (j) => j['courses'][0]['subjectId'] = 4,
      'card without course': (j) => j['cards'][0]['courseId'] = 6,
      'review without card': (j) => j['reviews'][0]['cardId'] = 6,
      'course without a kind': (j) => (j['courses'][0] as Json).remove('kind'),
      'unknown kind': (j) => j['courses'][0]['kind'] = 'other',
      'no conversations': (j) => j.remove('conversations'),
      'conversation with a number as id': (j) =>
          j['conversations'][1]['id'] = 3,
      'same conversation twice': (j) =>
          j['conversations'].add({...j['conversations'][0] as Json}),
      'card of a conversation missing': (j) =>
          j['conversations'][0]['card']['cardId'] = 99,
      'course of a conversation missing': (j) =>
          j['conversations'][0]['card']['courseId'] = 99,
      'card of a conversation without text': (j) =>
          (j['conversations'][0]['card'] as Json).remove('front'),
      'message without conversation': (j) =>
          j['messages'][0]['conversationId'] =
              'aaaaaaaa-0000-4000-8000-000000000000',
      'two messages at the same place': (j) => j['messages'][1]['position'] = 0,
      'unknown role': (j) => j['messages'][0]['role'] = 'system',
      'unknown state': (j) => j['messages'][1]['state'] = 'other',
      'failed without a reason': (j) => j['messages'][1]['errorKind'] = null,
      'negative tokens': (j) =>
          j['messages'][1]['usage'][0]['cacheReadTokens'] = -1,
      'document missing': (j) =>
          j['messages'][1]['documents'][0]['courseId'] = 99,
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

/// A chosen file that says it has [size] bytes, to not really create it.
class _LargeFile extends FakeBackupFiles {
  _LargeFile(this._bytes, this._size);

  final List<int> _bytes;
  final int _size;
  bool wasRead = false;

  @override
  Future<XFile?> choose() async => _LargeXFile(this);
}

class _LargeXFile extends XFile {
  _LargeXFile(this._file)
    : super.fromData(Uint8List.fromList(_file._bytes), length: _file._size);

  final _LargeFile _file;

  /// A real file accepts an end after its last byte.
  @override
  Stream<Uint8List> openRead([int? start, int? end]) => Stream.value(
    Uint8List.fromList(_file._bytes.skip(start!).take(end! - start).toList()),
  );

  @override
  Future<Uint8List> readAsBytes() {
    _file.wasRead = true;
    return super.readAsBytes();
  }
}

/// The subjects of a file made before format 3. The names must be different:
/// they are all at the root.
void _removeFolders(Json json) {
  for (final subject in json['subjects'] as List) {
    (subject as Json).remove('parentId');
  }
}

const _chat = '00000000-0000-4000-8000-000000000001';
const _emptyChat = '00000000-0000-4000-8000-000000000002';
const _question = '00000000-0000-4000-8000-000000000003';
const _answer = '00000000-0000-4000-8000-000000000004';

/// [row] after the import of a file without folders nor colors: each color is
/// the one of the art panel, since no neighbor has the same.
SubjectRow _atRootWithoutColor(SubjectRow row) => row.copyWith(
  parentId: const Value(null),
  bandColor: Value(BandColor.ofArt(row.id)),
);

/// What did not exist before format 5.
void _removeChats(Json json) {
  json
    ..remove('conversations')
    ..remove('messages');
  for (final subject in json['subjects'] as List) {
    (subject as Json).remove('bandColor');
  }
  for (final course in json['courses'] as List) {
    (course as Json).remove('kind');
  }
}
