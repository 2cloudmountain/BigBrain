import 'ai_request.dart';

/// What one answer of the AI used: kept to know what a course really costs.
class AiCall {
  const AiCall({
    required this.task,
    required this.model,
    required this.inputTokens,
    required this.outputTokens,
    required this.duration,
  });

  final AiTask task;

  /// The model that really answered: the price depends on it.
  final String model;

  final int inputTokens;
  final int outputTokens;

  /// From the sending to the end of the answer, new attempts included.
  final Duration duration;
}
