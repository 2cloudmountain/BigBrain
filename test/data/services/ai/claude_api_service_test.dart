import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:big_brain/data/services/ai/claude_api_service.dart';
import 'package:big_brain/data/services/ai/claude_client.dart';
import 'package:big_brain/domain/models/ai_exception.dart';
import 'package:big_brain/domain/models/ai_request.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../../../helpers/test_ai.dart';

const request = AiRequest(
  task: AiTask.review,
  instructions: 'Relis ce cours.',
  text: 'Le cours',
);

/// UTF-8, as the real API (http.Response(String) would use latin1).
http.Response ok(String body) => http.Response.bytes(utf8.encode(body), 200);

Matcher throwsAi(AiErrorKind kind) =>
    throwsA(isA<AiException>().having((e) => e.kind, 'kind', kind));

void main() {
  late List<Duration> waits;
  late List<http.Request> sent;

  setUp(() {
    waits = [];
    sent = [];
  });

  ClaudeApiService service(
    FutureOr<http.Response> Function(int attempt) answer, {
    String? key = testKey,
  }) => ClaudeApiService(
    client: MockClient((request) async {
      sent.add(request);
      return answer(sent.length);
    }),
    readKey: () async => key,
    wait: (delay) async => waits.add(delay),
  );

  Map<String, Object?> sentBody() =>
      jsonDecode(sent.single.body) as Map<String, Object?>;

  group('request', () {
    test('headers, instructions and text', () async {
      await service((_) => ok(claudeStream(['ok']))).ask(request);

      expect(sent.single.method, 'POST');
      expect('${sent.single.url}', 'https://api.anthropic.com/v1/messages');
      expect(sent.single.headers['x-api-key'], testKey);
      expect(
        sent.single.headers['content-type'],
        'application/json; charset=utf-8',
      );
      expect(sent.single.headers['anthropic-version'], '2026-10-21');
      expect(
        sent.single.headers['anthropic-beta'],
        'server-side-fallback-2026-07-01',
      );
      final body = sentBody();
      expect(body['model'], 'claude-sonnet-5-6');
      expect(body['stream'], isTrue);
      expect(body['system'], 'Relis ce cours.');
      expect(body['messages'], [
        {
          'role': 'user',
          'content': [
            {'type': 'text', 'text': 'Le cours'},
          ],
        },
      ]);
      expect(sent.single.body, isNot(contains(testKey)));
    });

    test('files in order, in base64, without an empty text', () async {
      await service((_) => ok(claudeStream(['ok']))).ask(
        AiRequest(
          task: AiTask.course,
          instructions: 'x',
          files: [
            AiFile(AiFileType.jpeg, Uint8List.fromList([1, 2, 3])),
            AiFile(AiFileType.pdf, Uint8List.fromList([4])),
          ],
        ),
      );

      final message = (sentBody()['messages'] as List).single as Map;
      expect(message['content'], [
        {
          'type': 'image',
          'source': {
            'type': 'base64',
            'media_type': 'image/jpeg',
            'data': 'AQID',
          },
        },
        {
          'type': 'document',
          'source': {
            'type': 'base64',
            'media_type': 'application/pdf',
            'data': 'BA==',
          },
        },
      ]);
    });
  });

  group('answer', () {
    test('pieces put together, with the tokens', () async {
      final answer = await service(
        (_) => ok(claudeStream(['# Théorème\n', r'$\varepsilon$ é∀'])),
      ).ask(request);

      expect(answer.text, '# Théorème\n\$\\varepsilon\$ é∀');
      expect(answer.model, 'claude-sonnet-5-6');
      expect(answer.inputTokens, 120);
      expect(answer.outputTokens, 45);
    });

    test('bytes cut anywhere, even inside an accent', () async {
      final bytes = utf8.encode(claudeStream(['é∀é']));
      final client = MockClient.streaming(
        (request, _) async => http.StreamedResponse(
          Stream.fromIterable([
            for (final byte in bytes) [byte],
          ]),
          200,
        ),
      );
      final answer = await ClaudeApiService(
        client: client,
        readKey: () async => testKey,
      ).ask(request);
      expect(answer.text, 'é∀é');
    });

    for (final (reason, kind) in [
      ('refusal', AiErrorKind.refused),
      ('max_tokens', AiErrorKind.truncated),
      ('model_context_window_exceeded', AiErrorKind.tooLarge),
      ('something_new', AiErrorKind.unexpected),
    ]) {
      test('stopped by $reason: no partial text', () {
        expect(
          service((_) => ok(claudeStream(['début'], stopReason: reason)))
              .ask(request),
          throwsA(
            isA<AiException>()
                .having((e) => e.kind, 'kind', kind)
                // Billed all the same: the tokens must not be lost.
                .having((e) => e.response?.outputTokens, 'tokens', 45),
          ),
        );
      });
    }

    test('connection cut before the end', () {
      expect(
        service((_) => ok(claudeStream(['début'], finished: false)))
            .ask(request),
        throwsAi(AiErrorKind.network),
      );
    });

    for (final (name, start, tokens) in [
      // 300 characters received: estimated, the API only counts at the end.
      (
        'during the answer: what it used',
        claudeStream(['x' * 300], finished: false),
        (120, 100),
      ),
      ('before the answer: nothing is known', '', null),
    ]) {
      test('abandoned $name', () async {
        final abandoned = Completer<void>();
        final answer = StreamController<List<int>>(
          onListen: () => Timer.run(abandoned.complete),
        )..add(utf8.encode(start));
        final client = MockClient.streaming((request, _) async {
          // As the real client: once aborted, the answer ends with an error.
          unawaited(
            (request as http.Abortable).abortTrigger!.then((_) {
              answer.addError(http.RequestAbortedException());
              return answer.close();
            }),
          );
          return http.StreamedResponse(answer.stream, 200);
        });
        final call =
            ClaudeApiService(client: client, readKey: () async => testKey).ask(
              AiRequest(
                task: AiTask.review,
                instructions: 'x',
                text: 'x',
                whenAbandoned: abandoned.future,
              ),
            );
        await expectLater(
          call,
          throwsA(
            isA<AiException>().having(
              (e) => switch (e.response) {
                final response? => (
                  response.inputTokens,
                  response.outputTokens,
                ),
                null => null,
              },
              'tokens',
              tokens,
            ),
          ),
        );
      });
    }

    test('error in the middle of the answer: not sent again', () async {
      final start = claudeStream(['début'], finished: false);
      const error = '{"type":"error","error":{"type":"overloaded_error"}}';
      final body = '${start}data: $error\n\n';
      await expectLater(
        service((_) => ok(body)).ask(request),
        throwsAi(AiErrorKind.overloaded),
      );
      expect(sent, hasLength(1));
    });

    for (final (name, body) in [
      ('not JSON', 'data: {oops\n\n'),
      ('unknown format', 'data: {"type":"message_start","message":{}}\n\n'),
      ('empty text', claudeStream([])),
    ]) {
      test('unusable: $name', () {
        expect(
          service((_) => ok(body)).ask(request),
          throwsAi(AiErrorKind.unexpected),
        );
      });
    }
  });

  group('errors', () {
    for (final (status, type, kind) in [
      (400, 'invalid_request_error', AiErrorKind.unexpected),
      (401, 'authentication_error', AiErrorKind.invalidKey),
      (402, 'billing_error', AiErrorKind.noCredit),
      (403, 'permission_error', AiErrorKind.forbidden),
      (404, 'not_found_error', AiErrorKind.forbidden),
      (413, 'request_too_large', AiErrorKind.tooLarge),
      (500, 'api_error', AiErrorKind.serverError),
      (504, 'timeout_error', AiErrorKind.serverError),
    ]) {
      test('$status: one attempt only', () async {
        await expectLater(
          service((_) => claudeError(status, type)).ask(request),
          throwsAi(kind),
        );
        expect(sent, hasLength(1));
        expect(waits, isEmpty);
      });
    }

    for (final (status, kind) in [
      (429, AiErrorKind.rateLimited),
      (529, AiErrorKind.overloaded),
    ]) {
      test('$status: three more attempts, further and further apart', () async {
        await expectLater(
          service((_) => claudeError(status, 'x')).ask(request),
          throwsAi(kind),
        );
        expect(sent, hasLength(4));
        expect(waits.map((w) => w.inSeconds), [2, 8, 30]);
      });

      test('$status, then an answer', () async {
        final answer = await service(
          (attempt) => attempt < 3
              ? claudeError(status, 'x')
              : ok(claudeStream(['enfin'])),
        ).ask(request);
        expect(answer.text, 'enfin');
        expect(waits, hasLength(2));
      });
    }

    test('waits as long as the API asks', () async {
      await service(
        (attempt) => attempt == 1
            ? claudeError(429, 'x', headers: {'retry-after': '20'})
            : ok(claudeStream(['ok'])),
      ).ask(request);
      expect(waits, [const Duration(seconds: 20)]);
    });

    test('gives up if the API asks to wait too long', () async {
      await expectLater(
        service((_) => claudeError(429, 'x', headers: {'retry-after': '3600'}))
            .ask(request),
        throwsAi(AiErrorKind.rateLimited),
      );
      expect(waits, isEmpty);
    });

    test('spending limit: waiting would not help', () async {
      await expectLater(
        service(
          (_) => claudeError(
            429,
            'rate_limit_error',
            code: 'enforced_spend_limit_reached',
          ),
        ).ask(request),
        throwsAi(AiErrorKind.noCredit),
      );
      expect(sent, hasLength(1));
    });

    // The API gives the same status and type to all of these.
    for (final (message, kind) in [
      (
        'You have reached your specified API usage limits. You will regain '
            'access on 2027-02-01 at 00:00 UTC.',
        AiErrorKind.noCredit,
      ),
      (
        'You have reached your specified workspace API usage limits. You will '
            'regain access on 2027-02-01 at 00:00 UTC.',
        AiErrorKind.noCredit,
      ),
      (
        'prompt is too long: 1000001 tokens > 1000000 maximum',
        AiErrorKind.tooLarge,
      ),
      (
        'messages.0.content.0.pdf.source.base64.data: A maximum of 600 PDF '
            'pages may be provided.',
        AiErrorKind.tooManyPages,
      ),
      (
        'messages.0.content.0.pdf.source.base64.data: The PDF specified is '
            'password protected.',
        AiErrorKind.unusablePdf,
      ),
      (
        'messages.0.content.0.pdf.source.base64.data: The PDF specified was '
            'not valid.',
        AiErrorKind.unusablePdf,
      ),
      ('max_tokens: must be positive', AiErrorKind.unexpected),
      (
        'messages.0: "You have reached your specified API usage limits"',
        AiErrorKind.unexpected,
      ),
    ]) {
      test('400, $message', () async {
        await expectLater(
          service(
            (_) => claudeError(400, 'invalid_request_error', message: message),
          ).ask(request),
          throwsAi(kind),
        );
        expect(sent, hasLength(1));
        expect(waits, isEmpty);
      });
    }

    test('an error page that is not JSON', () {
      expect(
        service((_) => http.Response('<html>', 502)).ask(request),
        throwsAi(AiErrorKind.serverError),
      );
    });

    test('no network, and the key is not in the error', () async {
      try {
        await service((_) => throw http.ClientException('failed with $testKey'))
            .ask(request);
        fail('should throw');
      } on AiException catch (error) {
        expect(error.kind, AiErrorKind.network);
        expect('$error', isNot(contains(testKey)));
      }
    });

    testWidgets('no answer at all', (tester) async {
      // testWidgets: the time is simulated, the 5 minutes last an instant.
      final result = expectLater(
        service((_) => Completer<http.Response>().future).ask(request),
        throwsAi(AiErrorKind.network),
      );
      await tester.pump(const Duration(minutes: 6));
      await result;
    });
  });

  group('key', () {
    test('missing: nothing is sent', () async {
      await expectLater(
        service((_) => ok(''), key: null).ask(request),
        throwsAi(AiErrorKind.missingKey),
      );
      expect(sent, isEmpty);
    });

    test('with an invisible character: nothing is sent', () async {
      await expectLater(
        service((_) => ok(''), key: '$testKey\u200B').ask(request),
        throwsAi(AiErrorKind.invalidKey),
      );
      expect(sent, isEmpty);
    });

    test('isWellFormedKey', () {
      expect(ClaudeClient.isWellFormedKey(testKey), isTrue);
      for (final wrong in [
        '',
        'sk-ant-',
        'sk-proj-0000000000000000000000000000',
        ' $testKey',
        '$testKey\n',
        testKey.replaceFirst('test', 'te st'),
      ]) {
        expect(ClaudeClient.isWellFormedKey(wrong), isFalse, reason: wrong);
      }
    });

    test('testKey: a tiny request, valid whatever the answer', () async {
      await service((_) => ok('{"content": []}')).testKey();
      final body = sentBody();
      expect(body['max_tokens'], lessThanOrEqualTo(16));
      expect(body['model'], 'claude-sonnet-5-6');
    });

    test('testKey: refused key', () {
      expect(
        service((_) => claudeError(401, 'authentication_error')).testKey(),
        throwsAi(AiErrorKind.invalidKey),
      );
    });
  });
}
