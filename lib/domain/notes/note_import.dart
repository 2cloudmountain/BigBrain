import '../models/course_summary.dart';
import '../models/subject_tree.dart';
import 'note_export.dart';
import 'obsidian_converter.dart';

/// A converted note, with the folders that contained it: ["Semestre 1",
/// "Analyse"]. The folder chosen by the user is not one of them.
class ImportedNote {
  const ImportedNote({
    required this.folders,
    required this.title,
    required this.content,
    this.missingImages = const [],
    this.fileName,
  });

  ImportedNote.fromConverted(
    ConvertedNote note, {
    required this.folders,
    this.fileName,
  }) : title = note.title,
       content = note.content,
       missingImages = note.missingImages;

  final List<String> folders;
  final String title;
  final String content;
  final List<String> missingImages;

  /// "Suites (2).md": tells apart the notes of the same title.
  final String? fileName;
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
  /// Folders of the same name are merged, capitals ignored. Throws an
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
    // By parent, then by name in small letters.
    final children = <PlannedFolder?, Map<String, PlannedFolder>>{};
    PlannedFolder folderIn(PlannedFolder? parent, String name) {
      final key = name.toLowerCase();
      return children.putIfAbsent(parent, () => {}).putIfAbsent(key, () {
        final canExist = parent == null || parent.id != null;
        final existing = canExist
            ? tree
                  .childrenOf(parent?.id)
                  .where((s) => s.name.toLowerCase() == key)
                  .firstOrNull
            : null;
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

    // By folder, then by title in small letters.
    final existing = <int, Map<String, List<CourseSummary>>>{};
    for (final course in courses) {
      existing
          .putIfAbsent(course.subjectId, () => {})
          .putIfAbsent(course.title.toLowerCase(), () => [])
          .add(course);
    }
    return ImportPlan(
      folders: folders,
      courses: [
        for (final MapEntry(key: folder, value: notes) in notesByFolder.entries)
          ..._plannedIn(folder, notes, existing[folder.id] ?? const {}, tree),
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
  static List<PlannedCourse> _plannedIn(
    PlannedFolder folder,
    List<ImportedNote> notes,
    Map<String, List<CourseSummary>> existing,
    SubjectTree tree,
  ) {
    final found = _coursesOf(notes, existing, folder, tree);
    final taken = {for (final note in notes) note.title.toLowerCase()};
    final seen = <String>{};
    final planned = <PlannedCourse>[];
    for (final (index, note) in notes.indexed) {
      final key = note.title.toLowerCase();
      final sameTitle = existing[key]?.length ?? 0;
      var title = note.title;
      var course = found[index];
      final isFirst = seen.add(key);
      if (course == null && sameTitle > 1) {
        // Which one is it? Replacing the text of a wrong course would be worse
        // than adding one.
        do {
          title = freeTitle(note.title, taken);
        } while (existing.containsKey(title.toLowerCase()));
      } else if (course == null && (!isFirst || sameTitle == 1)) {
        title = freeTitle(title, taken);
        course = existing[title.toLowerCase()]?.first;
      }
      planned.add((note: note, folder: folder, title: title, existing: course));
    }
    return planned;
  }

  /// The course of the same title for each of [notes], or null: there is none,
  /// or nothing says which one it is.
  static List<CourseSummary?> _coursesOf(
    List<ImportedNote> notes,
    Map<String, List<CourseSummary>> existing,
    PlannedFolder folder,
    SubjectTree tree,
  ) {
    final found = List<CourseSummary?>.filled(notes.length, null);
    final used = <int>{};
    void match(Iterable<CourseSummary> Function(ImportedNote note) find) {
      for (final (index, note) in notes.indexed) {
        if (found[index] != null) continue;
        final candidates = find(note).take(2).toList();
        if (candidates.length == 1 && used.add(candidates.single.id)) {
          found[index] = candidates.single;
        }
      }
    }

    List<CourseSummary> sameTitle(ImportedNote note) =>
        existing[note.title.toLowerCase()] ?? const [];

    // The name of each file, if this folder was exported now.
    late final fileNames = {
      for (final note in ExportPlan.of(
        tree: tree,
        courses: existing.values.expand((courses) => courses),
        rootId: folder.id,
      ).notes)
        note.courseId: note.fileName.toLowerCase(),
    };
    match((note) {
      final courses = sameTitle(note);
      final fileName = note.fileName?.toLowerCase();
      return courses.length < 2 || fileName == null
          ? const []
          : courses.where((course) => fileNames[course.id] == fileName);
    });
    match(
      (note) => sameTitle(note).where((course) => course.title == note.title),
    );
    match(sameTitle);
    return found;
  }
}

/// "Title (2)", or the first number that is not in [taken] (titles in small
/// letters). Adds it there.
String freeTitle(String title, Set<String> taken) {
  for (var number = 2; ; number++) {
    final candidate = '$title ($number)';
    if (taken.add(candidate.toLowerCase())) return candidate;
  }
}
