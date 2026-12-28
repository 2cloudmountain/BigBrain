import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:big_brain/data/services/ai/fake_ai_service.dart';
import 'package:big_brain/data/services/backup/backup_files.dart';
import 'package:big_brain/data/services/files/generation_files.dart';
import 'package:big_brain/data/services/files/page_picker.dart';
import 'package:big_brain/data/services/notes/note_picker.dart';
import 'package:big_brain/domain/models/ai_request.dart';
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
  Future<void> deleteAllExcept(Iterable<String> used) async {
    final kept = used.toSet();
    saved.removeWhere((path, _) => !kept.contains(path));
  }
}

/// Plays the role of the camera, the gallery and the file picker.
class FakePagePicker implements PagePicker {
  List<XFile> photos = [];
  List<XFile> lostPhotos = [];
  XFile? pdf;

  @override
  Future<XFile?> takePhoto() async => photos.firstOrNull;

  @override
  Future<List<XFile>> choosePhotos() async => photos;

  @override
  Future<List<XFile>> recoverPhotos() async => lostPhotos;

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

/// Keeps the last shared and saved backups, and gives [toChoose] to the import.
class FakeBackupFiles implements BackupFiles {
  String? sharedName;
  List<int>? shared;
  String? savedName;
  List<int>? saved;
  List<int>? toChoose;

  /// The user closes the window that asks for a folder.
  bool givesUpSaving = false;

  @override
  Future<bool> save(String name, List<int> bytes) async {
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

  @override
  Future<XFile?> choose() async =>
      toChoose == null ? null : XFile.fromData(Uint8List.fromList(toChoose!));
}

/// A valid image of one pixel. The bytes after its end are ignored by the
/// decoders: [mark] makes each photo recognizable.
XFile testPhoto(int mark) =>
    XFile.fromData(Uint8List.fromList([..._onePixel, mark]));

final _onePixel = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGA'
  'WjR9awAAAABJRU5ErkJggg==',
);
