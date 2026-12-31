import 'dart:convert';

import 'package:big_brain/data/repositories/course_repository.dart';
import 'package:big_brain/data/repositories/subject_repository.dart';
import 'package:big_brain/data/services/database/app_database.dart';
import 'package:big_brain/domain/models/chat_exchange.dart';
import 'package:big_brain/domain/models/document_kind.dart';
import 'package:big_brain/domain/use_cases/library_tools.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;
  late CourseRepository courses;
  late LibraryTools tools;
  late int algebra;
  late int sheets;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    courses = CourseRepository(db);
    final subjects = SubjectRepository(db);
    tools = LibraryTools(courses: courses, subjects: subjects);
    algebra = await subjects.addSubject('Algèbre');
    sheets = await subjects.addSubject('TD', parentId: algebra);
  });
  tearDown(() => db.close());

  Future<LibraryToolResult> run(
    String name,
    Map<String, Object?>? input, {
    void Function(LibraryAction)? onAction,
  }) => tools.run(
    ChatToolCall(id: 'c', name: name, input: input),
    onAction: onAction,
  );
  Future<String> search(Map<String, Object?> input) async {
    final (:result, :document) = await run('search_library', input);
    expect(result.isError, isFalse, reason: result.text);
    expect(document, isNull);
    return result.text;
  }

  test('search: id, title, kind, folder, section and excerpt', () async {
    final id = await courses.addCourse(
      subjectId: sheets,
      title: 'Feuille 3',
      content: '# Feuille 3\n\n## Exercice 1\n\n> Calculer le **noyau**.',
      kind: DocumentKind.exercises,
    );
    final actions = <LibraryAction>[];
    final (:result, :document) = await run('search_library', {
      'query': ' Noyau ',
    }, onAction: actions.add);
    expect(result.callId, 'c');
    expect(document, isNull);
    expect(
      result.text,
      '<resultats>\n'
      '[id $id] Feuille 3 (TD, dossier Algèbre / TD)\n'
      '  - Exercice 1 : Calculer le noyau.\n'
      '</resultats>',
    );
    expect((actions.single as SearchingLibrary).words, 'Noyau');
  });

  test('search: what to do when nothing is found', () async {
    expect(await search({'query': 'noyau'}), 'La bibliothèque est vide.');
    await courses.addCourse(subjectId: algebra, title: 'A', content: 'Texte');
    expect(await search({'query': 'noyau'}), contains('synonyme'));
    expect(
      await search({'query': 'texte', 'kind': 'exam'}),
      'La bibliothèque n’a aucun document de ce type.',
    );
    expect(
      await search({'query': 'texte', 'folder': 'Analyse'}),
      contains('Dossiers qui en ont : Algèbre.'),
    );
    expect(
      await search({'query': 'texte', 'folder': 'algebre', 'kind': 'course'}),
      contains('[id '),
    );
  });

  test('search: a long library gives a short answer', () async {
    for (var i = 0; i < 60; i++) {
      await courses.addCourse(
        subjectId: algebra,
        title: 'Chapitre $i',
        content: [
          for (var j = 0; j < 20; j++)
            '## Partie $j\n\n${'le noyau de f ' * 80}',
        ].join('\n\n'),
      );
    }
    final text = await search({'query': 'noyau'});
    expect(text.length, lessThan(6000));
    expect(text, endsWith('52 autre(s) document(s), moins pertinents.'));
  });

  test('read: the document is the one really opened', () async {
    final id = await courses.addCourse(
      subjectId: algebra,
      title: 'Groupes',
      content: '# Groupes\n\n## Noyau\n\nTexte.',
    );
    final actions = <LibraryAction>[];
    for (final value in [id, '$id', id.toDouble()]) {
      final (:result, :document) = await run('read_document', {
        'document_id': value,
        'section': 'noyau',
      }, onAction: actions.add);
      expect(result.isError, isFalse);
      expect(result.text, contains('Texte.'));
      expect((document!.courseId, document.title), (id, 'Groupes'));
    }
    expect((actions.first as ReadingDocument).title, 'Groupes');
    expect(await tools.open(id), contains('Texte.'));
    expect(await tools.open(999), isNull);
  });

  test('read: a plan is not a reading', () async {
    final id = await courses.addCourse(
      subjectId: algebra,
      title: 'Long',
      content: '# Long\n\n## A\n\n${'a ' * 9000}\n\n## B\n\n${'b ' * 9000}',
    );
    final (:result, :document) = await run('read_document', {
      'document_id': id,
    });
    expect(result.isError, isFalse);
    expect(result.text, contains('<plan>'));
    expect(document, isNull);
  });

  test('wrong inputs: an error that says what to do', () async {
    for (final (name, input, message) in [
      ('search_library', null, 'illisibles'),
      ('search_library', <String, Object?>{}, '« query » est obligatoire'),
      ('search_library', {'query': '  '}, '« query » est obligatoire'),
      ('search_library', {'query': 3}, 'doit être un texte'),
      ('search_library', {'query': 'a' * 201}, 'trop long'),
      ('search_library', {'query': 'a', 'kind': 'td'}, '« kind »'),
      ('read_document', <String, Object?>{}, '« document_id » est'),
      ('read_document', {'document_id': 'x'}, 'nombre entier'),
      ('read_document', {'document_id': 1.5}, 'nombre entier'),
      ('read_document', {'document_id': 999}, 'Aucun document'),
      ('Read_Document', {'document_id': 1}, 'Outils disponibles'),
    ]) {
      final (:result, :document) = await run(name, input);
      expect(result.isError, isTrue, reason: '$name $input');
      expect(result.text, contains(message));
      expect(document, isNull);
    }
  });

  test('the database fails: an error for the AI, not an exception', () async {
    await db.customStatement('DROP TABLE courses');
    final (:result, document: _) = await run('search_library', {'query': 'a'});
    expect(result.isError, isTrue);
  });

  test('definitions: JSON, required inputs described', () {
    for (final tool in LibraryTools.definitions) {
      expect(jsonEncode(tool.inputSchema), isNotEmpty);
      final properties = tool.inputSchema['properties']! as Map;
      expect(
        properties.keys,
        containsAll(tool.inputSchema['required']! as List),
      );
      for (final property in properties.values) {
        expect((property as Map)['description'], isNotEmpty);
      }
    }
  });
}
