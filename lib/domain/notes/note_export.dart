import '../models/course_summary.dart';
import '../models/subject.dart';
import '../models/subject_tree.dart';
import '../text/french_order.dart';
import 'safe_file_name.dart';

/// A folder to create. [parent]: null at the top of the export.
class ExportedFolder {
  const ExportedFolder({
    required this.id,
    required this.title,
    required this.name,
    required this.parent,
  });

  /// The one of the folder in the app.
  final int id;

  /// Its name in the app.
  final String title;

  /// The name of the real folder.
  final String name;

  final ExportedFolder? parent;

  /// "Semestre 1 / Analyse", with the names of the app.
  String get label => parent == null ? title : '${parent!.label} / $title';
}

/// A .md file to write. [courseKey]: null, unless another course of the folder
/// has the same title. Only then does the import need it to find the course.
typedef ExportedNote = ({
  int courseId,
  String? courseKey,
  String title,
  String fileName,
  ExportedFolder folder,
});

/// A name that a file cannot have, and the one it gets.
typedef AdaptedName = ({String title, String name});

/// Thrown when the folder or the course to export no longer exists.
class ExportSourceGoneException implements Exception {
  const ExportSourceGoneException();
}

/// The folders and the files of an export. Writes nothing.
class ExportPlan {
  const ExportPlan({required this.folders, required this.notes});

  /// Exports the folder [rootId] with all it contains, or every folder if it is
  /// null. Throws an [ExportSourceGoneException].
  ///
  /// The same folder always gives the same file names, whatever the order of
  /// [courses].
  factory ExportPlan.of({
    required SubjectTree tree,
    required Iterable<CourseSummary> courses,
    int? rootId,
  }) {
    if (rootId != null && tree.pathTo(rootId).isEmpty) {
      throw const ExportSourceGoneException();
    }
    final coursesByFolder = <int, List<CourseSummary>>{};
    // In the order of the app. The oldest first if they have the same title.
    final byAge = [...courses]..sort((a, b) => a.id - b.id);
    for (final course in sortedFrench(byAge, (course) => course.title)) {
      coursesByFolder.putIfAbsent(course.subjectId, () => []).add(course);
    }

    final folders = <ExportedFolder>[];
    final notes = <ExportedNote>[];
    // What is left to visit: some folders, and the one that contains them. The
    // list grows during the loop.
    final groups = <(ExportedFolder?, List<Subject>)>[
      (
        null,
        rootId == null ? tree.childrenOf(null) : [tree.pathTo(rootId).last],
      ),
    ];
    for (var i = 0; i < groups.length; i++) {
      final (parent, subjects) = groups[i];
      // The folders and the notes of one folder share their names.
      final taken = <String>{};
      final names = _differentNames([
        for (final subject in subjects)
          (title: subject.name, name: safeFolderName(subject.name)),
      ], taken);
      for (final (index, subject) in subjects.indexed) {
        final folder = ExportedFolder(
          id: subject.id,
          title: subject.name,
          name: names[index],
          parent: parent,
        );
        folders.add(folder);
        groups.add((folder, tree.childrenOf(subject.id)));
      }
      if (parent == null) continue;

      final inside = coursesByFolder[parent.id] ?? const [];
      final fileNames = _differentNames(
        [
          for (final course in inside)
            (title: course.title, name: safeNoteName(course.title)),
        ],
        taken,
        extension: '.md',
      );
      final titles = <String, int>{};
      for (final course in inside) {
        titles.update(
          course.title.toLowerCase(),
          (count) => count + 1,
          ifAbsent: () => 1,
        );
      }
      for (final (index, course) in inside.indexed) {
        notes.add((
          courseId: course.id,
          courseKey: titles[course.title.toLowerCase()]! > 1
              ? course.exportKey
              : null,
          title: course.title,
          fileName: fileNames[index],
          folder: parent,
        ));
      }
    }
    return ExportPlan(folders: folders, notes: notes);
  }

  /// Each one after its parent.
  final List<ExportedFolder> folders;

  final List<ExportedNote> notes;

  /// The folders whose name had to change. The title of a course is not lost:
  /// it is also in the note.
  Iterable<AdaptedName> get adaptedFolders => [
    for (final folder in folders)
      if (folder.name != folder.title) (title: folder.title, name: folder.name),
  ];

  Iterable<AdaptedName> get adaptedNotes => [
    for (final note in notes)
      if (note.fileName != '${note.title}.md')
        (title: note.title, name: note.fileName),
  ];

  /// A name for each of [wanted], followed by [extension]: the second "Name"
  /// becomes "Name (2)". Those that did not have to change are served first.
  /// Adds them to [taken], where all is in small letters: for a phone, "A" and
  /// "a" are the same file.
  static List<String> _differentNames(
    List<AdaptedName> wanted,
    Set<String> taken, {
    String extension = '',
  }) {
    final names = List<String?>.filled(wanted.length, null);
    void takeFreeNames({required bool onlyUnchanged}) {
      for (final (index, (:title, :name)) in wanted.indexed) {
        if (names[index] != null || (onlyUnchanged && title != name)) continue;
        final full = '$name$extension';
        if (taken.add(full.toLowerCase())) names[index] = full;
      }
    }

    takeFreeNames(onlyUnchanged: true);
    takeFreeNames(onlyUnchanged: false);
    for (final (index, (title: _, :name)) in wanted.indexed) {
      for (var number = 2; names[index] == null; number++) {
        final full = '$name ($number)$extension';
        if (taken.add(full.toLowerCase())) names[index] = full;
      }
    }
    return names.cast<String>();
  }
}
