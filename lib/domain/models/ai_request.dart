import 'dart:typed_data';

import 'document_kind.dart';

/// The steps of the generation of a course, one AI call each.
enum AiTask {
  /// Photos or PDF -> course, or correction, in Markdown.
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

  /// The file before any turn. It stays the same when the photo is turned, so
  /// it also tells which photo is which.
  AiFile get original => this;

  /// By how many quarter turns clockwise the [original] was turned, 0 to 3.
  int get quarterTurns => 0;
}

/// A photo whose pixels were turned: [bytes] is what the AI receives.
class TurnedPhoto extends AiFile {
  const TurnedPhoto(
    super.type,
    super.bytes, {
    required this.original,
    required this.quarterTurns,
  });

  /// The next turn starts from it: writing a JPEG again and again would blur
  /// the handwriting.
  @override
  final AiFile original;

  @override
  final int quarterTurns;
}

/// One question to the AI. Names no provider: the same request works with any
/// AiService.
class AiRequest {
  const AiRequest({
    required this.task,
    required this.instructions,
    this.kind = DocumentKind.course,
    this.text = '',
    this.files = const [],
    this.isAbandoned,
    this.whenAbandoned,
  });

  final AiTask task;

  /// What is being worked on. A real AI does not need it, because it reads the
  /// [instructions]: only FakeAiService uses it, to choose its example.
  final DocumentKind kind;

  /// The prompt (assets/prompts/).
  final String instructions;

  /// The text to work on, e.g. the course to review. With [files], it is
  /// empty or only helps to read them.
  final String text;

  /// The pages of the course, in order.
  final List<AiFile> files;

  /// True if nobody waits for the answer any more. Asked before each new
  /// attempt after a refusal of the AI: it would be paid for nothing.
  final Future<bool> Function()? isAbandoned;

  /// Ends when the user gives up: the call is then stopped, even in the middle
  /// of the answer. It fails with what it has used, if that is known.
  final Future<void>? whenAbandoned;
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
