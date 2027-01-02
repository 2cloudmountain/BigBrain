import 'dart:convert';

import 'package:drift/drift.dart';

import '../../../domain/models/ai_call.dart';
import '../../../domain/models/ai_exception.dart';
import '../../../domain/models/ai_provider.dart';
import '../../../domain/models/ai_request.dart';
import '../../../domain/models/ai_usage.dart';
import '../../../domain/models/band_color.dart';
import '../../../domain/models/card_flag.dart';
import '../../../domain/models/card_phase.dart';
import '../../../domain/models/card_type.dart';
import '../../../domain/models/chat_message.dart';
import '../../../domain/models/document_kind.dart';
import '../../../domain/models/generation_output.dart';

// Each class below describes one SQL table. Drift reads these classes and
// generates the real code (rows, queries, CREATE TABLE) in app_database.g.dart.
//
// @DataClassName sets the name of the generated class for ONE row of the
// table. We add "Row" so these names never clash with the domain models of
// step 1.2 (Subject, Course, Card...) or with Flutter's Card widget.
//
// @TableIndex adds an index: like the index of a book, it lets SQLite find the
// rows of one parent (e.g. the cards of a course) without reading the whole
// table. SQLite does not create it by itself for a foreign key.

/// One folder of the tree, e.g. "Semestre 1" or "Analyse". It holds courses
/// and other folders. It is still called a subject in the code: before version
/// 6 of the database, there was a single level.
@DataClassName('SubjectRow')
@TableIndex(name: 'subjects_parent_id', columns: {#parentId})
class Subjects extends Table {
  IntColumn get id => integer().autoIncrement()();

  /// Two folders of the same parent cannot have the same name, but SQLite does
  /// not check it: SubjectRepository does, because capitals are ignored.
  TextColumn get name => text()();

  /// The folder that contains this one; null at the root of the tree.
  /// Cascade: deleting a folder deletes everything inside, at any depth.
  IntColumn get parentId => integer().nullable().references(
    Subjects,
    #id,
    onDelete: KeyAction.cascade,
  )();

  /// Color of the band of a main folder, null for the others. Chosen by
  /// fillBandColors, which must run after each change that adds a main folder.
  TextColumn get bandColor => textEnum<BandColor>().nullable()();
}

/// One course: the Markdown text written by the AI for one subject.
@DataClassName('CourseRow')
@TableIndex(name: 'courses_subject_id', columns: {#subjectId})
class Courses extends Table {
  /// Primary key: SQLite picks the next free number at each insertion.
  IntColumn get id => integer().autoIncrement()();

  /// Foreign key to Subjects. onDelete cascade: deleting a subject also
  /// deletes its courses (and, through Cards, their cards).
  IntColumn get subjectId =>
      integer().references(Subjects, #id, onDelete: KeyAction.cascade)();

  TextColumn get title => text()();

  /// Full course in Markdown with Obsidian callouts and LaTeX.
  TextColumn get content => text()();

  /// What the document is: a course, or the correction of an exam or of
  /// exercises. The user can change it.
  TextColumn get kind => textEnum<DocumentKind>().withDefault(
    Constant(DocumentKind.course.name),
  )();

  /// Creation date, always given in UTC.
  DateTimeColumn get createdAt => dateTime()();
}

/// One card, with its current review state (used by the scheduler).
@DataClassName('CardRow')
@TableIndex(name: 'cards_course_id', columns: {#courseId})
class Cards extends Table {
  IntColumn get id => integer().autoIncrement()();

  /// Foreign key to Courses, cascade: deleting a course deletes its cards.
  IntColumn get courseId =>
      integer().references(Courses, #id, onDelete: KeyAction.cascade)();

  /// textEnum stores the enum name as text ("memorize", "understand"
  /// or "method").
  TextColumn get type => textEnum<CardType>()();

  /// Short location in the course, e.g. "Suites – convergence".
  TextColumn get context => text()();

  /// Question side, Markdown + LaTeX.
  TextColumn get front => text()();

  /// Answer side, Markdown + LaTeX.
  TextColumn get back => text()();

  TextColumn get flag =>
      textEnum<CardFlag>().withDefault(Constant(CardFlag.none.name))();

  /// A suspended card stays in the database but is never reviewed.
  BoolColumn get suspended => boolean().withDefault(const Constant(false))();

  // --- Review state: only the CURRENT state, the history is in Reviews. ---

  /// SM-2, the algorithm used before version 5 of the database, had the three
  /// columns below. Nothing reads or changes them any more, except the backups:
  /// they only keep the old progress.
  IntColumn get repetitions => integer().withDefault(const Constant(0))();
  IntColumn get intervalDays => integer().withDefault(const Constant(0))();
  RealColumn get easeFactor => real().withDefault(const Constant(2.5))();

  /// Date (UTC) from which the card must be reviewed again. Means nothing for
  /// a new card.
  DateTimeColumn get dueAt => dateTime()();

  // The columns below are the state of FSRS: see ReviewState.

  TextColumn get phase =>
      textEnum<CardPhase>().withDefault(Constant(CardPhase.newCard.name))();
  IntColumn get step => integer().withDefault(const Constant(0))();

  /// Days between the last review and the next one: ReviewState.intervalDays.
  IntColumn get scheduledDays => integer().withDefault(const Constant(0))();

  /// Both null for a new card, both filled afterwards.
  RealColumn get stability => real().nullable()();
  RealColumn get difficulty => real().nullable()();

  /// Date (UTC) of the last answer given with FSRS.
  DateTimeColumn get lastReviewedAt => dateTime().nullable()();
}

/// History: one row each time a card is reviewed. Never modified afterwards.
@DataClassName('ReviewRow')
@TableIndex(name: 'reviews_card_id', columns: {#cardId})
class Reviews extends Table {
  IntColumn get id => integer().autoIncrement()();

  /// Foreign key to Cards, cascade: deleting a card deletes its history.
  IntColumn get cardId =>
      integer().references(Cards, #id, onDelete: KeyAction.cascade)();

  /// When the review happened (UTC).
  DateTimeColumn get reviewedAt => dateTime()();

  /// The grade chosen by the user (1, 3, 4 or 5; see ReviewGrade.quality).
  IntColumn get grade => integer()();

  IntColumn get intervalBeforeDays => integer()();
  IntColumn get intervalAfterDays => integer()();

  /// Phase of the card before the answer; null for the reviews made with SM-2,
  /// before version 5 of the database.
  TextColumn get phaseBefore => textEnum<CardPhase>().nullable()();
}

/// The first answer of each new card: what the limit of new cards per day
/// counts. Apart from the history, because deleting a card deletes its history:
/// the card learned today would give its place to another one.
@DataClassName('CardIntroductionRow')
class CardIntroductions extends Table {
  /// The row of this answer in [Reviews]. Not a foreign key: it stays when the
  /// card is deleted. The ids of the reviews are never used twice.
  IntColumn get reviewId => integer()();

  /// When it happened (UTC): the date of the review.
  DateTimeColumn get introducedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {reviewId};
}

/// One course being written by the AI, or already written. Or only the cards of
/// a course that already exists: see cardsForCourseId.
///
/// Each answer of the AI is saved here before the next call: after a failure
/// or a restart, only the missing steps are done (see Generation.nextStep).
@DataClassName('GenerationRow')
@TableIndex(name: 'generations_subject_id', columns: {#subjectId})
@TableIndex(name: 'generations_course_id', columns: {#courseId})
@TableIndex(
  name: 'generations_cards_for_course_id',
  columns: {#cardsForCourseId},
)
class Generations extends Table {
  IntColumn get id => integer().autoIncrement()();

  /// The subject that will receive the course.
  IntColumn get subjectId =>
      integer().references(Subjects, #id, onDelete: KeyAction.cascade)();

  /// The photos in order, or the PDF: paths inside the folder of
  /// GenerationFiles.
  TextColumn get files => text().map(const StringListConverter())();

  DateTimeColumn get createdAt => dateTime()();

  /// What the pages are: it decides what the AI is asked to write.
  TextColumn get kind => textEnum<DocumentKind>().withDefault(
    Constant(DocumentKind.course.name),
  )();

  /// What the user wants from the pages. Ignored if [cardsForCourseId] is set.
  TextColumn get output => textEnum<GenerationOutput>().withDefault(
    Constant(GenerationOutput.textAndCards.name),
  )();

  /// The AI found nothing to study, and the user asked to go on.
  BoolColumn get isContentConfirmed =>
      boolean().withDefault(const Constant(false))();

  /// Answer of the first call: the course, before its corrections.
  TextColumn get draft => text().nullable()();

  /// Answer of the second call: the corrections (JSON).
  TextColumn get reviewJson => text().nullable()();

  /// Answer of the third call: the cards (JSON).
  TextColumn get cardsJson => text().nullable()();

  /// The course that receives the cards, when only cards are asked for (for an
  /// imported course, for example). null: the generation writes a course too.
  /// cascade: without its course, this work has no use any more.
  IntColumn get cardsForCourseId => integer().nullable().references(
    Courses,
    #id,
    onDelete: KeyAction.cascade,
  )();

  /// The course finished at the end; null until then.
  /// cascade: with "set null", deleting the course would make the generation
  /// look unfinished, and it would start again.
  IntColumn get courseId => integer().nullable().references(
    Courses,
    #id,
    onDelete: KeyAction.cascade,
  )();

  /// Why the last attempt failed; null if there was no failure.
  TextColumn get errorKind => textEnum<AiErrorKind>().nullable()();
  TextColumn get errorDetail => text().nullable()();

  /// Total of all the calls, failed answers included when they are known.
  IntColumn get inputTokens => integer().withDefault(const Constant(0))();
  IntColumn get outputTokens => integer().withDefault(const Constant(0))();

  /// The detail of these calls: model, tokens and duration of each one.
  TextColumn get calls => text()
      .map(const AiCallListConverter())
      .withDefault(const Constant('[]'))();
}

/// What each answer of the AI used, to know the money spent.
///
/// Linked to nothing: the money stays spent when the course is deleted, or
/// when a backup replaces everything else.
@DataClassName('AiExpenseRow')
class AiExpenses extends Table {
  IntColumn get id => integer().autoIncrement()();

  /// When the answer arrived (UTC).
  DateTimeColumn get spentAt => dateTime()();

  /// The price is not saved: it is computed from the model and the tokens.
  TextColumn get model => text()();

  /// Without the tokens of the cache, counted below: their prices differ.
  IntColumn get inputTokens => integer()();
  IntColumn get outputTokens => integer()();
  IntColumn get cacheWriteTokens => integer().withDefault(const Constant(0))();
  IntColumn get cacheReadTokens => integer().withDefault(const Constant(0))();
}

// --- The chat. The ids are UUIDs made on the device, not numbers: two devices
// can then create conversations without ever giving them the same id. ---

/// One conversation with the AI.
@DataClassName('ConversationRow')
class Conversations extends Table {
  TextColumn get id => text()();

  /// null until the AI, or the user, gives one.
  TextColumn get title => text().nullable()();

  /// The answer from which the AI wrote the title, to replace this title if the
  /// answer is deleted. null if the user chose the title, or may have: nobody
  /// knows for those written before version 12 of the database.
  ///
  /// Not a foreign key: the answer also refers to its conversation.
  TextColumn get titleAnswerId => text().nullable()();

  DateTimeColumn get createdAt => dateTime()();

  /// Date (UTC) of the last question: the order of the list.
  DateTimeColumn get lastMessageAt => dateTime()();

  /// The card the conversation started from, with its course. The texts are
  /// copied: they stay when the card or the course is deleted, and only the
  /// link is lost. [cardFront] is null if there is no card.
  IntColumn get cardId => integer().nullable().references(
    Cards,
    #id,
    onDelete: KeyAction.setNull,
  )();
  TextColumn get cardContext => text().nullable()();
  TextColumn get cardFront => text().nullable()();
  TextColumn get cardBack => text().nullable()();
  IntColumn get courseId => integer().nullable().references(
    Courses,
    #id,
    onDelete: KeyAction.setNull,
  )();
  TextColumn get courseTitle => text().nullable()();

  /// What the AI used outside the answers: to write the title and the
  /// summaries, and for the answers deleted when a question was edited.
  TextColumn get usage => text()
      .map(const AiUsageListConverter())
      .withDefault(const Constant('[]'))();

  @override
  Set<Column> get primaryKey => {id};
}

/// One message of a conversation, in a format that names no AI provider.
@DataClassName('MessageRow')
class Messages extends Table {
  TextColumn get id => text()();
  TextColumn get conversationId =>
      text().references(Conversations, #id, onDelete: KeyAction.cascade)();

  /// Order in the conversation, from 0. Not the date: the clock of the phone
  /// can go back.
  IntColumn get position => integer()();
  TextColumn get role => textEnum<ChatRole>()();

  /// Markdown + LaTeX. For an answer that did not end: what was received.
  TextColumn get content => text()();

  /// Paths inside the folder of the photos of the chat.
  TextColumn get photos => text()
      .map(const StringListConverter())
      .withDefault(const Constant('[]'))();

  /// How many photos were sent. More than [photos] after a backup is restored:
  /// it does not contain them, but the message must still say it had some.
  IntColumn get photoCount => integer().withDefault(const Constant(0))();

  DateTimeColumn get createdAt => dateTime()();

  /// Always complete for a question.
  TextColumn get state => textEnum<AnswerState>()();

  /// Why the answer failed; null unless [state] is failed.
  TextColumn get errorKind => textEnum<AiErrorKind>().nullable()();
  TextColumn get errorDetail => text().nullable()();

  /// One element per call to the AI: an answer can need several, and they are
  /// not always answered by the same model.
  TextColumn get usage => text()
      .map(const AiUsageListConverter())
      .withDefault(const Constant('[]'))();

  /// Summary, for the AI, of the conversation from its start to this message
  /// included. The last one of the conversation is the useful one.
  TextColumn get summary => text().nullable()();

  @override
  Set<Column> get primaryKey => {id};

  @override
  List<Set<Column>> get uniqueKeys => [
    {conversationId, position},
  ];
}

/// One document that the app gave to the AI for an answer.
@DataClassName('MessageDocumentRow')
class MessageDocuments extends Table {
  TextColumn get messageId =>
      text().references(Messages, #id, onDelete: KeyAction.cascade)();

  /// Order under the answer, from 0.
  IntColumn get position => integer()();

  /// null once the document is deleted.
  IntColumn get courseId => integer().nullable().references(
    Courses,
    #id,
    onDelete: KeyAction.setNull,
  )();

  /// Its title when it was used.
  TextColumn get title => text()();

  @override
  Set<Column> get primaryKey => {messageId, position};
}

/// What was exchanged with the provider, exactly as it wants it back. Never
/// needed to show a conversation, so it is apart from the messages. Rows are
/// only added, or all deleted to start a new history.
@DataClassName('ChatHistoryRow')
@TableIndex(name: 'chat_history_conversation_id', columns: {#conversationId})
@TableIndex(name: 'chat_history_message_id', columns: {#messageId})
class ChatHistory extends Table {
  /// Also the order.
  IntColumn get id => integer().autoIncrement()();
  TextColumn get conversationId =>
      text().references(Conversations, #id, onDelete: KeyAction.cascade)();

  /// The question or the answer it belongs to: asking for an answer again
  /// deletes the history of the first attempt. null for what comes from no
  /// message.
  TextColumn get messageId => text().nullable().references(
    Messages,
    #id,
    onDelete: KeyAction.cascade,
  )();

  TextColumn get provider => textEnum<AiProvider>()();
  TextColumn get model => text()();

  /// Only the service of [provider] can read it.
  TextColumn get content => text()();
}

/// The settings of the app: a single row, with one column per setting. The API
/// key is not here but in the encrypted storage (see AiSettingsStorage).
@DataClassName('SettingsRow')
class Settings extends Table {
  IntColumn get id => integer()();

  /// Maximum number of new cards per day.
  IntColumn get newCardsPerDay => integer()();

  @override
  Set<Column> get primaryKey => {id};
}

/// Saves a list of texts in one column, as JSON: ["a", "b"].
class StringListConverter extends TypeConverter<List<String>, String> {
  const StringListConverter();

  @override
  List<String> fromSql(String fromDb) =>
      (jsonDecode(fromDb) as List).cast<String>();

  @override
  String toSql(List<String> value) => jsonEncode(value);
}

/// Saves a list of AI calls in one column, as JSON.
///
/// The names of AiTask and the keys below are in the databases already on
/// phones: do not rename them.
class AiCallListConverter extends TypeConverter<List<AiCall>, String> {
  const AiCallListConverter();

  @override
  List<AiCall> fromSql(String fromDb) => [
    for (final call in (jsonDecode(fromDb) as List).cast<Map>())
      AiCall(
        task: AiTask.values.byName(call['task'] as String),
        model: call['model'] as String,
        inputTokens: call['inputTokens'] as int,
        outputTokens: call['outputTokens'] as int,
        duration: Duration(milliseconds: call['durationMs'] as int),
      ),
  ];

  @override
  String toSql(List<AiCall> value) => jsonEncode([
    for (final call in value)
      {
        'task': call.task.name,
        'model': call.model,
        'inputTokens': call.inputTokens,
        'outputTokens': call.outputTokens,
        'durationMs': call.duration.inMilliseconds,
      },
  ]);
}

/// Saves what several calls to the AI used in one column, as JSON.
///
/// The keys below are in the databases already on phones: do not rename them.
class AiUsageListConverter extends TypeConverter<List<AiUsage>, String> {
  const AiUsageListConverter();

  @override
  List<AiUsage> fromSql(String fromDb) => [
    for (final usage in (jsonDecode(fromDb) as List).cast<Map>())
      AiUsage(
        model: usage['model'] as String,
        inputTokens: usage['inputTokens'] as int,
        outputTokens: usage['outputTokens'] as int,
        cacheWriteTokens: usage['cacheWriteTokens'] as int,
        cacheReadTokens: usage['cacheReadTokens'] as int,
        // Added after the others: absent from the older rows.
        isEstimated: usage['isEstimated'] == true,
      ),
  ];

  @override
  String toSql(List<AiUsage> value) => jsonEncode([
    for (final usage in value)
      {
        'model': usage.model,
        'inputTokens': usage.inputTokens,
        'outputTokens': usage.outputTokens,
        'cacheWriteTokens': usage.cacheWriteTokens,
        'cacheReadTokens': usage.cacheReadTokens,
        if (usage.isEstimated) 'isEstimated': true,
      },
  ]);
}
