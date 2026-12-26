import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart' show XFile;
import 'package:share_plus/share_plus.dart' show ShareParams, SharePlus;

/// Puts a backup outside the app, and gets one back.
class BackupFiles {
  const BackupFiles(this._temporaryFolder);

  /// getTemporaryDirectory in the app.
  final Future<Directory> Function() _temporaryFolder;

  /// Lets the user choose a folder, and writes a file called [name] there.
  /// Returns false if they gave up.
  Future<bool> save(String name, List<int> bytes) async {
    final saved = await FilePicker.saveFile(
      fileName: name,
      bytes: Uint8List.fromList(bytes),
      mimeType: 'application/json',
    );
    return saved != null;
  }

  /// Opens the Android share menu with a file called [name].
  Future<void> share(String name, List<int> bytes) async {
    final folder = await (await _temporaryFolder()).createTemp('backup');
    try {
      final file = File('${folder.path}/$name');
      await file.writeAsBytes(bytes, flush: true);
      await SharePlus.instance.share(
        ShareParams(files: [XFile(file.path, mimeType: 'application/json')]),
      );
    } finally {
      // share_plus gives the other app its own copy.
      await folder.delete(recursive: true);
    }
  }

  /// null if the user chose nothing.
  ///
  /// Any type of file: some storage apps do not say that a file is JSON, and
  /// Android would then refuse to select it. The content is checked instead.
  Future<XFile?> choose() async => (await FilePicker.pickFile())?.xFile;
}
