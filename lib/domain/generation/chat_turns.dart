import '../library/document_reading.dart';
import '../models/ai_exception.dart';
import '../models/chat_exchange.dart';
import '../models/chat_message.dart';
import '../models/conversation.dart';

/// What the AI receives for the question [question], sent after [previous] (the
/// answer before it, null for the first question).
///
/// An answer that did not end well is not in the history of the AI as the user
/// saw it: a note gives its text and what happened, before the question.
///
/// [photos]: those still on the phone. The AI is told about the others.
/// [attached]: see [attachedCardText]; only for the first question.
ChatTurn questionTurn(
  ChatMessage question, {
  ChatMessage? previous,
  List<String> photos = const [],
  String? attached,
}) {
  final lost = question.photoCount - photos.length;
  return ChatTurn(
    ChatRole.user,
    [
      ?attached,
      if (previous != null && previous.state != AnswerState.complete)
        _note(_unfinished(previous)),
      if (lost > 0)
        _note(
          '$lost photo(s) étai(en)t jointe(s) à ce message, mais tu ne peux '
          'plus la ou les voir.',
        ),
      if (question.text.trim().isNotEmpty) question.text,
    ].join('\n\n'),
    photos: photos,
  );
}

String _unfinished(ChatMessage answer) {
  final reason = switch (answer.state) {
    AnswerState.stopped => 'L’étudiant a arrêté ta réponse précédente.',
    AnswerState.interrupted || AnswerState.inProgress =>
      'Ta réponse précédente a été coupée (connexion perdue ou app fermée).',
    _ => switch (answer.error?.kind) {
      AiErrorKind.refused =>
        'Un contrôle de sécurité automatique a arrêté ta réponse précédente. '
            'N’en réécris pas le contenu et ne devine pas pourquoi.',
      AiErrorKind.truncated =>
        'Ta réponse précédente a atteint la longueur maximale et a été coupée.',
      _ => 'Ta réponse précédente a échoué (erreur technique).',
    },
  };
  final seen = answer.text.trim();
  return seen.isEmpty
      ? '$reason Il n’en a rien vu.'
      : '$reason Voici tout ce qu’il en a vu :\n'
            '<reponse_partielle>\n${asData(seen)}\n</reponse_partielle>';
}

String _note(String text) => '<note_app>$text</note_app>';

/// Follows the results of the last round of tools.
final lastRoundNote = _note(
  'Limite de recherches atteinte pour cette question. Réponds maintenant avec '
  'ce que tu as, et dis ce qui te manque.',
);

/// The card from which a conversation started. [document]: its course, as
/// read_document gives it; null if it no longer exists.
String attachedCardText(AttachedCard card, String? document) {
  final parts = [
    '<fiche_jointe>',
    'Cours : ${asData(card.courseTitle)}',
    if (card.context.isNotEmpty) 'Contexte : ${asData(card.context)}',
    'Recto :\n${asData(card.front)}',
    'Verso :\n${asData(card.back)}',
    '</fiche_jointe>',
  ];
  return [parts.join('\n'), ?document].join('\n\n');
}
