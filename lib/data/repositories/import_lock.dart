/// Thrown when a backup or notes are already being imported.
class ImportInProgressException implements Exception {
  const ImportInProgressException();
}

/// Makes sure that a backup and notes are never imported at the same time: the
/// backup replaces all the folders, so the notes could land in a wrong one.
///
/// Shared by BackupRepository and NoteImportRepository.
class ImportLock {
  Object? _owner;

  /// Reserves the import for [owner], until [release]. Does nothing if it
  /// already has it. Throws an [ImportInProgressException].
  void take(Object owner) {
    if (_owner != null && !identical(_owner, owner)) {
      throw const ImportInProgressException();
    }
    _owner = owner;
  }

  /// Does nothing if [owner] does not have it.
  void release(Object owner) {
    if (identical(_owner, owner)) _owner = null;
  }
}
