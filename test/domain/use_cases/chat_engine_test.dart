import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:big_brain/data/repositories/chat_repository.dart';
import 'package:big_brain/data/repositories/course_repository.dart';
import 'package:big_brain/data/repositories/generation_repository.dart';
import 'package:big_brain/data/repositories/card_repository.dart';
import 'package:big_brain/data/repositories/subject_repository.dart';
import 'package:big_brain/data/services/ai/chat_service.dart';
import 'package:big_brain/data/services/ai/claude_chat_service.dart';
import 'package:big_brain/data/services/ai/fake_chat_service.dart';
import 'package:big_brain/data/services/database/app_database.dart';
import 'package:big_brain/data/services/files/generation_files.dart';
import 'package:big_brain/domain/models/ai_exception.dart';
import 'package:big_brain/domain/models/ai_provider.dart';
import 'package:big_brain/domain/models/ai_request.dart';
import 'package:big_brain/domain/models/ai_usage.dart';
import 'package:big_brain/domain/models/chat_history_entry.dart';
import 'package:big_brain/domain/models/chat_message.dart';
import 'package:big_brain/domain/models/conversation.dart';
import 'package:big_brain/domain/use_cases/chat_engine.dart';
import 'package:big_brain/domain/use_cases/library_tools.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import '../../helpers/chat_server.dart';
import '../../helpers/test_ai.dart';
import '../../helpers/test_files.dart';

/// The whole chat, from the question to the exact body sent to Claude: only the
/// network is replaced.
void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  late Directory folder;
  late AppDatabase db;
  late ChatRepository chats;
  late CourseRepository courses;
  late ChatEngine engine;
  late FakeClaudeServer server;
  late ChatService service;
  late int courseId;

  /// Opens the app: everything is new, except the files on the disk.
  Future<void> open() async {
    db = AppDatabase(NativeDatabase(File('${folder.path}/db.sqlite')));
    chats = ChatRepository(
      db: db,
      files: GenerationFiles(() async => folder, folder: 'conversations'),
      saveInterval: const Duration(milliseconds: 5),
    );
    courses = CourseRepository(db);
    await chats.markInterruptedAnswers();
    engine = ChatEngine(
      chats: chats,
      tools: LibraryTools(courses: courses, subjects: SubjectRepository(db)),
      chooseService: () async => service,
      loadPrompt: readAsset,
    );
  }

  setUp(() async {
    folder = Directory.systemTemp.createTempSync('chat_engine');
    server = FakeClaudeServer();
    service = ClaudeChatService(
      client: server.client,
      readKey: () async => testKey,
      wait: (_) async {},
    );
    await open();
    final subject = await SubjectRepository(db).addSubject('Algèbre');
    courseId = await courses.addCourse(
      subjectId: subject,
      title: 'Groupes',
      content: '# Groupes\n\n## Noyau\n\nLe noyau est un sous-groupe.',
    );
  });
  tearDown(() async {
    await db.close();
    folder.deleteSync(recursive: true);
  });

  Map<String, Object?> search(String id, [String query = 'noyau']) =>
      toolUse(id, 'search_library', {'query': query});
  Map<String, Object?> read(String id, [int? document]) =>
      toolUse(id, 'read_document', {'document_id': document ?? courseId});

  /// Waits for the end of the answer.
  Future<NewQuestion> ask(
    String text, {
    String? to,
    AttachedCard? card,
    List<AiFile> photos = const [],
  }) async {
    final ids = await engine.ask(
      text,
      conversationId: to,
      card: card,
      photos: photos,
    );
    await engine.whenIdle(ids.conversationId);
    return ids;
  }

  Future<ChatMessage> answerOf(NewQuestion ids) async =>
      (await chats.getMessages(ids.conversationId))
          .singleWhere((m) => m.id == ids.answerId);

  Future<List<Map<String, Object?>>> historyOf(NewQuestion ids) async => [
    for (final entry in await chats.getHistory(ids.conversationId))
      jsonDecode(entry.content) as Map<String, Object?>,
  ];

  Map<String, Object?> user(String text) => {
    'role': 'user',
    'content': [textBlock(text)],
  };
  Map<String, Object?> assistant(List<Map<String, Object?>> blocks) => {
    'role': 'assistant',
    'content': blocks,
  };
  String lastText(int request) =>
      ((server.messages[request].last['content'] as List).last as Map)['text']
          as String;

  /// Each request must start with the whole previous one, except for the
  /// "tool_choice" of the last round.
  void expectAppendOnly() {
    String prefix(Map<String, Object?> request) => jsonEncode(
      {...request}
        ..remove('messages')
        ..remove('tool_choice'),
    );
    for (var i = 1; i < server.requests.length; i++) {
      expect(prefix(server.requests[i]), prefix(server.requests[i - 1]));
      final before = server.messages[i - 1].map(jsonEncode).toList();
      final after = server.messages[i].map(jsonEncode).toList();
      expect(after.take(before.length), before, reason: 'request $i');
    }
  }

  /// Every tool call has its result in the next message, and no other result
  /// exists.
  void expectValid(List<Map<String, Object?>> messages) {
    List<Object?> ids(Map<String, Object?>? message, String type, String id) =>
        [
          for (final block in message?['content'] as List? ?? const [])
            if ((block as Map)['type'] == type) block[id],
        ];
    expect(messages.first['role'], 'user');
    expect(messages.last['role'], 'user');
    for (final (index, message) in messages.indexed) {
      expect(message['content'], isNotEmpty);
      expect(
        ids(message, 'tool_use', 'id'),
        ids(messages.elementAtOrNull(index + 1), 'tool_result', 'tool_use_id'),
      );
    }
  }

  tearDown(() => server.messages.forEach(expectValid));

  test('two questions with tools: everything is replayed as received, and '
      'the requests only get longer', () async {
    final first = [thinking('s1'), search('a')];
    final second = [thinking('s2'), textBlock('Je lis.'), read('b')];
    final third = [thinking('s3'), textBlock('Voilà.')];
    final fourth = [thinking('s4'), textBlock('Oui.')];
    server
      ..answer(first, stop: 'tool_use')
      ..answer(second, stop: 'tool_use')
      ..answer(third)
      ..answer(fourth);
    final ids = await ask('Le noyau ?');
    final next = await ask('Et après ?', to: ids.conversationId);

    expect(server.requests, hasLength(4));
    expectAppendOnly();
    final messages = server.messages.last;
    expect(messages.map((m) => m['role']), [
      'user', 'assistant', 'user', 'assistant', 'user', 'assistant', 'user', //
    ]);
    expect(messages[0], user('Le noyau ?'));
    // Byte for byte.
    expect(jsonEncode(messages[1]), jsonEncode(assistant(first)));
    expect(jsonEncode(messages[3]), jsonEncode(assistant(second)));
    expect(jsonEncode(messages[5]), jsonEncode(assistant(third)));
    expect(messages[6], user('Et après ?'));
    expect('${messages[2]}', contains('[id $courseId] Groupes'));
    expect('${messages[4]}', contains('Le noyau est un sous-groupe.'));

    final answer = await answerOf(ids);
    expect(answer.state, AnswerState.complete);
    expect(answer.text, 'Je lis.\n\nVoilà.');
    expect(answer.documents.map((d) => (d.courseId, d.title)), [
      (courseId, 'Groupes'),
    ]);
    expect(answer.usage, hasLength(3));
    expect((await answerOf(next)).usage, hasLength(1));
    expect(
      ChatEngine.contextTokens(await chats.getMessages(ids.conversationId)),
      10 + 200 + 3000 + 40,
    );
  });

  test('the expenses have the cache tokens', () async {
    server.answer([textBlock('Oui.')]);
    await ask('?');
    final generations = GenerationRepository(
      db: db,
      files: GenerationFiles(() async => folder),
      courses: courses,
      cards: CardRepository(db),
    );
    final [expense] = await generations.watchExpenses().first;
    expect((expense.cacheWriteTokens, expense.cacheReadTokens), (200, 3000));
  });

  test('parallel tools: all the results in one message, a failure marked; a '
      'document read twice is given once to the screen', () async {
    server
      ..answer([
        search('a'),
        read('b'),
        read('c', 999),
        toolUse('d', 'delete_all', {}),
        read('e'),
      ], stop: 'tool_use')
      ..answer([textBlock('Oui.')]);
    final ids = await ask('?');
    final results = server.messages.last.last['content'] as List;
    expect(results.map((r) => (r as Map)['tool_use_id']), [
      'a', 'b', 'c', 'd', 'e', //
    ]);
    expect(results.map((r) => (r as Map)['is_error']), [
      null, null, true, true, null, //
    ]);
    expect((await answerOf(ids)).documents, hasLength(1));
  });

  test('too many tools at once: the last ones are not run', () async {
    server
      ..answer([for (var i = 0; i < 9; i++) search('$i')], stop: 'tool_use')
      ..answer([textBlock('Oui.')]);
    await ask('?');
    final results = server.messages.last.last['content'] as List;
    expect(results.where((r) => (r as Map)['is_error'] == true), hasLength(3));
  });

  test('after 6 rounds of tools, the AI must answer', () async {
    for (var i = 0; i < 6; i++) {
      server.answer([thinking('$i'), search('$i')], stop: 'tool_use');
    }
    server
      ..answer([textBlock('Avec ce que j’ai.')])
      ..answer([textBlock('Suite.')]);
    final ids = await ask('?');
    expect(server.requests, hasLength(7));
    expect((await answerOf(ids)).state, AnswerState.complete);
    expect(server.requests.map((r) => r['tool_choice']), [
      ...List.filled(6, null),
      {'type': 'none'},
    ]);
    // Inside the last result: a text after the results can make the AI end its
    // turn without a word.
    final last = server.messages[6].last['content'] as List;
    expect(last.map((block) => (block as Map)['type']), ['tool_result']);
    expect(
      (last.single as Map)['content'],
      allOf(
        contains('</resultats>'),
        contains('<note_app>Limite de recherches'),
      ),
    );

    // The next question can search again.
    await ask('Et ?', to: ids.conversationId);
    expect(server.requests.last['tool_choice'], isNull);
    expectAppendOnly();
  });

  test('empty lines before a tool are not sent back', () async {
    server
      ..answer([textBlock('\n\n'), search('a')], stop: 'tool_use')
      ..answer([textBlock('Oui.')]);
    final ids = await ask('?');
    expect(server.messages.last[1], assistant([search('a')]));
    expect((await answerOf(ids)).text, 'Oui.');
  });

  test('status: thinking, searching, reading, writing, then nothing', () async {
    server
      ..answer([search('a', 'noyau')], stop: 'tool_use')
      ..answer([read('b')], stop: 'tool_use')
      ..answer([textBlock('Un texte.')]);
    final seen = <String>[];
    final ids = await engine.ask('?');
    final following = engine
        .watchStatus(ids.conversationId)
        .listen(
          (status) => seen.add(switch (status) {
            null => '-',
            ChatThinking() => 'thinking',
            ChatSummarizing() => 'summarizing',
            ChatSearching(:final words) => 'search $words',
            ChatReading(:final title) => 'read $title',
            ChatWriting() => 'writing',
          }),
        );
    await engine.whenIdle(ids.conversationId);
    await pumpEventQueue();
    await following.cancel();
    final changes = [
      for (final (i, s) in seen.indexed)
        if (i == 0 || seen[i - 1] != s) s,
    ];
    expect(changes, [
      'thinking',
      'search noyau',
      'thinking',
      'read Groupes',
      'thinking',
      'writing',
      '-',
    ]);
    expect(seen.where((s) => s == 'writing'), hasLength(1));
    expect(engine.statusOf(ids.conversationId), isNull);
  });

  group('reasons to stop', () {
    for (final (stop, kind, text) in [
      ('refusal', AiErrorKind.refused, ''),
      ('max_tokens', AiErrorKind.truncated, 'Début'),
      ('model_context_window_exceeded', AiErrorKind.tooLarge, 'Début'),
      ('new_reason', AiErrorKind.unexpected, 'Début'),
    ]) {
      test(stop, () async {
        // The unfinished call is not run.
        server.answer([textBlock('Début'), read('a')], stop: stop);
        final ids = await ask('?');
        final answer = await answerOf(ids);
        expect(answer.state, AnswerState.failed);
        expect(answer.error!.kind, kind);
        expect(answer.text, text);
        expect(answer.usage, hasLength(1));
        expect(answer.documents, isEmpty);
        expect(server.requests, hasLength(1));

        // The next question tells what happened.
        server.answer([textBlock('Oui.')]);
        final next = await ask('Et ?', to: ids.conversationId);
        expect((await answerOf(next)).state, AnswerState.complete);
        expect(lastText(1), startsWith('<note_app>'));
        expect(lastText(1), endsWith('</note_app>\n\nEt ?'));
        expect(
          lastText(1),
          contains(
            text.isEmpty
                ? 'contrôle de sécurité'
                : '<reponse_partielle>\nDébut\n</reponse_partielle>',
          ),
        );
      });
    }

    test('an empty answer is an error', () async {
      server.answer([thinking('s')]);
      final ids = await ask('?');
      expect((await answerOf(ids)).error!.kind, AiErrorKind.badAnswer);
    });

    test('an empty answer after 6 rounds of tools: what was read stays for the '
        'next question', () async {
      for (var i = 0; i < ChatEngine.maxToolRounds; i++) {
        server.answer([thinking('s$i'), search('t$i')], stop: 'tool_use');
      }
      server
        ..answer([])
        ..answer([textBlock('Voilà.')])
        ..answer([textBlock('Oui.')]);
      final ids = await ask('Q1');
      final answer = await answerOf(ids);
      expect(answer.state, AnswerState.failed);
      expect(answer.error!.detail, 'empty answer');
      // The question, then each call with its results.
      expect(await historyOf(ids), hasLength(1 + 2 * ChatEngine.maxToolRounds));

      await ask('Q2', to: ids.conversationId);
      await ask('Q3', to: ids.conversationId);
      // expectValid checks each request.
      expectAppendOnly();
      expect(lastText(7), contains('Ta réponse précédente a échoué'));
      expect(lastText(7), endsWith('Q2'));
      expect((await chats.getMessages(ids.conversationId)).last.text, 'Oui.');
    });

    test('an empty answer, then a retry: the same question alone', () async {
      server
        ..answer([thinking('s'), search('a')], stop: 'tool_use')
        ..answer([])
        ..answer([textBlock('Voilà.')]);
      final ids = await ask('Q');
      expect(await engine.retry(ids.conversationId, ids.answerId), isTrue);
      await engine.whenIdle(ids.conversationId);
      expect(server.messages.last, server.messages.first);
      expect((await answerOf(ids)).text, 'Voilà.');
    });
  });

  group('cut', () {
    test('before the answer: no connection', () async {
      server.fail(http.ClientException('no network'));
      final ids = await ask('?');
      final answer = await answerOf(ids);
      expect(answer.state, AnswerState.failed);
      expect(answer.error!.kind, AiErrorKind.network);
      expect(answer.usage, isEmpty);
      expect(server.bodies, hasLength(1));
    });

    test('before the text', () async {
      server.cut(claudeEvents([textBlock('Oui.')]), 2);
      final ids = await ask('?');
      final answer = await answerOf(ids);
      expect(answer.state, AnswerState.interrupted);
      expect(answer.error, isNull);
      expect(answer.text, '');
      expect(answer.usage, hasLength(1));
      expect(server.bodies, hasLength(1));
    });

    test(
      'in the middle of the text: it is kept, and its cost is close',
      () async {
        final text = 'a' * 600;
        final events = claudeEvents([textBlock(text)]);
        server.cut(events, 4, error: http.ClientException('reset'));
        final ids = await ask('?');
        final answer = await answerOf(ids);
        expect(answer.state, AnswerState.interrupted);
        expect(answer.text, 'a' * 300);
        expect(answer.usage.single.outputTokens, 100);
        expect(answer.usage.single.isEstimated, isTrue);
        expect(answer.usage.single.cacheReadTokens, 3000);
        expect(server.bodies, hasLength(1));
      },
    );

    test('between two rounds: what was done is kept', () async {
      server
        ..answer([thinking('s'), read('a')], stop: 'tool_use')
        ..fail(http.ClientException('no network'));
      final ids = await ask('Q1');
      final answer = await answerOf(ids);
      expect(answer.state, AnswerState.interrupted);
      expect(answer.documents, hasLength(1));

      server.answer([textBlock('Oui.')]);
      await ask('Q2', to: ids.conversationId);
      expectAppendOnly();
      expect(server.messages.last.map((m) => m['role']), [
        'user', 'assistant', 'user', 'user', //
      ]);
      expect(lastText(2), contains('a été coupée'));
      expect(lastText(2), contains('Il n’en a rien vu'));
    });

    test(
      'the server gives up in the middle: an error, never a new call',
      () async {
        server.events([
          ...claudeEvents([textBlock('Début')]).take(4),
          {
            'type': 'error',
            'error': {'type': 'overloaded_error', 'message': 'x'},
          },
        ]);
        final ids = await ask('?');
        final answer = await answerOf(ids);
        expect(answer.state, AnswerState.failed);
        expect(answer.error!.kind, AiErrorKind.overloaded);
        expect(answer.text, 'Dé');
        expect(server.bodies, hasLength(1));
      },
    );
  });

  group('stop', () {
    test('in the text: it is kept, and the next question tells it', () async {
      final network = server.open();
      final ids = await engine.ask('Q1');
      for (final event in claudeEvents([textBlock('Bonjour à tous')]).take(4)) {
        network.add(sse(event));
      }
      while (engine.statusOf(ids.conversationId) is! ChatWriting) {
        await pumpEventQueue();
      }
      engine
        ..stop(ids.conversationId)
        ..stop(ids.conversationId);
      await engine.whenIdle(ids.conversationId);
      // A late piece changes nothing.
      network.add(sse(claudeEvents([textBlock('Bonjour à tous')])[4]));
      await pumpEventQueue();
      final answer = await answerOf(ids);
      expect(answer.state, AnswerState.stopped);
      expect(answer.text, 'Bonjour');
      expect(answer.usage, hasLength(1));

      server.answer([textBlock('Oui.')]);
      await ask('Q2', to: ids.conversationId);
      expectAppendOnly();
      expect(server.messages.last, [
        user('Q1'),
        user(
          '<note_app>L’étudiant a arrêté ta réponse précédente. Voici tout ce '
          'qu’il en a vu :\n<reponse_partielle>\nBonjour\n'
          '</reponse_partielle></note_app>\n\nQ2',
        ),
      ]);
    });

    test('before anything arrives: does not wait for the network', () async {
      server.replies.add(() => Completer<http.StreamedResponse>().future);
      final ids = await engine.ask('?');
      while (server.bodies.isEmpty) {
        await pumpEventQueue();
      }
      engine.stop(ids.conversationId);
      await engine.whenIdle(ids.conversationId);
      expect((await answerOf(ids)).state, AnswerState.stopped);
    });

    test('at once: nothing is sent', () async {
      final ids = await engine.ask('?');
      engine.stop(ids.conversationId);
      await engine.whenIdle(ids.conversationId);
      expect((await answerOf(ids)).state, AnswerState.stopped);
      expect(server.bodies, isEmpty);
    });

    test('nothing in progress: does nothing', () => engine.stop('unknown'));
  });

  group('one answer at a time', () {
    test('in a conversation; another one can answer meanwhile', () async {
      final network = server.open();
      final ids = await engine.ask('Q1');
      while (server.bodies.isEmpty) {
        await pumpEventQueue();
      }
      await expectLater(
        engine.ask('Q2', conversationId: ids.conversationId),
        throwsA(isA<AnswerInProgressException>()),
      );
      expect(await engine.retry(ids.conversationId, ids.answerId), isFalse);
      expect(await chats.getMessages(ids.conversationId), hasLength(2));

      server.answer([textBlock('Autre.')]);
      final other = await ask('Autre question');
      expect((await answerOf(other)).text, 'Autre.');
      engine.stop(ids.conversationId);
      await engine.whenIdle(ids.conversationId);
      await network.close();
    });

    test('a double tap on "send"', () async {
      server
        ..answer([textBlock('Un.')])
        ..answer([textBlock('Deux.')]);
      final ids = await ask('Q1');
      final results = await Future.wait([
        for (var i = 0; i < 2; i++)
          engine
              .ask('Q2', conversationId: ids.conversationId)
              .then<Object>((r) => r)
              .onError((e, _) => e!),
      ]);
      await engine.whenIdle(ids.conversationId);
      expect(results.whereType<AnswerInProgressException>(), hasLength(1));
      expect(server.bodies, hasLength(2));
    });

    test('a question that cannot be saved frees the conversation', () async {
      await expectLater(
        engine.ask('?', conversationId: 'gone'),
        throwsA(isA<ConversationGoneException>()),
      );
      expect(engine.statusOf('gone'), isNull);
      expect(() => engine.ask('  '), throwsArgumentError);
    });
  });

  group('retry', () {
    test('starts again from the same question, with the same bytes', () async {
      server
        ..answer([thinking('s'), read('a')], stop: 'tool_use')
        ..cut(claudeEvents([textBlock('Début')]), 5)
        ..answer([textBlock('Complet.')]);
      final ids = await ask('?');
      expect((await answerOf(ids)).state, AnswerState.interrupted);
      expect(await engine.retry(ids.conversationId, ids.answerId), isTrue);
      await engine.whenIdle(ids.conversationId);
      expect(server.bodies.last, server.bodies.first);
      final answer = await answerOf(ids);
      expect(answer.state, AnswerState.complete);
      expect(answer.text, 'Complet.');
      expect(answer.documents, isEmpty);
      // All of it was paid for.
      expect(answer.usage, hasLength(3));
      expect(await historyOf(ids), [
        user('?'),
        assistant([textBlock('Complet.')]),
      ]);
    });

    test(
      'not for a complete answer, an older one, or an unknown one',
      () async {
        server
          ..cut(claudeEvents([textBlock('Début')]), 5)
          ..answer([textBlock('Oui.')]);
        final first = await ask('Q1');
        final second = await ask('Q2', to: first.conversationId);
        for (final id in [first.answerId, second.answerId, 'x']) {
          expect(await engine.retry(first.conversationId, id), isFalse);
        }
        expect(await engine.retry('x', 'x'), isFalse);
        expect(engine.statusOf(first.conversationId), isNull);
        expect(server.bodies, hasLength(2));
      },
    );
  });

  test('conversation deleted during the answer: stopped, but its cost is '
      'counted', () async {
    final network = server.open();
    final ids = await engine.ask('?');
    for (final event in claudeEvents([textBlock('Oui')]).take(3)) {
      network.add(sse(event));
    }
    while (server.bodies.isEmpty) {
      await pumpEventQueue();
    }
    await pumpEventQueue();
    await chats.deleteConversation(ids.conversationId);
    await engine.whenIdle(ids.conversationId);
    expect(await chats.getMessages(ids.conversationId), isEmpty);
    expect(await db.select(db.aiExpenses).get(), hasLength(1));
    expect(await db.select(db.chatHistory).get(), isEmpty);
  });

  test('app closed during the answer: nothing starts again alone, and the '
      'next question continues the same history', () async {
    server
      ..answer([textBlock('Un.')])
      ..answer([thinking('s'), read('a')], stop: 'tool_use');
    final network = server.open();
    final ids = await ask('Q1');
    final second = await engine.ask('Q2', conversationId: ids.conversationId);
    for (final event in claudeEvents([textBlock('Mi-chemin')]).take(4)) {
      network.add(sse(event));
    }
    while (server.bodies.length < 3 ||
        engine.statusOf(ids.conversationId) is! ChatWriting) {
      await pumpEventQueue();
    }
    await Future<void>.delayed(const Duration(milliseconds: 50));
    await db.close();

    await open();
    final answer = await answerOf(second);
    expect(answer.state, AnswerState.interrupted);
    expect(answer.text, 'Mi-c');
    expect(server.bodies, hasLength(3));

    server.answer([textBlock('Trois.')]);
    await ask('Q3', to: ids.conversationId);
    expectAppendOnly();
    expect(lastText(3), contains('Mi-c'));
  });

  test('app closed before the question entered the history', () async {
    server.answer([textBlock('Un.')]);
    final ids = await ask('Q1');
    await chats.addQuestion('Q2', conversationId: ids.conversationId);
    await chats.markInterruptedAnswers();
    server.answer([textBlock('Trois.')]);
    await ask('Q3', to: ids.conversationId);
    final messages = server.messages.last;
    expect(messages.take(3), [
      user('Q1'),
      assistant([textBlock('Un.')]),
      user('Q2'),
    ]);
    expect(lastText(1), endsWith('Q3'));
  });

  test('spending limit chosen by the user: the history and the photos stay, '
      'and the same question can be sent again', () async {
    final photo = AiFile(AiFileType.jpeg, Uint8List.fromList([1, 2, 3]));
    server
      ..answer([thinking('s'), textBlock('Un.')])
      ..error(
        400,
        'You have reached your specified API usage limits. You will regain '
        'access on 2027-02-01 at 00:00 UTC.',
      )
      ..answer([textBlock('Deux.')])
      ..answer([textBlock('Trois.')]);
    final ids = await ask('Q1', photos: [photo]);
    final second = await ask('Q2', to: ids.conversationId, photos: [photo]);
    final answer = await answerOf(second);
    expect(answer.state, AnswerState.failed);
    expect(answer.error!.kind, AiErrorKind.noCredit);
    expect(answer.usage, isEmpty);
    expect(server.bodies, hasLength(2));
    expect(await historyOf(second), hasLength(3));

    expect(await engine.retry(ids.conversationId, second.answerId), isTrue);
    await engine.whenIdle(ids.conversationId);
    expect(server.bodies[2], server.bodies[1]);
    await ask('Q3', to: ids.conversationId);
    expectAppendOnly();
  });

  group('new history from the messages', () {
    const refused =
        'messages.1.content.0: Invalid `signature` in `thinking` block. The '
        'block is bound to a different conversation.';

    test('the thinking is refused: one new attempt without it', () async {
      server
        ..answer([thinking('s'), read('a')], stop: 'tool_use')
        ..answer([thinking('t'), textBlock('Un.')])
        ..error(400, refused)
        ..answer([thinking('u'), textBlock('Deux.')])
        ..answer([textBlock('Trois.')]);
      final ids = await ask('Q1');
      final second = await ask('Q2', to: ids.conversationId);
      final rebuilt = [
        user('Q1'),
        assistant([textBlock('Un.')]),
        user('Q2'),
      ];
      expect(server.messages[3], rebuilt);
      expect((await answerOf(second)).state, AnswerState.complete);
      expect((await answerOf(second)).usage, hasLength(1));

      // Then it grows as usual.
      await ask('Q3', to: ids.conversationId);
      expect(server.messages[4], [
        ...rebuilt,
        assistant([thinking('u'), textBlock('Deux.')]),
        user('Q3'),
      ]);
    });

    test('refused twice: an error, not a loop', () async {
      server
        ..error(400, refused)
        ..error(400, refused);
      final ids = await ask('?');
      expect((await answerOf(ids)).error!.kind, AiErrorKind.unexpected);
      expect(server.bodies, hasLength(2));
      expect(await historyOf(ids), isEmpty);
    });

    test('another provider or model wrote it', () async {
      server.answer([textBlock('Un.')]);
      final ids = await ask('Q1');
      for (final (provider, model) in [
        (AiProvider.fake, 'claude-sonnet-5-6'),
        (AiProvider.claude, 'older'),
      ]) {
        final history = await chats.getHistory(ids.conversationId);
        await chats.clearHistory(
          ids.conversationId,
          start: [
            for (final entry in history)
              ChatHistoryEntry(
                provider: provider,
                model: model,
                content: 'unreadable',
                messageId: entry.messageId,
              ),
          ],
        );
        server.answer([textBlock('Suite.')]);
        await ask('Encore', to: ids.conversationId);
        expect(server.bodies.last, isNot(contains('unreadable')));
        expect(server.messages.last.take(2), [
          user('Q1'),
          assistant([textBlock('Un.')]),
        ]);
      }
    });

    test('after a restored backup: no history at all', () async {
      server.answer([thinking('s'), textBlock('Un.')]);
      final ids = await ask('Q1');
      await chats.clearHistory(ids.conversationId);
      server.answer([textBlock('Deux.')]);
      await ask('Q2', to: ids.conversationId);
      expect(server.messages.last, [
        user('Q1'),
        assistant([textBlock('Un.')]),
        user('Q2'),
      ]);
    });
  });

  group('photos', () {
    final photo = AiFile(AiFileType.jpeg, Uint8List.fromList([1, 2, 3]));
    const image = {
      'type': 'image',
      'source': {'type': 'base64', 'media_type': 'image/jpeg', 'data': 'AQID'},
    };

    test('sent as images before the text, the same at each call', () async {
      server
        ..answer([search('a')], stop: 'tool_use')
        ..answer([textBlock('Un.')])
        ..answer([textBlock('Deux.')]);
      final ids = await ask('Corrigez.', photos: [photo]);
      await ask('Et ?', to: ids.conversationId);
      expect(server.messages.first.single['content'], [
        image,
        textBlock('Corrigez.'),
      ]);
      expectAppendOnly();
      // The database only has the path.
      expect('${await historyOf(ids)}', isNot(contains('AQID')));
    });

    test('alone, without text', () async {
      server.answer([textBlock('Un.')]);
      await ask('', photos: [photo]);
      expect(server.messages.single.single['content'], [image]);
    });

    test('lost: a new history says it, without a paid error', () async {
      server
        ..answer([textBlock('Un.')])
        ..answer([textBlock('Deux.')]);
      final ids = await ask('Corrigez.', photos: [photo, photo]);
      final question = (await chats.getMessages(ids.conversationId)).first;
      File('${folder.path}/conversations/${question.photos.last}').deleteSync();
      final next = await ask('Et ?', to: ids.conversationId);
      expect(server.bodies, hasLength(2));
      expect((await answerOf(next)).state, AnswerState.complete);
      final [kept, text] = server.messages.last.first['content'] as List;
      expect(kept, image);
      expect((text as Map)['text'], startsWith('<note_app>1 photo(s)'));
      expect(text['text'], endsWith('Corrigez.'));
    });

    test(
      'refused by the AI: the next question does not send it again',
      () async {
        server
          ..error(413, 'too large', type: 'request_too_large')
          ..answer([textBlock('Oui.')]);
        final ids = await ask('Ceci ?', photos: [photo]);
        expect((await answerOf(ids)).error!.kind, AiErrorKind.tooLarge);
        await ask('Et ?', to: ids.conversationId);
        expect(server.bodies.last, isNot(contains('AQID')));
        expect(server.bodies.last, contains('Ceci ?'));
      },
    );
  });

  test('the attached card and its course are given with the first question '
      'only', () async {
    server
      ..answer([textBlock('Un.')])
      ..answer([textBlock('Deux.')]);
    final ids = await ask(
      'Expliquez.',
      card: AttachedCard(
        cardId: null,
        context: 'Groupes – noyau',
        front: 'Définition du noyau ?',
        back: r'$\ker f$',
        courseId: courseId,
        courseTitle: 'Groupes',
      ),
    );
    await ask('Et ?', to: ids.conversationId);
    final text = lastText(0);
    expect(text, startsWith('<fiche_jointe>\nCours : Groupes'));
    expect(text, contains(r'$\ker f$'));
    expect(text, contains('<document id="$courseId"'));
    expect(text, contains('Le noyau est un sous-groupe.'));
    expect(text, endsWith('\n\nExpliquez.'));
    expect(lastText(1), 'Et ?');
    // Given by the app, not opened by the AI.
    expect((await answerOf(ids)).documents, isEmpty);
  });

  test('the prompt and the tools do not change during a conversation, even if '
      'the library does', () async {
    server
      ..answer([textBlock('Un.')])
      ..answer([textBlock('Deux.')]);
    final ids = await ask('Q1');
    await courses.deleteCourse(courseId);
    await ask('Q2', to: ids.conversationId);
    expectAppendOnly();
  });

  test('the database fails: the answer ends, and can be asked again', () async {
    await db.customStatement(
      'CREATE TRIGGER full BEFORE INSERT ON ai_expenses '
      "BEGIN SELECT RAISE(ABORT, 'full'); END",
    );
    server
      ..answer([textBlock('Un.')])
      ..answer([textBlock('Deux.')]);
    final ids = await ask('?');
    final answer = await answerOf(ids);
    expect(answer.state, AnswerState.failed);
    expect(answer.error!.kind, AiErrorKind.notSaved);
    expect(answer.text, 'Un.');
    await db.customStatement('DROP TRIGGER full');
    expect(await engine.retry(ids.conversationId, ids.answerId), isTrue);
    await engine.whenIdle(ids.conversationId);
    expect((await answerOf(ids)).text, 'Deux.');
  });

  test('the key is nowhere in the database', () async {
    server
      ..error(401, 'invalid x-api-key: $testKey')
      ..answer([textBlock('Un.')]);
    final ids = await ask('Q1');
    expect((await answerOf(ids)).error!.kind, AiErrorKind.invalidKey);
    await ask('Q2', to: ids.conversationId);
    await db.close();
    for (final file in folder.listSync().whereType<File>()) {
      expect(
        latin1.decode(file.readAsBytesSync()),
        isNot(contains(testKey)),
        reason: file.path,
      );
    }
    await open();
  });

  test('contextTokens', () {
    ChatMessage message(List<AiUsage> usage) => ChatMessage(
      id: 'm',
      conversationId: 'c',
      role: ChatRole.assistant,
      text: '',
      createdAt: DateTime.utc(2026),
      usage: usage,
    );
    expect(ChatEngine.contextTokens([]), 0);
    expect(
      ChatEngine.contextTokens([
        message(const [
          AiUsage(model: 'm', inputTokens: 1),
          AiUsage(model: 'm', inputTokens: 2, cacheReadTokens: 5),
        ]),
        message(const []),
      ]),
      7,
    );
  });

  group('with the fake AI', () {
    setUp(() => service = const FakeChatService(delay: Duration.zero));

    for (final (question, state, kind, texts, documents) in [
      (
        'Le noyau ?',
        AnswerState.complete,
        null,
        ['– Groupes', 'Le noyau est un sous-groupe.'],
        1,
      ),
      ('Bonjour', AnswerState.complete, null, ['Avec plaisir'], 0),
      (
        'Les tenseurs ?',
        AnswerState.complete,
        null,
        ['[!note] Pas dans vos cours'],
        0,
      ),
      (
        'Le noyau, hors cours ?',
        AnswerState.complete,
        null,
        ['[!note] Pas dans vos cours'],
        0,
      ),
      (
        'Une faute sur le noyau ?',
        AnswerState.complete,
        null,
        ['[!warning] Erreur dans votre cours'],
        1,
      ),
      ('Noyau, coupure', AnswerState.interrupted, null, ['[!info]'], 1),
      ('Noyau, refus', AnswerState.failed, AiErrorKind.refused, <String>[], 1),
      (
        'Noyau, trop long',
        AnswerState.failed,
        AiErrorKind.truncated,
        ['[!info]'],
        1,
      ),
      ('Surcharge', AnswerState.failed, AiErrorKind.overloaded, <String>[], 0),
      ('Boucle', AnswerState.complete, null, ['Pas dans vos cours'], 0),
    ]) {
      test(question, () async {
        final ids = await ask(question);
        final answer = await answerOf(ids);
        expect(answer.state, state);
        expect(answer.error?.kind, kind);
        for (final text in texts) {
          expect(answer.text, contains(text));
        }
        if (texts.isEmpty) expect(answer.text, isEmpty);
        expect(answer.documents, hasLength(documents));

        // The conversation goes on, and the words of the first question do not
        // choose the case of the second one.
        final next = await ask('Bonjour', to: ids.conversationId);
        expect((await answerOf(next)).text, startsWith('Avec plaisir'));
      });
    }

    test('then Claude, in the same conversation', () async {
      final ids = await ask('Bonjour');
      service = ClaudeChatService(
        client: server.client,
        readKey: () async => testKey,
      );
      server.answer([textBlock('Oui.')]);
      await ask('Et ?', to: ids.conversationId);
      expect(server.messages.single, hasLength(3));
    });
  });
}
