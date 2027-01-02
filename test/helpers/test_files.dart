import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:big_brain/data/services/ai/fake_ai_service.dart';
import 'package:big_brain/data/services/backup/backup_files.dart';
import 'package:big_brain/data/services/files/generation_files.dart';
import 'package:big_brain/data/services/files/page_picker.dart';
import 'package:big_brain/data/services/memory/browsing_memory_file.dart';
import 'package:big_brain/data/services/notes/note_picker.dart';
import 'package:big_brain/data/services/notes/note_writer.dart';
import 'package:big_brain/domain/models/ai_request.dart';
import 'package:big_brain/domain/models/browsing_memory.dart';
import 'package:image_picker/image_picker.dart' show XFile;

// In a widget test the time is simulated: reading a real file with a Future
// would never end. Everything here is immediate.

Future<String> readAsset(String path) async => File(path).readAsStringSync();

/// Gives the example course and its cards.
const exampleAi = FakeAiService(loadAsset: readAsset, delay: Duration.zero);

/// GenerationFiles without a disk.
class MemoryFiles implements GenerationFiles {
  final saved = <String, AiFile>{};

  @override
  Future<List<String>> save(List<AiFile> files) async => [
    for (final file in files)
      () {
        final path = 'g/${saved.length + 1}.${file.type.name}';
        saved[path] = file;
        return path;
      }(),
  ];

  @override
  Future<List<AiFile>> read(List<String> paths) async => [
    for (final path in paths) saved[path]!,
  ];

  @override
  Future<void> delete(Iterable<String> paths) async =>
      paths.toList().forEach(saved.remove);

  @override
  Future<void> deleteAllExcept(Iterable<String> used) async {
    final kept = used.toSet();
    saved.removeWhere((path, _) => !kept.contains(path));
  }
}

/// BrowsingMemoryFile without a disk.
class FakeMemoryFile implements BrowsingMemoryFile {
  var saved = const BrowsingMemory();

  @override
  Future<BrowsingMemory> read() async => saved;

  @override
  Future<void> write(BrowsingMemory memory) async => saved = memory;
}

/// Plays the role of the camera, the gallery and the file picker.
class FakePagePicker implements PagePicker {
  List<XFile> photos = [];
  List<XFile> lostPhotos = [];

  /// The screen that asked for [lostPhotos].
  String lostAsker = 'new-course';

  /// The screens that asked for photos, in order.
  final askers = <String>[];
  XFile? pdf;

  @override
  Future<XFile?> takePhoto(String asker) async {
    askers.add(asker);
    return photos.firstOrNull;
  }

  @override
  Future<List<XFile>> choosePhotos(String asker) async {
    askers.add(asker);
    return photos;
  }

  @override
  Future<List<XFile>> recoverPhotos(String asker) async {
    if (asker != lostAsker) return const [];
    final photos = lostPhotos;
    lostPhotos = [];
    return photos;
  }

  @override
  Future<XFile?> choosePdf() async => pdf;
}

/// Plays the role of the pickers for the notes. [files] and [folder] are what
/// the user chooses; null: they give up.
class FakeNotePicker implements NotePicker {
  List<NoteFile> files = [];
  NoteFolder? folder;
  int cancels = 0;

  @override
  Future<List<NoteFile>> chooseFiles() async => files;

  @override
  Future<NoteFolder?> chooseFolder() async => folder;

  @override
  Future<void> cancel() async => cancels++;
}

/// A file at [path], e.g. "Analyse/Suites.md".
NoteFile testNote(String path, String text) {
  final parts = path.split('/');
  final bytes = utf8.encode(text);
  return NoteFile(
    name: parts.removeLast(),
    folders: parts,
    size: bytes.length,
    read: () async => bytes,
  );
}

NoteFolder testNoteFolder(
  String name,
  Map<String, String> notes, {
  List<String> unreadable = const [],
}) => NoteFolder(
  name: name,
  list: () async => (
    files: [
      for (final MapEntry(key: path, value: text) in notes.entries)
        testNote(path, text),
    ],
    unreadable: unreadable,
  ),
);

/// A folder without a disk. [files] and [folders] are what it contains.
class MemoryFolder implements WritableFolder {
  MemoryFolder(this.name, {this.parent, this.beforeWriting});

  @override
  final String name;
  final MemoryFolder? parent;
  final folders = <MemoryFolder>[];
  final files = <String, Uint8List>{};

  /// Called with each name before it is written: it can throw, or wait. The
  /// folders created here have the same.
  Future<void> Function(String name)? beforeWriting;

  /// What [delete] throws, if it must fail. The folders created here have the
  /// same.
  Object? deleteError;

  /// As Android does: another name if this one is taken.
  @override
  Future<MemoryFolder> createFolder(String name) async {
    await beforeWriting?.call(name);
    var free = name;
    for (var i = 1; folders.any((folder) => folder.name == free); i++) {
      free = '$name ($i)';
    }
    final folder = MemoryFolder(
      free,
      parent: this,
      beforeWriting: beforeWriting,
    )..deleteError = deleteError;
    folders.add(folder);
    return folder;
  }

  @override
  Future<void> createNote(String fileName, Uint8List bytes) async {
    await beforeWriting?.call(fileName);
    if (files.containsKey(fileName)) throw StateError('$fileName: replaced');
    files[fileName] = bytes;
  }

  @override
  Future<void> delete() async {
    if (deleteError case final error?) throw error;
    parent!.folders.remove(this);
  }

  /// Every note, at any depth: "Analyse/Suites.md" and its text.
  Map<String, String> get notes => {
    for (final MapEntry(key: name, value: bytes) in files.entries)
      name: utf8.decode(bytes),
    for (final folder in folders)
      for (final MapEntry(key: path, value: text) in folder.notes.entries)
        '${folder.name}/$path': text,
  };
}

/// Plays the role of Android for the exports. null in [folder]: the user gives
/// up.
class FakeNoteWriter implements NoteWriter {
  MemoryFolder? folder = MemoryFolder('Documents');

  /// The user closes the window that asks where to save.
  bool givesUpSaving = false;
  Object? error;
  final saved = <String, String>{};
  final shared = <String, String>{};

  @override
  Future<WritableFolder?> chooseFolder() async => folder;

  @override
  Future<bool> save(String fileName, Uint8List bytes) async {
    if (error case final error?) throw error;
    if (givesUpSaving) return false;
    saved[fileName] = utf8.decode(bytes);
    return true;
  }

  @override
  Future<void> share(String fileName, Uint8List bytes) async {
    if (error case final error?) throw error;
    shared[fileName] = utf8.decode(bytes);
  }
}

/// Keeps the last shared and saved backups, and gives [toChoose] to the import.
class FakeBackupFiles implements BackupFiles {
  String? sharedName;
  List<int>? shared;
  String? savedName;
  List<int>? saved;
  List<int>? toChoose;

  /// The user closes the window that asks for a folder.
  bool givesUpSaving = false;

  /// What [save] throws, if it must fail.
  Object? saveError;

  @override
  Future<bool> save(String name, List<int> bytes) async {
    if (saveError case final error?) throw error;
    if (givesUpSaving) return false;
    savedName = name;
    saved = bytes;
    return true;
  }

  @override
  Future<void> share(String name, List<int> bytes) async {
    sharedName = name;
    shared = bytes;
  }

  /// Called when the user opens the file picker, to make it last.
  Future<void> Function()? beforeChoosing;

  @override
  Future<XFile?> choose() async {
    await beforeChoosing?.call();
    return toChoose == null
        ? null
        : XFile.fromData(Uint8List.fromList(toChoose!));
  }
}

/// A valid image of one pixel. The bytes after its end are ignored by the
/// decoders: [mark] makes each photo recognizable.
XFile testPhoto(int mark) =>
    XFile.fromData(Uint8List.fromList([..._onePixel, mark]));

/// How many bytes [testPhoto] has: the last one is its mark.
final testPhotoLength = _onePixel.length + 1;

final _onePixel = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGA'
  'WjR9awAAAABJRU5ErkJggg==',
);
