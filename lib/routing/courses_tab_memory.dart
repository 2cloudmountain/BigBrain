import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';

import '../data/repositories/browsing_memory_repository.dart';
import '../data/repositories/subject_repository.dart';
import '../domain/library/period_folder.dart';
import 'router.dart';

/// The first screen of the app: the folder screen that the user left, or the
/// root of the Courses tab if there is none, if this folder was deleted, or if
/// it now only unfolds.
Future<String> startLocation(
  BrowsingMemoryRepository memory,
  SubjectRepository subjects,
) async {
  final id = memory.current.value.folderId;
  if (id == null) return Routes.courses;
  try {
    final tree = await subjects.getTree();
    // Itself, and not a folder around it.
    return tree.closestWithScreen(id)?.id == id
        ? Routes.subjectCourses(id)
        : Routes.courses;
  } catch (error) {
    // The Courses tab says itself that the folders cannot be read.
    debugPrint('startLocation: $error');
    return Routes.courses;
  }
}

/// Keeps the folder screen shown in the Courses tab in [memory], from the
/// address of [router]. Returns a function that stops it.
///
/// The other tabs and the screens above the tabs change nothing.
VoidCallback rememberFolder(GoRouter router, BrowsingMemoryRepository memory) {
  void onRoute() {
    final parts = router.routerDelegate.currentConfiguration.uri.pathSegments;
    if (parts.isEmpty || '/${parts.first}' != Routes.courses) return;
    final isInFolder = parts.length > 2 && parts[1] == 'subjects';
    memory.setLastFolder(isInFolder ? int.tryParse(parts[2]) : null);
  }

  router.routerDelegate.addListener(onRoute);
  return () => router.routerDelegate.removeListener(onRoute);
}
