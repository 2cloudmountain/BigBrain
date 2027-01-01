import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../../../domain/models/ai_exception.dart';

/// Sends requests to the Claude API (Messages API) with the user's key, and
/// turns every failure into an AiException. Shared by the generation of the
/// courses and by the chat.
class ClaudeClient {
  ClaudeClient({
    required this._client,
    required this._readKey,
    Future<void> Function(Duration)? wait,
  }) : _wait = wait ?? Future<void>.delayed;

  final http.Client _client;

  /// Read again before each call: the key can change in the settings.
  final Future<String?> Function() _readKey;

  /// Pause before a new attempt. Replaced in the tests, to not really wait.
  final Future<void> Function(Duration) _wait;

  /// Needed by "fallbacks" in the body.
  static const fallbackBeta = 'server-side-fallback-2026-07-01';

  static final _url = Uri.parse('https://api.anthropic.com/v1/messages');

  /// Longer and longer: if the service is overloaded, insisting quickly would
  /// make it worse. Three pauses, so four attempts at most.
  static const _retryDelays = [
    Duration(seconds: 2),
    Duration(seconds: 8),
    Duration(seconds: 30),
  ];

  /// If the API asks to wait longer than this, give up and tell the user.
  static const _longestWait = Duration(minutes: 2);

  /// Time to send the photos and get the first reply.
  static const _startTimeout = Duration(minutes: 5);

  /// Longest silence once the answer has started. The API regularly sends
  /// "ping" events, even while Claude thinks.
  static const _silenceTimeout = Duration(seconds: 90);

  /// True if [key] looks like a Claude key.
  ///
  /// Checked before any call: a key containing an invisible character (bad
  /// copy and paste) would be quoted in full in the error of the http package.
  static bool isWellFormedKey(String key) => _keyPattern.hasMatch(key);

  static final _keyPattern = RegExp(r'^sk-ant-[A-Za-z0-9_-]{20,200}$');

  /// The error to give for [error], or null if it is a mistake in the code.
  /// The texts of the network and of the JSON errors are not kept: they could
  /// quote the request.
  static AiException? asAiException(Object error) => switch (error) {
    AiException() => error,
    TimeoutException() => const AiException(AiErrorKind.network, 'timeout'),
    http.ClientException() ||
    IOException() => const AiException(AiErrorKind.network),
    FormatException() => const AiException(
      AiErrorKind.unexpected,
      'unreadable answer',
    ),
    // A field of the JSON is missing or has another type.
    TypeError() => const AiException(
      AiErrorKind.unexpected,
      'unknown answer format',
    ),
    _ => null,
  };

  /// Sends [body], again if the service is overloaded. Returns the response
  /// only if its status is 200. [whenStopped] closes the connection, even
  /// during the answer.
  Future<http.StreamedResponse> send(
    Map<String, Object?> body, {
    String? beta,
    Future<bool> Function()? isAbandoned,
    Future<void>? whenStopped,
  }) async {
    final key = await _readKey();
    if (key == null) throw const AiException(AiErrorKind.missingKey);
    if (!isWellFormedKey(key)) throw const AiException(AiErrorKind.invalidKey);
    // Straight to bytes, without making a String first: with a large PDF, that
    // String would be one more copy of the whole file in memory.
    final encoded = JsonUtf8Encoder().convert(body);

    for (var attempt = 0; ; attempt++) {
      // A request can only be sent once: a new one for each attempt.
      final request =
          (whenStopped == null
                ? http.Request('POST', _url)
                : http.AbortableRequest(
                    'POST',
                    _url,
                    abortTrigger: whenStopped,
                  ))
            ..headers.addAll({
              'content-type': 'application/json; charset=utf-8',
              'x-api-key': key,
              'anthropic-version': '2026-10-21',
              'anthropic-beta': ?beta,
            })
            ..bodyBytes = encoded;
      final response = await _client.send(request).timeout(_startTimeout);
      if (response.statusCode == 200) return response;

      final error = _readError(
        response.statusCode,
        await utf8.decodeStream(response.stream.timeout(_silenceTimeout)),
        key,
      );
      final canRetry =
          error.kind == AiErrorKind.rateLimited ||
          error.kind == AiErrorKind.overloaded;
      if (!canRetry || attempt == _retryDelays.length) throw error;

      var delay = _retryDelays[attempt];
      final asked = int.tryParse(response.headers['retry-after'] ?? '');
      if (asked != null && asked > delay.inSeconds) {
        delay = Duration(seconds: asked);
      }
      if (delay > _longestWait) throw error;
      // Before the pause too: nobody must wait for an attempt never made.
      if (isAbandoned != null && await isAbandoned()) throw error;
      await _wait(delay);
      if (isAbandoned != null && await isAbandoned()) throw error;
    }
  }

  /// Error returned instead of an answer: {"error": {"type": "...", ...}}.
  AiException _readError(int status, String body, String key) {
    Object? decoded;
    try {
      decoded = jsonDecode(body);
    } on FormatException {
      // Not JSON (e.g. a page from a Wi-Fi portal): the status is enough.
    }
    final error = switch (decoded) {
      {'error': final Map<String, Object?> error} => error,
      _ => const <String, Object?>{},
    };
    final detail = [status, ?error['type'], ?error['message']]
        .join(' ')
        // The API does not quote the key. But this text is saved and shown.
        .replaceAll(key, '...');
    // Same status as "too many requests", but waiting would not help.
    final spendLimit = switch (error['details']) {
      {'error_code': 'enforced_spend_limit_reached'} => true,
      _ => false,
    };
    return AiException(switch (status) {
      400 => _kindOfInvalidRequest(error['message']),
      401 => AiErrorKind.invalidKey,
      402 => AiErrorKind.noCredit,
      403 || 404 => AiErrorKind.forbidden,
      413 => AiErrorKind.tooLarge,
      429 => spendLimit ? AiErrorKind.noCredit : AiErrorKind.rateLimited,
      529 => AiErrorKind.overloaded,
      >= 500 => AiErrorKind.serverError,
      _ => AiErrorKind.unexpected,
    }, detail);
  }

  /// A 400 is a mistake of the app, except in two cases. The API has no code for
  /// them: only the message tells. If its text changes, the user only gets a
  /// less precise error.
  static AiErrorKind _kindOfInvalidRequest(Object? message) =>
      switch (message) {
        final String text when _ownSpendLimit.hasMatch(text) =>
          AiErrorKind.noCredit,
        final String text when text.contains('prompt is too long') =>
          AiErrorKind.tooLarge,
        _ => AiErrorKind.unexpected,
      };

  /// The limit that the user set in the Claude Console. From
  /// platform.claude.com, "Rate limits", "Setting your own spend limit", read
  /// on 2027-01-01.
  static final _ownSpendLimit = RegExp(
    '^You have reached your specified (workspace )?API usage limits',
  );

  /// The events of a streamed answer, one JSON object per "data: {...}" line.
  /// Throws an AiException if the API gives up during the answer.
  Stream<Map<String, Object?>> events(http.StreamedResponse response) async* {
    final lines = response.stream
        .timeout(_silenceTimeout)
        .transform(utf8.decoder)
        .transform(const LineSplitter());
    await for (final line in lines) {
      if (!line.startsWith('data:')) continue;
      final event = jsonDecode(line.substring(5)) as Map<String, Object?>;
      if (event case {'type': 'error', 'error': final Map error}) {
        throw AiException(switch (error['type']) {
          'overloaded_error' => AiErrorKind.overloaded,
          'rate_limit_error' => AiErrorKind.rateLimited,
          'api_error' || 'timeout_error' => AiErrorKind.serverError,
          _ => AiErrorKind.unexpected,
        }, 'during the answer: ${error['type']}');
      }
      yield event;
    }
  }

  /// Reads an answer to its end, and ignores it.
  Future<void> drain(http.StreamedResponse response) =>
      response.stream.timeout(_silenceTimeout).drain<void>();
}
