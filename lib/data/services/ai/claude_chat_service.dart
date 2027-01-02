import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:http/http.dart' as http;

import '../../../domain/models/ai_exception.dart';
import '../../../domain/models/ai_provider.dart';
import '../../../domain/models/ai_request.dart';
import '../../../domain/models/ai_usage.dart';
import '../../../domain/models/chat_exchange.dart';
import '../../../domain/models/chat_history_entry.dart';
import 'chat_service.dart';
import 'claude_client.dart';
import 'claude_request.dart';

/// Longest answer accepted, thinking included. A chat answer is much shorter
/// than a course: this only bounds the cost of an answer that goes wrong.
int _maxTokensFor(ChatPurpose purpose) => switch (purpose) {
  ChatPurpose.answer => 32000,
  ChatPurpose.summary => 16000,
  ChatPurpose.title => 2000,
};

/// Chats with Claude.
///
/// Each entry of the history is one message of the API, as JSON. The answers
/// are kept as received, with the hidden thinking of Claude and its signature:
/// the API refuses a conversation in which something before them has changed.
/// So the history only grows, and the instructions and the tools do not change.
class ClaudeChatService implements ChatService {
  /// See ClaudeClient for the parameters.
  ClaudeChatService({
    required http.Client client,
    required Future<String?> Function() readKey,
    Future<void> Function(Duration)? wait,
  }) : _claude = ClaudeClient(client: client, readKey: readKey, wait: wait);

  final ClaudeClient _claude;

  @override
  AiProvider get provider => AiProvider.claude;

  @override
  String get model => claudeModel;

  @override
  ChatHistoryEntry encode(ChatContent content) => switch (content) {
    ChatTurn(:final role, :final text, :final photos) => _entry(role.name, [
      for (final path in photos)
        {
          'type': 'image',
          'source': {'type': _photoSource, 'path': path},
        },
      // The API refuses an empty text.
      if (text.trim().isNotEmpty) {'type': 'text', 'text': text},
    ]),
    // All the results in one message: required by the API. The note is inside
    // the last one: after a text that follows the results, Claude can end its
    // turn without a word.
    ChatToolResults(:final results, :final note) => _entry('user', [
      for (final (index, result) in results.indexed)
        {
          'type': 'tool_result',
          'tool_use_id': result.callId,
          'content': note != null && index == results.length - 1
              ? '${result.text}\n\n$note'
              : result.text,
          if (result.isError) 'is_error': true,
        },
    ]),
  };

  ChatHistoryEntry _entry(String role, List<Object?> content) =>
      ChatHistoryEntry(
        provider: provider,
        model: model,
        content: jsonEncode({'role': role, 'content': content}),
      );

  /// In the saved history, a photo is only its path: base64 would copy it into
  /// the database. [_withPhotos] puts the bytes back before each call.
  static const _photoSource = 'app_photo';

  @override
  Stream<ChatEvent> send(ChatRequest request) async* {
    try {
      final messages = await _messagesOf(request);
      final http.StreamedResponse response;
      try {
        response = await _claude.send(
          _body(request, messages),
          beta: ClaudeClient.fallbackBeta,
          // Only an answer is worth insisting when the service is overloaded.
          isAbandoned: () async =>
              request.purpose != ChatPurpose.answer || request.isStopped(),
          whenStopped: request.whenStopped,
        );
      } on AiException catch (error) {
        throw _unusableHistory(error) ?? error;
      }
      yield const ChatAnswerStarted();
      // Not yield*: it would pass the errors on without the catch below.
      await for (final event in _read(_claude.events(response))) {
        yield event;
      }
    } on UnusableHistoryException {
      rethrow;
    } catch (error) {
      final known = ClaudeClient.asAiException(error);
      if (known == null) rethrow;
      throw known;
    }
  }

  Future<List<Object?>> _messagesOf(ChatRequest request) async {
    try {
      return [
        for (final entry in request.history)
          await _withPhotos(
            jsonDecode(entry.content) as Map<String, Object?>,
            request.readPhoto,
          ),
      ];
    } on FileSystemException {
      throw const UnusableHistoryException(
        AiException(AiErrorKind.missingFiles),
      );
    }
  }

  static Future<Map<String, Object?>> _withPhotos(
    Map<String, Object?> message,
    Future<AiFile> Function(String path) readPhoto,
  ) async => {
    'role': message['role'],
    'content': [
      for (final block in message['content'] as List)
        if (block case {
          'type': 'image',
          'source': {'type': _photoSource, 'path': final String path},
        })
          await readPhoto(path).then(_image)
        else
          block,
    ],
  };

  static Map<String, Object?> _image(AiFile file) => {
    'type': 'image',
    'source': {
      'type': 'base64',
      'media_type': file.type.mediaType,
      'data': base64Encode(file.bytes),
    },
  };

  /// For a summary, only "max_tokens" differs from an answer. Another effort or
  /// another "tool_choice" would make Claude read the whole conversation again
  /// at the full price: they are part of what the cache compares.
  Map<String, Object?> _body(ChatRequest request, List<Object?> messages) => {
    'model': claudeModel,
    'max_tokens': _maxTokensFor(request.purpose),
    'stream': true,
    'output_config': {
      'effort': request.purpose == ChatPurpose.title ? 'low' : 'medium',
    },
    'fallbacks': 'default',
    if (request.purpose == ChatPurpose.title)
      // Never sent again: saving it in the cache would be paid for nothing.
      'system': request.instructions
    else
      ..._cachedStart(request),
    'messages': messages,
  };

  static Map<String, Object?> _cachedStart(ChatRequest request) => {
    // Prompt caching: what Claude has already read costs 20 times less for 5
    // minutes. Here, the mark follows the end of the conversation by itself.
    'cache_control': _cached,
    'system': [
      // This second mark keeps the tools (sent before) and the instructions in
      // the cache for all the conversations.
      {'type': 'text', 'text': request.instructions, 'cache_control': _cached},
    ],
    'tools': [
      for (final tool in request.tools)
        {
          'name': tool.name,
          'description': tool.description,
          'input_schema': tool.inputSchema,
        },
    ],
    // The tools stay in the request, otherwise the history would be refused.
    if (!request.canUseTools) 'tool_choice': {'type': 'none'},
  };

  static const _cached = {'type': 'ephemeral'};

  /// Not null if [error] is the refusal of the history itself. Nothing was
  /// answered, so nothing is billed.
  ///
  /// The API has no code for the first case: its documentation says to look at
  /// the message. ClaudeClient recognizes the second one, a history too long.
  static UnusableHistoryException? _unusableHistory(AiException error) {
    final detail = error.detail ?? '';
    if (!detail.startsWith('400 ')) return null;
    return _invalidThinking.hasMatch(detail) ||
            error.kind == AiErrorKind.tooLarge
        ? UnusableHistoryException(error)
        : null;
  }

  static final _invalidThinking = RegExp(
    'bound to a different conversation|signature.*thinking.*block|'
    'thinking.*blocks?.*cannot be modified',
  );

  Stream<ChatEvent> _read(Stream<Map<String, Object?>> events) async* {
    final answer = _ClaudeAnswer();
    await for (final event in events) {
      switch (event) {
        case {'type': 'message_start', 'message': final Map message}:
          answer.model = message['model'] as String;
          answer.addUsage(message['usage']);
          yield ChatUsageKnown(answer.usage);
        case {
          'type': 'content_block_start',
          'index': final int index,
          'content_block': final Map<String, Object?> block,
        }:
          final text = answer.startBlock(index, block);
          if (text.isNotEmpty) yield ChatTextPiece(text);
        case {
          'type': 'content_block_delta',
          'index': final int index,
          'delta': final Map<String, Object?> delta,
        }:
          final text = answer.addDelta(index, delta);
          if (text.isNotEmpty) yield ChatTextPiece(text);
        case {'type': 'message_delta', 'delta': final Map delta}:
          answer
            ..stopReason = delta['stop_reason'] as String?
            ..refusalCategory = switch (delta['stop_details']) {
              {'category': final String category} => category,
              _ => null,
            }
            ..addUsage(event['usage']);
          yield ChatUsageKnown(answer.usage);
        case {'type': 'message_stop'}:
          yield _end(answer);
          return;
        // The other events (ping, content_block_stop...) are not needed.
      }
    }
    // The connection closed before the end.
    throw const AiException(AiErrorKind.network, 'answer cut');
  }

  ChatCallEnded _end(_ClaudeAnswer answer) {
    ChatHistoryEntry entry() => _entry('assistant', answer.contentToSendBack);
    switch (answer.stopReason) {
      case 'end_turn':
        return ChatCallEnded(ChatEndReason.answered, answer: entry());
      case 'tool_use':
        final calls = answer.toolCalls;
        if (calls.isEmpty) {
          throw const AiException(AiErrorKind.unexpected, 'no tool to run');
        }
        return ChatCallEnded(
          ChatEndReason.toolCalls,
          toolCalls: calls,
          answer: entry(),
        );
      // An answer cut in the middle is not sent back: its last block can be
      // incomplete. The app tells the AI what the user saw instead.
      case 'refusal':
        return const ChatCallEnded(ChatEndReason.refused);
      case 'max_tokens':
        return const ChatCallEnded(ChatEndReason.truncated);
      case 'model_context_window_exceeded':
        return const ChatCallEnded(ChatEndReason.contextFull);
      default:
        throw AiException(
          AiErrorKind.unexpected,
          'stopped: ${answer.stopReason}',
        );
    }
  }
}

/// One answer, put together from its events.
///
/// It is made of blocks: thinking (hidden), text, tool_use, and "fallback"
/// where another model took over because the first one declined.
class _ClaudeAnswer {
  String model = claudeModel;
  String? stopReason;
  String? refusalCategory;

  /// By index. Each one as received, once its pieces are put together.
  final _blocks = <int, Map<String, Object?>>{};

  /// The pieces of the long fields, by block and by name of field.
  final _pieces = <int, Map<String, StringBuffer>>{};
  final _usage = <String, Object?>{};

  /// Returns the text to show.
  String startBlock(int index, Map<String, Object?> block) {
    _blocks[index] = {...block};
    if (block case {'type': 'fallback', 'to': {'model': final String next}}) {
      model = next;
    }
    return switch (block) {
      {'type': 'text', 'text': final String text} => text,
      _ => '',
    };
  }

  /// Returns the text to show.
  String addDelta(int index, Map<String, Object?> delta) {
    switch (delta) {
      case {'type': 'text_delta', 'text': final String text}:
        _add(index, 'text', text);
        return text;
      case {'type': 'thinking_delta', 'thinking': final String text}:
        _add(index, 'thinking', text);
      case {'type': 'signature_delta', 'signature': final String signature}:
        _add(index, 'signature', signature);
      case {'type': 'input_json_delta', 'partial_json': final String json}:
        _add(index, 'input', json);
    }
    return '';
  }

  void _add(int index, String field, String piece) => _pieces
      .putIfAbsent(index, () => {})
      .putIfAbsent(
        field,
        () => StringBuffer(
          // The input starts as an empty object, only to be replaced.
          field == 'input' ? '' : _blocks[index]![field] as String? ?? '',
        ),
      )
      .write(piece);

  late final List<Map<String, Object?>> _content = () {
    final indexes = _blocks.keys.toList()..sort();
    return [
      for (final index in indexes)
        {
          ..._blocks[index]!,
          for (final MapEntry(key: field, value: pieces)
              in (_pieces[index] ?? const <String, StringBuffer>{}).entries)
            field: field == 'input' ? _input(pieces) : pieces.toString(),
        },
    ];
  }();

  /// The API normally makes sure that the input is a JSON object, and refuses
  /// to receive anything else.
  Map<String, Object?> _input(StringBuffer json) {
    if (json.isEmpty) return const {};
    try {
      if (jsonDecode('$json') case final Map<String, Object?> input) {
        return input;
      }
    } on FormatException {
      // See below.
    }
    return const {_unreadableKey: true};
  }

  static const _unreadableKey = 'unreadable_input';

  /// The blocks to put in the history: all of them, except in the case, given
  /// by the documentation of the API, of a model that declined in the middle of
  /// its answer. The next model then only continues its text, and the thinking
  /// and the calls of the first one are refused if they are sent back.
  late final List<Map<String, Object?>> contentToSendBack = () {
    final fallback = _content.lastIndexWhere((b) => b['type'] == 'fallback');
    return [
      for (final (index, block) in _content.indexed)
        if (index >= fallback ||
            const {'text', 'fallback'}.contains(block['type']))
          // The API sometimes gives a text that is empty or only has line
          // breaks, but refuses to receive it.
          if (block['type'] != 'text' ||
              (block['text'] as String).trim().isNotEmpty)
            block,
    ];
  }();

  List<ChatToolCall> get toolCalls => [
    for (final block in contentToSendBack)
      if (block case {
        'type': 'tool_use',
        'id': final String id,
        'name': final String name,
        'input': final Map<String, Object?> input,
      })
        ChatToolCall(
          id: id,
          name: name,
          input: input.containsKey(_unreadableKey) ? null : input,
        ),
  ];

  /// The counts of the API are totals since the beginning of the answer.
  void addUsage(Object? usage) {
    if (usage is! Map<String, Object?>) return;
    for (final MapEntry(:key, :value) in usage.entries) {
      if (value != null) _usage[key] = value;
    }
  }

  /// See ChatUsageKnown. When a model declined and another one answered,
  /// "iterations" has one element per model; the counts outside it are only
  /// those of the last one.
  List<AiUsage> get usage {
    final attempts = switch (_usage['iterations']) {
      final List attempts when attempts.isNotEmpty =>
        attempts.cast<Map<String, Object?>>(),
      _ => [_usage],
    };
    // Why each model declined, in order.
    final categories = [
      for (final index in _blocks.keys.toList()..sort())
        if (_blocks[index] case final block! when block['type'] == 'fallback')
          switch (block['trigger']) {
            {'category': final String category} => category,
            _ => null,
          },
      if (stopReason == 'refusal') refusalCategory,
    ];
    final hasFallback = attempts.any((a) => a['type'] == 'fallback_message');
    // After a fallback, all the attempts but the last one declined.
    final declined = stopReason == 'refusal'
        ? attempts.length
        : hasFallback
        ? attempts.length - 1
        : 0;
    return [
      for (final (index, attempt) in attempts.indexed)
        if (index >= declined ||
            _isBilled(attempt, categories.elementAtOrNull(index)))
          AiUsage(
            model: attempt['model'] as String? ?? model,
            inputTokens: _count(attempt, 'input_tokens'),
            outputTokens: _count(attempt, 'output_tokens'),
            cacheWriteTokens: _count(attempt, 'cache_creation_input_tokens'),
            cacheReadTokens: _count(attempt, 'cache_read_input_tokens'),
          ),
    ];
  }

  static int _count(Map<String, Object?> usage, String field) =>
      max(0, usage[field] as int? ?? 0);

  /// A model that declines before writing anything is only billed in these
  /// categories. From platform.claude.com, "Refusals and fallback pricing",
  /// read on 2026-12-31.
  static bool _isBilled(Map<String, Object?> attempt, String? category) =>
      _count(attempt, 'output_tokens') > 0 ||
      const {'bio', 'frontier_llm', 'reasoning_extraction'}.contains(category);
}
