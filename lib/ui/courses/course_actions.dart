import 'package:flutter/foundation.dart';

import '../../data/repositories/course_repository.dart';
import '../../domain/models/course_summary.dart';
import '../../domain/models/document_kind.dart';

/// What the user can do with a course, shared by the ViewModels of the screens
/// that list courses. Same rules as SubjectActions.
mixin CourseActions {
  CourseRepository get courseRepository;

  /// Changes the title of [course], also at the top of its text.
  /// Returns null if it worked, otherwise the message to show. The Stream then
  /// brings the list with the new title.
  Future<String?> renameCourse(CourseSummary course, String title) async {
    final cleanTitle = title.trim();
    if (cleanTitle.isEmpty) return 'Le titre ne peut pas être vide.';
    if (cleanTitle == course.title) return null;
    try {
      await courseRepository.renameCourse(course.id, cleanTitle);
      return null;
    } catch (error) {
      debugPrint('renameCourse: $error');
      return 'Impossible d’enregistrer le titre.';
    }
  }

  /// Deletes a course, with its cards and their history (cascade).
  /// The screen asks for confirmation BEFORE calling this method.
  /// Returns null if it worked, otherwise the message to show. The Stream then
  /// brings the list without this course.
  Future<String?> deleteCourse(CourseSummary course) async {
    try {
      await courseRepository.deleteCourse(course.id);
      return null;
    } catch (error) {
      debugPrint('deleteCourse: $error');
      return 'Impossible de supprimer le cours.';
    }
  }

  /// Moves a course, with its cards, to the folder [newSubjectId].
  /// Returns null if it worked, otherwise the message to show.
  Future<String?> moveCourse(CourseSummary course, int newSubjectId) async {
    try {
      await courseRepository.moveCourse(course.id, newSubjectId);
      return null;
    } catch (error) {
      debugPrint('moveCourse: $error');
      return 'Impossible de déplacer le cours.';
    }
  }

  /// Changes what [course] is said to be.
  /// Returns null if it worked, otherwise the message to show.
  Future<String?> changeKind(CourseSummary course, DocumentKind kind) async {
    if (kind == course.kind) return null;
    try {
      await courseRepository.setCourseKind(course.id, kind);
      return null;
    } catch (error) {
      debugPrint('changeKind: $error');
      return 'Impossible de changer le type.';
    }
  }
}
