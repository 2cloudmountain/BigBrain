import 'dart:async';

import 'package:big_brain/data/repositories/course_repository.dart';
import 'package:big_brain/data/repositories/note_export_repository.dart';
import 'package:big_brain/data/repositories/subject_repository.dart';
import 'package:big_brain/data/services/database/app_database.dart';
import 'package:big_brain/ui/note_export/note_export_view_model.dart';
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/test_files.dart';

void main() {
  late AppDatabase db;
  late SubjectRepository subjects;
  late CourseRepository courses;
  late MemoryFolder phone;
  late _SlowNoteWriter writer;
  late int subject;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    subjects = SubjectRepository(db);
    courses = CourseRepository(db);
    phone = MemoryFolder('Documents');
    writer = _SlowNoteWriter()..folder = phone;
    subject = await subjects.addSubject('Analyse');
    for (final title in ['Intégrales', 'Suites']) {
      await courses.addCourse(
        subjectId: subject,
        title: title,
        content: 'Texte',
      );
    }
  });

  /// [states]: each stage and number of notes given to the screen, without the
  /// repetitions.
  (NoteExportViewModel, List<(NoteExportStage, int)> states) create({
    int? subjectId,
  }) {
    final viewModel = NoteExportViewModel(
      NoteExportRepository(
        db,
        writer,
        now: () => DateTime(2026, 12, 28),
        convertAll: (courses) async => convertCourses(courses),
      ),
      subjectId: subjectId,
    );
    final states = [(viewModel.stage, viewModel.doneCount)];
    viewModel.addListener(() {
      final state = (viewModel.stage, viewModel.doneCount);
      if (state != states.last) states.add(state);
    });
    return (viewModel, states);
  }

  test('loading, summary, writing, done', () async {
    final (viewModel, states) = create();
    addTearDown(viewModel.dispose);
    expect(viewModel.stage, NoteExportStage.loading);
    expect(viewModel.plan, isNull);
    expect(viewModel.canExport, isFalse);
    expect(await viewModel.export(), isNull);
    expect(writer.asked, 0);

    await pumpEventQueue();
    expect(viewModel.canExport, isTrue);
    expect(viewModel.plan!.notes, hasLength(2));
    expect(viewModel.folderTitle, isNull);
    expect(viewModel.newFolderName, 'BigBrain-export-2026-12-28');

    expect(await viewModel.export(), isNull);
    expect(states, [
      (NoteExportStage.loading, 0),
      (NoteExportStage.summary, 0),
      (NoteExportStage.writing, 0),
      (NoteExportStage.writing, 1),
      (NoteExportStage.writing, 2),
      (NoteExportStage.done, 2),
    ]);
    expect(viewModel.result, (
      destination: 'Documents',
      folderName: 'BigBrain-export-2026-12-28',
      notes: 2,
      folders: 1,
    ));
    // Finished: a new call changes nothing.
    expect(viewModel.canExport, isFalse);
    await viewModel.export();
    viewModel.cancel();
    expect(viewModel.stage, NoteExportStage.done);
    expect(phone.folders, hasLength(1));
  });

  test('only one folder; one that does not exist', () async {
    final empty = await subjects.addSubject('Algèbre');
    final (viewModel, _) = create(subjectId: empty);
    addTearDown(viewModel.dispose);
    await pumpEventQueue();
    expect(viewModel.folderTitle, 'Algèbre');
    expect(viewModel.stage, NoteExportStage.summary);
    expect(viewModel.canExport, isFalse);
    await viewModel.export();
    expect(writer.asked, 0);

    final (wrong, _) = create(subjectId: 999);
    addTearDown(wrong.dispose);
    await pumpEventQueue();
    expect(wrong.stage, NoteExportStage.failed);
    expect(wrong.error, 'Ce dossier n’existe pas.');
    expect(wrong.folderTitle, isNull);
    expect(wrong.canExport, isFalse);
  });

  test('the courses cannot be read', () async {
    await db.customStatement('ALTER TABLE courses RENAME TO hidden');
    final (viewModel, _) = create();
    addTearDown(viewModel.dispose);
    await pumpEventQueue();
    expect(viewModel.stage, NoteExportStage.failed);
    expect(viewModel.error, 'Impossible de lire les cours.');

    expect(viewModel.canRetry, isTrue);
    await db.customStatement('ALTER TABLE hidden RENAME TO courses');
    await viewModel.load();
    expect(viewModel.stage, NoteExportStage.summary);
  });

  test('a second call while the user chooses is ignored', () async {
    final (viewModel, _) = create();
    addTearDown(viewModel.dispose);
    await pumpEventQueue();
    writer.choice = Completer();
    final first = viewModel.export();
    expect(await viewModel.export(), isNull);
    // Nothing is written yet: nothing to cancel.
    viewModel.cancel();
    expect(viewModel.stage, NoteExportStage.summary);
    writer.choice!.complete();
    await first;
    expect(writer.asked, 1);
    expect(phone.folders, hasLength(1));
  });

  test('the user gives up: nothing changes', () async {
    final (viewModel, states) = create();
    addTearDown(viewModel.dispose);
    await pumpEventQueue();
    writer.folder = null;
    expect(await viewModel.export(), isNull);
    expect(states.last, (NoteExportStage.summary, 0));
    expect(states, hasLength(2));
    expect(viewModel.canExport, isTrue);
  });

  test('a course added since the summary is exported', () async {
    final (viewModel, _) = create();
    addTearDown(viewModel.dispose);
    await pumpEventQueue();
    await courses.addCourse(subjectId: subject, title: 'Séries', content: 'S');
    await viewModel.export();
    expect(viewModel.plan!.notes, hasLength(3));
    expect(viewModel.result!.notes, 3);
  });

  test('cancel, then start again', () async {
    final (viewModel, states) = create();
    addTearDown(viewModel.dispose);
    await pumpEventQueue();
    final gate = Completer<void>();
    phone.beforeWriting = (name) async {
      if (name == 'Suites.md') await gate.future;
    };
    final export = viewModel.export();
    await pumpEventQueue();
    expect(states.last, (NoteExportStage.writing, 1));
    viewModel.cancel();
    viewModel.cancel();
    expect(viewModel.stage, NoteExportStage.cancelling);
    expect(viewModel.canExport, isFalse);
    gate.complete();
    expect(await export, isNull);
    expect(viewModel.stage, NoteExportStage.summary);
    expect(viewModel.result, isNull);
    expect(phone.folders, isEmpty);

    states.clear();
    states.add((viewModel.stage, 0));
    await viewModel.export();
    // The count starts again from 0.
    expect(states[1], (NoteExportStage.writing, 0));
    expect(viewModel.stage, NoteExportStage.done);
  });

  test('an error gives a message and comes back to the summary', () async {
    final (viewModel, _) = create();
    addTearDown(viewModel.dispose);
    await pumpEventQueue();
    phone.beforeWriting = (_) async =>
        throw const NoteWriteException(NoteWriteProblem.refused);
    expect(await viewModel.export(), startsWith('Android refuse'));
    expect(viewModel.stage, NoteExportStage.summary);

    phone
      ..beforeWriting = (name) async {
        if (name == 'Suites.md') throw StateError('test');
      }
      ..deleteError = StateError('deletion');
    expect(
      await viewModel.export(),
      contains('«\u00A0BigBrain-export-2026-12-28\u00A0»'),
    );
    expect(viewModel.canExport, isTrue);
  });

  test('the folder is deleted since the summary', () async {
    final (viewModel, _) = create(subjectId: subject);
    addTearDown(viewModel.dispose);
    await pumpEventQueue();
    await subjects.deleteSubject(subject);
    expect(await viewModel.export(), isNull);
    expect(viewModel.stage, NoteExportStage.failed);
    expect(viewModel.error, 'Ce dossier n’existe plus.');
    expect(phone.folders, isEmpty);
  });

  // notifyListeners after dispose throws an error: it would fail these tests.
  group('screen closed', () {
    test('during the loading', () async {
      final (viewModel, states) = create();
      viewModel.dispose();
      await pumpEventQueue();
      expect(states, hasLength(1));
    });

    test('while the user chooses: nothing is written', () async {
      final (viewModel, states) = create();
      await pumpEventQueue();
      writer.choice = Completer();
      final export = viewModel.export();
      viewModel.dispose();
      writer.choice!.complete();
      expect(await export, isNull);
      expect(states, hasLength(2));
      expect(phone.folders, isEmpty);
    });

    test('during the writing: what is written is deleted', () async {
      final (viewModel, states) = create();
      await pumpEventQueue();
      final gate = Completer<void>();
      phone.beforeWriting = (name) async {
        if (name == 'Intégrales.md') await gate.future;
      };
      final export = viewModel.export();
      await pumpEventQueue();
      expect(phone.folders, hasLength(1));
      final count = states.length;
      viewModel.dispose();
      gate.complete();
      expect(await export, isNull);
      expect(states, hasLength(count));
      expect(phone.folders, isEmpty);
    });
  });
}

/// The window that asks for a folder stays open until [choice] is completed.
class _SlowNoteWriter extends FakeNoteWriter {
  Completer<void>? choice;

  /// How many times the window was opened.
  int asked = 0;

  @override
  Future<WritableFolder?> chooseFolder() async {
    asked++;
    await choice?.future;
    return super.chooseFolder();
  }
}
