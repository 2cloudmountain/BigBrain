import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../../../domain/models/browsing_memory.dart';

/// Keeps the [BrowsingMemory] in a small file of the private folder of the app.
///
/// It is only a comfort: nothing here ever throws. A missing or damaged file
/// means that nothing is remembered.
class BrowsingMemoryFile {
  const BrowsingMemoryFile(this._appFolder);

  /// getApplicationSupportDirectory in the app, a temporary folder in tests.
  final Future<Directory> Function() _appFolder;

  static const _name = 'browsing_memory.json';

  // The keys are in the files already on phones: do not rename them.
  static const _openFolders = 'openFolders';
  static const _folder = 'folder';
  static const _course = 'course';

  Future<BrowsingMemory> read() async {
    try {
      final file = File('${(await _appFolder()).path}/$_name');
      if (!await file.exists()) return const BrowsingMemory();
      final json = jsonDecode(await file.readAsString()) as Map;
      return BrowsingMemory(
        openFolders: (json[_openFolders] as List).cast<int>().toSet(),
        folderId: json[_folder] as int?,
        courseId: json[_course] as int?,
      );
    } catch (error) {
      // Also the TypeErrors of a file with another content.
      debugPrint('BrowsingMemoryFile.read: $error');
      return const BrowsingMemory();
    }
  }

  /// To call one at a time (see BrowsingMemoryRepository).
  Future<void> write(BrowsingMemory memory) async {
    try {
      final folder = await _appFolder();
      await folder.create(recursive: true);
      // Written beside, then renamed: if the app is closed in the middle, the
      // previous file stays whole.
      final draft = File('${folder.path}/$_name.tmp');
      await draft.writeAsString(
        jsonEncode({
          _openFolders: memory.openFolders.toList(),
          _folder: memory.folderId,
          _course: memory.courseId,
        }),
        flush: true,
      );
      await draft.rename('${folder.path}/$_name');
    } catch (error) {
      debugPrint('BrowsingMemoryFile.write: $error');
    }
  }
}
