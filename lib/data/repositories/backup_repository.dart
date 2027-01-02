import 'package:drift/drift.dart' show OrderingTerm, TableInfo;
import 'package:flutter/foundation.dart' show listEquals;
import 'package:image_picker/image_picker.dart' show XFile;

import '../../domain/models/card_phase.dart';
import '../../domain/models/chat_message.dart' show AnswerState;
import '../services/backup/backup_codec.dart';
import '../services/backup/backup_files.dart';
import '../services/database/app_database.dart';
import '../services/database/subject_subtree.dart';
import 'browsing_memory_repository.dart';
import 'import_lock.dart';

export '../services/files/file_sender.dart' show InterruptedSaveException;
export 'import_lock.dart' show ImportInProgressException;
export '../services/backup/backup_codec.dart'
    show Backup, BackupException, BackupProblem;

/// Thrown when a course, or the cards of a course ([cardsOnly]), are being
/// prepared: importing would destroy them.
class CourseInPreparationException implements Exception {
  const CourseInPreparationException({this.cardsOnly = false});

  final bool cardsOnly;
}

/// Thrown when the AI is answering in the chat: its answer would go on, paid
/// for, and be saved over the imported conversations.
class AnswerArrivingException implements Exception {
  const AnswerArrivingException();
}

/// Where the user wants to put a backup.
enum BackupDestination { phone, otherApp }

/// Copies all the user's data to a file, and puts it back.
class BackupRepository {
  BackupRepository(
    this._db,
    this._files, {
    ImportLock? lock,
    this._memory,
    this._now = DateTime.now,
  }) : _lock = lock ?? ImportLock();

  final AppDatabase _db;
  final BackupFiles _files;
  final DateTime Function() _now;

  /// Cleared by [restore]: the ids it holds would be those of other folders.
  final BrowsingMemoryRepository? _memory;

  /// Shared with NoteImportRepository.
  final ImportLock _lock;

  /// Far more than years of courses. Beyond, it is probably another kind of
  /// file, which could fill the memory of the phone.
  static const maxMegabytes = 100;

  /// Even a backup of the app is refused beyond: it is read whole, and the
  /// system would close the app in the middle.
  static const maxBackupMegabytes = 500;

  /// Makes a backup of all the data, and lets the user save it in a folder of
  /// the phone or share it with another app.
  ///
  /// Returns true if the file is saved in a folder. After a share, nobody
  /// knows what the other app did: false.
  Future<bool> export(BackupDestination destination) async {
    final now = _now();
    // A transaction: the lists describe the same moment.
    final backup = await _db.transaction(
      () async => Backup(
        exportedAt: now.toUtc(),
        subjects: await _db.select(_db.subjects).get(),
        courses: await _db.select(_db.courses).get(),
        cards: await _db.select(_db.cards).get(),
        reviews: await _db.select(_db.reviews).get(),
        conversations: await _db.select(_db.conversations).get(),
        messages:
            await (_db.select(_db.messages)..orderBy([
                  (m) => OrderingTerm.asc(m.conversationId),
                  (m) => OrderingTerm.asc(m.position),
                ]))
                .get(),
        messageDocuments: await _db.select(_db.messageDocuments).get(),
      ),
    );
    // The local date: the one the user sees on the phone.
    final date = now.toLocal().toIso8601String().substring(0, 10);
    final name = 'bigbrain-sauvegarde-$date.json';
    final bytes = encodeBackup(backup);
    switch (destination) {
      case BackupDestination.phone:
        return _files.save(name, bytes);
      case BackupDestination.otherApp:
        await _files.share(name, bytes);
        return false;
    }
  }

  /// Lets the user choose a file, and checks it. Changes nothing in the app.
  /// null if the user chose nothing.
  ///
  /// Throws a BackupException if the file cannot be used, a
  /// CourseInPreparationException, or an AnswerArrivingException.
  Future<Backup?> choose() async {
    await _checkNothingInPreparation();
    final file = await _files.choose();
    if (file == null) return null;
    // Checked before reading, to not fill the memory. A backup of the app can be
    // much larger than another file: several imports of notes are enough.
    final megabytes = await file.length() / (1024 * 1024);
    if (megabytes > maxMegabytes) {
      if (!await _startsLikeBackup(file)) {
        throw const BackupException(BackupProblem.unreadable, 'too large');
      }
      if (megabytes > maxBackupMegabytes) {
        throw const BackupException(BackupProblem.tooLarge);
      }
    }
    return decodeBackup(await file.readAsBytes());
  }

  static Future<bool> _startsLikeBackup(XFile file) async {
    final start = [
      await for (final bytes in file.openRead(0, backupStart.length)) ...bytes,
    ];
    return listEquals(start, backupStart);
  }

  /// Replaces all the data of the app by [backup].
  ///
  /// The photos of the replaced conversations are deleted at the next launch.
  ///
  /// In one transaction: if anything fails, everything stays as it was.
  /// Throws a CourseInPreparationException, an AnswerArrivingException, or an
  /// ImportInProgressException if notes are being imported.
  Future<void> restore(Backup backup) async {
    _lock.take(backup);
    try {
      await _replaceAll(backup);
      _memory?.clear();
    } finally {
      _lock.release(backup);
    }
  }

  Future<void> _replaceAll(Backup backup) => _db.transaction(() async {
    // Checked again: one may have been started since the choice of the file.
    await _checkNothingInPreparation();
    // Deleting the subjects would be enough (cascade), but Drift only updates
    // the screens that show the tables named here.
    for (final table in <TableInfo>[
      _db.chatHistory,
      _db.messageDocuments,
      _db.messages,
      _db.conversations,
      _db.cardIntroductions,
      _db.reviews,
      _db.cards,
      _db.generations,
      _db.courses,
      _db.subjects,
    ]) {
      await _db.delete(table).go();
    }
    // The ids are kept: the links between the rows stay right, and each
    // subject keeps its color.
    await _db.batch((batch) {
      batch
        ..insertAll(_db.subjects, parentsFirst(backup.subjects))
        ..insertAll(_db.courses, backup.courses)
        ..insertAll(_db.cards, backup.cards)
        ..insertAll(_db.reviews, backup.reviews)
        ..insertAll(_db.conversations, backup.conversations)
        ..insertAll(_db.messages, backup.messages)
        ..insertAll(_db.messageDocuments, backup.messageDocuments);
    });
    // Not in the file. The cards deleted before the backup are not counted: it
    // only matters on the day they were learned.
    final reviews = _db.reviews;
    await _db
        .into(_db.cardIntroductions)
        .insertFromSelect(
          _db.selectOnly(reviews)
            ..addColumns([reviews.id, reviews.reviewedAt])
            ..where(reviews.phaseBefore.equalsValue(CardPhase.newCard)),
          columns: {
            _db.cardIntroductions.reviewId: reviews.id,
            _db.cardIntroductions.introducedAt: reviews.reviewedAt,
          },
        );
    // An older file does not have the colors.
    await fillBandColors(_db);
  });

  Future<void> _checkNothingInPreparation() async {
    final unfinished =
        await (_db.select(_db.generations)
              ..where((g) => g.courseId.isNull())
              ..limit(1))
            .get();
    if (unfinished.isNotEmpty) {
      throw CourseInPreparationException(
        cardsOnly: unfinished.single.cardsForCourseId != null,
      );
    }
    final arriving =
        await (_db.select(_db.messages)
              ..where((m) => m.state.equalsValue(AnswerState.inProgress))
              ..limit(1))
            .get();
    if (arriving.isNotEmpty) throw const AnswerArrivingException();
  }
}
