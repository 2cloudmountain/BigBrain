import 'dart:convert';
import 'dart:io';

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
/// - "boucle": it never stops asking for tools, until the app forbids it;
/// - "longue conversation": it claims to have read 60,000 tokens, so the app
///   asks for a summary before the next question;
/// - "sans titre": it cannot give a title;
/// - "sans résumé": it cannot summarize the conversation.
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
    ChatTurn(:final role, :final text, :final photos) => {
      'role': role.name,
      'text': text,
      if (photos.isNotEmpty) 'photos': photos,
    },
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
    try {
      for (final entry in history) {
        for (final path in _photosOf(entry)) {
          await request.readPhoto(path);
        }
      }
    } on FileSystemException {
      throw const UnusableHistoryException(
        AiException(AiErrorKind.missingFiles),
      );
    }
    if (request.purpose != ChatPurpose.answer) {
      yield* _aside(request.purpose, history);
      return;
    }
    final asked = history.lastIndexWhere(
      (e) => e['role'] == ChatRole.user.name,
    );
    final question = _words(history[asked]);
    final photoCount = _photosOf(history[asked]).length;
    final results = [
      for (final entry in history.skip(asked + 1))
        ...(entry['results'] as List? ?? const []).cast<String>(),
    ];
    final has = ' ${searchWords(question).join(' ')} '.contains;

    if (has(' surcharge ')) throw const AiException(AiErrorKind.overloaded);
    yield const ChatAnswerStarted();
    final inputTokens = has(' longue conversation ') ? 60000 : 1000;
    yield ChatUsageKnown([AiUsage(model: 'fake', inputTokens: inputTokens)]);

    final call =
        !request.canUseTools ||
            has(' bonjour ') ||
            has(' merci ') ||
            question.isEmpty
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
        : photoCount > 0
        ? '${photoCount == 1 ? 'Votre photo est bien arrivée.' : 'Vos $photoCount photos sont bien arrivées.'}\n\n$_afterPhoto'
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
      AiUsage(
        model: 'fake',
        inputTokens: inputTokens,
        outputTokens: kept.length,
      ),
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

  /// Without the notes of the app, which are not the words of the user.
  static String _words(Map<String, Object?> entry) => (entry['text'] as String)
      .replaceAll(RegExp('<note_app>.*?</note_app>', dotAll: true), '')
      .trim();

  static List<String> _photosOf(Map<String, Object?> entry) =>
      (entry['photos'] as List? ?? const []).cast();

  /// A title or a summary.
  Stream<ChatEvent> _aside(
    ChatPurpose purpose,
    List<Map<String, Object?>> history,
  ) async* {
    final isTitle = purpose == ChatPurpose.title;
    final asked = [
      for (final entry in history)
        if (entry['role'] == ChatRole.user.name) _words(entry),
    ];
    final words = ' ${searchWords(asked.join(' ')).join(' ')} ';
    if (words.contains(isTitle ? ' sans titre ' : ' sans resume ')) {
      throw const AiException(AiErrorKind.overloaded);
    }
    yield const ChatAnswerStarted();
    yield const ChatUsageKnown([
      AiUsage(model: 'fake', inputTokens: 500, outputTokens: 20),
    ]);
    final text = isTitle
        ? _title(asked.single)
        : '**Résumé d’exemple**, écrit sans IA. '
              '${asked.where((text) => text.isNotEmpty).length} messages de '
              'l’étudiant.';
    yield ChatTextPiece(text);
    yield ChatCallEnded(
      ChatEndReason.answered,
      answer: _entry({'role': ChatRole.assistant.name, 'text': text}),
    );
  }

  /// The first words of the question.
  static String _title(String request) {
    final question =
        RegExp(
          '<question>(.*?)</question>',
          dotAll: true,
        ).firstMatch(request)?[1] ??
        '';
    final words = question
        .replaceAll(RegExp(r'^\s*\(\d+ photo.*'), '')
        .split(RegExp(r'[^\p{L}\p{N}’-]+', unicode: true))
        .where((word) => word.isNotEmpty)
        .take(4)
        .join(' ');
    return words.isEmpty
        ? 'Exercice en photo'
        : words[0].toUpperCase() + words.substring(1);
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

  static const _afterPhoto = r'''
**Réponse d'exemple**, écrite sans IA : le contenu de la photo n'a pas été lu.

1. On vérifie que $u_0 \ge 0$.
2. On suppose $u_n \ge 0$, et on montre que $u_{n+1} \ge 0$.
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
