import 'dart:io';
import 'dart:typed_data';

import 'package:big_brain/data/repositories/card_repository.dart';
import 'package:big_brain/data/repositories/chat_repository.dart';
import 'package:big_brain/data/repositories/course_repository.dart';
import 'package:big_brain/data/repositories/subject_repository.dart';
import 'package:big_brain/data/services/database/app_database.dart';
import 'package:big_brain/data/services/files/generation_files.dart';
import 'package:big_brain/domain/models/ai_exception.dart';
import 'package:big_brain/domain/models/ai_provider.dart';
import 'package:big_brain/domain/models/ai_request.dart';
import 'package:big_brain/domain/models/ai_usage.dart';
import 'package:big_brain/domain/models/card_draft.dart';
import 'package:big_brain/domain/models/card_type.dart';
import 'package:big_brain/domain/models/chat_history_entry.dart';
import 'package:big_brain/domain/models/chat_message.dart';
import 'package:big_brain/domain/models/conversation.dart';
import 'package:big_brain/domain/text/uuid.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // Some tests close the app, then open it again.
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late Directory folder;
  late AppDatabase db;
  late GenerationFiles files;
  late ChatRepository chats;
  late DateTime now;

  /// Opens the app: everything is new, except the files on the disk.
  void open({Duration saveInterval = const Duration(milliseconds: 20)}) {
    db = AppDatabase(NativeDatabase(File('${folder.path}/db.sqlite')));
    files = GenerationFiles(() async => folder, folder: 'conversations');
    chats = ChatRepository(
      db: db,
      files: files,
      now: () => now,
      saveInterval: saveInterval,
    );
  }

  setUp(() {
    folder = Directory.systemTemp.createTempSync('chat_repository');
    now = DateTime.utc(2026, 12, 31, 10);
    open();
  });
  tearDown(() async {
    await db.close();
    folder.deleteSync(recursive: true);
  });

  final photo = AiFile(AiFileType.jpeg, Uint8List.fromList([1, 2, 3]));
  const usage = AiUsage(
    model: 'm',
    inputTokens: 1,
    outputTokens: 2,
    cacheWriteTokens: 3,
    cacheReadTokens: 4,
  );
  ChatHistoryEntry entry(String content) => ChatHistoryEntry(
    provider: AiProvider.claude,
    model: 'm',
    content: content,
  );

  Future<ChatMessage> answerOf(NewQuestion ids) async =>
      (await chats.getMessages(ids.conversationId))
          .singleWhere((message) => message.id == ids.answerId);

  Future<List<String>> historyOf(NewQuestion ids) async => [
    for (final e in await chats.getHistory(ids.conversationId)) e.content,
  ];

  Future<({int course, AttachedCard card})> addCard() async {
    final subject = await SubjectRepository(db).addSubject('Analyse');
    final course = await CourseRepository(db)
        .addCourse(subjectId: subject, title: 'Suites', content: '# Suites');
    final cards = CardRepository(db);
    await cards.addCards(course, const [
      CardDraft(type: CardType.memorize, context: 'c', front: 'f', back: 'b'),
    ]);
    final [card] = await cards.watchCardsOfCourse(course).first;
    return (
      course: course,
      card: AttachedCard(
        cardId: card.id,
        context: card.context,
        front: card.front,
        back: card.back,
        courseId: course,
        courseTitle: 'Suites',
      ),
    );
  }

  test(
    'a first question creates its conversation, a second one follows',
    () async {
      final first = await chats.addQuestion('Pourquoi ?');
      expect(isUuid(first.conversationId), isTrue);
      var conversation = (await chats
          .watchConversation(first.conversationId)
          .first)!;
      expect(conversation.title, isNull);
      expect(conversation.card, isNull);
      expect(conversation.lastMessageAt, now);
      expect(conversation.lastMessageAt.isUtc, isTrue);
      await chats.endAnswer(first.answerId, AnswerState.complete);

      // The order does not depend on the clock.
      now = now.subtract(const Duration(days: 1));
      final second = await chats.addQuestion(
        'Et sinon ?',
        conversationId: first.conversationId,
      );
      expect(second.conversationId, first.conversationId);
      final messages = await chats.getMessages(first.conversationId);
      expect(
        [for (final m in messages) (m.id, m.role, m.text, m.state)],
        [
          (first.questionId, ChatRole.user, 'Pourquoi ?', AnswerState.complete),
          (first.answerId, ChatRole.assistant, '', AnswerState.complete),
          (
            second.questionId,
            ChatRole.user,
            'Et sinon ?',
            AnswerState.complete,
          ),
          (second.answerId, ChatRole.assistant, '', AnswerState.inProgress),
        ],
      );
      conversation = (await chats
          .watchConversation(first.conversationId)
          .first)!;
      expect(conversation.lastMessageAt, now);
    },
  );

  test('the list: the most recent question first', () async {
    final a = await chats.addQuestion('a');
    now = now.add(const Duration(minutes: 1));
    final b = await chats.addQuestion('b');
    Future<List<String>> ids() async => [
      for (final c in await chats.watchConversations().first) c.id,
    ];
    expect(await ids(), [b.conversationId, a.conversationId]);
    now = now.add(const Duration(minutes: 1));
    await chats.addQuestion('c', conversationId: a.conversationId);
    expect(await ids(), [a.conversationId, b.conversationId]);
    // A new title does not move it.
    await chats.renameConversation(b.conversationId, 'Suites');
    expect(await ids(), [a.conversationId, b.conversationId]);
  });

  test('a question to a deleted conversation leaves nothing', () async {
    final ids = await chats.addQuestion('a');
    await chats.deleteConversation(ids.conversationId);
    await expectLater(
      chats.addQuestion(
        'b',
        conversationId: ids.conversationId,
        photos: [photo],
      ),
      throwsA(isA<ConversationGoneException>()),
    );
    expect(await db.select(db.messages).get(), isEmpty);
    expect(Directory('${folder.path}/conversations').listSync(), isEmpty);
  });

  group('a text that arrives', () {
    test('is written a few times, whatever the number of pieces', () async {
      final ids = await chats.addQuestion('a');
      final seen = <String>[];
      final subscription = chats
          .watchMessages(ids.conversationId)
          .listen((messages) => seen.add(messages.last.text));
      final lists = <int>[];
      final listSubscription = chats.watchConversations().listen(
        (list) => lists.add(list.length),
      );
      await pumpEventQueue();
      final expected = StringBuffer();
      for (var i = 0; i < 1000; i++) {
        chats.appendText(ids.answerId, 'mot$i ');
        expected.write('mot$i ');
        if (i % 100 == 99) {
          await Future<void>.delayed(const Duration(milliseconds: 10));
        }
      }
      await chats.endAnswer(ids.answerId, AnswerState.complete);
      await pumpEventQueue();

      expect((await answerOf(ids)).text, '$expected');
      expect(seen.last, '$expected');
      // Followed while it arrives, but far from once per piece.
      expect(seen.length, inInclusiveRange(3, 40));
      for (final (i, text) in seen.skip(1).indexed) {
        expect(text, startsWith(seen[i]));
      }
      // The list has nothing new.
      expect(lists, [1]);
      await subscription.cancel();
      await listSubscription.cancel();
    });

    test('is saved without waiting for the end', () async {
      final ids = await chats.addQuestion('a');
      chats.appendText(ids.answerId, 'Parce ');
      chats.appendText(ids.answerId, 'que');
      expect((await answerOf(ids)).text, '');
      await Future<void>.delayed(const Duration(milliseconds: 200));
      final answer = await answerOf(ids);
      expect(
        (answer.text, answer.state),
        ('Parce que', AnswerState.inProgress),
      );
      await chats.endAnswer(ids.answerId, AnswerState.stopped);
    });

    test('is not lost if a writing fails', () async {
      final ids = await chats.addQuestion('a');
      await db.customStatement(
        'CREATE TRIGGER full BEFORE UPDATE ON messages '
        "BEGIN SELECT RAISE(ABORT, 'disk full'); END",
      );
      chats.appendText(ids.answerId, 'Parce ');
      await Future<void>.delayed(const Duration(milliseconds: 200));
      chats.appendText(ids.answerId, 'que');
      await expectLater(
        chats.endAnswer(ids.answerId, AnswerState.complete),
        throwsA(anything),
      );
      await db.customStatement('DROP TRIGGER full');
      await chats.endAnswer(ids.answerId, AnswerState.complete);
      final answer = await answerOf(ids);
      expect((answer.text, answer.state), ('Parce que', AnswerState.complete));
    });

    test('changes nothing after the end', () async {
      final ids = await chats.addQuestion('a');
      chats.appendText(ids.answerId, 'Oui');
      await chats.endAnswer(ids.answerId, AnswerState.stopped);
      chats.appendText(ids.answerId, ' non');
      await chats.endAnswer(ids.answerId, AnswerState.complete);
      await Future<void>.delayed(const Duration(milliseconds: 100));
      final answer = await answerOf(ids);
      expect((answer.text, answer.state), ('Oui', AnswerState.stopped));
    });
  });

  test('a failed answer keeps its text and its error; a new attempt starts '
      'from nothing, but what was paid stays', () async {
    final (:course, card: _) = await addCard();
    final ids = await chats.addQuestion('a');
    await chats.saveCall(ids.questionId, history: [entry('question')]);
    chats.appendText(ids.answerId, 'Parce');
    await chats.saveCall(
      ids.answerId,
      usage: [usage],
      documents: [UsedDocument(courseId: course, title: 'Suites')],
      history: [entry('first')],
    );
    await chats.endAnswer(
      ids.answerId,
      AnswerState.failed,
      error: const AiException(AiErrorKind.network, 'detail'),
    );
    var answer = await answerOf(ids);
    expect((answer.text, answer.state), ('Parce', AnswerState.failed));
    expect(
      (answer.error!.kind, answer.error!.detail),
      (AiErrorKind.network, 'detail'),
    );

    expect(
      await Future.wait([
        chats.restartAnswer(ids.answerId),
        chats.restartAnswer(ids.answerId),
      ]),
      [true, false],
    );
    answer = await answerOf(ids);
    expect((answer.text, answer.state), ('', AnswerState.inProgress));
    expect(answer.error, isNull);
    expect(answer.documents, isEmpty);
    expect(answer.usage, hasLength(1));
    expect(await historyOf(ids), ['question']);

    chats.appendText(ids.answerId, 'Car');
    await chats.endAnswer(ids.answerId, AnswerState.complete);
    expect((await answerOf(ids)).text, 'Car');
    expect(await chats.restartAnswer(ids.answerId), isFalse);
    expect(await chats.restartAnswer(ids.questionId), isFalse);
  });

  test('endAnswer: an error goes with a failure, and only with it', () async {
    final ids = await chats.addQuestion('a');
    for (final call in [
      () => chats.endAnswer(ids.answerId, AnswerState.inProgress),
      () => chats.endAnswer(ids.answerId, AnswerState.failed),
      () => chats.endAnswer(
        ids.answerId,
        AnswerState.complete,
        error: const AiException(AiErrorKind.network),
      ),
    ]) {
      await expectLater(call(), throwsArgumentError);
    }
  });

  test('app killed during an answer: interrupted at the next launch, with '
      'what was saved', () async {
    final done = await chats.addQuestion('a');
    chats.appendText(done.answerId, 'Fini');
    await chats.endAnswer(done.answerId, AnswerState.complete);
    final cut = await chats.addQuestion('b', photos: [photo]);
    chats.appendText(cut.answerId, 'Reçu');
    await Future<void>.delayed(const Duration(milliseconds: 200));
    await db.close();

    open();
    expect((await answerOf(cut)).state, AnswerState.inProgress);
    await chats.markInterruptedAnswers();
    await chats.deleteUnusedFiles();
    final answer = await answerOf(cut);
    expect((answer.text, answer.state), ('Reçu', AnswerState.interrupted));
    expect(answer.error, isNull);
    expect((await answerOf(done)).state, AnswerState.complete);
    // Nothing starts again alone, but the user can ask for it.
    chats.appendText(cut.answerId, ' trop tard');
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect((await answerOf(cut)).text, 'Reçu');
    expect(await chats.restartAnswer(cut.answerId), isTrue);
  });

  test('several calls for one answer: usage and expenses, documents once, '
      'history in order', () async {
    final (:course, card: _) = await addCard();
    final document = UsedDocument(courseId: course, title: 'Suites');
    final ids = await chats.addQuestion('a');
    await chats.saveCall(ids.questionId, history: [entry('1')]);
    await chats.saveCall(ids.answerId, usage: [usage], history: [entry('2')]);
    await chats.saveCall(
      ids.answerId,
      documents: [document],
      history: [entry('3')],
    );
    await chats.saveCall(
      ids.answerId,
      usage: const [AiUsage(model: 'other', inputTokens: 9)],
      documents: [
        document,
        // Deleted since the AI read it.
        const UsedDocument(courseId: 999, title: 'Supprimé'),
      ],
      history: [entry('4'), entry('5')],
    );
    final answer = await answerOf(ids);
    expect(
      [for (final d in answer.documents) (d.courseId, d.title)],
      [(course, 'Suites'), (null, 'Supprimé')],
    );
    expect(
      [
        for (final u in answer.usage)
          (
            u.model,
            u.inputTokens,
            u.outputTokens,
            u.cacheWriteTokens,
            u.cacheReadTokens,
          ),
      ],
      [('m', 1, 2, 3, 4), ('other', 9, 0, 0, 0)],
    );
    expect(await historyOf(ids), ['1', '2', '3', '4', '5']);
    final history = await chats.getHistory(ids.conversationId);
    expect(
      (history.first.provider, history.first.model),
      (AiProvider.claude, 'm'),
    );
    final expenses = await db.select(db.aiExpenses).get();
    expect(
      [for (final e in expenses) (e.model, e.cacheWriteTokens, e.spentAt)],
      [('m', 3, now), ('other', 0, now)],
    );
  });

  test(
    'titles: the one of the AI never replaces the one of the user',
    () async {
      final a = await chats.addQuestion('a');
      await chats.saveGeneratedTitle(
        a.conversationId,
        'De l’IA',
        answerId: a.answerId,
      );
      await chats.addConversationUsage(a.conversationId, [usage]);
      final b = await chats.addQuestion('b');
      await chats.renameConversation(b.conversationId, 'De moi');
      await chats.saveGeneratedTitle(
        b.conversationId,
        'De l’IA',
        answerId: b.answerId,
      );
      await chats.addConversationUsage(b.conversationId, [usage]);
      for (final (ids, title) in [(a, 'De l’IA'), (b, 'De moi')]) {
        final conversation = await chats
            .watchConversation(ids.conversationId)
            .first;
        expect(conversation!.title, title);
        expect(conversation.usage, hasLength(1));
      }
      expect(await db.select(db.aiExpenses).get(), hasLength(2));
    },
  );

  test('a summary stays on its message and starts a new history', () async {
    final ids = await chats.addQuestion('a');
    await chats.saveCall(ids.answerId, history: [entry('old')]);
    final other = await chats.addQuestion('b');
    await chats.saveCall(other.answerId, history: [entry('other')]);

    await chats.saveSummary(ids.answerId, 'Résumé');
    expect(await historyOf(ids), isEmpty);
    expect(await historyOf(other), ['other']);
    final messages = await chats.getMessages(ids.conversationId);
    expect([for (final m in messages) m.summary], [null, 'Résumé']);

    await chats.clearHistory(ids.conversationId, start: [entry('Résumé')]);
    await chats.saveCall(ids.answerId, history: [entry('next')]);
    expect(await historyOf(ids), ['Résumé', 'next']);
  });

  test('deleting the card and the document keeps their texts, and the screens '
      'know it', () async {
    final (:course, :card) = await addCard();
    final ids = await chats.addQuestion('a', card: card);
    await chats.saveCall(
      ids.answerId,
      documents: [UsedDocument(courseId: course, title: 'Suites')],
    );
    final conversations = <AttachedCard>[];
    final documents = <UsedDocument>[];
    final subscriptions = [
      chats
          .watchConversation(ids.conversationId)
          .listen((c) => conversations.add(c!.card!)),
      chats
          .watchMessages(ids.conversationId)
          .listen((m) => documents.add(m.last.documents.single)),
    ];
    await pumpEventQueue();
    expect(
      (conversations.last.cardId, conversations.last.courseId),
      (card.cardId, course),
    );

    await CardRepository(db).deleteCard(card.cardId!);
    await pumpEventQueue();
    expect(
      (conversations.last.cardId, conversations.last.courseId),
      (null, course),
    );

    await CourseRepository(db).deleteCourse(course);
    await pumpEventQueue();
    final last = conversations.last;
    expect((last.cardId, last.courseId), (null, null));
    expect(
      (last.context, last.front, last.back, last.courseTitle),
      ('c', 'f', 'b', 'Suites'),
    );
    expect((documents.last.courseId, documents.last.title), (null, 'Suites'));
    for (final subscription in subscriptions) {
      await subscription.cancel();
    }

    // Deleted while the user was writing the question.
    final late = await chats.addQuestion('b', card: card);
    final conversation = await chats
        .watchConversation(late.conversationId)
        .first;
    expect(conversation!.card!.cardId, isNull);
    expect(conversation.card!.front, 'f');
  });

  test('deleting a conversation deletes its messages and its photos', () async {
    final ids = await chats.addQuestion('a', photos: [photo, photo]);
    final other = await chats.addQuestion('b', photos: [photo]);
    await chats.saveCall(
      ids.answerId,
      documents: const [UsedDocument(courseId: null, title: 'x')],
      history: [entry('1')],
    );
    final question = (await chats.getMessages(ids.conversationId)).first;
    expect(question.photoCount, 2);
    expect((await chats.readPhotos(question)).last.bytes, [1, 2, 3]);

    chats.appendText(ids.answerId, 'Parce');
    await chats.deleteConversation(ids.conversationId);
    // The AI has not stopped yet: nothing comes back, but it is paid for.
    chats.appendText(ids.answerId, ' que');
    await chats.saveCall(ids.answerId, usage: [usage], history: [entry('2')]);
    await chats.endAnswer(ids.answerId, AnswerState.complete);

    expect(await chats.watchConversation(ids.conversationId).first, isNull);
    expect(await db.select(db.messages).get(), hasLength(2));
    expect(await db.select(db.messageDocuments).get(), isEmpty);
    expect(await db.select(db.chatHistory).get(), isEmpty);
    expect(await db.select(db.aiExpenses).get(), hasLength(1));
    await expectLater(
      chats.readPhotos(question),
      throwsA(isA<FileSystemException>()),
    );
    final kept = (await chats.getMessages(other.conversationId)).first;
    expect(await chats.readPhotos(kept), hasLength(1));
  });

  test('deleteUnusedFiles: only the photos of no message, and never those of '
      'the generations', () async {
    final generation = GenerationFiles(() async => folder);
    final pages = await generation.save([photo]);
    final ids = await chats.addQuestion('a', photos: [photo]);
    final unused = await files.save([photo]);
    await chats.deleteUnusedFiles();
    final question = (await chats.getMessages(ids.conversationId)).first;
    expect(await chats.readPhotos(question), hasLength(1));
    expect(await generation.read(pages), hasLength(1));
    await expectLater(files.read(unused), throwsA(isA<FileSystemException>()));
  });

  test('a new history remembers the message of each entry', () async {
    final ids = await chats.addQuestion('Q');
    await chats.clearHistory(
      ids.conversationId,
      start: [
        entry('résumé'),
        ChatHistoryEntry(
          provider: AiProvider.claude,
          model: 'm',
          content: 'question',
          messageId: ids.questionId,
        ),
      ],
    );
    final history = await chats.getHistory(ids.conversationId);
    expect(history.map((e) => e.messageId), [null, ids.questionId]);
  });

  test('an answer can end without its text', () async {
    final ids = await chats.addQuestion('Q');
    chats.appendText(ids.answerId, 'Début');
    await chats.endAnswer(
      ids.answerId,
      AnswerState.failed,
      error: const AiException(AiErrorKind.refused),
      keepText: false,
    );
    expect((await answerOf(ids)).text, '');
  });
}
