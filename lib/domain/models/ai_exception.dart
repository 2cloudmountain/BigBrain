import 'ai_request.dart';

/// Why a call to the AI failed.
///
/// The names are saved in the database (Generations.errorKind): renaming or
/// removing one needs a migration.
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

  /// The PDF has more pages than the AI accepts.
  tooManyPages,

  /// The PDF has a password, or is damaged.
  unusablePdf,

  /// The AI declined to answer.
  refused,

  /// The answer was cut because it reached the maximum length.
  truncated,

  /// The answer is complete, but not in the format asked for in the prompt.
  badAnswer,

  /// The AI found nothing to study in the pages.
  noContent,

  /// The photos or the PDF to send are no longer on the phone.
  missingFiles,

  /// The AI did its work, but the course could not be saved on the phone.
  notSaved,

  /// Anything else.
  unexpected,
}

/// Thrown by AiService when there is no usable answer.
class AiException implements Exception {
  const AiException(this.kind, [this.detail, this.response]);

  final AiErrorKind kind;

  /// Technical detail, in English. Never contains the API key.
  final String? detail;

  /// The unusable answer, if there was one: it was billed all the same.
  final AiResponse? response;

  @override
  String toString() =>
      'AiException(${kind.name}${detail == null ? '' : ', $detail'})';
}
