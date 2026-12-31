import 'document_kind.dart';

/// A course in a list: everything except its text, which can be long and is
/// only needed to read the course (see Course).
class CourseSummary {
  const CourseSummary({
    required this.id,
    required this.subjectId,
    required this.title,
    this.kind = DocumentKind.course,
    this.createdAt,
  });

  final int id;

  /// Id of the subject this course belongs to.
  final int subjectId;

  final String title;

  final DocumentKind kind;

  /// Only read for the exports and the imports of notes: see [exportKey].
  final DateTime? createdAt;

  /// Tells this course apart from every other one, even of another phone where
  /// the same [id] is used. null without [createdAt].
  String? get exportKey => createdAt == null
      ? null
      : '$id-${createdAt!.toUtc().millisecondsSinceEpoch}';
}
