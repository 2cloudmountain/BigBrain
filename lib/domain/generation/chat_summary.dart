import 'dart:math';

import '../library/document_reading.dart';
import '../models/chat_exchange.dart';
import '../models/chat_message.dart';

/// Above this context, a conversation is summarized for the AI before its next
/// question: the whole of it is sent, and paid for, with each question.
const summaryThreshold = 50000;

/// The last exchanges (a question and its answer) are not summarized: the next
/// question is most often about them.
const maxKeptExchanges = 3;

/// All of them together, in tokens. With the instructions, a summary and a
/// question with its photos, the new history stays under [summaryThreshold]:
/// a summary never leads to another one at once.
const maxKeptTokens = 12000;

/// The most a photo can use: see shrinkPhoto.
const _photoTokens = 4800;

/// The index of the last message to summarize among [messages], which start
/// with a question and end with an answer. There is always at least one
/// exchange to summarize, even if it is the last one.
int summaryEnd(List<ChatMessage> messages) {
  var end = messages.length - 1;
  var tokens = 0;
  for (var kept = 0; kept < maxKeptExchanges && end > 1; kept++) {
    tokens += _tokensOf(messages[end]) + _tokensOf(messages[end - 1]);
    if (tokens > maxKeptTokens) break;
    end -= 2;
  }
  return end;
}

/// About 3 characters per token in French with formulas.
int _tokensOf(ChatMessage message) =>
    (message.text.length / 3).ceil() + message.photos.length * _photoTokens;

/// Asks for the summary, at the end of the history. [keptExchanges]: how many
/// the AI will see again after it.
Future<ChatTurn> summaryRequestTurn(
  Future<String> Function(String path) load, {
  required int keptExchanges,
}) async {
  final prompt = await load('assets/prompts/chat_summary.md');
  final kept = switch (max(0, keptExchanges)) {
    0 =>
      'Garde donc aussi les étapes et les formules de ta dernière réponse : '
          'la suite portera sans doute dessus.',
    1 =>
      'Seul le texte du dernier échange te sera redonné : ne le recopie pas, '
          'mais garde ce que tu as lu dans les documents pour y répondre.',
    final count =>
      'Seul le texte des $count derniers échanges te sera redonné : ne le '
          'recopie pas, mais garde ce que tu as lu dans les documents pour y '
          'répondre.',
  };
  return ChatTurn(
    ChatRole.user,
    '<note_app>\n'
    '${prompt.trim().replaceFirst('{derniers_echanges}', kept)}\n'
    '</note_app>',
  );
}

/// The start of the new history.
ChatTurn summaryTurn(String summary) => ChatTurn(
  ChatRole.user,
  '<note_app>Le début de cette conversation est remplacé par le résumé que tu '
  'en as fait. Pour citer un document qui y figure, relis-le d’abord avec son '
  'identifiant.</note_app>\n\n'
  '<resume>\n${asData(summary.trim())}\n</resume>',
);
