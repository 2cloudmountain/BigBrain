import 'dart:typed_data';

/// The steps of the generation of a course, one AI call each.
enum AiTask {
  /// Photos or PDF -> course in Markdown.
  course,

  /// Course -> JSON list of corrections.
  review,

  /// Course -> JSON list of cards.
  cards,
}

/// The kinds of file that can be sent to the AI.
enum AiFileType {
  jpeg('image/jpeg'),
  png('image/png'),
  webp('image/webp'),
  pdf('application/pdf');

  const AiFileType(this.mediaType);

  /// Standard name of the format, as used in web requests.
  final String mediaType;
}

/// One photo, or one PDF.
class AiFile {
  const AiFile(this.type, this.bytes);

  final AiFileType type;
  final Uint8List bytes;
}

/// One question to the AI. Names no provider: the same request works with any
/// AiService.
class AiRequest {
  const AiRequest({
    required this.task,
    required this.instructions,
    this.text = '',
    this.files = const [],
    this.isAbandoned,
  });

  final AiTask task;

  /// The prompt (assets/prompts/).
  final String instructions;

  /// The text to work on, e.g. the course to review. May be empty if there
  /// are [files].
  final String text;

  /// The pages of the course, in order.
  final List<AiFile> files;

  /// True if nobody waits for the answer any more. Asked before each new
  /// attempt after a refusal of the AI: it would be paid for nothing.
  final Future<bool> Function()? isAbandoned;
}

/// The complete answer of the AI.
class AiResponse {
  const AiResponse({
    required this.text,
    required this.model,
    this.inputTokens = 0,
    this.outputTokens = 0,
  });

  final String text;

  /// The model that really answered.
  final String model;

  /// Tokens (pieces of words) read and written: this is what is billed.
  final int inputTokens;
  final int outputTokens;
}
