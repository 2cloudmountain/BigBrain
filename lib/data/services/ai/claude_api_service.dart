import 'dart:async';
import 'dart:math';

import 'package:http/http.dart' as http;

import '../../../domain/models/ai_exception.dart';
import '../../../domain/models/ai_request.dart';
import 'ai_service.dart';
import 'claude_client.dart';
import 'claude_request.dart';

/// Calls the Claude API (Messages API) with the user's key.
class ClaudeApiService implements AiService {
  /// See ClaudeClient for the parameters.
  ClaudeApiService({
    required http.Client client,
    required Future<String?> Function() readKey,
    Future<void> Function(Duration)? wait,
  }) : _claude = ClaudeClient(client: client, readKey: readKey, wait: wait);

  final ClaudeClient _claude;

  @override
  Future<AiResponse> ask(AiRequest request) => _guard(() async {
    var isAbandoned = false;
    unawaited(request.whenAbandoned?.then((_) => isAbandoned = true));
    final response = await _claude.send(
      buildClaudeBody(request),
      beta: ClaudeClient.fallbackBeta,
      isAbandoned: request.isAbandoned,
      whenStopped: request.whenAbandoned,
    );
    return _readAnswer(
      _claude.events(response),
      isAbandoned: () => isAbandoned,
    );
  });

  /// Makes a tiny real call. Throws an AiException if the key does not work.
  Future<void> testKey() => _guard(() async {
    final response = await _claude.send(buildClaudeTestBody());
    // The status was enough.
    await _claude.drain(response);
  });

  Future<T> _guard<T>(Future<T> Function() call) async {
    try {
      return await call();
    } catch (error) {
      final known = ClaudeClient.asAiException(error);
      if (known == null) rethrow;
      throw known;
    }
  }

  /// Puts together the pieces of a streamed answer.
  ///
  /// The API sends events: message_start, then many content_block_delta (pieces
  /// of text), then message_delta (why it stopped) and message_stop.
  ///
  /// The error of an answer stopped by the user ([isAbandoned]) contains what
  /// it has used: it is billed too.
  Future<AiResponse> _readAnswer(
    Stream<Map<String, Object?>> events, {
    required bool Function() isAbandoned,
  }) async {
    final text = StringBuffer();
    var model = claudeModel;
    var inputTokens = 0;
    var outputTokens = 0;
    String? stopReason;
    var started = false;
    var finished = false;

    try {
      await for (final event in events) {
        switch (event) {
          case {'type': 'message_start', 'message': final Map message}:
            started = true;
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
          // The other events (ping, thinking...) are not needed.
        }
      }
    } catch (_) {
      if (!started || !isAbandoned()) rethrow;
      // The API only gives the final count at the end. Estimated as in the
      // chat: about 3 characters per token, without the hidden thinking.
      throw AiException(
        AiErrorKind.network,
        'abandoned',
        AiResponse(
          text: text.toString(),
          model: model,
          inputTokens: inputTokens,
          outputTokens: max(outputTokens, (text.length / 3).ceil()),
        ),
      );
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
