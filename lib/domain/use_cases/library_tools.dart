import 'dart:isolate';

import '../../data/repositories/course_repository.dart';
import '../../data/repositories/subject_repository.dart';
import '../library/document_reading.dart';
import '../library/library_search.dart';
import '../models/chat_exchange.dart';
import '../models/chat_message.dart';
import '../models/course.dart';
import '../models/document_kind.dart';
import '../models/subject_tree.dart';

/// What a tool is doing, for the screen.
sealed class LibraryAction {
  const LibraryAction();
}

class SearchingLibrary extends LibraryAction {
  const SearchingLibrary(this.words);

  final String words;
}

class ReadingDocument extends LibraryAction {
  const ReadingDocument(this.title);

  final String title;
}

/// The result of a tool. [document] was really given to the AI: not null only
/// after a successful reading.
typedef LibraryToolResult = ({ChatToolResult result, UsedDocument? document});

/// The two tools that let the AI search and read the documents of the app. They
/// change nothing.
class LibraryTools {
  const LibraryTools({
    required this._courses,
    required this._subjects,
    this._search = _searchInBackground,
  });

  final CourseRepository _courses;
  final SubjectRepository _subjects;

  /// Replaced in the widget tests, where another isolate would never answer.
  final Future<LibraryResults> Function(
    List<LibraryDocument> documents,
    LibraryQuery query,
  )
  _search;

  static const searchName = 'search_library';
  static const readName = 'read_document';

  /// Part of the start of each conversation: changing them makes the
  /// conversations in progress start a new history.
  static const definitions = [
    ChatTool(
      name: searchName,
      description:
          'Cherche des mots dans la bibliothèque de l’étudiant (cours, annales '
          'corrigées et TD corrigés) : titres, dossiers, titres de sections et '
          'texte, sans tenir compte des majuscules ni des accents. À appeler '
          'avant de répondre dès que le sujet peut s’y trouver. Rend au plus '
          '$maxMatches documents, du plus au moins pertinent, avec leur '
          'identifiant et de courts extraits qui servent à choisir quoi lire '
          'avec $readName. Donne 1 à 4 mots-clés, pas une phrase. Si rien ne '
          'convient, recommence avec un synonyme ou un terme plus général.',
      inputSchema: {
        'type': 'object',
        'properties': {
          'query': {
            'type': 'string',
            'description':
                'Les mots-clés, par exemple « noyau morphisme ». Une notion '
                'plutôt qu’une formule.',
          },
          'kind': {
            'type': 'string',
            'enum': ['course', 'exam', 'exercises'],
            'description':
                'Pour ne chercher que dans les cours (course), les annales '
                '(exam) ou les TD (exercises). Par défaut : partout.',
          },
          'folder': {
            'type': 'string',
            'description':
                'Pour ne chercher que dans un dossier et ce qu’il contient, '
                'par exemple « Analyse ». Par défaut : partout.',
          },
        },
        'required': ['query'],
        'additionalProperties': false,
      },
    ),
    ChatTool(
      name: readName,
      description:
          'Ouvre un document de la bibliothèque et rend son texte, en Markdown '
          'et LaTeX : en entier, ou une seule section avec tout ce qu’elle '
          'contient. À appeler avant de citer un document ou de s’appuyer sur '
          'lui : les extraits de $searchName ne suffisent pas. Préfère la '
          'section utile quand tu la connais. Un document trop long rend '
          'seulement son plan : redemande alors avec une section.',
      inputSchema: {
        'type': 'object',
        'properties': {
          'document_id': {
            'type': 'integer',
            'description': 'L’identifiant donné par $searchName.',
          },
          'section': {
            'type': 'string',
            'description':
                'Le titre de la section, tel que donné par $searchName ou par '
                'le plan. Par défaut : tout le document.',
          },
          'part': {
            'type': 'integer',
            'description':
                'Numéro de la partie à lire, à partir de 1, si le texte est '
                'long et n’a pas de sections.',
          },
        },
        'required': ['document_id'],
        'additionalProperties': false,
      },
    ),
  ];

  /// Runs the tool that the AI asked for. Never throws: an error is a result,
  /// that the AI can read to try something else.
  Future<LibraryToolResult> run(
    ChatToolCall call, {
    void Function(LibraryAction action)? onAction,
  }) async {
    LibraryToolResult failed(String message) => (
      result: ChatToolResult(callId: call.id, text: message, isError: true),
      document: null,
    );
    LibraryToolResult done(String text, [UsedDocument? document]) => (
      result: ChatToolResult(callId: call.id, text: text),
      document: document,
    );
    try {
      final input = call.input;
      if (input == null) {
        return failed('Paramètres illisibles (JSON invalide).');
      }
      switch (call.name) {
        case searchName:
          final query = _readQuery(input);
          onAction?.call(SearchingLibrary(query.words));
          return done(await _runSearch(query));
        case readName:
          final id = _integer(input, 'document_id');
          if (id == null) {
            throw const ReadingException('« document_id » est obligatoire.');
          }
          final section = _text(input, 'section');
          final part = _integer(input, 'part');
          final document = await _find(id);
          onAction?.call(ReadingDocument(document.title));
          final reading = readDocument(document, section: section, part: part);
          return done(
            reading.text,
            reading.hasContent
                ? UsedDocument(courseId: id, title: document.title)
                : null,
          );
        default:
          return failed(
            'Outil inconnu. Outils disponibles : $searchName, $readName.',
          );
      }
    } on ReadingException catch (error) {
      return failed(error.message);
    } catch (_) {
      return failed('La bibliothèque n’a pas pu être lue.');
    }
  }

  /// The document [courseId] as [readName] gives it, or its plan if it is
  /// long. null if it no longer exists.
  Future<String?> open(int courseId) async {
    try {
      return readDocument(await _find(courseId)).text;
    } on ReadingException {
      return null;
    }
  }

  Future<LibraryDocument> _find(int id) async {
    final course = await _courses.findCourse(id);
    if (course == null) {
      throw ReadingException(
        'Aucun document n’a l’identifiant $id : utilise un identifiant donné '
        'par $searchName.',
      );
    }
    return _toDocument(course, await _subjects.watchTree().first);
  }

  static LibraryDocument _toDocument(Course course, SubjectTree tree) =>
      LibraryDocument(
        id: course.id,
        title: course.title,
        kind: course.kind,
        folder: tree.pathLabel(course.subjectId),
        content: course.content,
      );

  Future<String> _runSearch(LibraryQuery query) async {
    final tree = await _subjects.watchTree().first;
    final documents = [
      for (final course in await _courses.getAllCourses())
        _toDocument(course, tree),
    ];
    if (documents.isEmpty) return 'La bibliothèque est vide.';
    final results = await _search(documents, query);
    if (results.searched == 0) {
      final folders = {
        for (final document in documents)
          if (query.kind == null || document.kind == query.kind)
            asData(document.folder),
      }.toList()..sort();
      return folders.isEmpty
          ? 'La bibliothèque n’a aucun document de ce type.'
          : 'Aucun document avec ces filtres. Dossiers qui en ont : '
                '${folders.take(_maxFolders).join(' ; ')}'
                '${folders.length > _maxFolders ? ' ; …' : ''}.';
    }
    if (results.matches.isEmpty) {
      return 'Rien trouvé dans ${results.searched} document(s). Essaie un '
          'synonyme, un terme plus général ou moins de mots.';
    }
    final text = StringBuffer('<resultats>\n');
    for (final LibraryMatch(:document, :passages) in results.matches) {
      text.writeln(
        '[id ${document.id}] ${asData(document.title)} '
        '(${kindLabel(document.kind)}, dossier ${asData(document.folder)})',
      );
      for (final (:section, :excerpt) in passages) {
        final name = section.isEmpty ? '' : '${asData(section)} : ';
        text.writeln('  - $name${asData(excerpt)}');
      }
    }
    text.write('</resultats>');
    final others = results.total - results.matches.length;
    if (others > 0) {
      text.write('\n$others autre(s) document(s), moins pertinents.');
    }
    return '$text';
  }

  static const _maxFolders = 40;

  static LibraryQuery _readQuery(Map<String, Object?> input) {
    final words = _text(input, 'query');
    if (words == null) {
      throw const ReadingException('« query » est obligatoire.');
    }
    if (words.length > _maxQueryLength) {
      throw const ReadingException(
        '« query » est trop long : donne 1 à 4 mots-clés.',
      );
    }
    final kindName = _text(input, 'kind');
    final kind = DocumentKind.values.asNameMap()[kindName];
    if (kindName != null && kind == null) {
      throw const ReadingException(
        '« kind » doit être course, exam ou exercises.',
      );
    }
    return LibraryQuery(words, kind: kind, folder: _text(input, 'folder'));
  }

  static const _maxQueryLength = 200;

  /// null if it is missing or empty.
  static String? _text(Map<String, Object?> input, String name) {
    final value = input[name];
    if (value == null) return null;
    if (value is! String) {
      throw ReadingException('« $name » doit être un texte.');
    }
    return value.trim().isEmpty ? null : value.trim();
  }

  static int? _integer(Map<String, Object?> input, String name) {
    final value = input[name];
    if (value == null) return null;
    // "12" and 12.0 can only mean 12.
    final number = switch (value) {
      final int number => number,
      final double number when number == number.roundToDouble() =>
        number.toInt(),
      final String text => int.tryParse(text.trim()),
      _ => null,
    };
    if (number == null) {
      throw ReadingException('« $name » doit être un nombre entier.');
    }
    return number;
  }
}

/// In another isolate (a separate thread): the screen stays fluid even with a
/// large library.
Future<LibraryResults> _searchInBackground(
  List<LibraryDocument> documents,
  LibraryQuery query,
) => Isolate.run(() => searchLibrary(documents, query));
