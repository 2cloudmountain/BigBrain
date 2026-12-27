/// A course in a list: everything except its text, which can be long and is
/// only needed to read the course (see Course).
class CourseSummary {
  const CourseSummary({
    required this.id,
    required this.subjectId,
    required this.title,
  });

  final int id;

  /// Id of the subject this course belongs to.
  final int subjectId;

  final String title;
}
