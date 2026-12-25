import '../../../domain/models/ai_request.dart';
import 'ai_service.dart';

/// Answers with the example course and cards, after a short wait.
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
    final text = switch (request.task) {
      AiTask.course => await loadAsset('assets/examples/course.md'),
      AiTask.review => '{"fixes": []}',
      // Same shape as in assets/prompts/cards.md; the example file only
      // contains the list.
      AiTask.cards =>
        '{"cards": ${await loadAsset('assets/examples/cards.json')}}',
    };
    return AiResponse(text: text, model: 'fake');
  }
}
