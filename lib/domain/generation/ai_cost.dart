import '../models/ai_call.dart';
import '../models/ai_expense.dart';
import '../models/ai_usage.dart';

typedef _Price = ({
  double input,
  double cacheWrite,
  double cacheRead,
  double output,
});

/// Dollars per million tokens: read (input), saved in the cache for 5 minutes,
/// read from the cache, and written (output).
///
/// From platform.claude.com/docs/en/about-claude/pricing, read on 2026-12-31.
const _prices = <String, _Price>{
  'claude-sonnet-5-6': (input: 2, cacheWrite: 2.5, cacheRead: 0.1, output: 10),
  // The API may answer with one of these instead.
  'claude-sonnet-5-5': (input: 2, cacheWrite: 2.5, cacheRead: 0.1, output: 10),
  'claude-sonnet-5': (input: 2, cacheWrite: 2.5, cacheRead: 0.2, output: 10),
  // The examples of the app.
  'fake': (input: 0, cacheWrite: 0, cacheRead: 0, output: 0),
};

/// What [calls] cost in dollars, before taxes. null if the price of one of
/// the models is unknown (the API can answer with another model than the one
/// asked for): better no total than a wrong one.
double? costInDollars(Iterable<AiCall> calls) {
  var total = 0.0;
  for (final call in calls) {
    final cost = _cost(
      AiUsage(
        model: call.model,
        inputTokens: call.inputTokens,
        outputTokens: call.outputTokens,
      ),
    );
    if (cost == null) return null;
    total += cost;
  }
  return total;
}

/// Same as [costInDollars], for the answers of the chat.
double? usageCostInDollars(Iterable<AiUsage> usage) {
  var total = 0.0;
  for (final used in usage) {
    final cost = _cost(used);
    if (cost == null) return null;
    total += cost;
  }
  return total;
}

/// Money spent. [isComplete] is false if the price of a model is unknown: the
/// real amount is then higher than [dollars].
typedef Spending = ({double dollars, bool isComplete});

/// What [expenses] cost before taxes, in total and in the month of [now] (the
/// month of the phone, not the UTC one).
({Spending month, Spending total}) spendingOf(
  Iterable<AiExpense> expenses,
  DateTime now,
) {
  final today = now.toLocal();
  bool isThisMonth(AiExpense expense) {
    final date = expense.spentAt.toLocal();
    return date.year == today.year && date.month == today.month;
  }

  return (month: _sum(expenses.where(isThisMonth)), total: _sum(expenses));
}

Spending _sum(Iterable<AiExpense> expenses) {
  var dollars = 0.0;
  var isComplete = true;
  for (final expense in expenses) {
    final cost = _cost(
      AiUsage(
        model: expense.model,
        inputTokens: expense.inputTokens,
        outputTokens: expense.outputTokens,
        cacheWriteTokens: expense.cacheWriteTokens,
        cacheReadTokens: expense.cacheReadTokens,
      ),
    );
    if (cost == null) {
      isComplete = false;
    } else {
      dollars += cost;
    }
  }
  return (dollars: dollars, isComplete: isComplete);
}

/// null if the price of the model is unknown.
double? _cost(AiUsage usage) {
  final price = _prices[usage.model];
  if (price == null) return null;
  return (usage.inputTokens * price.input +
          usage.cacheWriteTokens * price.cacheWrite +
          usage.cacheReadTokens * price.cacheRead +
          usage.outputTokens * price.output) /
      1000000;
}

/// The time spent waiting for the answers of [calls].
Duration totalDuration(Iterable<AiCall> calls) =>
    calls.fold(Duration.zero, (total, call) => total + call.duration);
