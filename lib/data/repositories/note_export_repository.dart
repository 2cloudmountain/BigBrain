import 'dart:convert';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:drift/drift.dart';

import '../../domain/models/course_summary.dart';
import '../../domain/models/document_kind.dart';
import '../../domain/notes/note_export.dart';
import '../../domain/notes/obsidian_exporter.dart';
import '../services/database/app_database.dart';
import '../services/database/subject_subtree.dart';
import '../services/notes/note_picker.dart' show NotesCancelledException;
import '../services/notes/note_writer.dart';

export '../services/notes/note_picker.dart' show NotesCancelledException;
export '../services/notes/note_writer.dart'
    show NoteWriteException, NoteWriteProblem, WritableFolder;

/// Thrown when an export failed or was cancelled, and what was already written
/// could not be removed. [folderName] is the folder that stays, incomplete.
class IncompleteExportException implements Exception {
  const IncompleteExportException(this.folderName, this.cause);

  final String folderName;

  /// The first problem: a [NotesCancelledException], for example.
  final Object cause;
}

/// The result of an export, for the summary. [folderName] is the folder created
/// for it, inside [destination].
typedef ExportResult = ({
  String destination,
  String folderName,
  int notes,
  int folders,
});

/// Turns courses into Obsidian notes, outside the app. The opposite of
/// NoteImportRepository. Changes nothing in the app.
class NoteExportRepository {
  NoteExportRepository(
    this._db,
    this._writer, {
    this._now = DateTime.now,
    this._convertAll = _convertInBackground,
  });

  final AppDatabase _db;
  final NoteWriter _writer;
  final DateTime Function() _now;

  /// Writes the text of some notes, out of the thread of the screens. Replaced
  /// in the widget tests, where the time is simulated.
  final Future<List<Uint8List>> Function(List<CourseText> courses) _convertAll;

  /// How many courses are read and converted together: starting a thread has a
  /// cost, and all of them could fill the memory.
  static const _batchSize = 25;

  /// What exporting the folder [subjectId] (null: every folder) would write.
  /// Throws an [ExportSourceGoneException].
  Future<ExportPlan> plan({int? subjectId}) => _db.transaction(() async {
    final courses = _db.courses;
    // Without the text of the courses.
    final rows =
        await (_db.selectOnly(courses)..addColumns([
              courses.id,
              courses.subjectId,
              courses.title,
              courses.createdAt,
            ]))
            .get();
    final summaries = [
      for (final row in rows)
        CourseSummary(
          id: row.read(courses.id)!,
          subjectId: row.read(courses.subjectId)!,
          title: row.read(courses.title)!,
          createdAt: row.read(courses.createdAt)!,
        ),
    ];
    return ExportPlan.of(
      tree: subjectTreeOf(await _db.select(_db.subjects).get()),
      courses: summaries,
      rootId: subjectId,
    );
  });

  /// null if the user chose nothing.
  Future<WritableFolder?> chooseFolder() => _writer.chooseFolder();

  /// The folder that [write] creates, e.g. "BigBrain-export-2026-12-28".
  /// Android adds a number if there is already one.
  String get newFolderName {
    // The local date: the one the user sees on the phone.
    final date = _now().toLocal().toIso8601String().substring(0, 10);
    return 'BigBrain-export-$date';
  }

  /// Writes [plan] in a new folder of [destination], see [newFolderName].
  /// All or nothing: after an error or a cancel, this folder is deleted. Only
  /// Android can leave it incomplete, by stopping the app during the writing.
  ///
  /// [onProgress] receives the number of notes written. Throws a
  /// [NoteWriteException], a [NotesCancelledException] soon after [isCancelled]
  /// becomes true, or an [IncompleteExportException].
  Future<ExportResult> write(
    ExportPlan plan,
    WritableFolder destination, {
    required bool Function() isCancelled,
    void Function(int done)? onProgress,
  }) async {
    final root = await destination.createFolder(newFolderName);
    try {
      final notes = await _writeAll(plan, root, isCancelled, onProgress);
      return (
        destination: destination.name,
        folderName: root.name,
        notes: notes,
        folders: plan.folders.length,
      );
    } catch (error) {
      try {
        await root.delete();
      } catch (_) {
        throw IncompleteExportException(root.name, error);
      }
      rethrow;
    }
  }

  Future<int> _writeAll(
    ExportPlan plan,
    WritableFolder root,
    bool Function() isCancelled,
    void Function(int done)? onProgress,
  ) async {
    void checkNotCancelled() {
      if (isCancelled()) throw const NotesCancelledException();
    }

    // Each folder comes after its parent, so the parent is already created.
    final folders = <ExportedFolder, WritableFolder>{};
    for (final folder in plan.folders) {
      checkNotCancelled();
      final parent = folder.parent;
      folders[folder] = await (parent == null ? root : folders[parent]!)
          .createFolder(folder.name);
    }

    var done = 0;
    for (var start = 0; start < plan.notes.length; start += _batchSize) {
      checkNotCancelled();
      final batch = plan.notes.skip(start).take(_batchSize).toList();
      final texts = await _readTexts([for (final note in batch) note.courseId]);
      // A course deleted since the plan is no longer there.
      final found = [
        for (final note in batch)
          if (texts.containsKey(note.courseId)) note,
      ];
      final files = await _convertAll([
        for (final note in found)
          (
            title: texts[note.courseId]!.title,
            content: texts[note.courseId]!.content,
            courseKey: note.courseKey,
            kind: texts[note.courseId]!.kind,
          ),
      ]);
      for (final (index, note) in found.indexed) {
        checkNotCancelled();
        await folders[note.folder]!.createNote(note.fileName, files[index]);
        onProgress?.call(++done);
      }
    }
    // Cancelled during the last note: the user must not find a folder.
    checkNotCancelled();
    return done;
  }

  Future<Map<int, ({String title, String content, DocumentKind kind})>>
  _readTexts(List<int> ids) async {
    final rows = await (_db.select(
      _db.courses,
    )..where((c) => c.id.isIn(ids))).get();
    return {
      for (final row in rows)
        row.id: (title: row.title, content: row.content, kind: row.kind),
    };
  }

  /// Lets the user choose where to save the note of one course. Returns false
  /// if they gave up. Throws an [ExportSourceGoneException].
  Future<bool> saveCourse(int id) async {
    final (:fileName, :bytes) = await _noteOf(id);
    return _writer.save(fileName, bytes);
  }

  /// Opens the Android share menu with the note of one course. Throws an
  /// [ExportSourceGoneException].
  Future<void> shareCourse(int id) async {
    final (:fileName, :bytes) = await _noteOf(id);
    await _writer.share(fileName, bytes);
  }

  Future<({String fileName, Uint8List bytes})> _noteOf(int id) async {
    final row = await (_db.select(
      _db.courses,
    )..where((c) => c.id.equals(id))).getSingleOrNull();
    if (row == null) throw const ExportSourceGoneException();
    // The same name and key as in the export of its folder: "Title (2).md" for
    // the second course of this title. The import then finds the right one.
    final folder = await plan(subjectId: row.subjectId);
    final note = folder.notes.where((note) => note.courseId == id).firstOrNull;
    if (note == null) throw const ExportSourceGoneException();
    return (
      fileName: note.fileName,
      bytes: (await _convertAll([
        (
          title: row.title,
          content: row.content,
          courseKey: note.courseKey,
          kind: row.kind,
        ),
      ])).single,
    );
  }
}

/// A course to convert.
typedef CourseText = ({
  String title,
  String content,
  String? courseKey,
  DocumentKind kind,
});

Future<List<Uint8List>> _convertInBackground(List<CourseText> courses) =>
    // An isolate is a thread with its own memory: the screens stay smooth.
    Isolate.run(() => convertCourses(courses));

/// The .md file of each course, in UTF-8.
List<Uint8List> convertCourses(List<CourseText> courses) => [
  for (final (:title, :content, :courseKey, :kind) in courses)
    utf8.encode(
      exportObsidianNote(
        title: title,
        content: content,
        courseKey: courseKey,
        kind: kind,
      ),
    ),
];
