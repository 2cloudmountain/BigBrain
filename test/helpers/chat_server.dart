import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// The blocks of an answer of Claude, as the API gives them.
Map<String, Object?> thinking(String signature, [String text = '']) => {
  'type': 'thinking',
  'thinking': text,
  'signature': signature,
};
Map<String, Object?> textBlock(String text) => {'type': 'text', 'text': text};
Map<String, Object?> toolUse(
  String id,
  String name,
  Map<String, Object?> input,
) => {'type': 'tool_use', 'id': id, 'name': name, 'input': input};
Map<String, Object?> fallbackBlock(String from, String to, String? category) =>
    {
      'type': 'fallback',
      'from': {'model': from},
      'to': {'model': to},
      'trigger': {'type': 'refusal', 'category': category},
    };

const defaultUsage = {
  'input_tokens': 10,
  'cache_creation_input_tokens': 200,
  'cache_read_input_tokens': 3000,
  'output_tokens': 40,
};

/// The events of an answer made of [blocks], each long field in two pieces.
List<Map<String, Object?>> claudeEvents(
  List<Map<String, Object?>> blocks, {
  String stop = 'end_turn',
  String model = 'claude-sonnet-5-6',
  Map<String, Object?> usage = defaultUsage,
  Map<String, Object?>? stopDetails,
}) => [
  {
    'type': 'message_start',
    'message': {
      'id': 'msg_1',
      'role': 'assistant',
      'content': <Object?>[],
      'model': model,
      'usage': {...usage, 'output_tokens': 1}..remove('iterations'),
    },
  },
  {'type': 'ping'},
  for (final (index, block) in blocks.indexed) ...[
    {
      'type': 'content_block_start',
      'index': index,
      'content_block': switch (block['type']) {
        'text' => {...block, 'text': ''},
        'thinking' => {...block, 'thinking': '', 'signature': ''},
        'tool_use' => {...block, 'input': <String, Object?>{}},
        _ => block,
      },
    },
    for (final delta in switch (block['type']) {
      'text' => [
        for (final piece in _halves(block['text'] as String))
          {'type': 'text_delta', 'text': piece},
      ],
      'thinking' => [
        for (final piece in _halves(block['thinking'] as String))
          {'type': 'thinking_delta', 'thinking': piece},
        for (final piece in _halves(block['signature'] as String))
          {'type': 'signature_delta', 'signature': piece},
      ],
      'tool_use' => [
        for (final piece in _halves(jsonEncode(block['input'])))
          {'type': 'input_json_delta', 'partial_json': piece},
      ],
      _ => const <Map<String, Object?>>[],
    })
      {'type': 'content_block_delta', 'index': index, 'delta': delta},
    {'type': 'content_block_stop', 'index': index},
  ],
  {
    'type': 'message_delta',
    'delta': {'stop_reason': stop, 'stop_details': ?stopDetails},
    'usage': usage,
  },
  {'type': 'message_stop'},
];

List<String> _halves(String text) => [
  text.substring(0, text.length ~/ 2),
  text.substring(text.length ~/ 2),
];

List<int> sse(Map<String, Object?> event) =>
    utf8.encode('event: ${event['type']}\ndata: ${jsonEncode(event)}\n\n');

/// Plays the role of the Claude API: one element of [replies] per request.
class FakeClaudeServer {
  final replies = <FutureOr<http.StreamedResponse> Function()>[];

  /// The bodies received, as sent.
  final bodies = <String>[];
  final headers = <Map<String, String>>[];

  /// The same for the calls that ask for a title, apart: they are made after
  /// the answer, while the test does something else. Without a reply, they fail.
  final titleReplies = <FutureOr<http.StreamedResponse> Function()>[];
  final titleRequests = <Map<String, Object?>>[];

  late final http.Client client = MockClient.streaming((request, body) async {
    final text = utf8.decode(await body.toBytes());
    final json = jsonDecode(text) as Map<String, Object?>;
    if (!json.containsKey('tools')) {
      titleRequests.add(json);
      if (titleReplies.isEmpty) throw http.ClientException('no title');
      return titleReplies.removeAt(0)();
    }
    headers.add(request.headers);
    bodies.add(text);
    if (replies.isEmpty) throw StateError('Unexpected request');
    return replies.removeAt(0)();
  });

  List<Map<String, Object?>> get requests => [
    for (final body in bodies) jsonDecode(body) as Map<String, Object?>,
  ];

  List<List<Map<String, Object?>>> get messages => [
    for (final request in requests)
      (request['messages'] as List).cast<Map<String, Object?>>(),
  ];

  void answer(
    List<Map<String, Object?>> blocks, {
    String stop = 'end_turn',
    Map<String, Object?> usage = defaultUsage,
    Map<String, Object?>? stopDetails,
  }) => events(
    claudeEvents(blocks, stop: stop, usage: usage, stopDetails: stopDetails),
  );

  void title(String text, {String stop = 'end_turn'}) => titleReplies.add(
    () => http.StreamedResponse(
      Stream.fromIterable(claudeEvents([textBlock(text)], stop: stop).map(sse)),
      200,
    ),
  );

  void events(List<Map<String, Object?>> events) => replies.add(
    () => http.StreamedResponse(Stream.fromIterable(events.map(sse)), 200),
  );

  /// Only the first [count] events, then the connection closes, or fails.
  void cut(List<Map<String, Object?>> events, int count, {Object? error}) =>
      replies.add(
        () => http.StreamedResponse(() async* {
          yield* Stream.fromIterable(events.take(count).map(sse));
          if (error != null) throw error;
        }(), 200),
      );

  /// The answer arrives when the test wants.
  StreamController<List<int>> open() {
    final controller = StreamController<List<int>>();
    replies.add(() => http.StreamedResponse(controller.stream, 200));
    return controller;
  }

  void error(
    int status,
    String message, {
    String type = 'invalid_request_error',
  }) => replies.add(
    () => http.StreamedResponse(
      Stream.value(
        utf8.encode(
          jsonEncode({
            'type': 'error',
            'error': {'type': type, 'message': message},
          }),
        ),
      ),
      status,
    ),
  );

  void fail(Object error) => replies.add(() => throw error);
}
