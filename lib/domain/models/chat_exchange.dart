import 'ai_exception.dart';
import 'ai_request.dart';
import 'ai_usage.dart';
import 'chat_history_entry.dart';
import 'chat_message.dart';

// What the app and a ChatService say to each other. Names no provider.

/// Something the AI can ask the app to do.
class ChatTool {
  const ChatTool({
    required this.name,
    required this.description,
    required this.inputSchema,
  });

  final String name;

  /// For the AI: what the tool does and when to use it.
  final String description;

  /// The inputs, as a JSON Schema (a standard: every provider uses it).
  final Map<String, Object?> inputSchema;
}

/// The AI asks for a tool.
class ChatToolCall {
  const ChatToolCall({
    required this.id,
    required this.name,
    required this.input,
  });

  /// Given by the AI, to know which result answers which call.
  final String id;
  final String name;

  /// null if it was not readable JSON.
  final Map<String, Object?>? input;
}

class ChatToolResult {
  const ChatToolResult({
    required this.callId,
    required this.text,
    this.isError = false,
  });

  final String callId;
  final String text;

  /// True if the tool failed: [text] tells the AI why.
  final bool isError;
}

/// Something new to send to the AI.
sealed class ChatContent {
  const ChatContent();
}

/// A readable message.
class ChatTurn extends ChatContent {
  const ChatTurn(this.role, this.text, {this.photos = const []});

  final ChatRole role;
  final String text;

  /// Their paths: see [ChatRequest.readPhoto].
  final List<String> photos;
}

/// The results of all the tools that one answer asked for.
class ChatToolResults extends ChatContent {
  const ChatToolResults(this.results, {this.note});

  final List<ChatToolResult> results;

  /// A word from the app to the AI, after the results.
  final String? note;
}

/// What a call to the AI is for.
enum ChatPurpose {
  /// The answer to a question.
  answer,

  /// The summary of the conversation. The instructions, the tools and the
  /// history are those of an answer, with the request for the summary at the
  /// end: the AI has already read all the rest, so it costs far less.
  summary,

  /// The title of a conversation: a small call of its own, without tools.
  title,
}

/// One call to the AI.
class ChatRequest {
  const ChatRequest({
    required this.instructions,
    required this.tools,
    required this.history,
    required this.readPhoto,
    required this.whenStopped,
    required this.isStopped,
    this.canUseTools = true,
    this.purpose = ChatPurpose.answer,
  });

  /// The same for the whole conversation, as [tools].
  final String instructions;
  final List<ChatTool> tools;

  /// The whole conversation, new content included, oldest first. All written by
  /// the service that receives it: see ChatService.encode.
  final List<ChatHistoryEntry> history;

  /// Throws a FileSystemException if the photo is missing.
  final Future<AiFile> Function(String path) readPhoto;

  /// Completes if nobody waits for the answer any more.
  final Future<void> whenStopped;
  final bool Function() isStopped;

  /// False to get an answer without any new call to a tool.
  final bool canUseTools;

  final ChatPurpose purpose;
}

/// What arrives during one call to the AI, in order.
sealed class ChatEvent {
  const ChatEvent();
}

/// The AI accepted the request: it is answering.
class ChatAnswerStarted extends ChatEvent {
  const ChatAnswerStarted();
}

class ChatTextPiece extends ChatEvent {
  const ChatTextPiece(this.text);

  final String text;
}

/// What the call has used so far, for its price. Replaces the previous one.
class ChatUsageKnown extends ChatEvent {
  const ChatUsageKnown(this.usage);

  /// One element per model that worked and is billed, the one that answered
  /// last.
  final List<AiUsage> usage;
}

enum ChatEndReason {
  /// The answer is complete.
  answered,

  /// The AI waits for the results of its [ChatCallEnded.toolCalls].
  toolCalls,

  refused,

  /// Longest answer reached.
  truncated,

  /// The conversation has become too long for the AI.
  contextFull,
}

/// The last event of a call that was not cut.
class ChatCallEnded extends ChatEvent {
  const ChatCallEnded(this.reason, {this.toolCalls = const [], this.answer});

  final ChatEndReason reason;

  /// Never empty for [ChatEndReason.toolCalls], always for the others.
  final List<ChatToolCall> toolCalls;

  /// What to put in the history. null if the answer must not be sent back.
  final ChatHistoryEntry? answer;
}

/// Thrown by a ChatService, before any answer and at no cost, when the history
/// cannot be used (any more). A new one can be made from the messages.
class UnusableHistoryException implements Exception {
  const UnusableHistoryException(this.cause);

  /// What to tell the user if a new history does not help.
  final AiException cause;

  @override
  String toString() => 'UnusableHistoryException($cause)';
}
