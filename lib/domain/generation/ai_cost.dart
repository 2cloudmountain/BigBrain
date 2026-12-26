import '../models/ai_call.dart';
import '../models/ai_expense.dart';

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
    final cost = _cost(call.model, call.inputTokens, call.outputTokens);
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
      expense.model,
      expense.inputTokens,
      expense.outputTokens,
    );
    if (cost == null) {
      isComplete = false;
    } else {
      dollars += cost;
    }
  }
  return (dollars: dollars, isComplete: isComplete);
}

/// null if the price of [model] is unknown.
double? _cost(String model, int inputTokens, int outputTokens) {
  final price = _prices[model];
  if (price == null) return null;
  return (inputTokens * price.input + outputTokens * price.output) / 1000000;
}

/// The time spent waiting for the answers of [calls].
Duration totalDuration(Iterable<AiCall> calls) =>
    calls.fold(Duration.zero, (total, call) => total + call.duration);
