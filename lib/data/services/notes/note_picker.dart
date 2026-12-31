import 'dart:async';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';

/// A file chosen by the user, not read yet.
class NoteFile {
  const NoteFile({
    required this.name,
    required this.size,
    required this.read,
    this.folders = const [],
  });

  final String name;

  /// The folders that contain it, inside the chosen one.
  final List<String> folders;

  /// In bytes, null if the storage app does not say it.
  final int? size;

  final Future<Uint8List> Function() read;
}

/// A folder chosen by the user, not explored yet.
class NoteFolder {
  const NoteFolder({required this.name, required this.list});

  final String name;

  /// Finds the .md files, at any depth, except in the hidden folders.
  /// [unreadable]: the folders that could not be opened.
  /// Throws a [TooManyNotesException] or a [NotesCancelledException].
  final Future<({List<NoteFile> files, List<String> unreadable})> Function()
  list;
}

/// Thrown when a folder is so large that it is probably not the right one.
class TooManyNotesException implements Exception {
  const TooManyNotesException();
}

/// Thrown when [NotePicker.cancel] stopped the work.
class NotesCancelledException implements Exception {
  const NotesCancelledException();
}

/// Opens the file and folder pickers of Android.
///
/// They only hand over what the user chose: no permission is needed. The Dart
/// side of NoteFolderReader.kt, for the folders: file_picker gives the address
/// of a folder, but cannot read what is inside.
class NotePicker {
  const NotePicker();

  static const channel = MethodChannel('com.cloudmountain.bigbrain/notes');

  /// Far more than the notes of several years.
  static const maxNotes = 3000;

  /// A longer text is not a course: a list exported by a program, for example.
  static const maxBytes = 1024 * 1024;

  /// Empty if the user chose nothing.
  ///
  /// No filter on the type: many storage apps do not know the .md files, and
  /// Android would then refuse to select them. The names are checked later.
  Future<List<NoteFile>> chooseFiles() async => [
    for (final file in await FilePicker.pickFiles())
      NoteFile(
        name: file.name,
        size: await file.length(),
        read: file.readAsBytes,
      ),
  ];

  /// null if the user chose nothing.
  Future<NoteFolder?> chooseFolder() async {
    final chosen = await channel.invokeMapMethod<String, Object?>(
      'chooseFolder',
    );
    if (chosen == null) return null;
    final tree = chosen['tree'] as String;
    // Removes more invisible characters than Android (see ImportedNote).
    final name = (chosen['name'] as String).trim();
    return NoteFolder(
      name: name.isEmpty ? 'Notes' : name,
      list: () => _list(tree),
    );
  }

  Future<({List<NoteFile> files, List<String> unreadable})> _list(
    String tree,
  ) async {
    final Map<String, Object?> found;
    try {
      found = (await channel.invokeMapMethod<String, Object?>('list', {
        'tree': tree,
        'maxNotes': maxNotes,
      }))!;
    } on PlatformException catch (error) {
      throw switch (error.code) {
        'tooMany' => const TooManyNotesException(),
        'cancelled' => const NotesCancelledException(),
        _ => error,
      };
    }
    return (
      files: [
        for (final note in (found['notes'] as List).cast<Map>())
          NoteFile(
            name: note['name'] as String,
            folders: (note['folders'] as List).cast<String>(),
            size: note['size'] as int?,
            read: () async => (await channel.invokeMethod<Uint8List>('read', {
              'tree': tree,
              'id': note['id'],
              // One more: the caller sees that the file is too large.
              'maxBytes': maxBytes + 1,
            }))!,
          ),
      ],
      unreadable: (found['unreadable'] as List).cast<String>(),
    );
  }

  /// Stops the exploration of a folder, if there is one.
  Future<void> cancel() async {
    try {
      await channel.invokeMethod<void>('cancel');
    } on MissingPluginException {
      // Not on Android: nothing to stop.
    }
  }
}
