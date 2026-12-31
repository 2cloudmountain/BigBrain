/// One answer of the AI that was billed. Kept even if its course is deleted.
class AiExpense {
  const AiExpense({
    required this.spentAt,
    required this.model,
    required this.inputTokens,
    required this.outputTokens,
    this.cacheWriteTokens = 0,
    this.cacheReadTokens = 0,
  });

  /// In UTC.
  final DateTime spentAt;

  /// The model that really answered: the price depends on it.
  final String model;

  final int inputTokens;
  final int outputTokens;

  /// Not in [inputTokens]: see AiUsage.
  final int cacheWriteTokens;
  final int cacheReadTokens;
}
