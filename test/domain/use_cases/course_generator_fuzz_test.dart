import 'dart:async';
import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:big_brain/data/repositories/generation_repository.dart';
import 'package:big_brain/domain/models/ai_exception.dart';
import 'package:big_brain/domain/models/ai_request.dart';
import 'package:big_brain/domain/models/generation.dart';
import 'package:big_brain/domain/use_cases/course_generator.dart';
import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_generation_background.dart';
import '../../helpers/test_app.dart';

// Random actions of the user, answers of the AI and restarts of the app, in any
// order, some of them before the previous one has finished its work.

const _seed = 20261228;
const _stories = 60;
const _actions = 40;

/// The cards in each usable answer.
const _cardCount = 3;

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  test('no call paid twice, no duplicate, nothing left running', () async {
    for (var story = 0; story < _stories; story++) {
      final world = _World(_seed + story);
      try {
        await world.play();
      } catch (_) {
        printOnFailure('seed ${_seed + story}\n${world.history.join('\n')}');
        rethrow;
      } finally {
        await world.app.db.close();
      }
    }
  });
}

/// A request that waits for its answer.
class _Call {
  _Call(this.step, this.launch);

  /// The step and what it works on, e.g. "review p3" or "cards c7".
  final String step;

  /// The launch of the app that asked. A closed app never gets its answer.
  final int launch;
  final answer = Completer<AiResponse>();
}

class _World {
  _World(int seed) : random = Random(seed);

  final Random random;
  final app = TestApp();
  final history = <String>[];

  late GenerationRepository repository;
  late CourseGenerator generator;
  late FakeGenerationBackground background;
  int launch = 0;
  int marks = 0;

  final calls = <_Call>[];

  /// The steps whose usable answer was received: never to be asked again,
  /// unless [forget] says so.
  final answered = <String>{};

  /// The calls that should not have been made. Checked in [check]: an error
  /// thrown to the generator would be saved like an error of the AI.
  final paidTwice = <String>[];

  /// The answers received by an open app: what must be counted.
  int billed = 0;

  /// The triggers that refuse to write, like a full phone.
  final full = <String>{};

  /// True once a call could not even be counted: it is lost if the app closes,
  /// or if its generation is given up.
  bool canLoseExpenses = false;

  T pick<T>(List<T> list) => list[random.nextInt(list.length)];

  List<_Call> get waiting => [
    for (final call in calls)
      if (call.launch == launch && !call.answer.isCompleted) call,
  ];

  void open() {
    launch++;
    final now = launch;
    background = FakeGenerationBackground();
    // New: nothing stays in memory.
    repository = GenerationRepository(
      db: app.db,
      files: app.files,
      courses: app.courses,
      cards: app.cards,
    );
    generator = CourseGenerator(
      generations: repository,
      loadPrompt: (_) async => '',
      background: background,
      ask: (request) {
        final call = _Call(_stepOf(request), now);
        if (waiting.any((other) => other.step == call.step)) {
          paidTwice.add('${call.step}, at the same time');
        }
        if (answered.contains(call.step)) paidTwice.add(call.step);
        calls.add(call);
        return call.answer.future;
      },
    );
    unawaited(generator.resumeInterrupted());
  }

  /// The mark of the pages is in their only byte, then in the text of the
  /// course.
  static String _stepOf(AiRequest request) => switch (request.task) {
    AiTask.course => 'course p${request.files.single.bytes.single}',
    _ => '${request.task.name} ${request.text.split(' ').last}',
  };

  static String _usableAnswer(String step) {
    final [task, mark] = step.split(' ');
    return switch (task) {
      'course' => '# Cours $mark',
      'review' => '{"fixes": []}',
      _ => jsonEncode({
        'cards': [
          for (var i = 0; i < _cardCount; i++)
            {
              'type': 'memorize',
              'context': '',
              'front': 'Question $i $mark',
              'back': 'Réponse',
              'flag': null,
            },
        ],
      }),
    };
  }

  Future<List<Generation>> generations() async => [
    for (final row in await app.db.select(app.db.generations).get())
      (await repository.getGeneration(row.id))!,
  ];

  Future<void> play() async {
    await app.subjects.addSubject('Dossier 0');
    open();
    for (var i = 0; i < _actions; i++) {
      await act();
      // Otherwise the next action comes in the middle of the work.
      if (random.nextInt(3) > 0) {
        await pumpEventQueue();
        await check();
      }
    }
    // The end: everything works, and the user tries again what stopped.
    history.add('end');
    await setFull(false);
    for (var turn = 0; turn < 200; turn++) {
      await pumpEventQueue();
      if (waiting.isNotEmpty) {
        reply(waiting.first, isUsable: true);
        continue;
      }
      final stopped = (await generations()).where((g) => g.error != null);
      if (stopped.isEmpty) break;
      unawaited(generator.retry(stopped.first.id));
    }
    await check();
    expect(await repository.getInterruptedIds(), isEmpty);
    expect(await repository.watchUnfinished().first, isEmpty);
    expect(background.log.last, 'progress {}');
  }

  void reply(_Call call, {required bool isUsable}) {
    history.add('  ${isUsable ? 'answer' : 'unusable answer'} to ${call.step}');
    billed++;
    if (isUsable) answered.add(call.step);
    call.answer.complete(
      AiResponse(
        text: isUsable ? _usableAnswer(call.step) : '',
        model: 'test',
        inputTokens: 1,
        outputTokens: 1,
      ),
    );
  }

  /// The answers and the cards are too long to be saved. [isVery]: even an
  /// error is.
  Future<void> setFull(bool value, {bool isVery = false}) async {
    for (final name in full) {
      await app.db.customStatement('DROP TRIGGER $name');
    }
    full.clear();
    if (!value) return;
    if (isVery) canLoseExpenses = true;
    for (final (name, event) in [
      if (isVery) ...[
        ('full_generations', 'UPDATE ON generations'),
        ('full_expenses', 'INSERT ON ai_expenses'),
      ] else
        (
          'full_answers',
          'UPDATE OF draft, review_json, cards_json ON generations',
        ),
      ('full_cards', 'INSERT ON cards'),
    ]) {
      await app.db.customStatement(
        'CREATE TRIGGER $name BEFORE $event '
        "BEGIN SELECT RAISE(ABORT, 'disk full'); END",
      );
      full.add(name);
    }
  }

  Future<void> act() async {
    final all = await generations();
    final unfinished = all.where((g) => g.courseId == null).toList();
    final courses = await app.db.select(app.db.courses).get();
    final folders = await app.db.select(app.db.subjects).get();
    final mark = ++marks;
    switch (random.nextInt(24)) {
      case 0:
        history.add('add folder');
        await app.subjects.addSubject('Dossier $mark');
      case 1 || 2:
        history.add('send pages p$mark');
        await generator.start(
          subjectId: pick(folders).id,
          files: [
            AiFile(AiFileType.jpeg, Uint8List.fromList([mark])),
          ],
        );
      case 3 || 4:
        history.add('add course c$mark');
        await app.courses.addCourse(
          subjectId: pick(folders).id,
          title: 'c$mark',
          content: 'Texte c$mark',
        );
      case 5 || 6 || 7 when courses.isNotEmpty:
        final course = pick(courses);
        final taps = 1 + random.nextInt(2);
        history.add('create the cards of course ${course.id}, $taps taps');
        final ids = await Future.wait([
          for (var i = 0; i < taps; i++) generator.startCards(course.id),
        ]);
        expect(ids.toSet(), hasLength(1));
      case 8 || 9 || 10 when unfinished.any((g) => g.error != null):
        final id = pick(unfinished.where((g) => g.error != null).toList()).id;
        final taps = 1 + random.nextInt(2);
        history.add('retry $id, $taps taps');
        for (var i = 0; i < taps; i++) {
          // Refused if the phone is very full: the error stays.
          unawaited(generator.retry(id).catchError((Object _) {}));
        }
      case 11 when unfinished.isNotEmpty:
        final generation = pick(unfinished);
        history.add('give up ${generation.id}');
        await repository.deleteGeneration(generation.id);
        // The cards of this course can be asked for again.
        final courseId = generation.cardsForCourseId;
        if (courseId != null) {
          final content = courses.firstWhere((c) => c.id == courseId).content;
          final step = 'cards ${content.split(' ').last}';
          answered.remove(step);
          // A new text: the late answer to the old call stays apart.
          await app.db.customStatement(
            "UPDATE courses SET content = 'Texte c$mark' WHERE id = $courseId",
          );
        }
      case 12 when courses.isNotEmpty:
        final id = pick(courses).id;
        history.add('delete course $id');
        await app.courses.deleteCourse(id);
      case 13 when folders.length > 1:
        final id = pick(folders).id;
        history.add('delete folder $id');
        await app.subjects.deleteSubject(id);
      case 14 when courses.isNotEmpty && full.isEmpty:
        history.add('move a course');
        await app.courses.moveCourse(pick(courses).id, pick(folders).id);
      case 15:
        final isVery = random.nextBool();
        history.add('phone full: ${full.isEmpty}, very: $isVery');
        await setFull(full.isEmpty, isVery: isVery);
      case 16:
        history.add('restart');
        // What was not saved is lost with the memory of the app.
        await pumpEventQueue();
        final rows = await generations();
        answered.removeWhere((step) => !_isSaved(step, rows, courses));
        open();
      case _ when waiting.isNotEmpty:
        final call = pick(waiting);
        switch (random.nextInt(6)) {
          case 0:
            history.add('  no network for ${call.step}');
            call.answer.completeError(const AiException(AiErrorKind.network));
          case 1:
            reply(call, isUsable: false);
          case _:
            reply(call, isUsable: true);
        }
    }
  }

  /// True if the answer to [step] is in the database, or no longer matters.
  static bool _isSaved(
    String step,
    List<Generation> generations,
    List<dynamic> courses,
  ) {
    final [task, mark] = step.split(' ');
    for (final generation in generations) {
      final isMine = generation.isCardsOnly
          ? courses.any(
              (c) =>
                  c.id == generation.cardsForCourseId &&
                  (c.content as String).split(' ').last == mark,
            )
          : generation.draft == '# Cours $mark';
      if (!isMine) continue;
      return switch (task) {
        'course' => true,
        'review' => generation.reviewJson != null,
        _ => generation.cardsJson != null,
      };
    }
    // A first answer never saved leaves no trace of its mark.
    return task != 'course';
  }

  /// To call when nothing moves any more, except the calls to the AI.
  Future<void> check() async {
    expect(paidTwice, isEmpty);
    final all = await generations();
    final courses = await app.db.select(app.db.courses).get();
    final cards = await app.db.select(app.db.cards).get();
    for (final course in courses) {
      final count = cards.where((card) => card.courseId == course.id).length;
      final makers = all.where((g) => g.courseId == course.id);
      expect(makers.length, lessThanOrEqualTo(1));
      // Given up at the very end, a generation leaves its cards without it.
      expect(
        count,
        makers.isEmpty ? anyOf(0, _cardCount) : _cardCount,
        reason: course.title,
      );
      final waitingFor = all.where(
        (g) => g.cardsForCourseId == course.id && g.courseId == null,
      );
      expect(waitingFor.length, lessThanOrEqualTo(1));
    }
    // A course written from pages exists once.
    final written = [
      for (final course in courses)
        if (course.content.startsWith('# Cours ')) course.content,
    ];
    expect(written.toSet(), hasLength(written.length));

    // Everything billed is counted, and only once.
    final expenses = await app.db.select(app.db.aiExpenses).get();
    expect(
      expenses.length,
      canLoseExpenses ? lessThanOrEqualTo(billed) : billed,
    );

    // The service runs exactly as long as there is a call.
    final log = background.log;
    if (log.isNotEmpty) {
      final last = log.lastWhere((line) => line.startsWith('progress'));
      expect(last == 'progress {}', waiting.isEmpty, reason: last);
    }
    // What looks in progress really is.
    final running = all.where((g) => g.courseId == null && g.error == null);
    if (running.isNotEmpty) expect(waiting, isNotEmpty);
    final announced = [
      for (final line in log)
        if (line.contains('ready ')) line.split(' ready ').last,
    ];
    expect(announced.toSet(), hasLength(announced.length));
  }
}
