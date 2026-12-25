import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Keeps the AI settings in the encrypted storage of the phone.
///
/// The encryption key stays in the Android Keystore: neither another app nor
/// a copy of the files can read the API key. That is why it is not in the
/// Drift database, which is a plain file.
class AiSettingsStorage {
  const AiSettingsStorage([this._storage = const FlutterSecureStorage()]);

  final FlutterSecureStorage _storage;

  static const _claudeKey = 'claude_api_key';
  static const _provider = 'ai_provider';

  /// null if no key was saved.
  Future<String?> readClaudeKey() => _storage.read(key: _claudeKey);

  Future<void> writeClaudeKey(String key) =>
      _storage.write(key: _claudeKey, value: key);

  Future<void> deleteClaudeKey() => _storage.delete(key: _claudeKey);

  /// Name of the chosen AiProvider, null if none was chosen.
  Future<String?> readProvider() => _storage.read(key: _provider);

  Future<void> writeProvider(String name) =>
      _storage.write(key: _provider, value: name);
}
