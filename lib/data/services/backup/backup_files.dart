import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart' show XFile;

import '../files/file_sender.dart';

/// Puts a backup outside the app, and gets one back.
class BackupFiles {
  const BackupFiles(this._temporaryFolder);

  static const _mimeType = 'application/json';

  /// getTemporaryDirectory in the app.
  final Future<Directory> Function() _temporaryFolder;

  /// Lets the user choose a folder, and writes a file called [name] there.
  /// Returns false if they gave up.
  Future<bool> save(String name, List<int> bytes) =>
      FileSender(_temporaryFolder).save(name, bytes, mimeType: _mimeType);

  /// Opens the Android share menu with a file called [name].
  Future<void> share(String name, List<int> bytes) =>
      FileSender(_temporaryFolder).share(name, bytes, mimeType: _mimeType);

  /// null if the user chose nothing.
  ///
  /// Any type of file: some storage apps do not say that a file is JSON, and
  /// Android would then refuse to select it. The content is checked instead.
  Future<XFile?> choose() async => (await FilePicker.pickFile())?.xFile;
}
