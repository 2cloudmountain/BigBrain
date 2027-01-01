import 'dart:async';

import '../../domain/models/ai_choice.dart';
import '../../domain/models/ai_provider.dart';
import '../../domain/models/ai_request.dart';
import '../services/ai/ai_service.dart';
import '../services/ai/ai_settings_storage.dart';
import '../services/ai/chat_service.dart';
import '../services/ai/claude_api_service.dart';
import '../services/ai/claude_client.dart';

/// Thrown when the text given as an API key cannot be one.
class MalformedKeyException implements Exception {
  const MalformedKeyException();
}

/// The AI, as seen by the rest of the app: the settings, and [ask], which
/// sends each request to the chosen provider.
class AiRepository {
  AiRepository({
    required this._storage,
    required this._fake,
    required this._claude,
    required this._fakeChat,
    required this._claudeChat,
    required this._choice,
  });

  final AiSettingsStorage _storage;
  final AiService _fake;
  final ClaudeApiService _claude;
  final ChatService _fakeChat;
  final ChatService _claudeChat;

  final AiChoice _choice;
  final _providerChanges = StreamController<void>.broadcast();

  /// Emits when the user chooses another provider.
  Stream<void> get providerChanges => _providerChanges.stream;

  /// Otherwise a choice saved earlier is ignored: the setting that shows it
  /// would not be visible.
  bool get canChooseProvider => _choice != AiChoice.none;

  bool get isTrial => _choice == AiChoice.trial;

  /// Claude, without a key, only gives an error: no call, no cost.
  AiProvider get _defaultProvider =>
      isTrial ? AiProvider.fake : AiProvider.claude;

  /// True if the screens must say that the answers are invented.
  Future<bool> mustTellAnswersAreInvented() async =>
      isTrial && await getProvider() == AiProvider.fake;

  Future<AiResponse> ask(AiRequest request) async {
    final service = switch (await getProvider()) {
      AiProvider.fake => _fake,
      AiProvider.claude => _claude,
    };
    return service.ask(request);
  }

  /// The AI of the chat: same choice as for the courses.
  Future<ChatService> getChatService() async => switch (await getProvider()) {
    AiProvider.fake => _fakeChat,
    AiProvider.claude => _claudeChat,
  };

  Future<AiProvider> getProvider() async {
    if (!canChooseProvider) return _defaultProvider;
    final name = await _storage.readProvider(isTrial: isTrial);
    return AiProvider.values.asNameMap()[name] ?? _defaultProvider;
  }

  Future<void> setProvider(AiProvider provider) async {
    await _storage.writeProvider(provider.name, isTrial: isTrial);
    _providerChanges.add(null);
  }

  /// The last 4 characters of the saved key, null if there is no key.
  /// The whole key never leaves the data layer.
  Future<String?> getClaudeKeyEnding() async {
    final key = await _storage.readClaudeKey();
    if (key == null) return null;
    return key.length <= 4 ? '' : key.substring(key.length - 4);
  }

  /// Saves the key, without the spaces and line breaks around it.
  /// Throws a MalformedKeyException if it does not look like a Claude key.
  Future<void> saveClaudeKey(String key) async {
    final cleanKey = key.trim();
    if (!ClaudeClient.isWellFormedKey(cleanKey)) {
      throw const MalformedKeyException();
    }
    await _storage.writeClaudeKey(cleanKey);
  }

  Future<void> deleteClaudeKey() => _storage.deleteClaudeKey();

  /// Makes a tiny real call, whatever the chosen provider.
  /// Throws an AiException if the key does not work.
  Future<void> testClaudeKey() => _claude.testKey();
}
