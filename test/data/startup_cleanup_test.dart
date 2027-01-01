import 'dart:io';

import 'package:big_brain/data/repositories/card_repository.dart';
import 'package:big_brain/data/repositories/chat_repository.dart';
import 'package:big_brain/data/repositories/course_repository.dart';
import 'package:big_brain/data/repositories/generation_repository.dart';
import 'package:big_brain/data/services/database/app_database.dart';
import 'package:big_brain/data/startup_cleanup.dart';
import 'package:big_brain/domain/models/ai_request.dart';
import 'package:big_brain/domain/models/chat_message.dart';
import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

import '../helpers/test_files.dart';

/// A folder whose files cannot be deleted.
class _LockedFiles extends MemoryFiles {
  @override
  Future<void> deleteAllExcept(Iterable<String> used) async =>
      throw const FileSystemException('locked', '/private/photo.jpeg');
}

void main() {
  late AppDatabase db;
  late MemoryFiles generationFiles;
  late MemoryFiles chatFiles;
  late ChatRepository chats;
  late List<String> logs;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    generationFiles = MemoryFiles();
    chatFiles = MemoryFiles();
    chats = ChatRepository(db: db, files: chatFiles);
    logs = [];
    final print = debugPrint;
    debugPrint = (message, {wrapWidth}) => logs.add('$message');
    addTearDown(() => debugPrint = print);
  });
  tearDown(() => db.close());

  Future<void> cleanUp() => cleanUpAtLaunch(
    generations: GenerationRepository(
      db: db,
      files: generationFiles,
      courses: CourseRepository(db),
      cards: CardRepository(db),
    ),
    chats: chats,
  );

  /// An answer cut by the closing of the app. Returns how to read its state.
  Future<Future<AnswerState> Function()> addCutAnswer() async {
    final ids = await chats.addQuestion('Question secrète');
    return () async => (await chats.getMessages(ids.conversationId)).last.state;
  }

  Future<void> addUnusedFiles() async {
    final photo = AiFile(AiFileType.jpeg, Uint8List.fromList([1]));
    for (final files in [generationFiles, chatFiles]) {
      await files.save([photo]);
    }
  }

  test('deletes the unused files and ends the cut answers', () async {
    final state = await addCutAnswer();
    await addUnusedFiles();
    await cleanUp();
    expect(generationFiles.saved, isEmpty);
    expect(chatFiles.saved, isEmpty);
    expect(await state(), AnswerState.interrupted);
    expect(logs, isEmpty);
  });

  test('phone full: the app opens, and the next launch tries again', () async {
    final state = await addCutAnswer();
    await db.customStatement(
      'CREATE TRIGGER full BEFORE UPDATE ON messages '
      "BEGIN SELECT RAISE(ABORT, 'disk full: Question secrète'); END",
    );
    await cleanUp();
    expect(await state(), AnswerState.inProgress);
    // Only the type: the error quotes what was being saved.
    expect(logs, ['cleanUpAtLaunch: SqliteException']);

    await db.customStatement('DROP TRIGGER full');
    await cleanUp();
    expect(await state(), AnswerState.interrupted);
  });

  test('the database cannot be read: the rest is still done', () async {
    final state = await addCutAnswer();
    await addUnusedFiles();
    await db.customStatement('ALTER TABLE generations RENAME TO unreadable');
    await cleanUp();
    // Nothing says which ones are used: they all stay.
    expect(generationFiles.saved, hasLength(1));
    expect(chatFiles.saved, isEmpty);
    expect(await state(), AnswerState.interrupted);
  });

  test('a file cannot be deleted: the rest is still done', () async {
    final state = await addCutAnswer();
    generationFiles = _LockedFiles();
    await addUnusedFiles();
    await cleanUp();
    expect(chatFiles.saved, isEmpty);
    expect(await state(), AnswerState.interrupted);
    expect(logs, ['cleanUpAtLaunch: FileSystemException']);
  });
}
