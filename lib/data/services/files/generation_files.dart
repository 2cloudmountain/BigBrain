import 'dart:io';

import '../../../domain/models/ai_request.dart';

/// Keeps the photos and PDF sent to the AI in the private folder of the app.
///
/// They are copied because the original can disappear (photo deleted from the
/// gallery, temporary file of the camera) before the generation ends.
class GenerationFiles {
  const GenerationFiles(this._appFolder);

  /// getApplicationSupportDirectory in the app, a temporary folder in tests.
  final Future<Directory> Function() _appFolder;

  Future<Directory> _root() async =>
      Directory('${(await _appFolder()).path}/generations');

  /// Writes [files] in a new folder. Returns their paths, in the same order.
  ///
  /// The paths start from the folder of this class, not from the root of the
  /// phone: Android may move the folder of the app.
  Future<List<String>> save(List<AiFile> files) async {
    final root = await _root();
    await root.create(recursive: true);
    // createTemp adds random letters: the name is always new.
    final folder = await root.createTemp('g');
    final folderName = folder.path.split(Platform.pathSeparator).last;
    final paths = <String>[];
    for (final (index, file) in files.indexed) {
      // The extension is the name of the type: read() needs it.
      final path = '$folderName/${index + 1}.${file.type.name}';
      // flush: really on the disk before the database mentions it.
      await File('${root.path}/$path').writeAsBytes(file.bytes, flush: true);
      paths.add(path);
    }
    return paths;
  }

  /// Throws a FileSystemException if a file is missing.
  Future<List<AiFile>> read(List<String> paths) async {
    final root = await _root();
    return [
      for (final path in paths)
        AiFile(
          AiFileType.values.byName(path.split('.').last),
          await File('${root.path}/$path').readAsBytes(),
        ),
    ];
  }

  /// Deletes the folders that contain none of the [used] paths.
  Future<void> deleteAllExcept(Iterable<String> used) async {
    final root = await _root();
    if (!await root.exists()) return;
    final usedFolders = {for (final path in used) path.split('/').first};
    await for (final entry in root.list()) {
      final name = entry.path.split(Platform.pathSeparator).last;
      if (!usedFolders.contains(name)) await entry.delete(recursive: true);
    }
  }
}
