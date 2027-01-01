import 'ai_usage.dart';

/// A card, and its course, given to the AI at the start of a conversation. The
/// texts are a copy: they stay when the card or the course is deleted.
class AttachedCard {
  const AttachedCard({
    required this.cardId,
    required this.context,
    required this.front,
    required this.back,
    required this.courseId,
    required this.courseTitle,
  });

  /// null once the card is deleted.
  final int? cardId;
  final String context;
  final String front;
  final String back;

  /// null once the course is deleted.
  final int? courseId;
  final String courseTitle;
}

/// A conversation with the AI, without its messages.
class Conversation {
  const Conversation({
    required this.id,
    required this.title,
    required this.createdAt,
    required this.lastMessageAt,
    this.card,
    this.usage = const [],
  });

  final String id;

  /// null until the AI, or the user, gives one.
  final String? title;

  /// In UTC, as [lastMessageAt].
  final DateTime createdAt;

  /// Date of the last question.
  final DateTime lastMessageAt;

  /// The card it started from, if there is one.
  final AttachedCard? card;

  /// What the title, the summaries, and the answers deleted when a question was
  /// edited used. The other answers have their own usage:
  /// see ChatMessage.usage.
  final List<AiUsage> usage;
}
