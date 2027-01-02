import 'document_kind.dart';

/// A course of one subject, written in Markdown (Obsidian callouts + LaTeX).
class Course {
  const Course({
    required this.id,
    required this.subjectId,
    required this.title,
    required this.content,
    required this.createdAt,
    this.kind = DocumentKind.course,
  });

  final int id;

  /// Id of the subject this course belongs to.
  final int subjectId;

  final String title;

  /// Full course in Markdown.
  final String content;

  /// False if only its cards were asked for.
  bool get hasText => content.trim().isNotEmpty;

  /// Creation date, in UTC.
  final DateTime createdAt;

  final DocumentKind kind;
}
