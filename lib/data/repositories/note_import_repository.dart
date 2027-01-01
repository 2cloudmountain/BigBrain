import 'dart:convert';
import 'dart:isolate';

import 'package:drift/drift.dart';

import '../../domain/generation/ai_answers.dart';
import '../../domain/models/course_summary.dart';
import '../../domain/notes/note_import.dart';
import '../../domain/notes/obsidian_converter.dart';
import '../../domain/text/french_order.dart';
import '../../domain/text/name_key.dart';
import '../services/database/app_database.dart';
import '../services/database/subject_subtree.dart';
import '../services/notes/note_picker.dart';
import 'import_lock.dart';

export '../services/notes/note_picker.dart'
    show NoteFile, NoteFolder, NotesCancelledException, TooManyNotesException;
export 'import_lock.dart' show ImportInProgressException;

/// Thrown by [NoteImportRepository.save] when courses already exist and the
/// user has not been asked what to do with them.
class UnansweredConflictsException implements Exception {
  const UnansweredConflictsException();
}

/// The result of an import, for the summary.
typedef ImportResult = ({int added, int replaced, int skipped, int newFolders});

/// The notes read, and the files that cannot be imported.
typedef ReadNotes = ({List<ImportedNote> notes, List<SkippedFile> skipped});

/// Turns Obsidian notes, or any .md files, into courses. Free: the AI is never
/// called.
class NoteImportRepository {
  NoteImportRepository(
    this._db,
    this._picker,
    this._lock, {
    this._convertAll = _convertInBackground,
  });

  final AppDatabase _db;
  final NotePicker _picker;
  final ImportLock _lock;

  /// Converts some files, out of the thread of the screens. Replaced in the
  /// widget tests, where the time is simulated.
  final Future<List<NoteOutcome>> Function(List<NoteBytes> files) _convertAll;

  /// How many files are converted together: starting a thread has a cost.
  static const _batchSize = 25;

  /// More text than this would fill the memory of the phone.
  static const _maxTotalBytes = 60 * 1024 * 1024;

  /// Reserves the import for [owner] (a screen), so that no backup replaces
  /// the folders meanwhile. Throws an [ImportInProgressException].
  void start(Object owner) => _lock.take(owner);

  /// To call when [owner] is closed.
  void stop(Object owner) => _lock.release(owner);

  Future<List<NoteFile>> chooseFiles() => _picker.chooseFiles();

  Future<NoteFolder?> chooseFolder() => _picker.chooseFolder();

  Future<void> cancelListing() => _picker.cancel();

  /// Reads and converts [files]. Saves nothing.
  ///
  /// A file that cannot be used never stops the others. [onProgress] receives
  /// the number of files done. Throws a [NotesCancelledException] soon after
  /// [isCancelled] becomes true, and a [TooManyNotesException].
  Future<ReadNotes> read(
    List<NoteFile> files, {
    required bool Function() isCancelled,
    void Function(int done)? onProgress,
  }) async {
    final sorted = sortedFrench(files, _sortKey);
    final notes = <ImportedNote>[];
    final skipped = <SkippedFile>[];
    var totalBytes = 0;
    for (var start = 0; start < sorted.length; start += _batchSize) {
      final batch = <(NoteFile, Uint8List)>[];
      for (final file in sorted.skip(start).take(_batchSize)) {
        if (isCancelled()) throw const NotesCancelledException();
        final (:bytes, :problem) = await _readFile(file);
        if (problem != null) {
          skipped.add((path: _pathOf(file), problem: problem));
          continue;
        }
        totalBytes += bytes!.length;
        if (totalBytes > _maxTotalBytes) throw const TooManyNotesException();
        batch.add((file, bytes));
      }
      final outcomes = batch.isEmpty
          ? const <NoteOutcome>[]
          : await _convertAll([
              for (final (file, bytes) in batch)
                (name: file.name, bytes: bytes),
            ]);
      if (isCancelled()) throw const NotesCancelledException();
      for (final (index, (:note, :problem)) in outcomes.indexed) {
        final file = batch[index].$1;
        if (note == null) {
          skipped.add((path: _pathOf(file), problem: problem!));
        } else {
          notes.add(ImportedNote.fromConverted(note, folders: file.folders));
        }
      }
      onProgress?.call((start + _batchSize).clamp(0, sorted.length));
    }
    return (notes: notes, skipped: skipped);
  }

  static Future<({Uint8List? bytes, NoteProblem? problem})> _readFile(
    NoteFile file,
  ) async {
    if (!file.name.toLowerCase().endsWith('.md')) {
      return (bytes: null, problem: NoteProblem.notMarkdown);
    }
    // Checked before reading, to not fill the memory. And after: the size is
    // sometimes unknown, or wrong.
    if ((file.size ?? 0) > NotePicker.maxBytes) {
      return (bytes: null, problem: NoteProblem.tooLarge);
    }
    try {
      final bytes = await file.read();
      return bytes.length > NotePicker.maxBytes
          ? (bytes: null, problem: NoteProblem.tooLarge)
          : (bytes: bytes, problem: null);
    } catch (_) {
      // Deleted meanwhile, cloud file without network...
      return (bytes: null, problem: NoteProblem.unreadable);
    }
  }

  /// Without ".md": otherwise "Suites (2).md" would come before "Suites.md".
  static String _sortKey(NoteFile file) =>
      _pathOf(file).replaceFirst(RegExp(r'\.md$', caseSensitive: false), '');

  static String _pathOf(NoteFile file) =>
      [...file.folders, file.name].join(' / ');

  /// What importing [notes] in [destinationId] (null: the root) would do.
  /// Throws a [DestinationGoneException].
  Future<ImportPlan> plan(
    List<ImportedNote> notes, {
    required int? destinationId,
  }) => _db.transaction(() async {
    final courses = _db.courses;
    // Without the text of the courses.
    final titles =
        await (_db.selectOnly(courses)..addColumns([
              courses.id,
              courses.subjectId,
              courses.title,
              courses.createdAt,
            ]))
            .get();
    return ImportPlan.of(
      notes,
      destinationId: destinationId,
      tree: subjectTreeOf(await _db.select(_db.subjects).get()),
      courses: [
        for (final row in titles)
          CourseSummary(
            id: row.read(courses.id)!,
            subjectId: row.read(courses.subjectId)!,
            title: row.read(courses.title)!,
            createdAt: row.read(courses.createdAt)!,
          ),
      ],
    );
  });

  /// Imports [notes], all or nothing.
  ///
  /// The plan is made again here: something may have changed since the summary
  /// was shown, for example a course finished by the AI. Throws an
  /// [UnansweredConflictsException] if [choice] is null and courses already
  /// exist, and a [DestinationGoneException].
  Future<ImportResult> save(
    List<ImportedNote> notes, {
    required int? destinationId,
    ConflictChoice? choice,
  }) => _db.transaction(() async {
    final plan = await this.plan(notes, destinationId: destinationId);
    final conflicts = plan.conflicts.length;
    if (conflicts > 0 && choice == null) {
      throw const UnansweredConflictsException();
    }

    // Each folder comes after its parent, so the parent has its id.
    final ids = <PlannedFolder, int>{};
    int idOf(PlannedFolder folder) => folder.id ?? ids[folder]!;
    for (final folder in plan.newFolders) {
      final parent = folder.parent;
      ids[folder] = await _db
          .into(_db.subjects)
          .insert(
            SubjectsCompanion.insert(
              name: folder.name,
              parentId: Value(parent == null ? null : idOf(parent)),
            ),
          );
    }

    await fillBandColors(_db);

    final takenTitles = <PlannedFolder, Set<String>>{};
    if (choice == ConflictChoice.keepBoth) {
      for (final course in plan.courses) {
        takenTitles
            .putIfAbsent(course.folder, () => {})
            .add(nameKey(course.title));
      }
      for (final MapEntry(key: folder, value: titles) in takenTitles.entries) {
        if (folder.id case final id?) {
          final rows =
              await (_db.selectOnly(_db.courses)
                    ..addColumns([_db.courses.title])
                    ..where(_db.courses.subjectId.equals(id)))
                  .get();
          titles.addAll(
            rows.map((row) => nameKey(row.read(_db.courses.title)!)),
          );
        }
      }
    }

    final now = DateTime.now().toUtc();
    await _db.batch((batch) {
      for (final (:note, :folder, :title, :existing) in plan.courses) {
        if (existing != null && choice == ConflictChoice.skip) continue;
        if (existing != null && choice == ConflictChoice.replaceText) {
          batch.update(
            _db.courses,
            CoursesCompanion(
              content: Value(withTitle(note.content, existing.title)),
            ),
            where: (c) => c.id.equals(existing.id),
          );
          continue;
        }
        final newTitle = existing == null
            ? title
            : freeTitle(title, takenTitles[folder]!);
        batch.insert(
          _db.courses,
          CoursesCompanion.insert(
            subjectId: idOf(folder),
            title: newTitle,
            content: withTitle(note.content, newTitle),
            kind: Value(note.kind),
            createdAt: now,
          ),
        );
      }
    });

    final isAdded = choice == ConflictChoice.keepBoth;
    return (
      added: plan.courses.length - (isAdded ? 0 : conflicts),
      replaced: choice == ConflictChoice.replaceText ? conflicts : 0,
      skipped: choice == ConflictChoice.skip ? conflicts : 0,
      newFolders: ids.length,
    );
  });
}

/// A file to convert, and what it became: one of the two is null.
typedef NoteBytes = ({String name, Uint8List bytes});
typedef NoteOutcome = ({ConvertedNote? note, NoteProblem? problem});

Future<List<NoteOutcome>> _convertInBackground(List<NoteBytes> files) =>
    // An isolate is a thread with its own memory: the screens stay smooth.
    Isolate.run(() => convertNotes(files));

/// Converts each file. One that cannot be read does not stop the others.
List<NoteOutcome> convertNotes(List<NoteBytes> files) => [
  for (final file in files) _convertNote(file),
];

NoteOutcome _convertNote(NoteBytes file) {
  final String text;
  try {
    text = utf8.decode(file.bytes);
  } on FormatException {
    return (note: null, problem: NoteProblem.notUtf8);
  }
  try {
    final note = convertObsidianNote(text, fileName: file.name);
    return (note: note, problem: note == null ? NoteProblem.empty : null);
  } catch (_) {
    return (note: null, problem: NoteProblem.unreadable);
  }
}
