import 'dart:collection';
import 'dart:math' as math;

import '../models/card.dart';
import 'review_day.dart';

/// The cards of a review session, and which one to show next, like Anki:
///
/// 1. a card in its steps whose delay is over;
/// 2. else a known card or a new one;
/// 3. else a card in its steps, up to [learnAhead] before its time.
class ReviewQueue {
  /// When nothing else is left, waiting a few minutes would be useless.
  static const learnAhead = Duration(minutes: 20);

  final Queue<Card> _main = Queue<Card>();

  /// Cards in their learning or relearning steps, the first to show first.
  final List<({Card card, DateTime showAt})> _inSteps = [];

  Card? _current;

  /// The card on screen, or null if there is nothing to show. It only changes
  /// when a method below says so, never because time passes.
  Card? get current => _current;

  /// Number of cards left, including the current one.
  int get length => _main.length + _inSteps.length;

  /// Replaces everything: [due] cards (known or in their steps) and [fresh]
  /// ones, never answered.
  void fill({
    required List<Card> due,
    required List<Card> fresh,
    required DateTime now,
  }) {
    _main.clear();
    _inSteps.clear();
    for (final card in due) {
      if (card.reviewState.phase.hasSteps) add(card);
    }
    _main.addAll(
      _mix(
        _shuffleEachDay([
          for (final card in due)
            if (!card.reviewState.phase.hasSteps) card,
        ], ReviewDay.of(now)),
        fresh,
      ),
    );
    showNext(now);
  }

  /// Puts [card] in the queue, unless it is already there.
  void add(Card card) {
    if (find(card.id) != null) return;
    if (card.reviewState.phase.hasSteps) {
      _addInSteps(card, card.reviewState.dueAt);
    } else {
      _main.addLast(card);
    }
  }

  /// Puts back a card just answered, which has steps left.
  void addAnswered(Card card, DateTime now) {
    var showAt = card.reviewState.dueAt;
    if (_main.isEmpty && _inSteps.isNotEmpty) {
      // Only such cards are left. Without this, a short delay would show the
      // same card again at once, although another one is ready.
      final next = _inSteps.first.showAt;
      if (next.isAfter(showAt) && !next.isAfter(now.add(learnAhead))) {
        showAt = next;
      }
    }
    _addInSteps(card, showAt);
  }

  /// Shows [card] again, with the state it has here. The card that was on
  /// screen stays in the queue.
  void showAgain(Card card) {
    remove(card.id);
    if (card.reviewState.phase.hasSteps) {
      _addInSteps(card, card.reviewState.dueAt);
    } else {
      _main.addFirst(card);
    }
    _current = card;
  }

  /// Replaces every card by [update] of this card, which must keep its id and
  /// its review state: the order and the card on screen stay the same.
  void updateCards(Card Function(Card card) update) {
    final main = _main.map(update).toList();
    _main
      ..clear()
      ..addAll(main);
    for (final (i, entry) in _inSteps.indexed) {
      _inSteps[i] = (card: update(entry.card), showAt: entry.showAt);
    }
    final current = _current;
    if (current != null) _current = update(current);
  }

  void remove(int cardId) {
    _main.removeWhere((card) => card.id == cardId);
    _inSteps.removeWhere((entry) => entry.card.id == cardId);
    if (_current?.id == cardId) _current = null;
  }

  /// Chooses the next card to show.
  void showNext(DateTime now) {
    final waiting = _inSteps.firstOrNull;
    if (waiting != null && !waiting.showAt.isAfter(now)) {
      _current = waiting.card;
    } else if (_main.isNotEmpty) {
      _current = _main.first;
    } else if (waiting != null &&
        !waiting.showAt.isAfter(now.add(learnAhead))) {
      _current = waiting.card;
    } else {
      _current = null;
    }
  }

  /// The card with this id, or null if it is not in the queue.
  Card? find(int cardId) => _main
      .followedBy(_inSteps.map((entry) => entry.card))
      .where((card) => card.id == cardId)
      .firstOrNull;

  /// After the cards to show at the same time.
  void _addInSteps(Card card, DateTime showAt) {
    final after = _inSteps.indexWhere((e) => e.showAt.isAfter(showAt));
    _inSteps.insert(after == -1 ? _inSteps.length : after, (
      card: card,
      showAt: showAt,
    ));
  }

  /// The oldest days first, in a random order inside each day. The order stays
  /// the same all [today], even if the session is closed and opened again.
  static List<Card> _shuffleEachDay(List<Card> cards, ReviewDay today) {
    final seed = today.start.millisecondsSinceEpoch;
    final entries = [
      for (final card in cards)
        (
          card: card,
          day: ReviewDay.of(card.reviewState.dueAt).start,
          order: math.Random(seed + card.id * 1000003).nextDouble(),
        ),
    ];
    entries.sort((a, b) {
      final byDay = a.day.compareTo(b.day);
      return byDay != 0 ? byDay : a.order.compareTo(b.order);
    });
    return [for (final entry in entries) entry.card];
  }

  /// Spreads the [fresh] cards evenly among the [known] ones, without changing
  /// the order of either list.
  static List<Card> _mix(List<Card> known, List<Card> fresh) {
    final mixed = <Card>[];
    var k = 0;
    var f = 0;
    while (k < known.length || f < fresh.length) {
      // Compares how far each list would be: (k + 1) / (known.length + 1) and
      // (f + 1) / (fresh.length + 1), without dividing.
      final knownFirst =
          (k + 1) * (fresh.length + 1) <= (f + 1) * (known.length + 1);
      if (f == fresh.length || (k < known.length && knownFirst)) {
        mixed.add(known[k++]);
      } else {
        mixed.add(fresh[f++]);
      }
    }
    return mixed;
  }
}
