import '../library/document_reading.dart';
import '../models/chat_message.dart';

/// The instructions of the call that gives its title to a conversation.
const titlePromptPath = 'assets/prompts/chat_title.md';

/// The AI only reads the start of both texts: enough for a title, and almost
/// free.
const _maxQuestionLength = 600;
const _maxAnswerLength = 1200;

const _maxTitleLength = 60;

/// What the AI receives to write the title.
String titleRequestText(ChatMessage question, ChatMessage answer) {
  final asked = question.text.trim();
  return [
    '<question>',
    if (question.photoCount > 0)
      '(${question.photoCount} photo(s) jointe(s), non montrée(s) ici)',
    if (asked.isNotEmpty) asData(_start(asked, _maxQuestionLength)),
    '</question>',
    '<reponse>',
    asData(_start(answer.text.trim(), _maxAnswerLength)),
    '</reponse>',
  ].join('\n');
}

/// Never cuts a character made of two code units.
String _start(String text, int length) => text.length <= length
    ? text
    : '${String.fromCharCodes(text.runes.take(length))}…';

/// The title in the answer [text] of the AI, or null if there is none.
String? cleanTitle(String text) {
  final line = text
      .split('\n')
      .map((line) => line.trim())
      .firstWhere((line) => line.isNotEmpty, orElse: () => '');
  final title = line
      .replaceAll(RegExp(r'[*_`$#<>«»“”"\\]'), '')
      .replaceFirst(RegExp(r'^\s*titre\s*:', caseSensitive: false), '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .replaceFirst(RegExp(r'[\s.:,;]+$'), '')
      .trim();
  if (title.isEmpty) return null;
  if (title.length <= _maxTitleLength) return title;
  final cut = title.substring(0, _maxTitleLength);
  final space = cut.lastIndexOf(' ');
  return '${space < _maxTitleLength ~/ 2 ? cut : cut.substring(0, space)}…';
}
