import 'package:flutter/services.dart';

import '../files/file_sender.dart';
import 'note_picker.dart';

/// Why an export could not be written.
enum NoteWriteProblem {
  /// The phone, or the storage app, has no room left.
  noSpace,

  /// Android or the storage app refuses to write in this folder.
  refused,
  other,
}

class NoteWriteException implements Exception {
  const NoteWriteException(this.problem);

  final NoteWriteProblem problem;

  @override
  String toString() => 'NoteWriteException: ${problem.name}';
}

/// A folder of the phone in which the app can write.
///
/// All its methods can throw a [NoteWriteException].
abstract interface class WritableFolder {
  /// The real one: Android adds a number if [createFolder] was given a name
  /// already used.
  String get name;

  /// Never reuses a folder that exists.
  Future<WritableFolder> createFolder(String name);

  /// Never replaces a file that exists.
  Future<void> createNote(String fileName, Uint8List bytes);

  /// Deletes this folder and all it contains. Only for a folder made by
  /// [createFolder].
  Future<void> delete();
}

/// Puts notes outside the app: one file, or many in a chosen folder.
///
/// The Dart side of NoteFolderWriter.kt, for the folders: since Android 11, the
/// path given by file_picker does not allow to write in most of them.
class NoteWriter {
  const NoteWriter(this._sender);

  final FileSender _sender;

  static const _mimeType = 'text/markdown';

  /// See [FileSender.save].
  Future<bool> save(String fileName, Uint8List bytes) =>
      _sender.save(fileName, bytes, mimeType: _mimeType);

  /// See [FileSender.share].
  Future<void> share(String fileName, Uint8List bytes) =>
      _sender.share(fileName, bytes, mimeType: _mimeType);

  /// null if the user chose nothing.
  Future<WritableFolder?> chooseFolder() async {
    final chosen = await NotePicker.channel.invokeMapMethod<String, Object?>(
      'chooseFolder',
    );
    if (chosen == null) return null;
    return _AndroidFolder(
      tree: chosen['tree'] as String,
      // Android finds the chosen folder with the address of the tree.
      id: null,
      name: chosen['name'] as String,
    );
  }
}

class _AndroidFolder implements WritableFolder {
  const _AndroidFolder({
    required this.tree,
    required this.id,
    required this.name,
  });

  final String tree;
  final String? id;

  @override
  final String name;

  @override
  Future<WritableFolder> createFolder(String name) async {
    final created = await _call<Map<Object?, Object?>>('createFolder', {
      'name': name,
    });
    return _AndroidFolder(
      tree: tree,
      id: created!['id'] as String,
      name: created['name'] as String,
    );
  }

  @override
  Future<void> createNote(String fileName, Uint8List bytes) =>
      _call<void>('createNote', {'name': fileName, 'bytes': bytes});

  @override
  Future<void> delete() => _call<void>('deleteFolder', const {});

  Future<T?> _call<T>(String method, Map<String, Object?> arguments) async {
    try {
      return await NotePicker.channel.invokeMethod<T>(method, {
        'tree': tree,
        'folder': id,
        ...arguments,
      });
    } on PlatformException catch (error) {
      throw NoteWriteException(switch (error.code) {
        'noSpace' => NoteWriteProblem.noSpace,
        'refused' => NoteWriteProblem.refused,
        _ => NoteWriteProblem.other,
      });
    }
  }
}
