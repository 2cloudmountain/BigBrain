import '../../data/repositories/note_export_repository.dart';
import '../../domain/notes/note_export.dart';

/// The message for an [error] of the export of folders. It says what happened,
/// then what to do.
String exportErrorMessage(Object error) => switch (error) {
  IncompleteExportException(:final folderName) =>
    'L’export s’est arrêté et n’a pas pu être effacé. Supprimez le dossier '
        '«\u00A0$folderName\u00A0», il est incomplet.',
  ExportSourceGoneException() =>
    'Ce contenu n’existe plus dans l’app. Rien n’a été exporté.',
  NoteWriteException(problem: NoteWriteProblem.noSpace) =>
    'Il n’y a plus assez de place. Rien n’a été exporté\u00A0: libérez de '
        'l’espace, puis recommencez.',
  NoteWriteException(problem: NoteWriteProblem.refused) =>
    'Android refuse d’écrire dans ce dossier. Rien n’a été exporté\u00A0: '
        'choisissez-en un autre.',
  // Android does not always say that the storage is full.
  _ =>
    'L’export a échoué. Vérifiez qu’il reste de la place, puis réessayez ou '
        'choisissez un autre dossier.',
};

/// Same as [exportErrorMessage], for the file of one course.
String courseExportErrorMessage(Object error, {required bool isShared}) =>
    switch (error) {
      ExportSourceGoneException() => exportErrorMessage(error),
      _ when isShared => 'Le partage a échoué. Réessayez.',
      // Android creates the file before the app writes in it.
      _ =>
        'L’enregistrement a échoué. Si le fichier existe, il est peut-être '
            'incomplet\u00A0: supprimez-le, puis recommencez.',
    };
