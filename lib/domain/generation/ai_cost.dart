import '../models/ai_call.dart';

/// Dollars per million tokens read (input) and written (output).
///
/// From platform.claude.com/docs/en/about-claude/pricing, read on 2026-12-25.
const _prices = <String, ({double input, double output})>{
  'claude-sonnet-5-6': (input: 2, output: 10),
  // The examples of the app.
  'fake': (input: 0, output: 0),
};

/// What [calls] cost in dollars, before taxes. null if the price of one of
/// the models is unknown (the API can answer with another model than the one
/// asked for): better no total than a wrong one.
double? costInDollars(Iterable<AiCall> calls) {
  var total = 0.0;
  for (final call in calls) {
    final price = _prices[call.model];
    if (price == null) return null;
    total +=
        (call.inputTokens * price.input + call.outputTokens * price.output) /
        1000000;
  }
  return total;
}

/// The time spent waiting for the answers of [calls].
Duration totalDuration(Iterable<AiCall> calls) =>
    calls.fold(Duration.zero, (total, call) => total + call.duration);
