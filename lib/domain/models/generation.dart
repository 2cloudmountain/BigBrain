import 'ai_call.dart';
import 'ai_exception.dart';
import 'document_kind.dart';

/// What remains to be done to turn photos into a course and its cards.
enum GenerationStep {
  /// AI call: photos or PDF -> course.
  course,

  /// AI call: course -> corrections.
  review,

  /// AI call: corrected course -> cards.
  cards,

  /// No AI call: create the course and its cards in the database.
  save,

  /// Nothing left to do.
  done,
}

/// The making of one course by the AI, or only of the cards of a course, as
/// saved in the database.
class Generation {
  const Generation({
    required this.id,
    required this.subjectId,
    required this.files,
    required this.createdAt,
    this.kind = DocumentKind.course,
    this.draft,
    this.reviewJson,
    this.cardsJson,
    this.courseId,
    this.cardsForCourseId,
    this.error,
    this.inputTokens = 0,
    this.outputTokens = 0,
    this.calls = const [],
  });

  final int id;
  final int subjectId;

  /// The photos in order, or the PDF.
  final List<String> files;

  /// In UTC.
  final DateTime createdAt;

  /// What the [files] are or, if [isCardsOnly], the course that receives the
  /// cards.
  final DocumentKind kind;

  /// True if it writes the correction of an exam or of exercises. It is then
  /// saved like any other course.
  bool get isCorrection => kind.isCorrection && !isCardsOnly;

  /// The answers of the AI, null until received.
  final String? draft;
  final String? reviewJson;
  final String? cardsJson;

  /// The course finished at the end, null until then.
  final int? courseId;

  /// The existing course that receives the cards, when only cards are asked
  /// for. null: the generation writes a course and its cards.
  final int? cardsForCourseId;

  bool get isCardsOnly => cardsForCourseId != null;

  /// Why it stopped. null: in progress, or done.
  final AiException? error;

  final int inputTokens;
  final int outputTokens;

  /// The answers received, oldest first, unusable ones included. Empty for
  /// the generations made before this was saved.
  final List<AiCall> calls;

  /// The first step whose result is not saved yet.
  ///
  /// No separate "current step" is saved: it could contradict the results.
  GenerationStep get nextStep {
    if (courseId != null) return GenerationStep.done;
    if (!isCardsOnly) {
      if (draft == null) return GenerationStep.course;
      if (reviewJson == null) return GenerationStep.review;
    }
    if (cardsJson == null) return GenerationStep.cards;
    return GenerationStep.save;
  }
}
