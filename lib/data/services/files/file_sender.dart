import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart' show XFile;
import 'package:share_plus/share_plus.dart' show ShareParams, SharePlus;

/// Thrown when the writing stopped at the very end: if the file replaced another
/// one, that one may be lost.
class InterruptedSaveException implements Exception {
  const InterruptedSaveException();
}

/// Puts one file outside the app.
class FileSender {
  const FileSender(this._temporaryFolder);

  /// getTemporaryDirectory in the app.
  final Future<Directory> Function() _temporaryFolder;

  /// Lets the user choose a folder, and writes a file called [name] there.
  /// Android never replaces a file without asking. Returns false if they gave
  /// up.
  ///
  /// A replaced file is only touched at the end: until then, file_picker writes
  /// in a temporary file. So any error leaves it intact, except an
  /// [InterruptedSaveException].
  Future<bool> save(
    String name,
    List<int> bytes, {
    required String mimeType,
  }) async {
    var hasAllData = false;
    Stream<Uint8List> data() async* {
      yield Uint8List.fromList(bytes);
      // Only reached once the piece above is written.
      hasAllData = true;
    }

    try {
      final saved = await FilePicker.saveFileFromStream(
        fileName: name,
        data: data(),
        mimeType: mimeType,
      );
      return saved != null;
    } catch (_) {
      if (hasAllData) throw const InterruptedSaveException();
      rethrow;
    }
  }

  /// Opens the Android share menu with a file called [name].
  Future<void> share(
    String name,
    List<int> bytes, {
    required String mimeType,
  }) async {
    final folder = await (await _temporaryFolder()).createTemp('share');
    try {
      final file = File('${folder.path}/$name');
      await file.writeAsBytes(bytes, flush: true);
      await SharePlus.instance.share(
        ShareParams(files: [XFile(file.path, mimeType: mimeType)]),
      );
    } finally {
      // share_plus gives the other app its own copy.
      await folder.delete(recursive: true);
    }
  }
}
