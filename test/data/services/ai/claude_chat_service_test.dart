import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:big_brain/data/services/ai/claude_chat_service.dart';
import 'package:big_brain/domain/models/ai_exception.dart';
import 'package:big_brain/domain/models/ai_provider.dart';
import 'package:big_brain/domain/models/ai_request.dart';
import 'package:big_brain/domain/models/chat_exchange.dart';
import 'package:big_brain/domain/models/chat_history_entry.dart';
import 'package:big_brain/domain/models/chat_message.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

import '../../../helpers/chat_server.dart';
import '../../../helpers/test_ai.dart';

const tool = ChatTool(
  name: 'search_library',
  description: 'Cherche.',
  inputSchema: {
    'type': 'object',
    'properties': {
      'query': {'type': 'string'},
    },
  },
);

void main() {
  late FakeClaudeServer server;
  late List<Duration> waits;
  late ClaudeChatService service;
  String? key;

  setUp(() {
    server = FakeClaudeServer();
    waits = [];
    key = testKey;
    service = ClaudeChatService(
      client: server.client,
      readKey: () async => key,
      wait: (delay) async => waits.add(delay),
    );
  });

  Stream<ChatEvent> send(
    List<ChatHistoryEntry> history, {
    bool canUseTools = true,
    Completer<void>? stopped,
    Future<AiFile> Function(String)? readPhoto,
  }) => service.send(
    ChatRequest(
      instructions: 'Aide.',
      tools: const [tool],
      history: history,
      canUseTools: canUseTools,
      readPhoto: readPhoto ?? (_) => throw StateError('no photo'),
      whenStopped: (stopped ??= Completer<void>()).future,
      isStopped: () => stopped!.isCompleted,
    ),
  );

  final question = [const ChatTurn(ChatRole.user, 'Le noyau ?')];
  List<ChatHistoryEntry> encoded(List<ChatContent> contents) =>
      contents.map((c) => service.encode(c)).toList();

  Future<List<ChatEvent>> ask() => send(encoded(question)).toList();
  Future<ChatCallEnded> askEnd() async => (await ask()).last as ChatCallEnded;
  Future<List<Map<String, Object?>>> usageOf(Future<List<ChatEvent>> e) async =>
      [
        for (final u in (await e).whereType<ChatUsageKnown>().last.usage)
          {
            'model': u.model,
            'in': u.inputTokens,
            'write': u.cacheWriteTokens,
            'read': u.cacheReadTokens,
            'out': u.outputTokens,
          },
      ];
  Matcher throwsAi(AiErrorKind kind) =>
      throwsA(isA<AiException>().having((e) => e.kind, 'kind', kind));

  group('request', () {
    test('the exact body', () async {
      server.answer([textBlock('Oui.')]);
      await ask();
      expect(server.requests.single, {
        'model': 'claude-sonnet-5-6',
        'max_tokens': 32000,
        'stream': true,
        'output_config': {'effort': 'medium'},
        'fallbacks': 'default',
        'cache_control': {'type': 'ephemeral'},
        'system': [
          {
            'type': 'text',
            'text': 'Aide.',
            'cache_control': {'type': 'ephemeral'},
          },
        ],
        'tools': [
          {
            'name': 'search_library',
            'description': 'Cherche.',
            'input_schema': {
              'type': 'object',
              'properties': {
                'query': {'type': 'string'},
              },
            },
          },
        ],
        'messages': [
          {
            'role': 'user',
            'content': [
              {'type': 'text', 'text': 'Le noyau ?'},
            ],
          },
        ],
      });
      final headers = server.headers.single;
      expect(headers['x-api-key'], testKey);
      expect(headers['anthropic-version'], '2026-10-21');
      expect(headers['anthropic-beta'], 'server-side-fallback-2026-07-01');
      expect(server.bodies.single, isNot(contains(testKey)));
    });

    test('without tools: they stay in the request', () async {
      server.answer([textBlock('Oui.')]);
      await send(encoded(question), canUseTools: false).toList();
      expect(server.requests.single['tool_choice'], {'type': 'none'});
      expect(server.requests.single['tools'], hasLength(1));
    });

    test('tool results: one message, errors marked, note inside the '
        'last one', () {
      final entry = service.encode(
        const ChatToolResults([
          ChatToolResult(callId: 'a', text: 'A'),
          ChatToolResult(callId: 'b', text: 'B', isError: true),
        ], note: 'Note'),
      );
      expect(entry.provider, AiProvider.claude);
      expect(entry.model, 'claude-sonnet-5-6');
      expect(jsonDecode(entry.content), {
        'role': 'user',
        'content': [
          {'type': 'tool_result', 'tool_use_id': 'a', 'content': 'A'},
          {
            'type': 'tool_result',
            'tool_use_id': 'b',
            'content': 'B\n\nNote',
            'is_error': true,
          },
        ],
      });
    });

    test('photos: only their path is saved, the bytes are sent', () async {
      final entry = service.encode(
        const ChatTurn(ChatRole.user, '', photos: ['g/1.jpeg']),
      );
      expect(entry.content, contains('g/1.jpeg'));
      for (var i = 0; i < 2; i++) {
        server.answer([textBlock('Oui.')]);
        await send(
          [entry],
          readPhoto: (path) async =>
              AiFile(AiFileType.jpeg, Uint8List.fromList([1, 2, 3])),
        ).toList();
      }
      expect(server.messages.first.single['content'], [
        {
          'type': 'image',
          'source': {
            'type': 'base64',
            'media_type': 'image/jpeg',
            'data': 'AQID',
          },
        },
      ]);
      expect(server.bodies[0], server.bodies[1]);
    });

    test('a missing photo: the history cannot be used, nothing is sent', () {
      final entry = service.encode(
        const ChatTurn(ChatRole.user, 'Ceci ?', photos: ['g/1.jpeg']),
      );
      expect(
        send([
          entry,
        ], readPhoto: (_) => throw const FileSystemException()).toList(),
        throwsA(
          isA<UnusableHistoryException>().having(
            (e) => e.cause.kind,
            'kind',
            AiErrorKind.missingFiles,
          ),
        ),
      );
      expect(server.bodies, isEmpty);
    });
  });

  group('answer', () {
    test('text by pieces, and the blocks exactly as received', () async {
      final blocks = [
        thinking('sig==', 'Je réfléchis…'),
        textBlock('Voilà \$x\$ é 😀'),
      ];
      server.answer(blocks);
      final events = await ask();
      expect(events.first, isA<ChatAnswerStarted>());
      expect(events.whereType<ChatTextPiece>(), hasLength(2));
      expect(
        events.whereType<ChatTextPiece>().map((e) => e.text).join(),
        'Voilà \$x\$ é 😀',
      );
      final end = events.last as ChatCallEnded;
      expect(end.reason, ChatEndReason.answered);
      expect(
        end.answer!.content,
        jsonEncode({'role': 'assistant', 'content': blocks}),
      );
    });

    test('tools: several at once, input in pieces or missing', () async {
      final blocks = [
        thinking('s'),
        toolUse('a', 'search_library', {'query': 'é', 'n': 1}),
        toolUse('b', 'search_library', {}),
      ];
      server.answer(blocks, stop: 'tool_use');
      final end = await askEnd();
      expect(end.reason, ChatEndReason.toolCalls);
      expect(end.toolCalls.map((c) => c.id), ['a', 'b']);
      expect(end.toolCalls.first.input, {'query': 'é', 'n': 1});
      expect(end.toolCalls.last.input, isEmpty);
      expect(
        end.answer!.content,
        jsonEncode({'role': 'assistant', 'content': blocks}),
      );
    });

    test('an unreadable input is told, and replaced in the history', () async {
      final events = claudeEvents([
        toolUse('a', 'search_library', {'query': 'x'}),
      ], stop: 'tool_use');
      // Without the last piece of JSON.
      events.removeWhere(
        (e) =>
            e['type'] == 'content_block_delta' &&
            '$e'.contains(
              '}'
              '"',
            ),
      );
      events.removeAt(4);
      server.events(events);
      final end = await askEnd();
      expect(end.toolCalls.single.input, isNull);
      final content =
          (jsonDecode(end.answer!.content) as Map)['content'] as List;
      expect((content.single as Map)['input'], isA<Map<String, Object?>>());
    });

    for (final blank in ['', '\n\n', ' ']) {
      test('a text without words (${jsonEncode(blank)}) is not sent back: the '
          'API would refuse it', () async {
        server.answer([thinking('s'), textBlock(blank), textBlock('\nOui ')]);
        final end = await askEnd();
        expect((jsonDecode(end.answer!.content) as Map)['content'], [
          thinking('s'),
          // As received.
          textBlock('\nOui '),
        ]);
      });
    }

    test('the other reasons to stop give no answer to send back', () async {
      for (final (stop, reason) in [
        ('refusal', ChatEndReason.refused),
        ('max_tokens', ChatEndReason.truncated),
        ('model_context_window_exceeded', ChatEndReason.contextFull),
      ]) {
        server.answer([
          textBlock('Début'),
          toolUse('a', 'search_library', {}),
        ], stop: stop);
        final end = await askEnd();
        expect(end.reason, reason);
        expect(end.answer, isNull);
        expect(end.toolCalls, isEmpty);
      }
      for (final stop in ['pause_turn', 'new_reason', 'tool_use']) {
        server.answer([textBlock('Début')], stop: stop);
        await expectLater(ask(), throwsAi(AiErrorKind.unexpected));
      }
    });
  });

  group('usage', () {
    test('cache tokens; the last count replaces the first one', () async {
      server.answer([textBlock('Oui')]);
      expect(await usageOf(ask()), [
        {
          'model': 'claude-sonnet-5-6',
          'in': 10,
          'write': 200,
          'read': 3000,
          'out': 40,
        },
      ]);
    });

    test('older shape: the final event only has the output', () async {
      final events = claudeEvents([textBlock('Oui')]);
      events[events.length - 2]['usage'] = {'output_tokens': 40};
      server.events(events);
      expect((await usageOf(ask())).single['read'], 3000);
      server.events(events);
      expect((await usageOf(ask())).single['out'], 40);
    });

    Map<String, Object?> attempt(String type, String model, int out) => {
      'type': type,
      'model': model,
      'input_tokens': 100,
      'output_tokens': out,
      'cache_read_input_tokens': 5,
      'cache_creation_input_tokens': 6,
    };

    test('a fallback: each model has its own expense', () async {
      server.answer(
        [
          thinking('old'),
          textBlock('Début '),
          toolUse('x', 'search_library', {}),
          fallbackBlock('claude-sonnet-5-6', 'claude-sonnet-5-5', 'cyber'),
          thinking('new'),
          textBlock('suite'),
        ],
        usage: {
          ...defaultUsage,
          'iterations': [
            attempt('message', 'claude-sonnet-5-6', 12),
            attempt('fallback_message', 'claude-sonnet-5-5', 34),
          ],
        },
      );
      final events = await ask();
      final usage = await usageOf(Future.value(events));
      expect(usage.map((u) => (u['model'], u['out'])), [
        ('claude-sonnet-5-6', 12),
        ('claude-sonnet-5-5', 34),
      ]);
      // What the first model thought is not sent back.
      final end = events.last as ChatCallEnded;
      expect((jsonDecode(end.answer!.content) as Map)['content'], [
        textBlock('Début '),
        fallbackBlock('claude-sonnet-5-6', 'claude-sonnet-5-5', 'cyber'),
        thinking('new'),
        textBlock('suite'),
      ]);
    });

    test('a model that declined before writing: billed or not', () async {
      for (final (category, count) in [
        ('cyber', 1),
        ('cryptanalysis', 1),
        (null, 1),
        ('bio', 2),
      ]) {
        server.answer(
          [
            fallbackBlock('claude-sonnet-5-6', 'claude-sonnet-5-5', category),
            textBlock('Oui'),
          ],
          usage: {
            ...defaultUsage,
            'iterations': [
              attempt('message', 'claude-sonnet-5-6', 0),
              attempt('fallback_message', 'claude-sonnet-5-5', 34),
            ],
          },
        );
        expect(await usageOf(ask()), hasLength(count), reason: category);
      }
    });

    test('a refusal before any text: billed or not', () async {
      for (final (category, count) in [('cyber', 0), ('bio', 1)]) {
        server.answer(
          [],
          stop: 'refusal',
          usage: {...defaultUsage, 'output_tokens': 0},
          stopDetails: {'type': 'refusal', 'category': category},
        );
        expect(await usageOf(ask()), hasLength(count), reason: category);
      }
      // In the middle of the answer: always.
      server.answer(
        [textBlock('Début')],
        stop: 'refusal',
        stopDetails: {'type': 'refusal', 'category': 'cyber'},
      );
      expect(await usageOf(ask()), hasLength(1));
    });
  });

  test(
    'stopping closes the real connection, so Claude stops writing',
    () async {
      final local = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      addTearDown(() => local.close(force: true));
      final isClosed = Completer<void>();
      local.listen((request) async {
        await request.drain<void>();
        // detachSocket: to see the phone hang up.
        final socket = await request.response.detachSocket(writeHeaders: false);
        socket
          ..write('HTTP/1.1 200 OK\r\nconnection: close\r\n\r\n')
          ..add(sse(claudeEvents([textBlock('Oui')]).first));
        socket.listen(
          null,
          onDone: isClosed.complete,
          onError: (_) => isClosed.complete(),
          cancelOnError: true,
        );
      });
      service = ClaudeChatService(
        client: _LocalClient(local.port),
        readKey: () async => testKey,
      );
      final stopped = Completer<void>();
      final hasUsage = Completer<void>();
      final done = send(encoded(question), stopped: stopped).forEach((event) {
        if (event is ChatUsageKnown) hasUsage.complete();
      });
      unawaited(expectLater(done, throwsAi(AiErrorKind.network)));
      await hasUsage.future;
      expect(isClosed.isCompleted, isFalse);
      stopped.complete();
      await isClosed.future.timeout(const Duration(seconds: 5));
    },
  );

  group('errors', () {
    test('overload before the answer: tried again', () async {
      server
        ..error(529, 'Overloaded', type: 'overloaded_error')
        ..answer([textBlock('Oui')]);
      expect((await askEnd()).reason, ChatEndReason.answered);
      expect(waits, [const Duration(seconds: 2)]);
      expect(server.bodies[0], server.bodies[1]);
    });

    test('stopped during the pause: not tried again', () async {
      final stopped = Completer<void>();
      service = ClaudeChatService(
        client: server.client,
        readKey: () async => key,
        wait: (_) async => stopped.complete(),
      );
      server.error(529, 'Overloaded', type: 'overloaded_error');
      await expectLater(
        send(encoded(question), stopped: stopped).toList(),
        throwsAi(AiErrorKind.overloaded),
      );
      expect(server.bodies, hasLength(1));
    });

    test('overload during the answer: never tried again', () async {
      final events = claudeEvents([textBlock('Oui')]);
      server.events([
        ...events.take(4),
        {
          'type': 'error',
          'error': {'type': 'overloaded_error', 'message': 'x'},
        },
      ]);
      await expectLater(ask(), throwsAi(AiErrorKind.overloaded));
      expect(server.bodies, hasLength(1));
    });

    test('cut anywhere: a network error, whatever arrived', () async {
      final events = claudeEvents([thinking('s'), textBlock('Oui')]);
      for (var count = 0; count < events.length; count++) {
        server.cut(events, count);
        await expectLater(ask(), throwsAi(AiErrorKind.network));
        server.cut(events, count, error: http.ClientException('reset'));
        await expectLater(ask(), throwsAi(AiErrorKind.network));
      }
    });

    test('a refused history', () async {
      for (final (message, kind) in [
        (
          'messages.1.content.0: Invalid `signature` in `thinking` block. '
              'The block is bound to a different conversation.',
          AiErrorKind.unexpected,
        ),
        (
          'messages.1.content.0: Invalid `signature` in `thinking` block',
          AiErrorKind.unexpected,
        ),
        ('prompt is too long: 1000001 tokens > 1000000', AiErrorKind.tooLarge),
      ]) {
        server.error(400, message);
        await expectLater(
          ask(),
          throwsA(
            isA<UnusableHistoryException>().having(
              (e) => e.cause.kind,
              'kind',
              kind,
            ),
          ),
        );
      }
      server.error(400, 'max_tokens: must be positive');
      await expectLater(ask(), throwsAi(AiErrorKind.unexpected));
    });

    test('missing or wrong key: nothing is sent', () async {
      key = null;
      await expectLater(ask(), throwsAi(AiErrorKind.missingKey));
      key = 'sk-ant-\u200b';
      await expectLater(ask(), throwsAi(AiErrorKind.invalidKey));
      expect(server.bodies, isEmpty);
    });

    test('an answer in an unknown format', () async {
      server.events([
        {'type': 'message_start', 'message': <String, Object?>{}},
      ]);
      await expectLater(ask(), throwsAi(AiErrorKind.unexpected));
      server.replies.add(
        () => http.StreamedResponse(Stream.value(utf8.encode('data: {')), 200),
      );
      await expectLater(ask(), throwsAi(AiErrorKind.unexpected));
    });

    test('the key is never in an error, even if the API quotes it', () async {
      server.error(401, 'invalid x-api-key: $testKey');
      Object? error;
      try {
        await ask();
      } catch (e) {
        error = e;
      }
      expect('$error', contains('invalid x-api-key: ...'));
      expect('$error', isNot(contains(testKey)));

      server.fail(http.ClientException('header $testKey'));
      await expectLater(
        ask(),
        throwsA(
          isA<AiException>().having(
            (e) => '$e',
            'text',
            isNot(contains(testKey)),
          ),
        ),
      );
    });
  });
}

/// Sends the requests to this computer instead of the API.
class _LocalClient extends http.BaseClient {
  _LocalClient(this.port);

  final int port;
  final _client = http.Client();

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) => _client.send(
    http.AbortableRequest(
      'POST',
      Uri.parse('http://127.0.0.1:$port'),
      abortTrigger: (request as http.Abortable).abortTrigger,
    )..bodyBytes = (request as http.Request).bodyBytes,
  );
}
