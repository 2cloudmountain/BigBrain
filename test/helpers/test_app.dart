import 'package:big_brain/app.dart';
import 'package:big_brain/data/repositories/ai_repository.dart';
import 'package:big_brain/data/repositories/backup_repository.dart';
import 'package:big_brain/data/repositories/browsing_memory_repository.dart';
import 'package:big_brain/data/repositories/card_repository.dart';
import 'package:big_brain/data/repositories/chat_repository.dart';
import 'package:big_brain/data/repositories/course_repository.dart';
import 'package:big_brain/data/repositories/generation_repository.dart';
import 'package:big_brain/data/repositories/import_lock.dart';
import 'package:big_brain/data/repositories/note_export_repository.dart';
import 'package:big_brain/data/repositories/note_import_repository.dart';
import 'package:big_brain/data/repositories/page_repository.dart';
import 'package:big_brain/data/repositories/settings_repository.dart';
import 'package:big_brain/data/repositories/subject_repository.dart';
import 'package:big_brain/data/services/ai/chat_service.dart';
import 'package:big_brain/data/services/background/generation_background.dart';
import 'package:big_brain/data/services/database/app_database.dart';
import 'package:big_brain/domain/library/library_search.dart';
import 'package:big_brain/domain/models/ai_request.dart';
import 'package:big_brain/domain/models/card_draft.dart';
import 'package:big_brain/domain/models/card_type.dart';
import 'package:big_brain/domain/scheduling/scheduler.dart';
import 'package:big_brain/domain/scheduling/fsrs_scheduler.dart';
import 'package:big_brain/domain/use_cases/chat_engine.dart';
import 'package:big_brain/domain/use_cases/course_generator.dart';
import 'package:big_brain/domain/use_cases/library_tools.dart';
import 'package:big_brain/routing/courses_tab_memory.dart';
import 'package:big_brain/routing/router.dart';
import 'package:big_brain/ui/core/theme.dart';
import 'package:drift/drift.dart' show DatabaseConnection;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import 'fake_generation_background.dart';
import 'test_ai.dart';
import 'test_files.dart';

/// The whole app on an in-memory database, for the widget tests.
class TestApp {
  /// [ask] answers instead of the fake AI, which gives the example course, and
  /// [chat] instead of the AI of the chat.
  TestApp({
    AiRepository? ai,
    Future<AiResponse> Function(AiRequest request)? ask,
    ChatService? chat,
  }) : ai = ai ?? testAiRepository() {
    subjects = SubjectRepository(db);
    courses = CourseRepository(db);
    cards = CardRepository(db);
    settings = SettingsRepository(db);
    generations = GenerationRepository(
      db: db,
      files: files,
      courses: courses,
      cards: cards,
    );
    generator = CourseGenerator(
      generations: generations,
      ask: ask ?? exampleAi.ask,
      loadPrompt: readAsset,
      background: background,
    );
    chats = ChatRepository(db: db, files: chatFiles);
    chatEngine = ChatEngine(
      chats: chats,
      tools: LibraryTools(
        courses: courses,
        subjects: subjects,
        search: (documents, query) async => searchLibrary(documents, query),
      ),
      chooseService: chat == null ? this.ai.getChatService : () async => chat,
      loadPrompt: readAsset,
    );
  }

  // closeStreamsSynchronously: otherwise db.close() would never end, because
  // the time is simulated in a widget test.
  final db = AppDatabase(
    DatabaseConnection(
      NativeDatabase.memory(),
      closeStreamsSynchronously: true,
    ),
  );
  late final SubjectRepository subjects;
  late final CourseRepository courses;
  late final CardRepository cards;
  late final SettingsRepository settings;
  final AiRepository ai;
  late final GenerationRepository generations;
  late final CourseGenerator generator;
  late final ChatRepository chats;
  late final ChatEngine chatEngine;
  final background = FakeGenerationBackground();
  final files = MemoryFiles();
  final chatFiles = MemoryFiles();
  final picker = FakePagePicker();
  final backupFiles = FakeBackupFiles();
  final notePicker = FakeNotePicker();
  final noteWriter = FakeNoteWriter();
  final importLock = ImportLock();
  final memoryFile = FakeMemoryFile();
  late final memory = BrowsingMemoryRepository(memoryFile);

  /// Stops following the router, which is shared by all the tests.
  VoidCallback? _forgetRouter;

  /// Adds a course with [count] cards: "Question 1" / "Réponse 1"...
  Future<int> addCourse(int subjectId, String title, {int count = 0}) async {
    final courseId = await courses.addCourse(
      subjectId: subjectId,
      title: title,
      content: 'Texte de $title',
    );
    await cards.addCards(courseId, [
      for (var i = 1; i <= count; i++)
        CardDraft(
          type: CardType.memorize,
          context: 'Contexte $i',
          front: 'Question $i',
          back: 'Réponse $i',
        ),
    ]);
    return courseId;
  }

  /// Shows the app at the address [location], or a part of it with
  /// [routerConfig]. [pages] replaces the preparation of the photos.
  Future<void> open(
    WidgetTester tester,
    String location, {
    GoRouter? routerConfig,
    PageRepository? pages,
  }) async {
    // The router is shared by all the tests: go there before drawing, so that
    // the screen left by the previous test is not built.
    router.go(location);
    _forgetRouter ??= rememberFolder(router, memory);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<SubjectRepository>.value(value: subjects),
          Provider<CourseRepository>.value(value: courses),
          Provider<CardRepository>.value(value: cards),
          Provider<ChatRepository>.value(value: chats),
          Provider<ChatEngine>.value(value: chatEngine),
          Provider<AiRepository>.value(value: ai),
          Provider<GenerationRepository>.value(value: generations),
          Provider<SettingsRepository>.value(value: settings),
          Provider<BrowsingMemoryRepository>.value(value: memory),
          Provider<CourseGenerator>.value(value: generator),
          Provider<GenerationBackground>.value(value: background),
          Provider<PageRepository>.value(
            // Shrinking needs a real thread: tested apart.
            value:
                pages ?? PageRepository(picker, shrink: (bytes) async => bytes),
          ),
          Provider<BackupRepository>.value(
            value: BackupRepository(
              db,
              backupFiles,
              lock: importLock,
              memory: memory,
            ),
          ),
          Provider<NoteImportRepository>.value(
            value: NoteImportRepository(
              db,
              notePicker,
              importLock,
              // A real thread would never answer: the time is simulated.
              convertAll: (files) async => convertNotes(files),
            ),
          ),
          Provider<NoteExportRepository>.value(
            value: NoteExportRepository(
              db,
              noteWriter,
              now: () => DateTime(2026, 12, 28, 9),
              convertAll: (courses) async => convertCourses(courses),
            ),
          ),
          Provider<Scheduler>.value(value: const FsrsScheduler()),
        ],
        child: routerConfig == null
            ? const BigBrainApp()
            : MaterialApp.router(theme: lightTheme, routerConfig: routerConfig),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// Closes the app, then starts it again as main() does.
  Future<void> restart(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    _forgetRouter?.call();
    _forgetRouter = null;
    // Only what is in the file is known.
    await memory.saved;
    await memory.load();
    await open(tester, await startLocation(memory, subjects));
  }

  /// To call at the end of each test.
  Future<void> close(WidgetTester tester) async {
    _forgetRouter?.call();
    await tester.pumpWidget(const SizedBox());
    await db.close();
  }
}

/// What the new course and settings screens need, for the tests that do not use
/// TestApp. Without them, the Courses tab cannot be shown.
List<Provider> generationProviders(AppDatabase db) {
  final generations = GenerationRepository(
    db: db,
    files: MemoryFiles(),
    courses: CourseRepository(db),
    cards: CardRepository(db),
  );
  return [
    Provider<SettingsRepository>.value(value: SettingsRepository(db)),
    Provider<BrowsingMemoryRepository>.value(
      value: BrowsingMemoryRepository(FakeMemoryFile()),
    ),
    Provider<GenerationRepository>.value(value: generations),
    Provider<CourseGenerator>.value(
      value: CourseGenerator(
        generations: generations,
        ask: exampleAi.ask,
        loadPrompt: readAsset,
      ),
    ),
    Provider<GenerationBackground>.value(value: FakeGenerationBackground()),
    Provider<PageRepository>.value(value: PageRepository(FakePagePicker())),
    Provider<BackupRepository>.value(
      value: BackupRepository(db, FakeBackupFiles()),
    ),
    Provider<NoteImportRepository>.value(
      value: NoteImportRepository(db, FakeNotePicker(), ImportLock()),
    ),
    Provider<NoteExportRepository>.value(
      value: NoteExportRepository(db, FakeNoteWriter()),
    ),
  ];
}

/// A text drawn by MathMarkdown (find.text does not see it).
Finder findMarkdown(String text) =>
    find.textContaining(text, findRichText: true);
