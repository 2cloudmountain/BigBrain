import 'dart:async';
import 'dart:io';

import 'package:big_brain/data/services/ai/claude_client.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

import '../../../helpers/test_ai.dart';

/// The limits of time. In testWidgets, the time is simulated: the minutes last
/// an instant.
void main() {
  const limit = Duration(minutes: 5);
  const second = Duration(seconds: 1);
  const small = {'text': 'x'};
  final large = {'text': 'x' * (3 * 1024 * 1024)};

  late int sent;
  late bool isAborted;

  setUp(() {
    sent = 0;
    isAborted = false;
  });

  /// [answer] receives the body, and can take its time. As with the real
  /// client, the request fails as soon as it is aborted, unless [canAbort] is
  /// false.
  ClaudeClient claude(
    Future<http.StreamedResponse> Function(Stream<List<int>> body) answer, {
    bool canAbort = true,
  }) => ClaudeClient(
    client: MockClient.streaming((request, body) {
      sent++;
      final failed = Completer<http.StreamedResponse>();
      if (request case http.Abortable(:final abortTrigger?)) {
        abortTrigger.whenComplete(() {
          isAborted = true;
          if (canAbort) failed.completeError(http.RequestAbortedException());
        });
      }
      return Future.any([answer(body), failed.future]);
    }),
    readKey: () async => testKey,
    wait: (_) => fail('must not be sent again'),
  );

  http.StreamedResponse ok() =>
      http.StreamedResponse(const Stream.empty(), 200);

  /// Reads [body] as a network that sends [speed] bytes per second, until
  /// [stopAfter] bytes.
  Future<void> upload(
    Stream<List<int>> body, {
    required int speed,
    int? stopAfter,
  }) async {
    var count = 0;
    await for (final piece in body) {
      await Future<void>.delayed(second * (piece.length / speed));
      count += piece.length;
      if (stopAfter != null && count >= stopAfter) {
        await Completer<void>().future;
      }
    }
  }

  /// What the user is told.
  Future<Object?> outcome(Future<http.StreamedResponse> response) =>
      response.then<Object?>(
        (response) => response.statusCode,
        onError: (Object error) => '${ClaudeClient.asAiException(error)}',
      );
  const noAnswer = 'AiException(network, timeout)';

  testWidgets('a slow upload is not stopped while it moves forward', (
    tester,
  ) async {
    Object? result;
    final client = claude((body) async {
      // About 10 minutes, then the AI takes 4 more to answer.
      await upload(body, speed: 5000);
      await Future<void>.delayed(const Duration(minutes: 4));
      return ok();
    });
    unawaited(outcome(client.send(large)).then((r) => result = r));
    await tester.pump(const Duration(minutes: 9));
    expect(result, isNull);
    await tester.pump(const Duration(minutes: 8));
    expect(result, 200);
    expect(sent, 1);
    // Nor is the answer, however long it lasts.
    await tester.pump(const Duration(hours: 1));
    expect(isAborted, isFalse);
  });

  testWidgets('an upload that no longer moves is stopped', (tester) async {
    Object? result;
    final client = claude((body) async {
      await upload(body, speed: 5000, stopAfter: 1000000);
      return ok();
    });
    unawaited(outcome(client.send(large)).then((r) => result = r));
    // It moves for a little less than 200 seconds.
    await tester.pump(const Duration(seconds: 190) + limit);
    expect(result, isNull);
    await tester.pump(second * 10);
    expect(result, noAnswer);
    expect(isAborted, isTrue);
    expect(sent, 1);
  });

  for (final (name, delay) in [
    ('at once', Duration.zero),
    // A connection that took long to open does not give more time.
    ('late', const Duration(minutes: 4)),
  ]) {
    testWidgets('small request sent $name, no answer: 5 minutes, no more', (
      tester,
    ) async {
      Object? result;
      final client = claude((body) async {
        await Future<void>.delayed(delay);
        await body.drain<void>();
        return Completer<http.StreamedResponse>().future;
      });
      unawaited(outcome(client.send(small)).then((r) => result = r));
      await tester.pump(limit - second);
      expect(result, isNull);
      expect(isAborted, isFalse);
      await tester.pump(second);
      expect(result, noAnswer);
      expect(isAborted, isTrue);
      expect(sent, 1);
    });
  }

  for (final isError in [false, true]) {
    testWidgets('what comes after the limit is ignored, '
        '${isError ? 'an error' : 'an answer'}', (tester) async {
      Object? result;
      final client = claude(canAbort: false, (body) async {
        await upload(body, speed: 5000);
        await Future<void>.delayed(const Duration(minutes: 6));
        return isError ? throw http.ClientException('reset') : ok();
      });
      unawaited(outcome(client.send(small)).then((r) => result = r));
      await tester.pump(const Duration(minutes: 20));
      expect(result, noAnswer);
      // An error that nobody handles would fail the test.
      expect(tester.takeException(), isNull);
    });
  }

  for (final isStarted in [false, true]) {
    testWidgets('the user stops ${isStarted ? 'the answer' : 'the upload'}', (
      tester,
    ) async {
      Object? result;
      final stopped = Completer<void>();
      final client = claude((body) async {
        if (!isStarted) await upload(body, speed: 5000);
        return ok();
      });
      unawaited(
        outcome(client.send(large, whenStopped: stopped.future))
            .then((r) => result = r),
      );
      await tester.pump(second * 30);
      expect(result, isStarted ? 200 : null);
      expect(isAborted, isFalse);
      stopped.complete();
      await tester.pump();
      expect(isAborted, isTrue);
      if (!isStarted) expect(result, 'AiException(network)');
      await tester.pump(limit * 2);
      expect(sent, 1);
    });
  }

  test('no answer: the real connection is closed, and the rest of the file '
      'never leaves', () async {
    // testWidgets replaces the network of the whole file by a fake one.
    final fakeNetwork = HttpOverrides.current;
    HttpOverrides.global = null;
    addTearDown(() => HttpOverrides.global = fakeNetwork);
    final server = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(server.close);
    var received = 0;
    late void Function() readTheRest;
    final isClosed = Completer<void>();
    server.listen((socket) {
      late final StreamSubscription<List<int>> data;
      data = socket.listen(
        (bytes) {
          // The network stops here, until the phone has given up.
          if (received == 0) data.pause();
          received += bytes.length;
        },
        onDone: isClosed.complete,
        onError: (_) => isClosed.complete(),
        cancelOnError: true,
      );
      unawaited(socket.done.then((_) {}, onError: (_) {}));
      readTheRest = data.resume;
    });

    const size = 30 * 1024 * 1024;
    final client = _LocalClient(server.port);
    addTearDown(client.close);
    final result = await runZoned(
      () => outcome(
        ClaudeClient(
          client: client,
          readKey: () async => testKey,
        ).send({'text': 'x' * size}),
      ),
      // The 5 minutes last less than a second.
      zoneSpecification: ZoneSpecification(
        createTimer: (self, parent, zone, duration, run) => parent.createTimer(
          zone,
          duration == limit ? const Duration(milliseconds: 500) : duration,
          run,
        ),
      ),
    );
    expect(result, noAnswer);
    readTheRest();
    await isClosed.future.timeout(const Duration(seconds: 10));
    expect(received, lessThan(size));
  });
}

/// Sends the requests to this computer instead of the API.
class _LocalClient extends http.BaseClient {
  _LocalClient(this.port);

  final int port;
  final _client = http.Client();

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) =>
      _client.send(_Redirected(request, Uri.parse('http://127.0.0.1:$port')));

  @override
  void close() => _client.close();
}

/// [original], with another address: its body leaves in the same way.
class _Redirected extends http.BaseRequest with http.Abortable {
  _Redirected(this.original, Uri url) : super(original.method, url) {
    headers.addAll(original.headers);
    contentLength = original.contentLength;
  }

  final http.BaseRequest original;

  @override
  Future<void>? get abortTrigger => switch (original) {
    http.Abortable(:final abortTrigger) => abortTrigger,
    _ => null,
  };

  @override
  http.ByteStream finalize() {
    super.finalize();
    return original.finalize();
  }
}
