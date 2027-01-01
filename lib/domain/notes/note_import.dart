import '../models/course_summary.dart';
import '../models/document_kind.dart';
import '../models/subject.dart';
import '../models/subject_tree.dart';
import '../text/name_key.dart';
import 'obsidian_converter.dart';
import 'safe_file_name.dart';

/// A converted note, with the folders that contained it: ["Semestre 1",
/// "Analyse"]. The folder chosen by the user is not one of them.
class ImportedNote {
  const ImportedNote({
    required this.folders,
    required this.title,
    required this.content,
    this.missingImages = const [],
    this.courseKey,
    this.kind = DocumentKind.course,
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
       missingImages = note.missingImages,
       courseKey = note.courseKey,
       kind = note.kind;

  final List<String> folders;
  final String title;
  final String content;
  final List<String> missingImages;

  /// The course that this note was exported from: see CourseSummary.exportKey.
  /// null for most notes, whose title is enough.
  final String? courseKey;

  /// Of the course to create. An existing one keeps its own.
  final DocumentKind kind;

  /// The same note in other [folders]. Every field must be copied here: a
  /// forgotten one would be lost without any error.
  ImportedNote copyWith({List<String>? folders}) => ImportedNote(
    folders: folders ?? this.folders,
    title: title,
    content: content,
    missingImages: missingImages,
    courseKey: courseKey,
    kind: kind,
  );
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
  /// Folders of the same name are merged (see [nameKey]). So is a folder with
  /// the name that an export gave it: "Maths - Info" for "Maths / Info". Throws an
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
        final siblings = canExist
            ? tree.childrenOf(parent?.id)
            : const <Subject>[];
        final same = siblings.where((s) => nameKey(s.name) == key);
        final adapted = siblings
            .where((s) => nameKey(safeFolderName(s.name)) == key)
            .take(2)
            .toList();
        // Older versions of the app could create two of them.
        final existing =
            same.where((s) => s.name == name).firstOrNull ??
            same.firstOrNull ??
            // With two of them, nothing says which one it is.
            (adapted.length == 1 ? adapted.single : null);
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
          .putIfAbsent(nameKey(course.title), () => [])
          .add(course);
    }
    return ImportPlan(
      folders: folders,
      courses: [
        for (final MapEntry(key: folder, value: notes) in notesByFolder.entries)
          ..._plannedIn(folder, notes, existing[folder.id] ?? const {}),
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
  ) {
    final found = _coursesOf(notes, existing);
    final taken = {for (final note in notes) nameKey(note.title)};
    final seen = <String>{};
    final planned = <PlannedCourse>[];
    for (final (index, note) in notes.indexed) {
      final key = nameKey(note.title);
      final sameTitle = existing[key]?.length ?? 0;
      var title = note.title;
      var course = found[index];
      final isFirst = seen.add(key);
      if (course == null && (!isFirst || sameTitle > 0)) {
        // Which course is it? Replacing the text of a wrong one would be worse
        // than adding one: the title must then be a new one.
        final isInDoubt = note.courseKey != null || sameTitle > 1;
        do {
          title = freeTitle(note.title, taken);
        } while ((existing[nameKey(title)]?.length ?? 0) > (isInDoubt ? 0 : 1));
        course = existing[nameKey(title)]?.single;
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
        existing[nameKey(note.title)] ?? const [];

    // A note copied in Obsidian has the key of the first one: neither is sure.
    final keys = <String, int>{};
    for (final key in notes.map((note) => note.courseKey).nonNulls) {
      keys.update(key, (count) => count + 1, ifAbsent: () => 1);
    }
    // A note with a key is only for its course. If this one was deleted, those
    // of the same title are other courses.
    match(
      (note) => keys[note.courseKey] == 1
          ? sameTitle(note).where((c) => c.exportKey == note.courseKey)
          : const [],
    );
    match(
      (note) => note.courseKey == null
          ? sameTitle(note).where((course) => course.title == note.title)
          : const [],
    );
    match((note) => note.courseKey == null ? sameTitle(note) : const []);
    return found;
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
