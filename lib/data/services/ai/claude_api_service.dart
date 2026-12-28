import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../../../domain/models/ai_exception.dart';
import '../../../domain/models/ai_request.dart';
import 'ai_service.dart';
import 'claude_request.dart';

/// Calls the Claude API (Messages API) with the user's key.
class ClaudeApiService implements AiService {
  ClaudeApiService({
    required this._client,
    required this._readKey,
    Future<void> Function(Duration)? wait,
  }) : _wait = wait ?? Future<void>.delayed;

  final http.Client _client;

  /// Read again before each call: the key can change in the settings.
  final Future<String?> Function() _readKey;

  /// Pause before a new attempt. Replaced in the tests, to not really wait.
  final Future<void> Function(Duration) _wait;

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

  @override
  Future<AiResponse> ask(AiRequest request) => _guard(() async {
    final response = await _send(
      buildClaudeBody(request),
      // Needed by "fallbacks" in the body.
      beta: 'server-side-fallback-2026-07-01',
      isAbandoned: request.isAbandoned,
    );
    return _readAnswer(response.stream);
  });

  /// Makes a tiny real call. Throws an AiException if the key does not work.
  Future<void> testKey() => _guard(() async {
    final response = await _send(buildClaudeTestBody());
    // The status was enough; the answer itself is read and ignored.
    await response.stream.timeout(_silenceTimeout).drain<void>();
  });

  /// Turns the errors of the network and of the JSON into AiException.
  /// Their own texts are not kept: they could quote the request.
  Future<T> _guard<T>(Future<T> Function() call) async {
    try {
      return await call();
    } on AiException {
      rethrow;
    } on TimeoutException {
      throw const AiException(AiErrorKind.network, 'timeout');
    } on http.ClientException {
      throw const AiException(AiErrorKind.network);
    } on IOException {
      throw const AiException(AiErrorKind.network);
    } on FormatException {
      throw const AiException(AiErrorKind.unexpected, 'unreadable answer');
    } on TypeError {
      // A field of the JSON is missing or has another type.
      throw const AiException(AiErrorKind.unexpected, 'unknown answer format');
    }
  }

  /// Sends [body], again if the service is overloaded. Returns the response
  /// only if its status is 200.
  Future<http.StreamedResponse> _send(
    Map<String, Object?> body, {
    String? beta,
    Future<bool> Function()? isAbandoned,
  }) async {
    final key = await _readKey();
    if (key == null) throw const AiException(AiErrorKind.missingKey);
    if (!isWellFormedKey(key)) throw const AiException(AiErrorKind.invalidKey);
    // Straight to bytes, without making a String first: with a large PDF, that
    // String would be one more copy of the whole file in memory.
    final encoded = JsonUtf8Encoder().convert(body);

    for (var attempt = 0; ; attempt++) {
      // A request can only be sent once: a new one for each attempt.
      final request = http.Request('POST', _url)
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
      await _wait(delay);
      if (isAbandoned != null && await isAbandoned()) throw error;
    }
  }

  /// Error returned instead of an answer: {"error": {"type": "...", ...}}.
  AiException _readError(int status, String body) {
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
    final detail = [status, ?error['type'], ?error['message']].join(' ');
    // Same status as "too many requests", but waiting would not help.
    final spendLimit = switch (error['details']) {
      {'error_code': 'enforced_spend_limit_reached'} => true,
      _ => false,
    };
    return AiException(switch (status) {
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

  /// Puts together the pieces of a streamed answer.
  ///
  /// The API sends events, one JSON object per "data: {...}" line:
  /// message_start, then many content_block_delta (pieces of text), then
  /// message_delta (why it stopped) and message_stop.
  Future<AiResponse> _readAnswer(Stream<List<int>> bytes) async {
    final text = StringBuffer();
    var model = claudeModel;
    var inputTokens = 0;
    var outputTokens = 0;
    String? stopReason;
    var finished = false;

    final lines = bytes
        .timeout(_silenceTimeout)
        .transform(utf8.decoder)
        .transform(const LineSplitter());
    await for (final line in lines) {
      if (!line.startsWith('data:')) continue;
      final event = jsonDecode(line.substring(5)) as Map<String, Object?>;
      switch (event) {
        case {'type': 'message_start', 'message': final Map message}:
          model = message['model'] as String;
          inputTokens = (message['usage'] as Map)['input_tokens'] as int;
        case {
          'type': 'content_block_delta',
          'delta': {'type': 'text_delta', 'text': final String piece},
        }:
          text.write(piece);
        case {'type': 'message_delta', 'delta': final Map delta}:
          stopReason = delta['stop_reason'] as String?;
          // The total since the beginning, not only the last piece.
          outputTokens = (event['usage'] as Map)['output_tokens'] as int;
        case {'type': 'message_stop'}:
          finished = true;
        case {'type': 'error', 'error': final Map error}:
          throw AiException(switch (error['type']) {
            'overloaded_error' => AiErrorKind.overloaded,
            'rate_limit_error' => AiErrorKind.rateLimited,
            'api_error' || 'timeout_error' => AiErrorKind.serverError,
            _ => AiErrorKind.unexpected,
          }, 'during the answer: ${error['type']}');
        // The other events (ping, thinking...) are not needed.
      }
    }

    // The connection closed before the end: the text is incomplete.
    if (!finished) {
      throw const AiException(AiErrorKind.network, 'answer cut');
    }
    // Attached to the errors below: an unusable answer is billed too.
    final response = AiResponse(
      text: text.toString(),
      model: model,
      inputTokens: inputTokens,
      outputTokens: outputTokens,
    );
    switch (stopReason) {
      case 'end_turn':
        break;
      case 'refusal':
        throw AiException(AiErrorKind.refused, null, response);
      case 'max_tokens':
        throw AiException(AiErrorKind.truncated, null, response);
      case 'model_context_window_exceeded':
        throw AiException(AiErrorKind.tooLarge, null, response);
      default:
        throw AiException(
          AiErrorKind.unexpected,
          'stopped: $stopReason',
          response,
        );
    }
    if (text.toString().trim().isEmpty) {
      throw AiException(AiErrorKind.unexpected, 'empty answer', response);
    }
    return response;
  }
}
