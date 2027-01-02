import 'package:flutter/widgets.dart';

/// Where the list of each folder is scrolled, to find the same place again when
/// the user comes back from a folder inside it.
///
/// Each folder replaces the screen of the previous one, and the storage that
/// Flutter gives to a screen is lost with it. These are kept in the storage of
/// the tabs, which outlives the screens inside them.
abstract final class FolderPositions {
  /// The storage to put above the list of the folder [folderId].
  static PageStorageBucket of(BuildContext context, int folderId) =>
      _all(context).putIfAbsent(folderId, PageStorageBucket.new);

  /// To call before opening a folder from the one that contains it: it then
  /// starts at its top, with its name.
  static void forget(BuildContext context, int folderId) =>
      _all(context).remove(folderId);

  static Map<int, PageStorageBucket> _all(BuildContext context) {
    // The context of the Navigator of the tab is above all its screens. Without
    // the tabs (a screen shown alone), nothing is kept.
    final tabs = Navigator.of(context).context;
    final storage = PageStorage.maybeOf(tabs);
    final stored = storage?.readState(tabs, identifier: FolderPositions);
    if (stored is Map<int, PageStorageBucket>) return stored;
    final positions = <int, PageStorageBucket>{};
    storage?.writeState(tabs, positions, identifier: FolderPositions);
    return positions;
  }
}
