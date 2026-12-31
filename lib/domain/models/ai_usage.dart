/// What one call to the AI used, for its price.
class AiUsage {
  const AiUsage({
    required this.model,
    this.inputTokens = 0,
    this.outputTokens = 0,
    this.cacheWriteTokens = 0,
    this.cacheReadTokens = 0,
    this.isEstimated = false,
  });

  /// The model that really answered: the price depends on it.
  final String model;

  /// Read at the full price: without the tokens of the cache.
  final int inputTokens;
  final int outputTokens;

  /// Saved in the cache of the provider by this call, a little more expensive
  /// than [inputTokens], and read from it, much cheaper.
  final int cacheWriteTokens;
  final int cacheReadTokens;

  /// True if [outputTokens] is a guess, because the call was stopped or cut
  /// before its final count.
  final bool isEstimated;

  /// Everything the model had in front of it at the end of the call.
  int get contextTokens =>
      inputTokens + cacheWriteTokens + cacheReadTokens + outputTokens;

  /// The same call, with a guess of what it wrote.
  AiUsage withEstimatedOutput(int outputTokens) => AiUsage(
    model: model,
    inputTokens: inputTokens,
    outputTokens: outputTokens,
    cacheWriteTokens: cacheWriteTokens,
    cacheReadTokens: cacheReadTokens,
    isEstimated: true,
  );
}
