import '../../../domain/models/ai_request.dart';
import '../../../domain/models/document_kind.dart';
import 'ai_service.dart';

/// Answers with the example text and cards of each kind of document, after a
/// short wait.
///
/// For development and tests: no network, no key, no cost.
class FakeAiService implements AiService {
  const FakeAiService({
    required this.loadAsset,
    this.delay = const Duration(seconds: 2),
  });

  /// Reads a file of assets/ (rootBundle.loadString in the app).
  final Future<String> Function(String path) loadAsset;

  /// Imitates the time a real AI takes.
  final Duration delay;

  @override
  Future<AiResponse> ask(AiRequest request) async {
    await Future<void>.delayed(delay);
    final (textFile, cardsFile) = switch (request.kind) {
      DocumentKind.course => ('course.md', 'cards.json'),
      DocumentKind.exam => ('exam.md', 'exam_cards.json'),
      DocumentKind.exercises => ('exercises.md', 'exercises_cards.json'),
    };
    final text = switch (request.task) {
      AiTask.course => await loadAsset('assets/examples/$textFile'),
      AiTask.review => '{"fixes": []}',
      // Same shape as in assets/prompts/cards.md; the example files only
      // contain the list.
      AiTask.cards =>
        // Made from the pages, they also have a title: see page_cards.md.
        '{${request.files.isEmpty ? '' : '"title": "Fiches d’exemple", '}'
            '"cards": ${await loadAsset('assets/examples/$cardsFile')}}',
    };
    return AiResponse(text: text, model: 'fake');
  }
}
