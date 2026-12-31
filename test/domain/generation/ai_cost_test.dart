import 'package:big_brain/domain/generation/ai_cost.dart';
import 'package:big_brain/domain/models/ai_call.dart';
import 'package:big_brain/domain/models/ai_expense.dart';
import 'package:big_brain/domain/models/ai_request.dart';
import 'package:big_brain/domain/models/ai_usage.dart';
import 'package:big_brain/ui/generation/usage_text.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  AiCall call(String model, int input, int output) => AiCall(
    task: AiTask.course,
    model: model,
    inputTokens: input,
    outputTokens: output,
    duration: const Duration(seconds: 40),
  );

  test('input and output have their own price', () {
    final calls = [
      call('claude-sonnet-5-6', 1000000, 0),
      call('claude-sonnet-5-6', 0, 100000),
    ];
    expect(costInDollars(calls), closeTo(3, 1e-9));
    expect(totalDuration(calls), const Duration(seconds: 80));
  });

  test('the models the API may answer with have a price', () {
    for (final model in ['claude-sonnet-5-5', 'claude-sonnet-5']) {
      expect(costInDollars([call(model, 1000000, 100000)]), closeTo(3, 1e-9));
    }
  });

  test('the fake AI is free, an unknown model has no price', () {
    expect(costInDollars([call('fake', 10, 10)]), 0);
    expect(
      costInDollars([call('claude-sonnet-5-6', 10, 10), call('new', 1, 1)]),
      isNull,
    );
  });

  test('spending of the month: in local time, and incomplete if unknown', () {
    AiExpense expense(DateTime date, {String model = 'claude-sonnet-5-6'}) =>
        AiExpense(
          spentAt: date.toUtc(),
          model: model,
          inputTokens: 0,
          outputTokens: 100000,
        );
    final now = DateTime(2026, 12, 26);
    final expenses = [
      expense(DateTime(2025, 12, 26)),
      expense(DateTime(2026, 11, 30, 23, 59)),
      expense(DateTime(2026, 12, 1)),
      expense(DateTime(2026, 12, 25)),
    ];
    var spending = spendingOf(expenses, now);
    expect(spending.month.dollars, closeTo(2, 1e-9));
    expect(spending.total.dollars, closeTo(4, 1e-9));
    expect(spending.total.isComplete, isTrue);

    expenses.add(expense(DateTime(2026, 11, 2), model: 'new'));
    spending = spendingOf(expenses, now);
    expect(spending.month.isComplete, isTrue);
    expect(spending.total.isComplete, isFalse);
    expect(spending.total.dollars, closeTo(4, 1e-9));
  });

  test('chat: each kind of token has its price, unknown is not 0', () {
    const usage = AiUsage(
      model: 'claude-sonnet-5-6',
      inputTokens: 1000000,
      cacheWriteTokens: 1000000,
      cacheReadTokens: 1000000,
      outputTokens: 1000000,
    );
    expect(usageCostInDollars([usage]), closeTo(2 + 2.5 + 0.1 + 10, 1e-9));
    expect(usageCostInDollars([usage, usage]), closeTo(29.2, 1e-9));
    expect(usageCostInDollars([]), 0);
    expect(usageCostInDollars([const AiUsage(model: 'fake')]), 0);
    expect(usageCostInDollars([usage, const AiUsage(model: 'new')]), isNull);
  });

  test('the spending counts the cache; an old expense costs the same', () {
    final date = DateTime.utc(2026, 12, 31);
    Spending total(AiExpense expense) => spendingOf([expense], date).total;
    expect(
      total(
        AiExpense(
          spentAt: date,
          model: 'claude-sonnet-5-6',
          inputTokens: 0,
          outputTokens: 0,
          cacheWriteTokens: 400000,
          cacheReadTokens: 10000000,
        ),
      ).dollars,
      closeTo(2, 1e-9),
    );
    expect(
      total(
        AiExpense(
          spentAt: date,
          model: 'claude-sonnet-5-6',
          inputTokens: 1000000,
          outputTokens: 100000,
        ),
      ).dollars,
      closeTo(3, 1e-9),
    );
  });

  test('texts', () {
    expect(costText(0.1404), '0,140\u00A0\$');
    expect(costText(null), 'coût inconnu');
    expect(durationText(const Duration(seconds: 45)), '45 s');
    expect(durationText(const Duration(minutes: 2, seconds: 5)), '2 min 05 s');
  });
}
