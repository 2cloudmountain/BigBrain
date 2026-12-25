/// Why a call to the AI failed.
enum AiErrorKind {
  /// No key saved in the settings.
  missingKey,

  /// The key is wrong or was deleted.
  invalidKey,

  /// The key is right, but has no access to the model.
  forbidden,

  /// No credit left, or spending limit reached.
  noCredit,

  /// Too many requests in a short time.
  rateLimited,

  /// The AI has too many users at the moment.
  overloaded,

  /// Failure on the side of the AI.
  serverError,

  /// No connection, connection cut, or no answer in time.
  network,

  /// Too many photos, or photos too big.
  tooLarge,

  /// The AI declined to answer.
  refused,

  /// The answer was cut because it reached the maximum length.
  truncated,

  /// Anything else.
  unexpected,
}

/// Thrown by AiService when there is no usable answer.
class AiException implements Exception {
  const AiException(this.kind, [this.detail]);

  final AiErrorKind kind;

  /// Technical detail, in English. Never contains the API key.
  final String? detail;

  @override
  String toString() =>
      'AiException(${kind.name}${detail == null ? '' : ', $detail'})';
}
