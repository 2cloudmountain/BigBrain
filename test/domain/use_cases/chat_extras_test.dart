import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:big_brain/data/repositories/card_repository.dart';
import 'package:big_brain/data/repositories/chat_repository.dart';
import 'package:big_brain/data/repositories/course_repository.dart';
import 'package:big_brain/data/repositories/generation_repository.dart';
import 'package:big_brain/data/repositories/subject_repository.dart';
import 'package:big_brain/data/services/ai/chat_service.dart';
import 'package:big_brain/data/services/ai/claude_chat_service.dart';
import 'package:big_brain/data/services/ai/fake_chat_service.dart';
import 'package:big_brain/data/services/database/app_database.dart';
import 'package:big_brain/data/services/files/generation_files.dart';
import 'package:big_brain/domain/generation/ai_prompts.dart';
import 'package:big_brain/domain/models/ai_exception.dart';
import 'package:big_brain/domain/models/ai_request.dart';
import 'package:big_brain/domain/models/chat_message.dart';
import 'package:big_brain/domain/models/conversation.dart';
import 'package:big_brain/domain/use_cases/chat_engine.dart';
import 'package:big_brain/domain/use_cases/library_tools.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import '../../helpers/chat_server.dart';
import '../../helpers/test_ai.dart';
import '../../helpers/test_files.dart';

/// The titles and the summaries, down to the exact bodies sent to Claude: only
/// the network is replaced.
void main() {
  late Directory folder;
  late AppDatabase db;
  late ChatRepository chats;
  late CourseRepository courses;
  late ChatEngine engine;
  late FakeClaudeServer server;
  late ChatService service;
  late List<Duration> waits;

  final photo = AiFile(AiFileType.jpeg, Uint8List.fromList([1, 2, 3]));

  /// Above the limit of 50,000 tokens.
  const long = {
    'input_tokens': 10,
    'cache_creation_input_tokens': 2000,
    'cache_read_input_tokens': 48000,
    'output_tokens': 900,
  };

  setUp(() async {
    folder = Directory.systemTemp.createTempSync('chat_extras');
    server = FakeClaudeServer();
    waits = [];
    service = ClaudeChatService(
      client: server.client,
      readKey: () async => testKey,
      wait: (delay) async => waits.add(delay),
    );
    db = AppDatabase(NativeDatabase.memory());
    chats = ChatRepository(
      db: db,
      files: GenerationFiles(() async => folder, folder: 'conversations'),
      saveInterval: const Duration(milliseconds: 5),
    );
    courses = CourseRepository(db);
    engine = ChatEngine(
      chats: chats,
      tools: LibraryTools(courses: courses, subjects: SubjectRepository(db)),
      chooseService: () async => service,
      loadPrompt: readAsset,
    );
  });
  tearDown(() async {
    await db.close();
    folder.deleteSync(recursive: true);
  });

  /// Waits for the end of the answer, and of the title that follows it.
  Future<NewQuestion> ask(
    String text, {
    String? to,
    List<AiFile> photos = const [],
    AttachedCard? card,
    String? replacing,
  }) async {
    final ids = await engine.ask(
      text,
      conversationId: to,
      photos: photos,
      card: card,
      replacing: replacing,
    );
    await engine.whenIdle(ids.conversationId);
    await pumpEventQueue(times: 200);
    return ids;
  }

  /// Questions Q1, Q2... answered by R1, R2... The last answer has [usage].
  Future<String> conversation(
    int count, {
    Map<String, Object?> usage = long,
  }) async {
    String? id;
    for (var i = 1; i <= count; i++) {
      server.answer([
        thinking('s$i'),
        textBlock('R$i'),
      ], usage: i == count ? usage : defaultUsage);
      id = (await ask('Q$i', to: id)).conversationId;
    }
    return id!;
  }

  Future<List<ChatMessage>> messagesOf(String id) => chats.getMessages(id);
  Future<String?> titleOf(String id) async =>
      (await chats.getConversation(id))?.title;
  Future<int> expenseCount() async => (await GenerationRepository(
    db: db,
    files: GenerationFiles(() async => folder),
    courses: courses,
    cards: CardRepository(db),
  ).watchExpenses().first).length;

  Map<String, Object?> user(String text) => {
    'role': 'user',
    'content': [textBlock(text)],
  };
  Map<String, Object?> assistant(String text) => {
    'role': 'assistant',
    'content': [textBlock(text)],
  };
  String textOf(Map<String, Object?> message) =>
      [for (final block in message['content'] as List) (block as Map)['text']]
          .join();

  group('title', () {
    test('the exact request: small, without tools or cache', () async {
      server
        ..answer([thinking('s'), textBlock('Une suite monotone…')])
        ..title('« Suites monotones »');
      final ids = await ask('Suite monotone ?', photos: [photo]);
      expect(server.titleRequests.single, {
        'model': 'claude-sonnet-5-6',
        'max_tokens': 2000,
        'stream': true,
        'output_config': {'effort': 'low'},
        'fallbacks': 'default',
        'system': (await readAsset('assets/prompts/chat_title.md')).trim(),
        'messages': [
          user(
            '<question>\n(1 photo(s) jointe(s), non montrée(s) ici)\n'
            'Suite monotone ?\n</question>\n'
            '<reponse>\nUne suite monotone…\n</reponse>',
          ),
        ],
      });
      expect(await titleOf(ids.conversationId), 'Suites monotones');

      // Counted in the conversation and in the expenses.
      final conversation = await chats.getConversation(ids.conversationId);
      expect(conversation!.usage.single.cacheReadTokens, 3000);
      expect(await expenseCount(), 2);

      // Never again, and the answer it follows is not changed.
      server.answer([textBlock('Oui.')]);
      await ask('Et ?', to: ids.conversationId);
      expect(server.titleRequests, hasLength(1));
      expect(server.messages.last, hasLength(3));
    });

    test('a photo without text', () async {
      server
        ..answer([textBlock('On étudie la suite.')])
        ..title('Exercice sur les suites');
      final ids = await ask('', photos: [photo]);
      expect(await titleOf(ids.conversationId), 'Exercice sur les suites');
    });

    test('it fails: one more attempt after the next answer, and no more; the '
        'answers are not touched', () async {
      final id = await conversation(1, usage: defaultUsage);
      expect(server.titleRequests, hasLength(1));
      expect((await messagesOf(id)).last.state, AnswerState.complete);
      server.answer([textBlock('R')]);
      await ask('Q2', to: id);
      expect(server.titleRequests, hasLength(2));
      // About the first exchange, as the first attempt.
      expect(server.titleRequests.last, server.titleRequests.first);
      server.answer([textBlock('R')]);
      await ask('Q3', to: id);
      expect(server.titleRequests, hasLength(2));
      expect(await titleOf(id), isNull);
    });

    test('overloaded: not insisted on', () async {
      server.answer([textBlock('R')]);
      server.titleReplies.addAll([
        for (var i = 0; i < 3; i++)
          () => http.StreamedResponse(
            Stream.value(
              utf8.encode('{"error":{"type":"overloaded_error","message":""}}'),
            ),
            529,
          ),
      ]);
      await ask('Q');
      expect(server.titleRequests, hasLength(1));
      // Nor a pause before giving up.
      expect(waits, isEmpty);
    });

    test('question corrected while it is written: the title is about the new '
        'one', () async {
      final released = Completer<void>();
      server
        ..answer([textBlock('R1')])
        ..answer([textBlock('R2')])
        ..titleReplies.add(() async {
          await released.future;
          return http.StreamedResponse(
            Stream.fromIterable(claudeEvents([textBlock('Ancien')]).map(sse)),
            200,
          );
        })
        ..title('Nouveau');
      final first = await engine.ask('Groupes ?');
      final id = first.conversationId;
      await engine.whenIdle(id);
      await pumpEventQueue(times: 200);
      await ask('Espaces ?', to: id, replacing: first.questionId);
      released.complete();
      await pumpEventQueue(times: 200);
      expect(await titleOf(id), 'Nouveau');
      expect('${server.titleRequests.last['messages']}', contains('Espaces'));
    });

    group('question corrected after it:', () {
      /// A conversation with two questions, named "Groupes" by the AI.
      Future<List<NewQuestion>> start() async {
        server
          ..answer([textBlock('R1')])
          ..title('Groupes')
          ..answer([textBlock('R2')]);
        final first = await ask('Les groupes ?');
        final id = first.conversationId;
        expect(await titleOf(id), 'Groupes');
        return [first, await ask('Et après ?', to: id)];
      }

      Future<void> correct(NewQuestion question) async {
        server
          ..answer([textBlock('R3')])
          ..title('Espaces');
        await ask(
          'Les espaces ?',
          to: question.conversationId,
          replacing: question.questionId,
        );
      }

      test('a title about the new one, for one call', () async {
        final first = (await start()).first;
        await correct(first);
        expect(await titleOf(first.conversationId), 'Espaces');
        expect(server.titleRequests, hasLength(2));
        expect(
          '${server.titleRequests.last['messages']}',
          allOf(contains('espaces'), isNot(contains('groupes'))),
        );
        // Again.
        final question = (await messagesOf(first.conversationId)).first;
        server
          ..answer([textBlock('R4')])
          ..title('Anneaux');
        await ask(
          'Les anneaux ?',
          to: first.conversationId,
          replacing: question.id,
        );
        expect(await titleOf(first.conversationId), 'Anneaux');
        expect(server.titleRequests, hasLength(3));
      });

      test('not the one it is about: kept', () async {
        final second = (await start()).last;
        await correct(second);
        expect(await titleOf(second.conversationId), 'Groupes');
        expect(server.titleRequests, hasLength(1));
      });

      for (final chosen in ['Le mien', 'Groupes']) {
        test('chosen by the user ("$chosen"): kept', () async {
          final first = (await start()).first;
          await chats.renameConversation(first.conversationId, chosen);
          await correct(first);
          expect(await titleOf(first.conversationId), chosen);
          expect(server.titleRequests, hasLength(1));
        });
      }

      test('after the app was closed: a title about the new one', () async {
        final first = (await start()).first;
        chats = ChatRepository(
          db: db,
          files: GenerationFiles(() async => folder, folder: 'conversations'),
        );
        engine = ChatEngine(
          chats: chats,
          tools: LibraryTools(
            courses: courses,
            subjects: SubjectRepository(db),
          ),
          chooseService: () async => service,
          loadPrompt: readAsset,
        );
        await correct(first);
        expect(await titleOf(first.conversationId), 'Espaces');
        expect(server.titleRequests, hasLength(2));
      });

      test('titled before version 12 of the database: kept, the user may have '
          'chosen it', () async {
        final first = (await start()).first;
        await db.customStatement(
          'UPDATE conversations SET title_answer_id = NULL',
        );
        await correct(first);
        expect(await titleOf(first.conversationId), 'Groupes');
        expect(server.titleRequests, hasLength(1));
      });

      test('nothing changes if the correction cannot be saved', () async {
        final first = (await start()).first;
        await db.customStatement(
          'CREATE TRIGGER full BEFORE INSERT ON messages '
          "BEGIN SELECT RAISE(ABORT, 'full'); END",
        );
        await expectLater(
          ask(
            'Les espaces ?',
            to: first.conversationId,
            replacing: first.questionId,
          ),
          throwsException,
        );
        expect(await titleOf(first.conversationId), 'Groupes');
        await db.customStatement('DROP TRIGGER full');
        await correct(first);
        expect(await titleOf(first.conversationId), 'Espaces');
      });
    });

    test('an answer that is not complete gives no title', () async {
      server
        ..answer([textBlock('Début')], stop: 'max_tokens')
        ..answer([textBlock('Oui.')])
        ..title('Titre');
      final ids = await ask('Q1');
      expect(server.titleRequests, isEmpty);
      await ask('Q2', to: ids.conversationId);
      expect('${server.titleRequests.single['messages']}', contains('Q2'));
      expect(await titleOf(ids.conversationId), 'Titre');
    });

    test('chosen by the user while it is written: kept', () async {
      server.answer([textBlock('R')]);
      late String id;
      server.titleReplies.add(() async {
        await chats.renameConversation(id, 'Le mien');
        return http.StreamedResponse(
          Stream.fromIterable(claudeEvents([textBlock('De l’IA')]).map(sse)),
          200,
        );
      });
      final ids = await engine.ask('Q');
      id = ids.conversationId;
      await engine.whenIdle(id);
      await pumpEventQueue(times: 200);
      expect(await titleOf(id), 'Le mien');
    });

    test(
      'conversation deleted while it is written: its cost is kept',
      () async {
        server.answer([textBlock('R')]);
        late String id;
        server.titleReplies.add(() async {
          await chats.deleteConversation(id);
          return http.StreamedResponse(
            Stream.fromIterable(claudeEvents([textBlock('De l’IA')]).map(sse)),
            200,
          );
        });
        final ids = await engine.ask('Q');
        id = ids.conversationId;
        await engine.whenIdle(id);
        await pumpEventQueue(times: 200);
        expect(await chats.getConversation(id), isNull);
        expect(await expenseCount(), 2);
      },
    );
  });

  group('summary', () {
    test('at the limit: not yet', () async {
      final id = await conversation(
        5,
        usage: {
          ...defaultUsage,
          'cache_read_input_tokens': 50000 - 10 - 200 - 40,
        },
      );
      server.answer([textBlock('R6')]);
      await ask('Q6', to: id);
      expect(server.requests, hasLength(6));
    });

    test('the exact request: the previous one, longer, so that the cache is '
        'used; then a new history', () async {
      final id = await conversation(5);
      server
        ..answer([thinking('x'), textBlock('**Buts** : apprendre.')])
        ..answer([textBlock('R6')]);
      final ids = await ask('Q6', to: id);
      expect(server.requests, hasLength(7));

      final before = server.requests[4];
      final summary = server.requests[5];
      Map<String, Object?> start(Map<String, Object?> body) => {...body}
        ..remove('messages')
        ..remove('max_tokens');
      expect(jsonEncode(start(summary)), jsonEncode(start(before)));
      expect(summary['max_tokens'], 16000);
      expect(summary.containsKey('tool_choice'), isFalse);
      final sent = server.messages[5];
      expect(jsonEncode(sent.take(9).toList()), jsonEncode(server.messages[4]));
      // The last answer as received, with its thinking, then the request; the
      // new question is not in it.
      expect(sent[9], {
        'role': 'assistant',
        'content': [thinking('s5'), textBlock('R5')],
      });
      expect(sent, hasLength(11));
      final prompt = (await readAsset('assets/prompts/chat_summary.md')).trim();
      expect(
        sent.last,
        user(
          '<note_app>\n${prompt.replaceFirst('{derniers_echanges}', 'Seul le '
              'texte des 3 derniers échanges te sera redonné : ne le recopie '
              'pas, mais garde ce que tu as lu dans les documents pour y '
              'répondre.')}\n</note_app>',
        ),
      );

      // The new history: same instructions and tools, no old thinking.
      expect(jsonEncode(start(server.requests[6])), jsonEncode(start(before)));
      final next = server.messages[6];
      expect(textOf(next.first), startsWith('<note_app>Le début'));
      expect(
        textOf(next.first),
        endsWith('<resume>\n**Buts** : apprendre.\n</resume>'),
      );
      expect(next.skip(1), [
        user('Q3'), assistant('R3'), //
        user('Q4'), assistant('R4'),
        user('Q5'), assistant('R5'),
        user('Q6'),
      ]);

      // Everything stays readable; the summary is on the last message it covers.
      final messages = await messagesOf(id);
      expect(messages.map((m) => m.text), [
        for (var i = 1; i <= 6; i++) ...['Q$i', 'R$i'],
      ]);
      expect(
        [
          for (final (i, m) in messages.indexed)
            if (m.summary != null) i,
        ],
        [3],
      );
      expect(messages.last.id, ids.answerId);
      // Its cost: in the conversation, not in the answer.
      expect(messages.last.usage, hasLength(1));
      expect((await chats.getConversation(id))!.usage, hasLength(1));
      expect(await expenseCount(), 7);
    });

    test('then another question, a retry, and a second summary', () async {
      final id = await conversation(5);
      server
        ..answer([textBlock('Résumé 1')])
        ..cut(claudeEvents([textBlock('Début')]), 4)
        // The retry: no other summary.
        ..answer([thinking('t6'), textBlock('R6')])
        ..answer([thinking('t7'), textBlock('R7')], usage: long)
        ..answer([textBlock('Résumé 2')])
        ..answer([textBlock('R8')]);
      final sixth = await ask('Q6', to: id);
      expect((await messagesOf(id)).last.state, AnswerState.interrupted);
      expect(await engine.retry(id, sixth.answerId), isTrue);
      await engine.whenIdle(id);
      expect(server.messages[7], server.messages[6]);

      await ask('Q7', to: id);
      // Only longer: the cache is used, and the thinking is given back.
      expect(server.messages[8].take(8), server.messages[7]);
      expect(server.messages[8], hasLength(10));

      await ask('Q8', to: id);
      expect(server.requests, hasLength(11));
      // The second summary reads the first one.
      expect(textOf(server.messages[9].first), contains('Résumé 1'));
      expect(server.messages[9].take(10), server.messages[8]);
      final last = server.messages[10];
      expect(textOf(last.first), contains('Résumé 2'));
      expect(textOf(last.first), isNot(contains('Résumé 1')));
      expect(last.skip(1), [
        user('Q5'), assistant('R5'), //
        user('Q6'), assistant('R6'),
        user('Q7'), assistant('R7'),
        user('Q8'),
      ]);
      expect(
        [
          for (final (i, m) in (await messagesOf(id)).indexed)
            if (m.summary != null) i,
        ],
        [3, 7],
      );
    });

    test('a single long exchange: all of it is summarized', () async {
      final id = await conversation(1);
      server
        ..answer([textBlock('Résumé')])
        ..answer([textBlock('R2')])
        ..answer([textBlock('R3')]);
      await ask('Q2', to: id);
      expect(textOf(server.messages[1].last), contains('ta dernière réponse'));
      expect(server.messages[2], hasLength(2));
      expect(server.messages[2].last, user('Q2'));
      await ask('Q3', to: id);
      expect(server.messages[3], hasLength(4));
    });

    test('the kept exchanges are given with their photos, and the attached '
        'card is left to the summary', () async {
      server.answer([textBlock('R1')]);
      final id = (await ask(
        'Q1',
        card: const AttachedCard(
          cardId: null,
          context: '',
          front: 'Recto',
          back: 'Verso',
          courseId: null,
          courseTitle: 'Groupes',
        ),
      )).conversationId;
      server
        ..answer([textBlock('R2')], usage: long)
        ..answer([textBlock('Résumé')])
        ..answer([textBlock('R3')]);
      await ask('Q2', to: id, photos: [photo]);
      await ask('Q3', to: id);
      final kept = server.messages.last;
      expect(kept, hasLength(4));
      expect('${kept[1]['content']}', contains('data: AQID'));
      expect('$kept', isNot(contains('Recto')));
      expect('${server.messages[2]}', contains('Recto'));
    });

    for (final (name, fail) in [
      ('no network', (FakeClaudeServer s) => s.fail(http.ClientException(''))),
      ('server error', (FakeClaudeServer s) => s.error(500, 'x')),
      ('empty', (FakeClaudeServer s) => s.answer([thinking('x')])),
      (
        'too long',
        (FakeClaudeServer s) => s.answer([textBlock('x')], stop: 'max_tokens'),
      ),
      (
        'it searches instead',
        (FakeClaudeServer s) => s.answer([
          toolUse('a', 'search_library', {'query': 'x'}),
        ], stop: 'tool_use'),
      ),
    ]) {
      test(
        'it fails ($name): the question is sent with the whole history',
        () async {
          final id = await conversation(5);
          fail(server);
          server.answer([textBlock('R6')]);
          await ask('Q6', to: id);
          expect(server.requests, hasLength(7));
          expect(server.messages.last, hasLength(11));
          expect(
            server.messages.last.take(9).map(jsonEncode),
            server.messages[4].map(jsonEncode),
          );
          final messages = await messagesOf(id);
          expect(messages.last.state, AnswerState.complete);
          expect(messages.last.error, isNull);
          expect(messages.where((m) => m.summary != null), isEmpty);
        },
      );
    }

    test('stopped: the question is not sent; "Réessayer" summarizes', () async {
      final id = await conversation(5);
      final reply = server.open();
      final ids = await engine.ask('Q6', conversationId: id);
      await pumpEventQueue(times: 200);
      expect(engine.statusOf(id), isA<ChatSummarizing>());
      reply.add(sse(claudeEvents([textBlock('Résumé')]).first));
      await pumpEventQueue();
      engine.stop(id);
      await engine.whenIdle(id);
      expect(server.requests, hasLength(6));
      var messages = await messagesOf(id);
      expect(messages.last.state, AnswerState.stopped);
      expect(messages.last.text, isEmpty);
      expect(messages.where((m) => m.summary != null), isEmpty);
      // What was read is billed.
      expect((await chats.getConversation(id))!.usage, hasLength(1));

      server
        ..answer([textBlock('Résumé')])
        ..answer([textBlock('R6')]);
      expect(await engine.retry(id, ids.answerId), isTrue);
      await engine.whenIdle(id);
      messages = await messagesOf(id);
      expect(messages.last.text, 'R6');
      expect(server.messages.last.last, user('Q6'));
    });

    test(
      'conversation deleted during the summary: nothing else is sent',
      () async {
        final id = await conversation(5);
        final reply = server.open();
        await engine.ask('Q6', conversationId: id);
        await pumpEventQueue(times: 200);
        reply.add(sse(claudeEvents([textBlock('Résumé')]).first));
        await pumpEventQueue();
        await chats.deleteConversation(id);
        await engine.whenIdle(id);
        expect(server.requests, hasLength(6));
        expect(await chats.getConversation(id), isNull);
        expect(await expenseCount(), 6);
      },
    );

    test('history lost after a summary (backup restored, refused): made again '
        'from the summary', () async {
      for (final count in [1, 5]) {
        final id = await conversation(count);
        server
          ..answer([textBlock('Résumé $count')])
          ..answer([textBlock('R')]);
        await ask('Q', to: id);
        await chats.clearHistory(id);
        server.answer([textBlock('Suite')]);
        await ask('Encore', to: id);
        final messages = server.messages.last;
        expect(textOf(messages.first), contains('Résumé $count'));
        expect(messages.last, user('Encore'));
        expect(
          '$messages',
          count == 1 ? isNot(contains('Q1')) : contains('Q4'),
        );
      }
    });

    test('refused just after a summary: the retry still has it', () async {
      final id = await conversation(1);
      server
        ..answer([textBlock('Résumé')])
        ..error(413, 'x', type: 'request_too_large');
      final ids = await ask('Q2', to: id);
      expect((await messagesOf(id)).last.error!.kind, AiErrorKind.tooLarge);
      server.answer([textBlock('R2')]);
      expect(await engine.retry(id, ids.answerId), isTrue);
      await engine.whenIdle(id);
      expect(textOf(server.messages.last.first), contains('Résumé'));
      expect(server.messages.last.last, user('Q2'));
    });
  });

  group('a corrected question', () {
    test('the AI receives the start unchanged, and nothing of the rest; what '
        'was paid is kept', () async {
      final id = await conversation(3, usage: defaultUsage);
      final before = await messagesOf(id);
      final second = before[2];
      server
        ..answer([thinking('n'), textBlock('R2 bis')])
        ..answer([textBlock('R3 bis')]);
      await ask('Q2 bis', to: id, replacing: second.id);
      // Same start as the request of Q2: the cache and the thinking are kept.
      expect(server.messages[3].take(2), server.messages[1].take(2));
      expect(server.messages[3].skip(2), [user('Q2 bis')]);
      await ask('Q3 bis', to: id);
      expect(server.messages[4].take(3), server.messages[3]);
      expect(server.messages[4], hasLength(5));

      final after = await messagesOf(id);
      expect(after.map((m) => m.text), [
        'Q1', 'R1', 'Q2 bis', 'R2 bis', 'Q3 bis', 'R3 bis', //
      ]);
      expect(after.first.id, before.first.id);
      expect((await chats.getConversation(id))!.usage, hasLength(2));
      expect(await expenseCount(), 5);
    });

    test('the first one: a new history, with its card again', () async {
      final card = AttachedCard(
        cardId: null,
        context: 'Contexte',
        front: 'Recto',
        back: 'Verso',
        courseId: null,
        courseTitle: 'Suites',
      );
      server
        ..answer([textBlock('R1')])
        ..answer([textBlock('R1 bis')]);
      final ids = await ask('Q1', card: card);
      await ask('Q1 bis', to: ids.conversationId, replacing: ids.questionId);
      expect(server.messages[1], hasLength(1));
      expect(textOf(server.messages[1].single), contains('Recto'));
      expect(textOf(server.messages[1].single), endsWith('Q1 bis'));
    });

    for (final (name, position, expected) in [
      (
        'the one that led to the summary',
        10,
        ['Q3', 'R3', 'Q4', 'R4', 'Q5', 'R5'],
      ),
      ('a kept one', 8, ['Q3', 'R3', 'Q4', 'R4']),
      ('the first kept one', 4, <String>[]),
      ('a later one', 12, ['Q3', 'R3', 'Q4', 'R4', 'Q5', 'R5', 'Q6', 'R6']),
    ]) {
      test('after a summary, $name: the AI still has the summary', () async {
        final id = await conversation(5);
        server
          ..answer([textBlock('Résumé 1')])
          ..answer([textBlock('R6')])
          ..answer([textBlock('R7')])
          ..answer([textBlock('Nouvelle')]);
        await ask('Q6', to: id);
        await ask('Q7', to: id);
        final question = (await messagesOf(id))[position];
        await ask('Corrigée', to: id, replacing: question.id);
        final sent = server.messages.last;
        expect(textOf(sent.first), contains('Résumé 1'));
        expect(
          [for (final m in sent.skip(1)) textOf(m)],
          [...expected, 'Corrigée'],
        );
      });
    }

    test('before a summary: the summary is gone with what it told', () async {
      final id = await conversation(5);
      server
        ..answer([textBlock('Résumé 1')])
        ..answer([textBlock('R6')])
        ..answer([textBlock('R2 bis')]);
      await ask('Q6', to: id);
      final second = (await messagesOf(id))[2];
      await ask('Q2 bis', to: id, replacing: second.id);
      expect(server.messages.last, [
        user('Q1'),
        assistant('R1'),
        user('Q2 bis'),
      ]);
      expect((await messagesOf(id)).where((m) => m.summary != null), isEmpty);
    });

    test('its photos are replaced, and a missing question changes '
        'nothing', () async {
      server
        ..answer([textBlock('R1')])
        ..answer([textBlock('R1 bis')]);
      final ids = await ask('Q1', photos: [photo, photo]);
      final id = ids.conversationId;
      final old = (await messagesOf(id)).first.photos;
      await ask('Q1', to: id, photos: [photo], replacing: ids.questionId);
      final [question, _] = await messagesOf(id);
      expect(question.photos, hasLength(1));
      for (final path in old) {
        await expectLater(
          chats.readPhoto(path),
          throwsA(isA<FileSystemException>()),
        );
      }
      await chats.readPhoto(question.photos.single);

      await expectLater(
        ask('Q', to: id, replacing: ids.questionId),
        throwsStateError,
      );
      expect((await messagesOf(id)).map((m) => m.text), ['Q1', 'R1 bis']);
      expect(engine.statusOf(id), isNull);
    });
  });

  group('with the fake AI', () {
    setUp(() => service = const FakeChatService(delay: Duration.zero));

    test('title, or none', () async {
      for (final (text, photos, title) in [
        ('la suite monotone, c’est quoi ?', 0, 'La suite monotone c’est'),
        ('', 1, 'Exercice en photo'),
        ('Corrige cet exercice', 2, 'Corrige cet exercice'),
        ('Sans titre', 0, null),
      ]) {
        final ids = await ask(text, photos: List.filled(photos, photo));
        expect(await titleOf(ids.conversationId), title);
      }
    });

    test(
      '"longue conversation" gives a summary before the next question',
      () async {
        final ids = await ask('Bonjour, longue conversation');
        final id = ids.conversationId;
        await ask('Merci', to: id);
        final messages = await messagesOf(id);
        expect(messages[1].summary, startsWith('**Résumé d’exemple**'));
        await ask('Bonjour', to: id);
        expect(
          (await messagesOf(id)).where((m) => m.summary != null).length,
          1,
        );

        final other = await ask('Bonjour, longue conversation, sans résumé');
        await ask('Merci', to: other.conversationId);
        final kept = await messagesOf(other.conversationId);
        expect(kept.where((m) => m.summary != null), isEmpty);
        expect(kept.last.text, startsWith('Avec plaisir'));
      },
    );

    test('a photo is answered, and a missing one is not an error', () async {
      final ids = await ask('', photos: [photo, photo]);
      final messages = await messagesOf(ids.conversationId);
      expect(messages.last.text, startsWith('Vos 2 photos sont bien arrivées'));
      File('${folder.path}/conversations/${messages.first.photos.first}')
          .deleteSync();
      await ask('Merci', to: ids.conversationId);
      expect(
        (await messagesOf(ids.conversationId)).last.state,
        AnswerState.complete,
      );
    });
  });

  test('the instructions are the same for an answer and a summary', () async {
    final id = await conversation(1);
    server
      ..answer([textBlock('Résumé')])
      ..answer([textBlock('R2')]);
    await ask('Q2', to: id);
    final prompt = await buildChatPrompt(readAsset);
    for (final request in server.requests) {
      expect(((request['system'] as List).single as Map)['text'], prompt);
    }
  });
}
