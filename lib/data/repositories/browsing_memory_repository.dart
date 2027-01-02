import 'package:flutter/foundation.dart';

import '../../domain/models/browsing_memory.dart';
import '../services/memory/browsing_memory_file.dart';

/// Where the user was in the Courses tab: the unfolded folders, the last folder
/// screen and the last course.
///
/// The changes are immediate. The file follows behind, one write after the
/// other, so that the last change is always the one that stays.
class BrowsingMemoryRepository {
  BrowsingMemoryRepository(this._file);

  final BrowsingMemoryFile _file;
  final _current = ValueNotifier(const BrowsingMemory());
  Future<void> _writes = Future.value();

  ValueListenable<BrowsingMemory> get current => _current;

  /// Ends once every change so far is in the file.
  Future<void> get saved => _writes;

  /// Reads the file. To call once, before showing the app.
  Future<void> load() async => _current.value = await _file.read();

  void setFolderOpen(int id, {required bool isOpen}) {
    final now = _current.value;
    if (now.openFolders.contains(id) == isOpen) return;
    _change(
      openFolders: isOpen
          ? {...now.openFolders, id}
          : ({...now.openFolders}..remove(id)),
      folderId: now.folderId,
      courseId: now.courseId,
    );
  }

  /// [id] is null when the root is shown.
  void setLastFolder(int? id) {
    final now = _current.value;
    if (now.folderId == id) return;
    _change(openFolders: now.openFolders, folderId: id, courseId: now.courseId);
  }

  void setLastCourse(int id) {
    final now = _current.value;
    if (now.courseId == id) return;
    _change(openFolders: now.openFolders, folderId: now.folderId, courseId: id);
  }

  /// Forgets everything: the ids now belong to other folders and courses.
  void clear() =>
      _change(openFolders: const {}, folderId: null, courseId: null);

  void _change({
    required Set<int> openFolders,
    required int? folderId,
    required int? courseId,
  }) {
    final memory = BrowsingMemory(
      openFolders: openFolders,
      folderId: folderId,
      courseId: courseId,
    );
    _current.value = memory;
    _writes = _writes.then((_) => _file.write(memory));
  }
}
