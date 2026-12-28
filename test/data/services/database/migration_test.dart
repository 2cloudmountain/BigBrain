import 'package:big_brain/data/repositories/card_repository.dart';
import 'package:big_brain/domain/models/card_phase.dart';
import 'package:big_brain/data/services/database/app_database.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift_dev/api/migrations_native.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../generated_migrations/schema.dart';

void main() {
  late SchemaVerifier verifier;
  setUpAll(() => verifier = SchemaVerifier(GeneratedHelper()));

  test('from version 1: same structure as a new database', () async {
    final db = AppDatabase(await verifier.startAt(1));
    // Fails if a table, a column or an index differs.
    await verifier.migrateAndValidate(db, 7);
    await db.close();
  });

  test(
    'from version 2: same structure, and the generations are kept',
    () async {
      final schema = await verifier.schemaAt(2);
      schema.rawDatabase.execute('''
      INSERT INTO subjects (id, name) VALUES (1, 'Analyse');
      INSERT INTO generations (id, subject_id, files, created_at, draft,
          input_tokens)
        VALUES (5, 1, '["a.jpg"]', '2026-12-25T09:30:00.000Z', '# Suites', 7);
    ''');
      final db = AppDatabase(schema.newConnection());
      await verifier.migrateAndValidate(db, 7);
      final generation = await db.select(db.generations).getSingle();
      expect((generation.draft, generation.inputTokens), ('# Suites', 7));
      expect(generation.calls, isEmpty);
      await db.close();
    },
  );

  test('from version 3: the calls become expenses', () async {
    final schema = await verifier.schemaAt(3);
    schema.rawDatabase.execute('''
      INSERT INTO subjects (id, name) VALUES (1, 'Analyse');
      INSERT INTO generations (id, subject_id, files, created_at, calls)
        VALUES (5, 1, '[]', '2026-12-25T09:30:00.000Z',
          '[{"task":"course","model":"claude-sonnet-5-6","inputTokens":7,
             "outputTokens":8,"durationMs":9},
            {"task":"review","model":"fake","inputTokens":1,
             "outputTokens":2,"durationMs":3}]'),
        (6, 1, '[]', '2026-12-25T10:30:00.000Z', '[]');
    ''');
    final db = AppDatabase(schema.newConnection());
    await verifier.migrateAndValidate(db, 7);
    final expenses = await db.select(db.aiExpenses).get();
    expect(
      [for (final e in expenses) (e.model, e.inputTokens, e.outputTokens)],
      [('claude-sonnet-5-6', 7, 8), ('fake', 1, 2)],
    );
    expect(expenses.first.spentAt, DateTime.utc(2026, 12, 25, 9, 30));
    await db.close();
  });

  test(
    'from version 6: the generations are kept, and can make cards',
    () async {
      final schema = await verifier.schemaAt(6);
      schema.rawDatabase.execute('''
      INSERT INTO subjects (id, name) VALUES (1, 'Analyse');
      INSERT INTO courses (id, subject_id, title, content, created_at)
        VALUES (2, 1, 'Suites', '# Suites', '2026-12-28T09:30:00.000Z');
      INSERT INTO generations (id, subject_id, files, created_at, draft,
          course_id)
        VALUES (5, 1, '["a.jpg"]', '2026-12-28T09:30:00.000Z', '# Suites', 2),
          (6, 1, '["b.jpg"]', '2026-12-28T10:30:00.000Z', NULL, NULL);
    ''');
      List<Map<String, Object?>> rows() => [
        for (final row in schema.rawDatabase.select(
          'SELECT * FROM generations ORDER BY id',
        ))
          {...row},
      ];
      final before = rows();
      final db = AppDatabase(schema.newConnection());
      await verifier.migrateAndValidate(db, 7);
      expect(rows(), [
        for (final row in before) {...row, 'cards_for_course_id': null},
      ]);

      await db
          .into(db.generations)
          .insert(
            GenerationsCompanion.insert(
              subjectId: 1,
              files: const [],
              createdAt: DateTime.utc(2026, 12, 28),
              cardsForCourseId: const Value(2),
            ),
          );
      // Deleting the course deletes the work that was made for it.
      await (db.delete(db.courses)..where((c) => c.id.equals(2))).go();
      expect((await db.select(db.generations).getSingle()).id, 6);
      await db.close();
    },
  );

  test('from version 1: the data is kept', () async {
    final schema = await verifier.schemaAt(1);
    schema.rawDatabase.execute('''
      INSERT INTO subjects (id, name) VALUES (1, 'Analyse');
      INSERT INTO courses (id, subject_id, title, content, created_at)
        VALUES (2, 1, 'Suites', '# Suites', '2026-11-28T09:30:00.000Z');
      INSERT INTO cards (id, course_id, type, context, front, back,
          repetitions, interval_days, ease_factor, due_at)
        VALUES (3, 2, 'memorize', 'c', 'f', 'b', 2, 6, 2.36,
          '2026-12-04T00:00:00.000Z');
      INSERT INTO reviews (id, card_id, reviewed_at, grade,
          interval_before_days, interval_after_days)
        VALUES (4, 3, '2026-11-28T10:00:00.000Z', 4, 1, 6);
    ''');

    final db = AppDatabase(schema.newConnection());
    expect((await db.select(db.subjects).getSingle()).name, 'Analyse');
    expect((await db.select(db.courses).getSingle()).content, '# Suites');
    final card = await db.select(db.cards).getSingle();
    expect((card.intervalDays, card.easeFactor), (6, 2.36));
    expect(card.dueAt, DateTime.utc(2026, 12, 4));
    expect((await db.select(db.reviews).getSingle()).grade, 4);
    expect(await db.select(db.generations).get(), isEmpty);
    await db.close();
  });

  test('from version 4: same structure, every card is new again, and nothing '
      'is lost', () async {
    final schema = await verifier.schemaAt(4);
    schema.rawDatabase.execute('''
      INSERT INTO subjects (id, name) VALUES (1, 'Analyse');
      INSERT INTO courses (id, subject_id, title, content, created_at)
        VALUES (2, 1, 'Suites', '# Suites', '2026-11-28T09:30:00.000Z');
      INSERT INTO cards (id, course_id, type, context, front, back, suspended,
          repetitions, interval_days, ease_factor, due_at)
        VALUES
          (3, 2, 'memorize', 'c', 'f', 'b', 0, 2, 6, 2.36,
            '2026-12-04T00:00:00.000Z'),
          (4, 2, 'memorize', 'c', 'g', 'b', 1, 1, 1, 2.5,
            '2026-12-04T00:00:00.000Z'),
          (5, 2, 'memorize', 'c', 'h', 'b', 0, 0, 0, 2.5,
            '2026-12-01T00:00:00.000Z');
      INSERT INTO reviews (id, card_id, reviewed_at, grade,
          interval_before_days, interval_after_days)
        VALUES (6, 3, '2026-12-27T09:00:00.000Z', 4, 0, 1),
          (7, 3, '2026-12-27T10:00:00.000Z', 5, 1, 6);
      INSERT INTO settings (id, new_cards_per_day) VALUES (1, 1);
    ''');
    List<Map<String, Object?>> rowsOf(String table) => [
      ...schema.rawDatabase.select('SELECT * FROM $table ORDER BY id'),
    ];
    final cardsBefore = rowsOf('cards');
    final reviewsBefore = rowsOf('reviews');

    final db = AppDatabase(schema.newConnection());
    await verifier.migrateAndValidate(db, 7);

    // Every old column still has its old value, even the ones of SM-2.
    for (final (table, before) in [
      ('cards', cardsBefore),
      ('reviews', reviewsBefore),
    ]) {
      final after = rowsOf(table);
      expect(after, hasLength(before.length));
      for (final (i, row) in before.indexed) {
        expect({for (final key in row.keys) key: after[i][key]}, {...row});
      }
    }

    final cards = CardRepository(db);
    final all = await cards.watchCardsOfCourse(2).first;
    expect(
      all.map((c) => c.reviewState.phase),
      everyElement(CardPhase.newCard),
    );
    expect(all.map((c) => c.suspended), [false, true, false]);
    // Nothing is due. The old reviews of the day do not use up the new cards
    // of the day, and the limit still applies.
    final start = DateTime.utc(2026, 12, 27);
    final end = DateTime.utc(2026, 12, 28);
    expect(await cards.getDueCards(before: end), isEmpty);
    expect(await cards.getNewCards(limit: 10), hasLength(2));
    expect(await cards.countNewCardsReviewedBetween(start, end), 0);
    expect(
      await cards
          .watchReviewCount(
            startOfToday: start,
            endOfToday: end,
            newCardsPerDay: 1,
          )
          .first,
      1,
    );
    await db.close();
  });

  // foreign_keys: normally off when the migration starts. With it on, deleting
  // the old subjects table would delete all the courses.
  for (final foreignKeys in ['OFF', 'ON']) {
    test('from version 5, foreign keys $foreignKeys: the subjects are at the '
        'root, and nothing is lost', () async {
      final schema = await verifier.schemaAt(5);
      final raw = schema.rawDatabase;
      raw.execute('''
        INSERT INTO subjects (id, name) VALUES (3, 'Analyse'), (9, 'Algèbre');
        INSERT INTO courses (id, subject_id, title, content, created_at)
          VALUES (2, 3, 'Suites', '# Suites', '2026-11-28T09:30:00.000Z'),
            (5, 9, 'Groupes', '# Groupes', '2026-11-29T09:30:00.000Z');
        INSERT INTO cards (id, course_id, type, context, front, back,
            suspended, repetitions, interval_days, ease_factor, due_at, phase,
            step, scheduled_days, stability, difficulty, last_reviewed_at)
          VALUES
            (3, 2, 'memorize', 'c', 'f', 'b', 0, 2, 6, 2.36,
              '2027-01-04T00:00:00.000Z', 'review', 0, 8, 8.25, 5.5,
              '2026-12-27T09:00:00.000Z'),
            (4, 5, 'understand', 'c', 'g', 'b', 1, 0, 0, 2.5,
              '2026-12-27T09:10:00.000Z', 'learning', 1, 0, 0.4, 7.1,
              '2026-12-27T09:00:00.000Z');
        INSERT INTO reviews (id, card_id, reviewed_at, grade,
            interval_before_days, interval_after_days, phase_before)
          VALUES (6, 3, '2026-12-19T09:00:00.000Z', 4, 0, 1, NULL),
            (7, 3, '2026-12-27T09:00:00.000Z', 5, 1, 8, 'newCard');
        INSERT INTO generations (id, subject_id, files, created_at, draft,
            course_id, input_tokens)
          VALUES (5, 3, '["a.jpg"]', '2026-12-25T09:30:00.000Z', '# S', 2, 7),
            (6, 9, '["b.jpg"]', '2026-12-26T09:30:00.000Z', NULL, NULL, 0);
        INSERT INTO ai_expenses (id, spent_at, model, input_tokens,
            output_tokens)
          VALUES (1, '2026-12-25T09:30:00.000Z', 'fake', 7, 8);
        INSERT INTO settings (id, new_cards_per_day) VALUES (1, 12);
      ''');
      Map<String, List<Map<String, Object?>>> content() => {
        for (final table in [
          'subjects',
          'courses',
          'cards',
          'reviews',
          'generations',
          'ai_expenses',
          'settings',
        ])
          table: [
            for (final row in raw.select('SELECT * FROM $table ORDER BY id'))
              {...row},
          ],
      };
      final before = content();
      expect(before.values, everyElement(isNotEmpty));
      raw.execute('PRAGMA foreign_keys = $foreignKeys');

      final db = AppDatabase(schema.newConnection());
      await verifier.migrateAndValidate(db, 7);

      for (final subject in before['subjects']!) {
        subject['parent_id'] = null;
      }
      for (final generation in before['generations']!) {
        generation['cards_for_course_id'] = null;
      }
      expect(content(), before);
      expect(raw.select('PRAGMA foreign_key_check'), isEmpty);
      expect(raw.select('PRAGMA foreign_keys').single.values, [1]);

      // The same name in another folder: the old "unique" is gone. And the
      // links between the tables still work after the replacement.
      await db
          .into(db.subjects)
          .insert(
            SubjectsCompanion.insert(name: 'Analyse', parentId: const Value(3)),
          );
      await (db.delete(db.subjects)..where((s) => s.id.equals(3))).go();
      expect((await db.select(db.subjects).getSingle()).name, 'Algèbre');
      expect((await db.select(db.courses).getSingle()).title, 'Groupes');
      expect((await db.select(db.cards).getSingle()).id, 4);
      await db.close();
    });
  }

  test('from version 5, stopped in the middle: nothing changed', () async {
    final schema = await verifier.schemaAt(5);
    // This name is taken: the migration fails after replacing the table.
    schema.rawDatabase.execute('''
      INSERT INTO subjects (id, name) VALUES (3, 'Analyse');
      INSERT INTO courses (id, subject_id, title, content, created_at)
        VALUES (2, 3, 'Suites', '# Suites', '2026-11-28T09:30:00.000Z');
      CREATE INDEX subjects_parent_id ON reviews (grade);
    ''');
    final broken = AppDatabase(schema.newConnection());
    await expectLater(broken.select(broken.subjects).get(), throwsA(anything));
    await broken.close();
    expect(schema.rawDatabase.userVersion, 5);

    schema.rawDatabase.execute('DROP INDEX subjects_parent_id');
    final db = AppDatabase(schema.newConnection());
    await verifier.migrateAndValidate(db, 7);
    expect((await db.select(db.subjects).getSingle()).name, 'Analyse');
    expect((await db.select(db.courses).getSingle()).title, 'Suites');
    await db.close();
  });

  test('stopped in the middle: nothing changed, then it works', () async {
    final schema = await verifier.schemaAt(1);
    // This name is taken: the migration fails after creating the table.
    schema.rawDatabase.execute(
      'CREATE INDEX reviews_card_id ON reviews (grade)',
    );
    final broken = AppDatabase(schema.newConnection());
    await expectLater(broken.select(broken.subjects).get(), throwsA(anything));
    await broken.close();

    expect(schema.rawDatabase.userVersion, 1);
    expect(
      schema.rawDatabase.select(
        "SELECT * FROM sqlite_master WHERE name = 'generations'",
      ),
      isEmpty,
    );

    schema.rawDatabase.execute('DROP INDEX reviews_card_id');
    final db = AppDatabase(schema.newConnection());
    expect(await db.select(db.generations).get(), isEmpty);
    expect(schema.rawDatabase.userVersion, 7);
    await db.close();
  });
}
