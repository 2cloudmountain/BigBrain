import '../../../domain/models/ai_provider.dart';
import '../../../domain/models/chat_exchange.dart';
import '../../../domain/models/chat_history_entry.dart';

/// An AI that chats and can ask for tools, whoever provides it.
///
/// Adding a provider is writing this class once more: the database, ChatEngine
/// and the screens only know these neutral types.
abstract interface class ChatService {
  /// Written on each entry of the history. A service only receives the entries
  /// that have its own [provider] and [model].
  AiProvider get provider;
  String get model;

  /// [content] in the format of the provider. Always the same for the same
  /// content: it is saved, then sent again with every later call.
  ChatHistoryEntry encode(ChatContent content);

  /// Makes one call. Ends with a ChatCallEnded, or with an error: an
  /// AiException, or an UnusableHistoryException before any answer.
  ///
  /// It never runs a tool, and never calls again once an answer has started.
  Stream<ChatEvent> send(ChatRequest request);
}
