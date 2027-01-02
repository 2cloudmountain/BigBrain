import 'package:flutter/widgets.dart';
import 'package:go_router/go_router.dart';

import '../data/repositories/course_repository.dart';
import '../data/repositories/generation_repository.dart';
import '../data/services/background/generation_background.dart';
import '../ui/core/design/waiting_dialog.dart';
import '../ui/core/leave_guard.dart';
import 'close_all_and_go.dart';
import 'router.dart';

/// Opens the right screen after a tap on a notification.
class NotificationTaps {
  const NotificationTaps({
    required this._router,
    required this._generations,
    required this._courses,
  });

  final GoRouter _router;
  final GenerationRepository _generations;
  final CourseRepository _courses;

  Future<void> open(GenerationTap tap) async {
    // All the data is being replaced, with what the notification is about.
    if (WaitingDialog.isShown) return;
    switch (tap.target) {
      case GenerationTapTarget.progress:
        _openProgress(tap.generationId);
      case GenerationTapTarget.course:
        final location = await _courseLocation(tap.generationId);
        // The progress screen has a button to open the course, or says that
        // it no longer exists.
        if (location == null || _hasWorkToLose) {
          _openProgress(tap.generationId);
        } else {
          _router.closeAllAndGo(location);
        }
      case GenerationTapTarget.courses:
        if (LeaveGuard.losesWorkOnBack) {
          if (await LeaveGuard.confirmLeavingAll()) {
            _router.closeAllAndGo(Routes.courses);
          }
        } else if (_hasWorkToLose) {
          // Like "back": the screen asks before losing anything.
          await _navigator?.maybePop();
        } else {
          _router.closeAllAndGo(Routes.courses);
        }
    }
  }

  NavigatorState? get _navigator =>
      _router.routerDelegate.navigatorKey.currentState;

  void _openProgress(int id) {
    final location = Routes.generation(id);
    // Already on the screen: not a second time on top of itself.
    if (_router.state.uri.path == location) return;
    // push: "back" returns to what the user was doing.
    _router.push(location);
  }

  /// The course, or its cards if only they were made.
  /// null if the course does not exist (any more), or cannot be read.
  Future<String?> _courseLocation(int generationId) async {
    try {
      final generation = await _generations.getGeneration(generationId);
      final courseId = generation?.courseId;
      if (courseId == null) return null;
      final course = await _courses.getCourse(courseId);
      return generation!.isCardsOnly
          ? Routes.courseCards(course.subjectId, course.id)
          : Routes.courseReader(course.subjectId, course.id);
    } catch (error) {
      debugPrint('NotificationTaps: $error');
      return null;
    }
  }

  /// True if a screen, even hidden under another one, refuses to close without
  /// a question (pages not sent, card being edited), if a question not sent
  /// would be lost, or if a dialog is open.
  bool get _hasWorkToLose {
    // Hidden: for example the pages of a new course, under the folder picker.
    if (LeaveGuard.isWorkOpen) return true;
    Route<void>? front;
    // Returning true at once: nothing is closed, it only gives the route.
    _navigator?.popUntil((route) {
      front = route;
      return true;
    });
    final route = front;
    // The first route holds the tabs, where there is nothing to lose. It also
    // refuses to close when a tab has a page to go back to.
    if (route == null || route.isFirst) return false;
    return route is PopupRoute ||
        route.popDisposition == RoutePopDisposition.doNotPop;
  }
}
