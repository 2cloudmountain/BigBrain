import 'package:flutter/foundation.dart';
import 'package:go_router/go_router.dart';

import '../ui/browse/browse_screen.dart';
import '../ui/card_editor/card_editor_screen.dart';
import '../ui/cards/cards_screen.dart';
import '../ui/chat/conversation_screen.dart';
import '../ui/chat/conversations_screen.dart';
import '../ui/core/not_found_screen.dart';
import '../ui/core/shell_screen.dart';
import '../ui/course_reader/course_reader_screen.dart';
import '../ui/courses/courses_screen.dart';
import '../ui/generation/generation_screen.dart';
import '../ui/new_course/new_course_screen.dart';
import '../ui/note_export/note_export_screen.dart';
import '../ui/note_import/note_import_screen.dart';
import '../ui/review/course_selection_screen.dart';
import '../ui/review/review_session_screen.dart';
import '../ui/settings/settings_screen.dart';
import '../ui/subjects/subjects_screen.dart';

/// Screen paths, grouped here to avoid typos.
abstract final class Routes {
  static const courses = '/courses';
  static const chat = '/chat';
  static const cards = '/cards';
  static const settings = '/settings';
  static const newCourse = '/new-course';
  static const review = '/review';
  static const importNotes = '/import-notes';
  static const exportNotes = '/export-notes';
  static const newConversation = '/conversations/new';

  // The Tchat tab starts a conversation by itself, without this route.
  /// New conversation with a card and its course joined to the first question,
  /// e.g. /conversations/new?card=12. Open it with push: "back" returns to the
  /// review.
  static String newConversationAbout(int cardId) =>
      '$newConversation?card=$cardId';

  /// One conversation with the AI. [id] is a UUID.
  static String conversation(String id) => '/conversations/$id';

  /// Reader of one course above the tabs, e.g. /documents/7: "back" returns to
  /// the screen that opened it with push, not to its folder.
  static String document(int courseId) => '/documents/$courseId';

  /// Cards of a course opened with [document].
  static String documentCards(int courseId) => '${document(courseId)}/cards';

  /// New course with a folder already chosen, e.g. /new-course?subject=3.
  static String newCourseIn(int subjectId) => '$newCourse?subject=$subjectId';

  /// Import of notes into a folder, e.g. /import-notes?subject=3.
  static String importNotesIn(int subjectId) =>
      '$importNotes?subject=$subjectId';

  /// Export of one folder with all it contains, e.g. /export-notes?subject=3.
  static String exportNotesOf(int subjectId) =>
      '$exportNotes?subject=$subjectId';

  /// Progress of one generation, e.g. /generations/3.
  static String generation(int id) => '/generations/$id';

  /// One folder, at any depth, e.g. /courses/subjects/3. The tree is not in the
  /// path: CoursesScreen itself makes "back" return to the parent.
  static String subjectCourses(int subjectId) => '$courses/subjects/$subjectId';

  /// Reader of one course, e.g. /courses/subjects/3/courses/7.
  static String courseReader(int subjectId, int courseId) =>
      '${subjectCourses(subjectId)}/courses/$courseId';

  /// Cards of one course opened from its reader, e.g.
  /// /courses/subjects/3/courses/7/cards.
  static String courseCards(int subjectId, int courseId) =>
      '${courseReader(subjectId, courseId)}/cards';

  /// Reader of one course opened from the root of the Courses tab, e.g.
  /// /courses/documents/7: "back" returns to the root, not to its folder.
  static String courseFromRoot(int courseId) => '$courses/documents/$courseId';

  /// Cards of a course opened with [courseFromRoot].
  static String courseCardsFromRoot(int courseId) =>
      '${courseFromRoot(courseId)}/cards';

  /// Browse all cards of one subject, e.g. /cards/subjects/3.
  static String browseSubject(int subjectId) => '$cards/subjects/$subjectId';

  /// Browse the cards of one course, e.g. /cards/courses/7.
  static String browseCourse(int courseId) => '$cards/courses/$courseId';

  /// Editor of one card, e.g. /edit-card/12?subject=3. Open it with push: its
  /// result is the edited card, or null. [subjectId] only gives the color.
  static String editCard(int cardId, {int? subjectId}) =>
      '/edit-card/$cardId${subjectId == null ? '' : '?subject=$subjectId'}';

  /// Review session for one subject, e.g. /review/subjects/3.
  static String reviewSubject(int subjectId) => '$review/subjects/$subjectId';

  /// Choice of several courses to review, e.g. /review/subjects/3/courses.
  static String chooseCoursesToReview(int subjectId) =>
      '${reviewSubject(subjectId)}/courses';

  /// Review session for some courses of one subject, e.g.
  /// /review/subjects/3/courses/7,9.
  static String reviewCourses(int subjectId, List<int> courseIds) =>
      '${chooseCoursesToReview(subjectId)}/${courseIds.join(',')}';
}

/// The app's router: it maps each path to a screen.
///
/// The screens opened with an id have a key made from it. Without it, going
/// straight from course 1 to course 2 would keep the screen of course 1: for
/// go_router it is the same route, so Flutter reuses the same State.
final GoRouter router = GoRouter(
  initialLocation: Routes.courses,
  // Address that matches no route: our page in French.
  errorBuilder: (context, state) => const NotFoundScreen(),
  routes: [
    // The 4 tabs. "indexedStack": the 4 branches stay in memory and only
    // one is shown, so each tab keeps its state.
    StatefulShellRoute.indexedStack(
      // builder builds what surrounds the tabs (the bottom bar).
      // navigationShell is the displayed tab, provided by go_router.
      builder: (context, state, navigationShell) =>
          ShellScreen(navigationShell: navigationShell),
      branches: [
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: Routes.courses,
              builder: (context, state) => const SubjectsScreen(),
              // Sub-route: its path is added to /courses. Being inside the
              // branch, it keeps the bottom bar.
              routes: [
                GoRoute(
                  path: 'documents/:courseId',
                  builder: (context, state) {
                    final id = int.tryParse(state.pathParameters['courseId']!);
                    if (id == null) return const NotFoundScreen();
                    return CourseReaderScreen(
                      key: ValueKey(id),
                      courseId: id,
                      cardsLocation: Routes.courseCardsFromRoot(id),
                    );
                  },
                  routes: [
                    GoRoute(
                      path: 'cards',
                      builder: (context, state) {
                        final id = int.tryParse(
                          state.pathParameters['courseId']!,
                        );
                        if (id == null) return const NotFoundScreen();
                        return BrowseScreen.course(
                          key: ValueKey(id),
                          courseId: id,
                        );
                      },
                    ),
                  ],
                ),
                GoRoute(
                  // :subjectId is a parameter: in /courses/subjects/3, it
                  // is "3" (always a String, hence int.tryParse).
                  path: 'subjects/:subjectId',
                  builder: (context, state) {
                    // null if the parameter is not a number (/subjects/abc):
                    // int.parse would crash, tryParse lets us show a page.
                    final id = int.tryParse(state.pathParameters['subjectId']!);
                    if (id == null) return const NotFoundScreen();
                    return CoursesScreen(key: ValueKey(id), subjectId: id);
                  },
                  routes: [
                    // Sub-route of the subject's courses: "back" returns to
                    // them. Its path is added to subjects/:subjectId.
                    GoRoute(
                      path: 'courses/:courseId',
                      builder: (context, state) {
                        final id = int.tryParse(
                          state.pathParameters['courseId']!,
                        );
                        final folderId = int.tryParse(
                          state.pathParameters['subjectId']!,
                        );
                        if (id == null || folderId == null) {
                          return const NotFoundScreen();
                        }
                        // The folder of the path is the screen under this one.
                        // The course can be deeper inside, or elsewhere.
                        return CourseReaderScreen(
                          key: ValueKey(id),
                          courseId: id,
                          cardsLocation: Routes.courseCards(folderId, id),
                        );
                      },
                      routes: [
                        // Sub-route of the reader: opened with go so Android
                        // back returns to the course inside the Cours tab.
                        GoRoute(
                          path: 'cards',
                          builder: (context, state) {
                            final subjectId = int.tryParse(
                              state.pathParameters['subjectId']!,
                            );
                            final courseId = int.tryParse(
                              state.pathParameters['courseId']!,
                            );
                            if (subjectId == null || courseId == null) {
                              return const NotFoundScreen();
                            }
                            return BrowseScreen.course(
                              key: ValueKey(courseId),
                              courseId: courseId,
                            );
                          },
                        ),
                      ],
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: Routes.chat,
              builder: (context, state) => const ConversationsScreen(),
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: Routes.cards,
              builder: (context, state) => const CardsScreen(),
              routes: [
                GoRoute(
                  path: 'subjects/:subjectId',
                  builder: (context, state) {
                    final id = int.tryParse(state.pathParameters['subjectId']!);
                    if (id == null) return const NotFoundScreen();
                    return BrowseScreen.subject(
                      key: ValueKey(id),
                      subjectId: id,
                    );
                  },
                ),
                GoRoute(
                  path: 'courses/:courseId',
                  builder: (context, state) {
                    final id = int.tryParse(state.pathParameters['courseId']!);
                    if (id == null) return const NotFoundScreen();
                    return BrowseScreen.course(key: ValueKey(id), courseId: id);
                  },
                ),
              ],
            ),
          ],
        ),
        StatefulShellBranch(
          routes: [
            GoRoute(
              path: Routes.settings,
              builder: (context, state) => const SettingsScreen(),
            ),
          ],
        ),
      ],
    ),
    // Outside the tabs: shown on top, without the bottom bar.
    GoRoute(
      path: Routes.newCourse,
      builder: (context, state) => NewCourseScreen(
        subjectId: int.tryParse(state.uri.queryParameters['subject'] ?? ''),
      ),
    ),
    // Before /conversations/:conversationId, which would take it for an id.
    GoRoute(
      path: Routes.newConversation,
      builder: (context, state) {
        final card = state.uri.queryParameters['card'];
        final id = int.tryParse(card ?? '');
        if (card != null && id == null) return const NotFoundScreen();
        return ConversationScreen(key: ValueKey(id), cardId: id);
      },
    ),
    GoRoute(
      path: '/conversations/:conversationId',
      builder: (context, state) {
        final id = state.pathParameters['conversationId']!;
        return ConversationScreen(key: ValueKey(id), conversationId: id);
      },
    ),
    GoRoute(
      path: '/documents/:courseId',
      builder: (context, state) {
        final id = int.tryParse(state.pathParameters['courseId']!);
        if (id == null) return const NotFoundScreen();
        return CourseReaderScreen(key: ValueKey(id), courseId: id);
      },
    ),
    GoRoute(
      path: '/documents/:courseId/cards',
      builder: (context, state) {
        final id = int.tryParse(state.pathParameters['courseId']!);
        if (id == null) return const NotFoundScreen();
        return BrowseScreen.course(key: ValueKey(id), courseId: id);
      },
    ),
    GoRoute(
      path: Routes.importNotes,
      builder: (context, state) => NoteImportScreen(
        subjectId: int.tryParse(state.uri.queryParameters['subject'] ?? ''),
      ),
    ),
    GoRoute(
      path: Routes.exportNotes,
      builder: (context, state) {
        final subject = state.uri.queryParameters['subject'];
        final id = int.tryParse(subject ?? '');
        // Never everything in place of a folder that cannot be read.
        if (subject != null && id == null) return const NotFoundScreen();
        return NoteExportScreen(key: ValueKey(id), subjectId: id);
      },
    ),
    GoRoute(
      path: '/generations/:generationId',
      builder: (context, state) {
        final id = int.tryParse(state.pathParameters['generationId']!);
        if (id == null) return const NotFoundScreen();
        return GenerationScreen(key: ValueKey(id), generationId: id);
      },
    ),
    GoRoute(
      path: '/edit-card/:cardId',
      builder: (context, state) {
        final id = int.tryParse(state.pathParameters['cardId']!);
        if (id == null) return const NotFoundScreen();
        return CardEditorScreen(
          key: ValueKey(id),
          cardId: id,
          subjectId: int.tryParse(state.uri.queryParameters['subject'] ?? ''),
        );
      },
    ),
    GoRoute(
      path: Routes.review,
      builder: (context, state) => const ReviewSessionScreen(),
    ),
    GoRoute(
      path: '${Routes.review}/subjects/:subjectId',
      builder: (context, state) {
        final id = int.tryParse(state.pathParameters['subjectId']!);
        if (id == null) return const NotFoundScreen();
        return ReviewSessionScreen(key: ValueKey(id), subjectId: id);
      },
    ),
    GoRoute(
      path: '${Routes.review}/subjects/:subjectId/courses',
      builder: (context, state) {
        final id = int.tryParse(state.pathParameters['subjectId']!);
        if (id == null) return const NotFoundScreen();
        return CourseSelectionScreen(key: ValueKey(id), subjectId: id);
      },
    ),
    GoRoute(
      path: '${Routes.review}/subjects/:subjectId/courses/:courseIds',
      builder: (context, state) {
        final subjectId = int.tryParse(state.pathParameters['subjectId']!);
        final list = state.pathParameters['courseIds']!;
        final courseIds = list.split(',').map(int.tryParse).toList();
        if (subjectId == null || courseIds.contains(null)) {
          return const NotFoundScreen();
        }
        return ReviewSessionScreen(
          key: ValueKey('$subjectId/$list'),
          subjectId: subjectId,
          courseIds: courseIds.nonNulls.toList(),
        );
      },
    ),
  ],
);
