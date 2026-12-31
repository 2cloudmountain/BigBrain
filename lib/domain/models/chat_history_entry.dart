import 'ai_provider.dart';

/// A piece of the history that a provider wants to receive again, as it is.
class ChatHistoryEntry {
  const ChatHistoryEntry({
    required this.provider,
    required this.model,
    required this.content,
  });

  final AiProvider provider;
  final String model;

  /// Only the service of [provider] can read it.
  final String content;
}
