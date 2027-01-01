import 'dart:convert';

import 'package:big_brain/data/repositories/ai_repository.dart';
import 'package:big_brain/data/services/ai/ai_settings_storage.dart';
import 'package:big_brain/data/services/ai/claude_api_service.dart';
import 'package:big_brain/data/services/ai/claude_chat_service.dart';
import 'package:big_brain/data/services/ai/fake_ai_service.dart';
import 'package:big_brain/data/services/ai/fake_chat_service.dart';
import 'package:big_brain/domain/models/ai_choice.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// Has the format of a key, but is not one.
const testKey = 'sk-ant-test-0000000000000000000000-WXYZ';

/// An AiRepository without network. [onSend] plays the role of the Claude
/// server; by default, any call fails the test.
///
/// The encrypted storage only exists on a phone: here it is replaced by a Map
/// that contains [saved].
AiRepository testAiRepository({
  MockClientHandler? onSend,
  Map<String, String> saved = const {},
  AiChoice choice = AiChoice.debug,
}) {
  FlutterSecureStorage.setMockInitialValues({...saved});
  const storage = AiSettingsStorage();
  final client = MockClient(
    onSend ?? (_) => throw StateError('Unexpected network call'),
  );
  return AiRepository(
    storage: storage,
    fake: FakeAiService(
      loadAsset: (path) async => '["$path"]',
      delay: Duration.zero,
    ),
    claude: ClaudeApiService(
      client: client,
      readKey: storage.readClaudeKey,
      wait: (_) async {},
    ),
    fakeChat: const FakeChatService(delay: Duration.zero),
    claudeChat: ClaudeChatService(
      client: client,
      readKey: storage.readClaudeKey,
      wait: (_) async {},
    ),
    choice: choice,
  );
}

/// An error of the Claude API.
http.Response claudeError(
  int status,
  String type, {
  String? code,
  String message = 'Some message',
  Map<String, String> headers = const {},
}) => http.Response(
  jsonEncode({
    'type': 'error',
    'error': {
      'type': type,
      'message': message,
      if (code != null) 'details': {'error_code': code},
    },
  }),
  status,
  headers: headers,
);

/// A streamed answer of the Claude API, made of [pieces].
String claudeStream(
  List<String> pieces, {
  String stopReason = 'end_turn',
  bool finished = true,
}) => [
  {
    'type': 'message_start',
    'message': {
      'model': 'claude-sonnet-5-6',
      'usage': {'input_tokens': 120, 'output_tokens': 1},
    },
  },
  {
    'type': 'content_block_start',
    'index': 0,
    'content_block': {'type': 'thinking', 'thinking': ''},
  },
  {'type': 'ping'},
  for (final piece in pieces)
    {
      'type': 'content_block_delta',
      'index': 1,
      'delta': {'type': 'text_delta', 'text': piece},
    },
  if (finished) ...[
    {
      'type': 'message_delta',
      'delta': {'stop_reason': stopReason},
      'usage': {'output_tokens': 45},
    },
    {'type': 'message_stop'},
  ],
].map((e) => 'event: ${e['type']}\ndata: ${jsonEncode(e)}\n\n').join();
