import '../../domain/generation/ai_cost.dart';
import '../../domain/models/ai_usage.dart';
import '../../domain/use_cases/chat_engine.dart';
import '../generation/usage_text.dart';

/// Shows what each answer and each conversation cost. For the owner, who is
/// testing: build the app to distribute with --dart-define=CHAT_COSTS=false, or
/// change the default value here.
const showChatCosts = bool.fromEnvironment('CHAT_COSTS', defaultValue: true);

const untitledConversation = 'Nouvelle conversation';

/// Shown in a free trial, so that nobody learns from an example.
const inventedAnswersText = 'Version d’essai : réponses inventées, sans IA.';

/// Under the first question of a conversation started from a card.
String attachedCardLabel(String courseTitle) =>
    'Avec la fiche et le cours «\u00A0$courseTitle\u00A0»';

/// Instead of the photos of a question, after a backup is restored: it does not
/// contain them.
String lostPhotosText(int count) => count == 1
    ? '1 photo envoyée, qui n’est plus sur ce téléphone.'
    : '$count photos envoyées, qui ne sont plus sur ce téléphone.';

/// What the AI is doing, as shown to the user.
String chatStatusText(ChatStatus status) => switch (status) {
  ChatThinking() => 'Réflexion…',
  ChatSummarizing() => 'Résumé des messages précédents…',
  ChatSearching() => 'Recherche dans vos cours…',
  ChatReading(:final title) => 'Lecture de «\u00A0$title\u00A0»…',
  ChatWriting() => 'Rédaction de la réponse…',
};

/// "0,041 $". "environ" if a part of it is a guess, "au moins" if the price of
/// a model is unknown. null if the AI was not used.
String? chatCostText(Iterable<AiUsage> usage) {
  if (usage.isEmpty) return null;
  final total = usageCostInDollars(usage);
  if (total != null) {
    final text = costText(total);
    return usage.any((used) => used.isEstimated) ? 'environ $text' : text;
  }
  var known = 0.0;
  for (final used in usage) {
    known += usageCostInDollars([used]) ?? 0;
  }
  return known == 0 ? costText(null) : 'au moins ${costText(known)}';
}

const _months = [
  'janvier',
  'février',
  'mars',
  'avril',
  'mai',
  'juin',
  'juillet',
  'août',
  'septembre',
  'octobre',
  'novembre',
  'décembre',
];

/// "Aujourd’hui", "Hier", "28 décembre", or "28 décembre 2025" for another
/// year than the one of [now]. In the time of the phone.
String conversationDateText(DateTime date, DateTime now) {
  final day = date.toLocal();
  final today = now.toLocal();
  bool isDay(DateTime other) =>
      day.year == other.year &&
      day.month == other.month &&
      day.day == other.day;
  if (isDay(today)) return 'Aujourd’hui';
  // Not 24 hours before: a day can have 23 or 25.
  if (isDay(DateTime(today.year, today.month, today.day - 1))) return 'Hier';
  final text = '${day.day == 1 ? '1er' : day.day} ${_months[day.month - 1]}';
  return day.year == today.year ? text : '$text ${day.year}';
}
