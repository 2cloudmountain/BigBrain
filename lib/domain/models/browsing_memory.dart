/// Where the user was in the Courses tab, kept after the app is closed.
/// Immutable.
class BrowsingMemory {
  const BrowsingMemory({
    this.openFolders = const {},
    this.folderId,
    this.courseId,
  });

  /// Ids of the unfolded folders. Some may not exist any more.
  final Set<int> openFolders;

  /// Folder whose screen was shown last; null if it was the root.
  final int? folderId;

  /// Last course opened in the reader.
  final int? courseId;
}
