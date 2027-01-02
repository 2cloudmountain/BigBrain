import 'package:big_brain/data/repositories/card_repository.dart';
import 'package:big_brain/domain/models/band_color.dart';
import 'package:big_brain/domain/models/card_phase.dart';
import 'package:big_brain/domain/models/document_kind.dart';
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
    await verifier.migrateAndValidate(db, 12);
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
      await verifier.migrateAndValidate(db, 12);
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
    await verifier.migrateAndValidate(db, 12);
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
      await verifier.migrateAndValidate(db, 12);
      expect(rows(), [
        for (final row in before)
          {
            ...row,
            'cards_for_course_id': null,
            'kind': 'course',
            'output': 'textAndCards',
            'is_content_confirmed': 0,
          },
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

  test('from version 7: the generations were all made from courses, and a new '
      'one can be an exam', () async {
    final schema = await verifier.schemaAt(7);
    schema.rawDatabase.execute('''
      INSERT INTO subjects (id, name) VALUES (1, 'Analyse');
      INSERT INTO generations (id, subject_id, files, created_at, draft)
        VALUES (5, 1, '["a.jpg"]', '2026-12-30T09:30:00.000Z', '# Suites');
    ''');
    final db = AppDatabase(schema.newConnection());
    await verifier.migrateAndValidate(db, 12);
    await db
        .into(db.generations)
        .insert(
          GenerationsCompanion.insert(
            subjectId: 1,
            files: const [],
            createdAt: DateTime.utc(2026, 12, 31),
            kind: const Value(DocumentKind.exam),
          ),
        );
    final generations = await db.select(db.generations).get();
    expect(
      [for (final g in generations) (g.draft, g.kind)],
      [('# Suites', DocumentKind.course), (null, DocumentKind.exam)],
    );
    // The name is what a future version of the app will read.
    expect(
      schema.rawDatabase.select('SELECT kind FROM generations').last.values,
      ['exam'],
    );
    await db.close();
  });

  test('from version 8: each course gets the kind of the generation that wrote '
      'it', () async {
    final schema = await verifier.schemaAt(8);
    schema.rawDatabase.execute('''
      INSERT INTO subjects (id, name) VALUES (1, 'Analyse');
      INSERT INTO courses (id, subject_id, title, content, created_at)
        VALUES (1, 1, 'Suites', '', '2026-12-30T09:30:00.000Z'),
          (2, 1, 'Examen', '', '2026-12-30T09:30:00.000Z'),
          (3, 1, 'TD', '', '2026-12-30T09:30:00.000Z'),
          (4, 1, 'Importé', '', '2026-12-30T09:30:00.000Z');
      INSERT INTO generations (id, subject_id, files, created_at, kind,
          course_id, cards_for_course_id)
        VALUES (1, 1, '[]', '2026-12-30T09:30:00.000Z', 'course', 1, NULL),
          (2, 1, '[]', '2026-12-30T09:30:00.000Z', 'exam', 2, NULL),
          (3, 1, '[]', '2026-12-30T09:30:00.000Z', 'exercises', 3, NULL),
          (4, 1, '[]', '2026-12-30T09:30:00.000Z', 'exam', NULL, NULL),
          (5, 1, '[]', '2026-12-30T09:30:00.000Z', 'course', 3, 3),
          (6, 1, '[]', '2026-12-30T09:30:00.000Z', 'course', 4, 4);
    ''');
    final db = AppDatabase(schema.newConnection());
    await verifier.migrateAndValidate(db, 12);
    expect(
      [for (final course in await db.select(db.courses).get()) course.kind],
      [
        DocumentKind.course,
        DocumentKind.exam,
        DocumentKind.exercises,
        DocumentKind.course,
      ],
    );
    await db.close();
  });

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
    await verifier.migrateAndValidate(db, 12);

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
      await verifier.migrateAndValidate(db, 12);

      for (final subject in before['subjects']!) {
        subject['parent_id'] = null;
        subject['band_color'] = subject['id'] == 3 ? 'cream' : 'blue';
      }
      for (final generation in before['generations']!) {
        generation['cards_for_course_id'] = null;
        generation['kind'] = 'course';
        generation['output'] = 'textAndCards';
        generation['is_content_confirmed'] = 0;
      }
      for (final course in before['courses']!) {
        course['kind'] = 'course';
      }
      for (final expense in before['ai_expenses']!) {
        expense.addAll(_defaults['ai_expenses']!);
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

  test('from version 9: the main folders keep the color they had', () async {
    final schema = await verifier.schemaAt(9);
    // In the order of the screen: 8, 5, 2. The panels of 8 and 5 are coral.
    schema.rawDatabase.execute('''
      INSERT INTO subjects (id, name, parent_id) VALUES
        (2, 'Logique', NULL), (5, 'Électronique', NULL), (8, 'Analyse', NULL),
        (9, 'Suites', 8);
    ''');
    final db = AppDatabase(schema.newConnection());
    await verifier.migrateAndValidate(db, 12);
    expect(
      {for (final s in await db.select(db.subjects).get()) s.id: s.bandColor},
      {8: BandColor.coral, 5: BandColor.blue, 2: BandColor.apricot, 9: null},
    );
    await db.close();
  });

  test('from version 10: same structure as a new database', () async {
    final db = AppDatabase(await verifier.startAt(10));
    await verifier.migrateAndValidate(db, 12);
    await db.close();
  });

  test('from version 11: the new cards already seen today still count, even '
      'deleted, and the titles may be those of the user', () async {
    final schema = await verifier.schemaAt(11);
    final raw = schema.rawDatabase;
    raw.execute('''
      INSERT INTO subjects (id, name) VALUES (1, 'Analyse');
      INSERT INTO courses (id, subject_id, title, content, created_at)
        VALUES (2, 1, 'Suites', '# Suites', '2026-12-28T09:30:00.000Z');
      INSERT INTO cards (id, course_id, type, context, front, back, due_at,
          phase)
        VALUES (3, 2, 'memorize', 'c', 'f', 'b', '2027-01-04T11:00:00.000Z',
          'review');
      INSERT INTO reviews (id, card_id, reviewed_at, grade,
          interval_before_days, interval_after_days, phase_before)
        VALUES (4, 3, '2027-01-02T08:00:00.000Z', 4, 0, 1, NULL),
          (6, 3, '2027-01-02T09:00:00.001Z', 4, 0, 0, 'newCard'),
          (7, 3, '2027-01-02T09:10:00.000Z', 4, 0, 2, 'learning');
      INSERT INTO conversations (id, title, created_at, last_message_at)
        VALUES ('a', 'Groupes', '2027-01-02T09:30:00.000Z',
          '2027-01-02T09:30:00.000Z');
    ''');
    Map<String, List<Map<String, Object?>>> content() => {
      for (final table in ['cards', 'reviews', 'conversations'])
        table: [
          for (final row in raw.select('SELECT * FROM $table ORDER BY id'))
            {...row},
        ],
    };
    final before = content();
    final db = AppDatabase(schema.newConnection());
    await verifier.migrateAndValidate(db, 12);

    before['conversations']!.single['title_answer_id'] = null;
    expect(content(), before);
    expect(
      [
        for (final i in await db.select(db.cardIntroductions).get())
          (i.reviewId, i.introducedAt),
      ],
      [(6, DateTime.utc(2027, 1, 2, 9, 0, 0, 1))],
    );
    final cards = CardRepository(db);
    await cards.deleteCard(3);
    expect(
      await cards.countNewCardsReviewedBetween(
        DateTime.utc(2027, 1, 2),
        DateTime.utc(2027, 1, 3),
      ),
      1,
    );
    await db.close();
  });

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
    await verifier.migrateAndValidate(db, 12);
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
    expect(schema.rawDatabase.userVersion, 12);
    await db.close();
  });

  // Each test above looks at one change. Here: every table filled, every
  // column of the old version compared.
  for (var version = 1; version <= 8; version++) {
    group('from version $version, every table filled:', () {
      late InitializedSchema schema;
      late Map<String, List<Map<String, Object?>>> before;

      Map<String, List<Map<String, Object?>>> content() => {
        for (final table in _oldRows.keys)
          if (schema.rawDatabase.select('PRAGMA table_info($table)').isNotEmpty)
            table: [
              for (final row in schema.rawDatabase.select(
                'SELECT * FROM $table ORDER BY id',
              ))
                {...row},
            ],
      };

      setUp(() async {
        schema = await verifier.schemaAt(version);
        final raw = schema.rawDatabase;
        for (final MapEntry(key: table, value: rows) in _oldRows.entries) {
          final columns = {
            for (final row in raw.select('PRAGMA table_info($table)'))
              row['name'] as String,
          };
          if (columns.isEmpty) continue; // Not in this version.
          for (final row in rows) {
            final kept = {
              for (final MapEntry(:key, :value) in row.entries)
                if (columns.contains(key)) key: value,
            };
            raw.execute(
              'INSERT INTO $table (${kept.keys.join(', ')}) '
              'VALUES (${kept.keys.map((_) => '?').join(', ')})',
              kept.values.toList(),
            );
          }
        }
        before = content();
      });

      test('nothing is lost, the new columns have their default', () async {
        final db = AppDatabase(schema.newConnection());
        await verifier.migrateAndValidate(db, 12);

        final after = content();
        for (final MapEntry(key: table, value: rows) in before.entries) {
          expect(after[table], [
            for (final row in rows)
              {
                ...?_defaults[table],
                ...row,
                if (table == 'subjects')
                  'band_color': row['id'] == 3 ? 'cream' : 'blue',
                // Only version 8 knew that this course is a correction.
                if (table == 'courses' && row['id'] == 2 && version == 8)
                  'kind': 'exam',
              },
          ], reason: table);
        }
        // Before version 4, the expenses come from the calls of version 3.
        if (version < 4) {
          expect(after['settings'], isEmpty);
          expect(
            [
              for (final e in after['ai_expenses']!)
                (e['model'], e['spent_at']),
            ],
            [if (version == 3) ('fake', '2026-12-25T09:30:00.000Z')],
          );
        }
        final raw = schema.rawDatabase;
        expect(raw.select('PRAGMA foreign_key_check'), isEmpty);
        expect(raw.select('PRAGMA foreign_keys').single.values, [1]);
        expect(raw.select('PRAGMA integrity_check').single.values, ['ok']);
        // The generated code reads every row.
        expect((await db.select(db.cards).get()).last.suspended, isTrue);
        expect(
          (await db.select(db.courses).get()).first.createdAt,
          DateTime.utc(2026, 11, 28, 9, 30, 0, 1, 2),
        );
        await db.select(db.generations).get();
        // A new folder never takes the id, so the color, of an existing one.
        final id = await db
            .into(db.subjects)
            .insert(SubjectsCompanion.insert(name: 'Nouveau'));
        expect(id, 10);
        await db.close();
      });

      test('a failure at the very end changes nothing', () async {
        final raw = schema.rawDatabase;
        // This name is taken: the last command of the migration fails.
        const unblock = 'DROP INDEX chat_history_message_id';
        raw.execute('CREATE INDEX chat_history_message_id ON reviews (grade)');
        final contentBefore = content();
        List<Object?> structure() => [
          for (final row in raw.select(
            'SELECT name, sql FROM sqlite_master ORDER BY name',
          ))
            row.values,
        ];
        final structureBefore = structure();

        final broken = AppDatabase(schema.newConnection());
        await expectLater(
          broken.select(broken.subjects).get(),
          throwsA(anything),
        );
        await broken.close();
        expect(raw.userVersion, version);
        expect(structure(), structureBefore);
        expect(content(), contentBefore);

        raw.execute(unblock);
        expect(content(), before);
        final db = AppDatabase(schema.newConnection());
        await verifier.migrateAndValidate(db, 12);
        expect(await db.select(db.reviews).get(), hasLength(2));
        await db.close();
      });
    });
  }
}

/// Rows with every column of version 8. An older version only receives the
/// columns it has.
const _oldRows = <String, List<Map<String, Object?>>>{
  'subjects': [
    {'id': 3, 'name': 'Analyse'},
    {'id': 9, 'name': 'E\u0301lectronique « 🔥 »'},
  ],
  'courses': [
    {
      'id': 2,
      'subject_id': 3,
      'title': '',
      'content': '# Suites\n\$x\$ 🔥',
      'created_at': '2026-11-28T09:30:00.001002Z',
    },
    {
      'id': 5,
      'subject_id': 9,
      'title': 'Diodes',
      'content': '',
      'created_at': '2026-11-29T09:30:00.000Z',
    },
  ],
  'cards': [
    {
      'id': 3,
      'course_id': 2,
      'type': 'memorize',
      'context': '',
      'front': 'f',
      'back': 'b',
      'flag': 'uncertain',
      'suspended': 0,
      'repetitions': 2,
      'interval_days': 6,
      'ease_factor': 2.3600000000000003,
      'due_at': '2027-01-04T00:00:00.000Z',
      'phase': 'review',
      'step': 0,
      'scheduled_days': 8,
      'stability': 8.25,
      'difficulty': 5.5,
      'last_reviewed_at': '2026-12-27T09:00:00.000Z',
    },
    {
      'id': 4,
      'course_id': 5,
      'type': 'understand',
      'context': 'c',
      'front': 'g',
      'back': 'b',
      'flag': 'none',
      'suspended': 1,
      'repetitions': 0,
      'interval_days': 0,
      'ease_factor': 2.5,
      'due_at': '2026-12-27T09:10:00.000Z',
      'phase': 'learning',
      'step': 1,
      'scheduled_days': 0,
      'stability': 0.4,
      'difficulty': 7.1,
      'last_reviewed_at': '2026-12-27T09:00:00.000Z',
    },
  ],
  'reviews': [
    {
      'id': 6,
      'card_id': 3,
      'reviewed_at': '2026-12-19T09:00:00.000Z',
      'grade': 4,
      'interval_before_days': 0,
      'interval_after_days': 1,
      'phase_before': null,
    },
    {
      'id': 7,
      'card_id': 3,
      'reviewed_at': '2026-12-27T09:00:00.000Z',
      'grade': 5,
      'interval_before_days': 1,
      'interval_after_days': 8,
      'phase_before': 'newCard',
    },
  ],
  'generations': [
    {
      'id': 5,
      'subject_id': 3,
      'files': '["a.jpg"]',
      'created_at': '2026-12-25T09:30:00.000Z',
      'kind': 'exam',
      'draft': '# S',
      'review_json': '[]',
      'cards_json': '{}',
      'course_id': 2,
      'error_kind': null,
      'error_detail': null,
      'input_tokens': 7,
      'output_tokens': 8,
      'calls':
          '[{"task":"course","model":"fake","inputTokens":7,'
          '"outputTokens":8,"durationMs":9}]',
    },
    {
      'id': 6,
      'subject_id': 9,
      'files': '["b.jpg"]',
      'created_at': '2026-12-26T09:30:00.000Z',
      'draft': null,
      'review_json': null,
      'cards_json': null,
      'course_id': null,
      'error_kind': 'network',
      'error_detail': 'x',
      'input_tokens': 0,
      'output_tokens': 0,
      'calls': '[]',
    },
    {
      'id': 7,
      'subject_id': 9,
      'files': '[]',
      'created_at': '2026-12-28T09:30:00.000Z',
      'draft': null,
      'review_json': null,
      'cards_json': '{"cards": []}',
      'cards_for_course_id': 5,
      'course_id': null,
      'error_kind': null,
      'error_detail': null,
      'input_tokens': 3,
      'output_tokens': 4,
      'calls': '[]',
    },
    // The cards of the exam above, made again: it does not say that it is one.
    {
      'id': 8,
      'subject_id': 3,
      'files': '[]',
      'created_at': '2026-12-30T09:30:00.000Z',
      'kind': 'course',
      'cards_json': '{"cards": []}',
      'cards_for_course_id': 2,
      'course_id': 2,
      'input_tokens': 3,
      'output_tokens': 4,
      'calls': '[]',
    },
  ],
  'ai_expenses': [
    {
      'id': 1,
      'spent_at': '2026-12-25T09:30:00.000Z',
      'model': 'fake',
      'input_tokens': 7,
      'output_tokens': 8,
    },
  ],
  'settings': [
    {'id': 1, 'new_cards_per_day': 12},
  ],
};

/// What the migrations give to the columns that did not exist yet.
const _defaults = <String, Map<String, Object?>>{
  'subjects': {'parent_id': null},
  'courses': {'kind': 'course'},
  'ai_expenses': {'cache_write_tokens': 0, 'cache_read_tokens': 0},
  'cards': {
    'phase': 'newCard',
    'step': 0,
    'scheduled_days': 0,
    'stability': null,
    'difficulty': null,
    'last_reviewed_at': null,
  },
  'reviews': {'phase_before': null},
  'generations': {
    'calls': '[]',
    'cards_for_course_id': null,
    'kind': 'course',
    'output': 'textAndCards',
    'is_content_confirmed': 0,
  },
};
