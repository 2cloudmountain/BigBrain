import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import '../../../domain/models/ai_call.dart';
import '../../../domain/models/ai_exception.dart';
import '../../../domain/models/ai_provider.dart';
import '../../../domain/models/ai_usage.dart';
import '../../../domain/models/band_color.dart';
import '../../../domain/models/card_flag.dart';
import '../../../domain/models/card_phase.dart';
import '../../../domain/models/card_type.dart';
import '../../../domain/models/chat_message.dart';
import '../../../domain/models/document_kind.dart';
import '../../../domain/models/generation_output.dart';
import '../../../domain/models/subject.dart';
import '../../../domain/models/subject_tree.dart';
import 'tables.dart';

// "part" glues the generated file to this one: they form a single library,
// so the generated class _$AppDatabase can be used below.
// The generated file needs the enums, AiCall and AiUsage: hence the imports.
part 'app_database.g.dart';

/// The local SQLite database of the app.
@DriftDatabase(
  tables: [
    Subjects,
    Courses,
    Cards,
    Reviews,
    CardIntroductions,
    Generations,
    AiExpenses,
    Settings,
    Conversations,
    Messages,
    MessageDocuments,
    ChatHistory,
  ],
)
class AppDatabase extends _$AppDatabase {
  /// In the app: AppDatabase() opens the file on the phone.
  /// In tests: AppDatabase(NativeDatabase.memory()) uses a database in RAM,
  /// empty at each test and deleted at the end.
  AppDatabase([QueryExecutor? executor])
    : super(executor ?? driftDatabase(name: 'big_brain'));

  /// Version of the table structure. Each change of the tables increases
  /// it, adds a migration below and a file in drift_schemas/ (see README).
  @override
  int get schemaVersion => 12;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    // Runs only once, when the database file does not exist yet.
    onCreate: (m) => m.createAll(),
    // Runs once on a phone whose database has an older version.
    // In a transaction: if the app is stopped in the middle, nothing is
    // changed and the migration starts again at the next opening.
    onUpgrade: (m, from, to) async {
      // Version 6 deletes the old subjects table: with the foreign keys on,
      // SQLite would delete all the courses with it. They are normally still
      // off here (see beforeOpen), but too much depends on it. To do before
      // the transaction: inside, SQLite ignores this command.
      await customStatement('PRAGMA foreign_keys = OFF');
      await transaction(() async {
        if (from < 2) {
          await m.createTable(generations);
          await m.createIndex(coursesSubjectId);
          await m.createIndex(cardsCourseId);
          await m.createIndex(reviewsCardId);
          await m.createIndex(generationsSubjectId);
          await m.createIndex(generationsCourseId);
        } else if (from < 3) {
          // "else": createTable above already creates the current columns.
          await m.addColumn(generations, generations.calls);
        }
        if (from < 4) {
          await m.createTable(settings);
          await m.createTable(aiExpenses);
          // Copies the calls still known. json_each gives one row per element
          // of the list. Their exact date was not saved: the date of the
          // generation is close enough.
          await customStatement(r'''
          INSERT INTO ai_expenses (spent_at, model, input_tokens, output_tokens)
          SELECT g.created_at,
              json_extract(c.value, '$.model'),
              json_extract(c.value, '$.inputTokens'),
              json_extract(c.value, '$.outputTokens')
          FROM generations g, json_each(g.calls) c
          ORDER BY g.id, c.key
        ''');
        }
        if (from < 5) {
          // FSRS replaces SM-2. Only new columns, whose default values make
          // every card a new card: the user chose to start again from zero.
          // Nothing is erased, not even the SM-2 progress.
          await m.addColumn(cards, cards.phase);
          await m.addColumn(cards, cards.step);
          await m.addColumn(cards, cards.scheduledDays);
          await m.addColumn(cards, cards.stability);
          await m.addColumn(cards, cards.difficulty);
          await m.addColumn(cards, cards.lastReviewedAt);
          await m.addColumn(reviews, reviews.phaseBefore);
        }
        if (from < 6) {
          // The subjects become folders, all at the root (no parent). SQLite
          // cannot remove the "unique" of the name: alterTable creates a new
          // table, copies the rows with their ids, and replaces the old one.
          await m.alterTable(
            TableMigration(
              subjects,
              newColumns: [subjects.parentId, subjects.bandColor],
            ),
          );
          await m.createIndex(subjectsParentId);
        }
        if (from < 7) {
          // Before version 2, createTable above already made this column.
          if (from >= 2) {
            await m.addColumn(generations, generations.cardsForCourseId);
          }
          await m.createIndex(generationsCardsForCourseId);
        }
        // Before version 2, createTable above already made this column. The
        // generations already there were all made from courses: the default.
        if (from >= 2 && from < 8) {
          await m.addColumn(generations, generations.kind);
        }
        if (from < 9) {
          await m.addColumn(courses, courses.kind);
          // The corrections already written. Not from the generations that only
          // made the cards of a course: they never said what it was.
          await customStatement('''
          UPDATE courses SET kind = (
            SELECT g.kind FROM generations g
            WHERE g.course_id = courses.id AND g.cards_for_course_id IS NULL
          )
          WHERE id IN (
            SELECT course_id FROM generations
            WHERE cards_for_course_id IS NULL
          )
        ''');
          // Before version 4, createTable above already made these columns.
          if (from >= 4) {
            await m.addColumn(aiExpenses, aiExpenses.cacheWriteTokens);
            await m.addColumn(aiExpenses, aiExpenses.cacheReadTokens);
          }
          await m.createTable(conversations);
          await m.createTable(messages);
          await m.createTable(messageDocuments);
          await m.createTable(chatHistory);
          await m.createIndex(chatHistoryConversationId);
          await m.createIndex(chatHistoryMessageId);
        }
        if (from < 10) {
          // Before version 6, alterTable above already made this column.
          if (from >= 6) await m.addColumn(subjects, subjects.bandColor);
          // Saves the colors that the screens were showing. In SQL, not with
          // the generated code: it would read the columns of later versions.
          final roots = await customSelect(
            'SELECT id, name FROM subjects WHERE parent_id IS NULL',
          ).get();
          final tree = SubjectTree([
            for (final row in roots)
              Subject(id: row.read<int>('id'), name: row.read<String>('name')),
          ]);
          for (final MapEntry(key: id, value: color) in missingBandColors(
            tree.childrenOf(null),
          ).entries) {
            await customStatement(
              'UPDATE subjects SET band_color = ? WHERE id = ?',
              [color.name, id],
            );
          }
        }
        // Before version 2, createTable above already made these columns. The
        // defaults are what the generations already there were asked for.
        if (from >= 2 && from < 11) {
          await m.addColumn(generations, generations.output);
          await m.addColumn(generations, generations.isContentConfirmed);
        }
        if (from < 12) {
          await m.createTable(cardIntroductions);
          // From the history: the new cards already seen today still count.
          await customStatement('''
          INSERT INTO card_introductions (review_id, introduced_at)
          SELECT id, reviewed_at FROM reviews WHERE phase_before = 'newCard'
        ''');
          // Before version 9, createTable above already made this column.
          if (from >= 9) {
            await m.addColumn(conversations, conversations.titleAnswerId);
          }
        }
        // Drift also writes the version, but after the transaction: stopped just
        // between the two, the app would try to create the same table again.
        await customStatement('PRAGMA user_version = $to');
      });
    },
    // Runs at each opening. SQLite ignores foreign keys (and so the cascade
    // deletions) unless we switch them on for each connection.
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );
}
