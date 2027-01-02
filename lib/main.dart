import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:path_provider/path_provider.dart';
import 'package:provider/provider.dart';

import 'app.dart';
import 'data/repositories/ai_repository.dart';
import 'data/repositories/backup_repository.dart';
import 'data/repositories/browsing_memory_repository.dart';
import 'data/repositories/card_repository.dart';
import 'data/repositories/chat_repository.dart';
import 'data/repositories/course_repository.dart';
import 'data/repositories/generation_repository.dart';
import 'data/repositories/import_lock.dart';
import 'data/repositories/note_export_repository.dart';
import 'data/repositories/note_import_repository.dart';
import 'data/repositories/page_repository.dart';
import 'data/repositories/settings_repository.dart';
import 'data/repositories/subject_repository.dart';
import 'data/sample_data_seeder.dart';
import 'data/services/ai/ai_settings_storage.dart';
import 'data/services/ai/claude_api_service.dart';
import 'data/services/ai/claude_chat_service.dart';
import 'data/services/ai/fake_ai_service.dart';
import 'data/services/ai/fake_chat_service.dart';
import 'data/services/background/android_generation_background.dart';
import 'data/services/background/generation_background.dart';
import 'data/services/backup/backup_files.dart';
import 'data/services/database/app_database.dart';
import 'data/services/files/file_sender.dart';
import 'data/services/files/generation_files.dart';
import 'data/services/files/page_picker.dart';
import 'data/services/memory/browsing_memory_file.dart';
import 'data/services/notes/note_picker.dart';
import 'data/services/notes/note_writer.dart';
import 'data/startup_cleanup.dart';
import 'domain/models/ai_choice.dart';
import 'domain/scheduling/fsrs_scheduler.dart';
import 'domain/scheduling/scheduler.dart';
import 'domain/use_cases/chat_engine.dart';
import 'domain/use_cases/course_generator.dart';
import 'domain/use_cases/library_tools.dart';
import 'routing/courses_tab_memory.dart';
import 'routing/notification_taps.dart';
import 'routing/router.dart';
import 'ui/generation/generation_step_label.dart';

/// Entry point: Dart always starts with the main function.
///
/// async: main waits for the sample data to be saved before showing the app.
Future<void> main() async {
  // Prepares Flutter before runApp. Needed here because we read the assets
  // (rootBundle) before calling runApp.
  WidgetsFlutterBinding.ensureInitialized();

  // In the versions installed for real use (profile and release), debugPrint
  // writes nothing.
  // Otherwise its messages (errors, formulas) would go to the phone's
  // system log, which other tools can read.
  if (!kDebugMode) {
    debugPrint = (String? message, {int? wrapWidth}) {};
  }

  // Created ONCE for the whole app: every screen shares the same database
  // and the same repositories.
  final database = AppDatabase();
  final subjects = SubjectRepository(database);
  final courses = CourseRepository(database);
  final cards = CardRepository(database);
  const aiSettings = AiSettingsStorage();
  final httpClient = http.Client();
  final ai = AiRepository(
    storage: aiSettings,
    fake: FakeAiService(
      loadAsset: rootBundle.loadString,
      // Per AI call (3 for one course). Longer, to have time to lock the phone:
      // flutter run --dart-define=FAKE_AI_SECONDS=60
      delay: const Duration(
        seconds: int.fromEnvironment('FAKE_AI_SECONDS', defaultValue: 2),
      ),
    ),
    claude: ClaudeApiService(
      client: httpClient,
      readKey: aiSettings.readClaudeKey,
    ),
    fakeChat: const FakeChatService(),
    claudeChat: ClaudeChatService(
      client: httpClient,
      readKey: aiSettings.readClaudeKey,
    ),
    choice: AiChoice.of(
      isRelease: kReleaseMode,
      isDebug: kDebugMode,
      isTrialRequested: requestedTrial,
    ),
  );
  final generations = GenerationRepository(
    db: database,
    files: const GenerationFiles(getApplicationSupportDirectory),
    courses: courses,
    cards: cards,
  );
  final chats = ChatRepository(
    db: database,
    files: const GenerationFiles(
      getApplicationSupportDirectory,
      folder: 'conversations',
    ),
  );
  final chatEngine = ChatEngine(
    chats: chats,
    tools: LibraryTools(courses: courses, subjects: subjects),
    chooseService: ai.getChatService,
    loadPrompt: rootBundle.loadString,
  );
  final importLock = ImportLock();
  final memory = BrowsingMemoryRepository(
    const BrowsingMemoryFile(getApplicationSupportDirectory),
  );
  final background = AndroidGenerationBackground(
    stepLabel: generationStepLabel,
  );
  final generator = CourseGenerator(
    generations: generations,
    ask: ai.ask,
    loadPrompt: rootBundle.loadString,
    background: background,
  );

  // kDebugMode is true only when the app is started from the computer
  // (flutter run), never in the version installed for real use.
  if (kDebugMode) {
    final seeder = SampleDataSeeder(
      database: database,
      subjects: subjects,
      courses: courses,
      cards: cards,
    );
    final seeded = await seeder.seedIfEmpty(
      courseMarkdown: await rootBundle.loadString('assets/examples/course.md'),
      cardsJson: await rootBundle.loadString('assets/examples/cards.json'),
      latexMarkdown: await rootBundle.loadString('assets/examples/latex.md'),
    );
    // Shown in the terminal of flutter run (debugPrint does nothing visible
    // on the phone itself).
    debugPrint(
      seeded
          ? 'Sample data: inserted.'
          : 'Sample data: database not empty, nothing inserted.',
    );
  }

  await cleanUpAtLaunch(generations: generations, chats: chats);
  // unawaited: the app opens at once, the generations continue behind it.
  unawaited(generator.resumeInterrupted());

  // Chosen before the first drawing: the root is never shown in between. A tap
  // on a notification comes after, and opens its own screen.
  await memory.load();
  router.go(await startLocation(memory, subjects));
  rememberFolder(router, memory);

  // MultiProvider puts the repositories ABOVE the whole app in the widget
  // tree. Any widget below can then get one with
  // context.read<SubjectRepository>().
  // The database itself is not provided: the screens never use it directly.
  runApp(
    MultiProvider(
      providers: [
        Provider<SubjectRepository>.value(value: subjects),
        Provider<CourseRepository>.value(value: courses),
        Provider<CardRepository>.value(value: cards),
        Provider<ChatRepository>.value(value: chats),
        Provider<ChatEngine>.value(value: chatEngine),
        Provider<AiRepository>.value(value: ai),
        Provider<GenerationRepository>.value(value: generations),
        Provider<SettingsRepository>.value(value: SettingsRepository(database)),
        Provider<BrowsingMemoryRepository>.value(value: memory),
        Provider<CourseGenerator>.value(value: generator),
        Provider<GenerationBackground>.value(value: background),
        Provider<PageRepository>.value(
          value: PageRepository(PagePicker(getApplicationSupportDirectory)),
        ),
        Provider<BackupRepository>.value(
          value: BackupRepository(
            database,
            const BackupFiles(getTemporaryDirectory),
            lock: importLock,
            memory: memory,
          ),
        ),
        Provider<NoteImportRepository>.value(
          value: NoteImportRepository(database, const NotePicker(), importLock),
        ),
        Provider<NoteExportRepository>.value(
          value: NoteExportRepository(
            database,
            const NoteWriter(FileSender(getTemporaryDirectory)),
          ),
        ),
        Provider<Scheduler>.value(value: const FsrsScheduler()),
      ],
      child: const BigBrainApp(),
    ),
  );

  // After the first frame: before, there is no screen to put another one on.
  await WidgetsBinding.instance.endOfFrame;
  background.taps.listen(
    NotificationTaps(
      router: router,
      generations: generations,
      courses: courses,
    ).open,
  );
}
