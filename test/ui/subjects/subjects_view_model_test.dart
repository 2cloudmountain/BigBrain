import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:big_brain/data/repositories/browsing_memory_repository.dart';
import 'package:big_brain/data/repositories/course_repository.dart';
import 'package:big_brain/data/repositories/subject_repository.dart';
import 'package:big_brain/data/services/database/app_database.dart';
import 'package:big_brain/ui/subjects/subjects_view_model.dart';

import '../../helpers/test_files.dart';

/// Completes the next time the folders shown change, or at the end of the
/// loading. Must be called BEFORE the action that causes the change.
Future<void> nextChange(SubjectsViewModel notifier) {
  String shown() =>
      notifier.isLoading ? '' : '${notifier.subjects.map((s) => s.name)}';
  final before = shown();
  final completer = Completer<void>();
  void listener() {
    // The courses and the cards arrive separately.
    if (shown() == before) return;
    notifier.removeListener(listener);
    completer.complete();
  }

  notifier.addListener(listener);
  return completer.future;
}

void main() {
  late AppDatabase db;
  late SubjectRepository repository;
  late SubjectsViewModel viewModel;

  SubjectsViewModel openRoot() => SubjectsViewModel(
    repository,
    CourseRepository(db),
    BrowsingMemoryRepository(FakeMemoryFile()),
  );

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repository = SubjectRepository(db);
  });

  tearDown(() async {
    await db.close();
  });

  test('is loading at first, then shows the subjects', () async {
    await repository.addSubject('Analyse');
    viewModel = openRoot();
    expect(viewModel.isLoading, isTrue);

    await nextChange(viewModel);

    expect(viewModel.isLoading, isFalse);
    expect(viewModel.hasError, isFalse);
    expect(viewModel.subjects.map((s) => s.name), ['Analyse']);
    viewModel.dispose();
  });

  test('addSubject: the new subject arrives through the Stream', () async {
    viewModel = openRoot();
    await nextChange(viewModel); // first (empty) list

    final change = nextChange(viewModel);
    final error = await viewModel.addSubject('  Analyse  ');
    await change;

    expect(error, isNull);
    // The spaces around the name were removed.
    expect(viewModel.subjects.map((s) => s.name), ['Analyse']);
    viewModel.dispose();
  });

  test('addSubject refuses an empty name and a name taken', () async {
    await repository.addSubject('Analyse');
    viewModel = openRoot();
    await nextChange(viewModel);

    expect(await viewModel.addSubject('   '), 'Le nom ne peut pas être vide.');
    expect(
      await viewModel.addSubject('Analyse'),
      'Un dossier s’appelle déjà « Analyse » ici.',
    );
    expect(viewModel.subjects, hasLength(1));
    viewModel.dispose();
  });

  test('a database problem gives a message, not a crash', () async {
    final id = await repository.addSubject('Analyse');
    final subject = await repository.getSubject(id);
    viewModel = openRoot();
    await nextChange(viewModel);
    // Closed on purpose: every write then fails.
    await db.close();

    expect(
      await viewModel.addSubject('Algèbre'),
      'Impossible d’enregistrer le dossier.',
    );
    expect(
      await viewModel.renameSubject(subject, 'Algèbre'),
      'Impossible d’enregistrer le dossier.',
    );
    expect(
      await viewModel.deleteSubject(subject),
      'Impossible de supprimer le dossier.',
    );
    viewModel.dispose();
  });

  test('renameSubject changes the name in the list', () async {
    await repository.addSubject('Analyse');
    viewModel = openRoot();
    await nextChange(viewModel);

    final change = nextChange(viewModel);
    final error = await viewModel.renameSubject(
      viewModel.subjects.single,
      'Analyse 1',
    );
    await change;

    expect(error, isNull);
    expect(viewModel.subjects.single.name, 'Analyse 1');
    viewModel.dispose();
  });

  // The "done when" of step 1.3, without the screen.
  test('deleteSubject removes it from the list without reloading', () async {
    await repository.addSubject('Algèbre');
    await repository.addSubject('Analyse');
    viewModel = openRoot();
    await nextChange(viewModel);

    final change = nextChange(viewModel);
    final error = await viewModel.deleteSubject(viewModel.subjects.first);
    await change;

    expect(error, isNull);
    expect(viewModel.subjects.map((s) => s.name), ['Analyse']);
    viewModel.dispose();
  });

  test('after dispose, a change in the database is ignored', () async {
    viewModel = openRoot();
    await nextChange(viewModel);
    viewModel.dispose();

    // Without the cancel in dispose, the Stream would call notifyListeners
    // on a disposed ViewModel, and this test would fail.
    await repository.addSubject('Analyse');
    await pumpEventQueue();
  });
}
