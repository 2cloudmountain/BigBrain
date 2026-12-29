import '../models/course_summary.dart';
import '../models/subject.dart';
import '../models/subject_tree.dart';
import '../text/name_key.dart';
import 'obsidian_converter.dart';

/// A converted note, with the folders that contained it: ["Semestre 1",
/// "Analyse"]. The folder chosen by the user is not one of them.
class ImportedNote {
  const ImportedNote({
    required this.folders,
    required this.title,
    required this.content,
    this.missingImages = const [],
  });

  /// The names of the [folders] are cleaned. trim also removes invisible
  /// characters that Android keeps, and the database does not.
  ImportedNote.fromConverted(
    ConvertedNote note, {
    required List<String> folders,
  }) : folders = [
         for (final name in folders)
           if (name.trim().isNotEmpty) name.trim(),
       ],
       title = note.title,
       content = note.content,
       missingImages = note.missingImages;

  final List<String> folders;
  final String title;
  final String content;
  final List<String> missingImages;
}

/// Why a file could not become a course.
enum NoteProblem { notMarkdown, unreadable, notUtf8, empty, tooLarge }

typedef SkippedFile = ({String path, NoteProblem problem});

/// What to do with the courses that already exist.
enum ConflictChoice { skip, replaceText, keepBoth }

/// A folder that receives notes. [id]: null if it must be created.
class PlannedFolder {
  PlannedFolder({required this.name, required this.id, required this.parent});

  final String name;
  final int? id;

  /// null at the root of the app.
  final PlannedFolder? parent;

  /// "Semestre 1 / Analyse", from the destination.
  String get label {
    final above = parent?.label ?? '';
    return above.isEmpty ? name : '$above / $name';
  }
}

/// A note, where it goes, and the course of the same title already there.
typedef PlannedCourse = ({
  ImportedNote note,
  PlannedFolder folder,
  String title,
  CourseSummary? existing,
});

/// Thrown when the chosen destination no longer exists.
class DestinationGoneException implements Exception {
  const DestinationGoneException();
}

/// What an import would do. Changes nothing.
class ImportPlan {
  const ImportPlan({required this.folders, required this.courses});

  /// Puts [notes] in the folder [destinationId] (null: the root).
  ///
  /// Folders of the same name are merged (see [nameKey]). Throws an
  /// ArgumentError if a note would be at the root: a course needs a folder.
  factory ImportPlan.of(
    List<ImportedNote> notes, {
    required int? destinationId,
    required SubjectTree tree,
    required Iterable<CourseSummary> courses,
  }) {
    PlannedFolder? destination;
    if (destinationId != null) {
      final path = tree.pathTo(destinationId);
      if (path.isEmpty) throw const DestinationGoneException();
      // An empty name: the labels start after it.
      destination = PlannedFolder(name: '', id: destinationId, parent: null);
    }

    final folders = <PlannedFolder>[];
    // By parent, then by the key of the name.
    final children = <PlannedFolder?, Map<String, PlannedFolder>>{};
    PlannedFolder folderIn(PlannedFolder? parent, String name) {
      final key = nameKey(name);
      return children.putIfAbsent(parent, () => {}).putIfAbsent(key, () {
        final canExist = parent == null || parent.id != null;
        final same = canExist
            ? tree.childrenOf(parent?.id).where((s) => nameKey(s.name) == key)
            : const <Subject>[];
        // Older versions of the app could create two of them.
        final existing =
            same.where((s) => s.name == name).firstOrNull ?? same.firstOrNull;
        final folder = PlannedFolder(
          name: existing?.name ?? name,
          id: existing?.id,
          parent: parent,
        );
        folders.add(folder);
        return folder;
      });
    }

    final notesByFolder = <PlannedFolder, List<ImportedNote>>{};
    for (final note in notes) {
      var folder = destination;
      for (final name in note.folders) {
        folder = folderIn(folder, name);
      }
      if (folder == null) throw ArgumentError('A course needs a folder.');
      notesByFolder.putIfAbsent(folder, () => []).add(note);
    }

    final existing = <int, Map<String, CourseSummary>>{};
    for (final course in courses.toList()..sort((a, b) => a.id - b.id)) {
      existing
          .putIfAbsent(course.subjectId, () => {})
          // The oldest one, if several have this title.
          .putIfAbsent(nameKey(course.title), () => course);
    }
    return ImportPlan(
      folders: folders,
      courses: [
        for (final MapEntry(key: folder, value: notes) in notesByFolder.entries)
          for (final (:note, :title) in _withDifferentTitles(notes))
            (
              note: note,
              folder: folder,
              title: title,
              existing: existing[folder.id]?[nameKey(title)],
            ),
      ],
    );
  }

  /// The folders of the notes, each one after its parent. The destination is
  /// not one of them.
  final List<PlannedFolder> folders;

  final List<PlannedCourse> courses;

  Iterable<PlannedFolder> get newFolders => folders.where((f) => f.id == null);

  /// Those that already exist, and receive something.
  Iterable<PlannedFolder> get mergedFolders =>
      folders.where((f) => f.id != null);

  Iterable<PlannedCourse> get conflicts =>
      courses.where((course) => course.existing != null);

  /// Two notes of one folder can have the same title: the second one becomes
  /// "Title (2)". Always the same way, so that importing the same notes again
  /// finds the same courses.
  static List<({ImportedNote note, String title})> _withDifferentTitles(
    List<ImportedNote> notes,
  ) {
    final taken = {for (final note in notes) nameKey(note.title)};
    final seen = <String>{};
    return [
      for (final note in notes)
        (
          note: note,
          title: seen.add(nameKey(note.title))
              ? note.title
              : freeTitle(note.title, taken),
        ),
    ];
  }
}

/// "Title (2)", or the first number that is not in [taken] (the [nameKey] of
/// the titles). Adds it there.
String freeTitle(String title, Set<String> taken) {
  for (var number = 2; ; number++) {
    final candidate = '$title ($number)';
    if (taken.add(nameKey(candidate))) return candidate;
  }
}
