import 'dart:convert';

import '../../../domain/models/ai_exception.dart';
import '../../../domain/models/ai_provider.dart';
import '../../../domain/models/ai_usage.dart';
import '../../../domain/models/chat_exchange.dart';
import '../../../domain/models/chat_history_entry.dart';
import '../../../domain/models/chat_message.dart';
import '../../../domain/text/search_words.dart';
import '../../../domain/use_cases/library_tools.dart';
import 'chat_service.dart';

/// Chats with invented answers, for development and tests: no network, no key,
/// no cost. It really uses the tools: it searches the words of the question in
/// the library, opens the first document found, and quotes it.
///
/// A word anywhere in the question chooses another case:
/// - "bonjour" or "merci": an answer without any search;
/// - "hors cours": nothing found, "Pas dans vos cours";
/// - "faute": the course is wrong, "Erreur dans votre cours";
/// - "coupure": the connection is lost in the middle of the answer;
/// - "refus": the AI declines after a few words;
/// - "trop long": the answer reaches the maximum length;
/// - "surcharge": an error before any answer;
/// - "boucle": it never stops asking for tools, until the app forbids it.
class FakeChatService implements ChatService {
  const FakeChatService({this.delay = const Duration(milliseconds: 40)});

  /// Between two pieces of text. The first piece takes 20 times longer.
  final Duration delay;

  @override
  AiProvider get provider => AiProvider.fake;

  @override
  String get model => 'fake';

  @override
  ChatHistoryEntry encode(ChatContent content) => _entry(switch (content) {
    ChatTurn(:final role, :final text) => {'role': role.name, 'text': text},
    ChatToolResults(:final results) => {
      'results': [for (final result in results) result.text],
    },
  });

  ChatHistoryEntry _entry(Map<String, Object?> content) => ChatHistoryEntry(
    provider: provider,
    model: model,
    content: jsonEncode(content),
  );

  @override
  Stream<ChatEvent> send(ChatRequest request) async* {
    await Future<void>.delayed(delay * 20);
    final history = [
      for (final entry in request.history)
        jsonDecode(entry.content) as Map<String, Object?>,
    ];
    final asked = history.lastIndexWhere(
      (e) => e['role'] == ChatRole.user.name,
    );
    // The notes of the app are not the words of the user.
    final question = (history[asked]['text'] as String)
        .replaceAll(RegExp('<note_app>.*?</note_app>', dotAll: true), '')
        .trim();
    final results = [
      for (final entry in history.skip(asked + 1))
        ...(entry['results'] as List? ?? const []).cast<String>(),
    ];
    final has = ' ${searchWords(question).join(' ')} '.contains;

    if (has(' surcharge ')) throw const AiException(AiErrorKind.overloaded);
    yield const ChatAnswerStarted();
    yield const ChatUsageKnown([AiUsage(model: 'fake', inputTokens: 1000)]);

    final call = !request.canUseTools || has(' bonjour ') || has(' merci ')
        ? null
        : has(' boucle ')
        ? _search('boucle ${results.length + 1}', results.length)
        : switch (results) {
            [] => _search(question, 0),
            [final found] when !has(' hors cours ') => _read(found),
            _ => null,
          };
    if (call != null) {
      yield ChatCallEnded(
        ChatEndReason.toolCalls,
        toolCalls: [call],
        answer: _entry({'call': call.name}),
      );
      return;
    }

    final text = has(' bonjour ') || has(' merci ')
        ? 'Avec plaisir. Quelle notion voulez-vous revoir ?'
        : has(' faute ')
        ? _courseIsWrong
        : results.length == 2 && !has(' boucle ')
        ? _quote(results.last)
        : _notInCourses;
    final isCut = has(' coupure ');
    final isRefused = has(' refus ');
    final isTooLong = has(' trop long ');
    final pieces = _pieces.allMatches(text).map((m) => m[0]!).toList();
    final kept = isCut || isRefused || isTooLong
        ? pieces.take(pieces.length ~/ 2)
        : pieces;
    for (final piece in kept) {
      yield ChatTextPiece(piece);
      await Future<void>.delayed(delay);
    }
    if (isCut) throw const AiException(AiErrorKind.network, 'answer cut');
    yield ChatUsageKnown([
      AiUsage(model: 'fake', inputTokens: 1000, outputTokens: kept.length),
    ]);
    yield isRefused
        ? const ChatCallEnded(ChatEndReason.refused)
        : isTooLong
        ? const ChatCallEnded(ChatEndReason.truncated)
        : ChatCallEnded(
            ChatEndReason.answered,
            answer: _entry({'role': ChatRole.assistant.name, 'text': text}),
          );
  }

  static ChatToolCall _search(String words, int number) => ChatToolCall(
    id: 'search_$number',
    name: LibraryTools.searchName,
    input: {'query': words.length > 150 ? words.substring(0, 150) : words},
  );

  /// null if the search found nothing.
  static ChatToolCall? _read(String found) {
    final id = RegExp(r'\[id (\d+)\]').firstMatch(found)?[1];
    if (id == null) return null;
    return ChatToolCall(
      id: 'read_1',
      name: LibraryTools.readName,
      input: {'document_id': int.parse(id)},
    );
  }

  /// The first sentence of the document that is not a heading or a formula.
  static String _quote(String document) {
    final title = RegExp('titre="([^"]*)"').firstMatch(document)?[1];
    final sentence = document
        .split('\n')
        .map((line) => line.replaceFirst(RegExp(r'^\s*(?:>\s?)+'), '').trim())
        .where((line) => RegExp(r'^[A-ZÀ-Ü][^|]{20,}$').hasMatch(line))
        .firstOrNull;
    return '> [!info] Définition (exemple) – ${title ?? 'votre cours'}\n'
        '> ${sentence ?? 'Ce document est vide ou n’a que son plan.'}\n\n'
        '$_afterQuote';
  }

  static const _afterQuote = r'''
**Réponse d'exemple**, écrite sans IA. Le début vient de votre document, la suite est toujours la même.

On pose $f(x) = x^2$ sur $\mathbb{R}$. Pour tout réel $x$ :
$$
f(x) \ge 0
$$
L'égalité a lieu seulement en $0$, donc $f$ a un minimum, égal à $0$.
''';

  static const _notInCourses = r'''
> [!note] Pas dans vos cours
> Je n'ai rien trouvé sur ce sujet dans vos documents. Ce qui suit vient de mes connaissances.

**Réponse d'exemple**, écrite sans IA. Une suite croissante et majorée converge : par exemple $u_n = 1 - \frac{1}{n}$ a pour limite $1$.
''';

  static const _courseIsWrong = r'''
> [!warning] Erreur dans votre cours
> Il est écrit $(a + b)^2 = a^2 + b^2$. La bonne formule est $(a + b)^2 = a^2 + 2ab + b^2$ : le double produit a été oublié.

**Réponse d'exemple**, écrite sans IA. Avec $a = b = 1$, on trouve $4$ et non $2$.
''';

  static final _pieces = RegExp(r'\S+\s*|\s+');
}
