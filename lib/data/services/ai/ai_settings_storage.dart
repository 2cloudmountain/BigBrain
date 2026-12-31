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
  static const _trialProvider = 'trial_ai_provider';

  /// A trial version can replace a debug one, whose choice must not be taken
  /// for the one of the trial.
  static String _providerKey(bool isTrial) =>
      isTrial ? _trialProvider : _provider;

  /// null if no key was saved.
  Future<String?> readClaudeKey() => _storage.read(key: _claudeKey);

  Future<void> writeClaudeKey(String key) =>
      _storage.write(key: _claudeKey, value: key);

  Future<void> deleteClaudeKey() => _storage.delete(key: _claudeKey);

  /// Name of the chosen AiProvider, null if none was chosen.
  Future<String?> readProvider({bool isTrial = false}) =>
      _storage.read(key: _providerKey(isTrial));

  Future<void> writeProvider(String name, {bool isTrial = false}) =>
      _storage.write(key: _providerKey(isTrial), value: name);
}
