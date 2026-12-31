import 'ai_exception.dart';
import 'ai_usage.dart';

/// Who wrote a message. The names are saved in the database: do not rename
/// them.
enum ChatRole { user, assistant }

/// How far an answer went. The names are saved in the database: do not rename
/// them.
enum AnswerState {
  /// The text is arriving.
  inProgress,

  complete,

  /// The user stopped it.
  stopped,

  /// The connection was cut, or the app was closed, during the answer.
  interrupted,

  /// See ChatMessage.error.
  failed,
}

/// A document that the app gave to the AI for an answer.
class UsedDocument {
  const UsedDocument({required this.courseId, required this.title});

  /// null once the document is deleted.
  final int? courseId;

  /// Its title when it was used.
  final String title;
}

/// One message of a conversation: a question, or an answer of the AI.
class ChatMessage {
  const ChatMessage({
    required this.id,
    required this.conversationId,
    required this.role,
    required this.text,
    required this.createdAt,
    this.photos = const [],
    this.photoCount = 0,
    this.state = AnswerState.complete,
    this.error,
    this.documents = const [],
    this.usage = const [],
    this.summary,
  });

  final String id;
  final String conversationId;
  final ChatRole role;

  /// Markdown + LaTeX. What was received, if the answer did not end.
  final String text;

  /// In UTC.
  final DateTime createdAt;

  /// The photos still on the phone: see ChatRepository.readPhotos.
  final List<String> photos;

  /// How many were sent with the message.
  final int photoCount;

  /// True after a backup is restored: it does not contain the photos.
  bool get hasLostPhotos => photos.length < photoCount;

  /// Always complete for a question.
  final AnswerState state;

  /// Not null if [state] is failed.
  final AiException? error;

  /// What the AI read to answer, in order.
  final List<UsedDocument> documents;

  /// One element per call to the AI, or more if several models worked on it.
  final List<AiUsage> usage;

  /// Summary, for the AI, of the conversation up to this message included. null
  /// for most messages; the last one of the conversation is the useful one.
  final String? summary;
}
