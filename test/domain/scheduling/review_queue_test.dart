import 'package:big_brain/domain/models/card.dart';
import 'package:big_brain/domain/models/card_flag.dart';
import 'package:big_brain/domain/models/card_phase.dart';
import 'package:big_brain/domain/models/card_type.dart';
import 'package:big_brain/domain/models/review_state.dart';
import 'package:big_brain/domain/scheduling/review_queue.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime(2026, 12, 21, 10);
  late ReviewQueue queue;
  setUp(() => queue = ReviewQueue());

  Card card(int id, CardPhase phase, [DateTime? dueAt]) => Card(
    id: id,
    courseId: 1,
    type: CardType.memorize,
    context: '',
    front: '',
    back: '',
    flag: CardFlag.none,
    suspended: false,
    reviewState: ReviewState(phase: phase, dueAt: (dueAt ?? now).toUtc()),
  );

  DateTime inMinutes(int minutes) => now.add(Duration(minutes: minutes));

  Card step(int id, int minutes) =>
      card(id, CardPhase.learning, inMinutes(minutes));

  /// Shows and removes every card, without moving the clock.
  List<int> drain() {
    final ids = <int>[];
    while (queue.current != null) {
      ids.add(queue.current!.id);
      queue
        ..remove(queue.current!.id)
        ..showNext(now);
    }
    return ids;
  }

  test('a step whose delay is over, then the rest, then the steps to come', () {
    queue.fill(
      due: [step(1, 8), card(2, CardPhase.review), step(3, -1)],
      fresh: [card(4, CardPhase.newCard)],
      now: now,
    );
    expect(queue.length, 4);
    expect(drain(), [3, 2, 4, 1]);
  });

  test('not more than 20 minutes ahead', () {
    queue.fill(due: [step(1, 21)], fresh: [], now: now);
    expect(queue.current, isNull);
    queue.showNext(inMinutes(1));
    expect(queue.current!.id, 1);
  });

  test('the card on screen does not change by itself', () {
    queue.fill(
      due: [card(1, CardPhase.review), step(2, 1)],
      fresh: [],
      now: now,
    );
    expect(queue.current!.id, 1);
    queue.add(step(3, -5));
    expect(queue.current!.id, 1);
    queue.showNext(inMinutes(2));
    expect(queue.current!.id, 3);
  });

  test('with only steps left, not the same card twice in a row', () {
    queue.fill(due: [step(1, 1), step(2, 9)], fresh: [], now: now);
    queue
      ..remove(1)
      ..addAnswered(step(1, 1), now)
      ..showNext(now);
    expect(queue.current!.id, 2);
    // Alone, it comes back at once.
    queue
      ..remove(2)
      ..showNext(now);
    expect(queue.current!.id, 1);
  });

  test('new cards are spread among the others', () {
    queue.fill(
      due: [for (var i = 1; i <= 6; i++) card(i, CardPhase.review)],
      fresh: [for (var i = 11; i <= 12; i++) card(i, CardPhase.newCard)],
      now: now,
    );
    final ids = drain();
    expect(ids.indexed.where((e) => e.$2 > 10).map((e) => e.$1), [2, 5]);
    expect(ids.where((id) => id > 10), [11, 12]);
  });

  test('the oldest day first, in an order which is random but stable', () {
    List<Card> due() => [
      for (var i = 1; i <= 20; i++)
        card(i, CardPhase.review, DateTime(2026, 12, i <= 10 ? 20 : 19, 12)),
    ];
    queue.fill(due: due(), fresh: [], now: now);
    final ids = drain();
    expect(ids.take(10), everyElement(greaterThan(10)));
    expect(ids, isNot([...ids]..sort()));
    queue.fill(due: due(), fresh: [], now: inMinutes(60));
    expect(drain(), ids);
  });

  test('showAgain keeps the card that was on screen', () {
    queue.fill(
      due: [],
      fresh: [card(1, CardPhase.newCard), card(2, CardPhase.newCard)],
      now: now,
    );
    queue
      ..remove(1)
      ..addAnswered(step(1, 10), now)
      ..showNext(now);
    expect(queue.current!.id, 2);
    queue.showAgain(card(1, CardPhase.newCard));
    expect(queue.length, 2);
    expect(drain(), [1, 2]);
  });
}
