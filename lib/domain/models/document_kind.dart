/// What a document is: the pages sent to the AI, and then the course or the
/// correction written from them.
///
/// The names are saved in the database: do not rename them.
enum DocumentKind {
  /// A course, to write out cleanly.
  course,

  /// An exam paper, to correct.
  exam,

  /// An exercise sheet, to correct.
  exercises;

  /// True if the AI writes a correction and method cards, and not a course.
  bool get isCorrection => this != course;
}
