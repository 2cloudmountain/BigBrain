import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:big_brain/data/repositories/subject_repository.dart';
import 'package:big_brain/data/services/database/app_database.dart';

void main() {
  late AppDatabase db;
  late SubjectRepository repository;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repository = SubjectRepository(db);
  });

  tearDown(() async {
    await db.close();
  });

  test('watchSubjects returns Subject models sorted by name', () async {
    await repository.addSubject('Analyse');
    await repository.addSubject('Algèbre');

    final subjects = await repository.watchSubjects().first;

    expect(subjects.map((s) => s.name), ['Algèbre', 'Analyse']);
  });

  test('watchSubjects emits a new list when a subject is added', () async {
    final check = expectLater(
      repository.watchSubjects().map((list) => list.map((s) => s.name)),
      emitsInOrder([
        isEmpty,
        ['Analyse'],
      ]),
    );
    await repository.addSubject('Analyse');
    await check;
  });

  // Not checked with emitsInOrder: when two changes follow each other very
  // quickly, Drift may read the table only once, after both, and skip the
  // list in between. So we read the current list after each change.
  test('renameSubject then deleteSubject', () async {
    final id = await repository.addSubject('Analyse');

    await repository.renameSubject(id, 'Analyse 1');
    final renamed = await repository.watchSubjects().first;
    expect(renamed.map((s) => s.name), ['Analyse 1']);

    await repository.deleteSubject(id);
    expect(await repository.watchSubjects().first, isEmpty);
  });

  test('getSubject returns the subject with this id', () async {
    await repository.addSubject('Analyse');
    final id = await repository.addSubject('Algèbre');

    final subject = await repository.getSubject(id);

    expect(subject.id, id);
    expect(subject.name, 'Algèbre');
  });

  test('hasSubjects is false then true', () async {
    expect(await repository.hasSubjects(), isFalse);
    await repository.addSubject('Analyse');
    expect(await repository.hasSubjects(), isTrue);
  });

  test('adding a name that exists throws SubjectNameTakenException', () async {
    await repository.addSubject('Analyse');
    expect(
      repository.addSubject('Analyse'),
      throwsA(isA<SubjectNameTakenException>()),
    );
  });

  test('renaming to the name of another subject throws', () async {
    await repository.addSubject('Analyse');
    final id = await repository.addSubject('Algèbre');
    expect(
      repository.renameSubject(id, 'Analyse'),
      throwsA(isA<SubjectNameTakenException>()),
    );
  });

  test('renaming a subject to its own name is allowed', () async {
    final id = await repository.addSubject('Analyse');
    await repository.renameSubject(id, 'Analyse');
    final subjects = await repository.watchSubjects().first;
    expect(subjects.single.name, 'Analyse');
  });

  test('capitals are ignored when checking a name', () async {
    await repository.addSubject('Algèbre');
    await expectLater(
      repository.addSubject('ALGÈBRE'),
      throwsA(isA<SubjectNameTakenException>()),
    );
  });

  test('a subject can change only the capitals of its own name', () async {
    final id = await repository.addSubject('analyse');
    await repository.renameSubject(id, 'Analyse');
    final subjects = await repository.watchSubjects().first;
    expect(subjects.single.name, 'Analyse');
  });

  test('renaming changes only this subject', () async {
    final id = await repository.addSubject('Analyse');
    await repository.addSubject('Topologie');

    await repository.renameSubject(id, 'Algèbre');

    final subjects = await repository.watchSubjects().first;
    expect(subjects.map((s) => s.name), ['Algèbre', 'Topologie']);
  });
}
