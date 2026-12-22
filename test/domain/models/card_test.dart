import 'package:flutter_test/flutter_test.dart';
import 'package:big_brain/domain/models/card.dart';
import 'package:big_brain/domain/models/card_flag.dart';
import 'package:big_brain/domain/models/card_type.dart';
import 'package:big_brain/domain/models/review_state.dart';

void main() {
  final initialState = ReviewState(
    repetitions: 0,
    intervalDays: 0,
    easeFactor: 2.5,
    dueAt: DateTime.utc(2026, 12, 21),
  );

  final sampleCard = Card(
    id: 1,
    courseId: 2,
    type: CardType.memorize,
    context: 'Groupes – noyau',
    front: 'Question',
    back: 'Réponse',
    flag: CardFlag.none,
    suspended: false,
    reviewState: initialState,
  );

  test('copyWith keeps every field when called with no arguments', () {
    final copy = sampleCard.copyWith();

    expect(copy.id, sampleCard.id);
    expect(copy.courseId, sampleCard.courseId);
    expect(copy.type, sampleCard.type);
    expect(copy.context, sampleCard.context);
    expect(copy.front, sampleCard.front);
    expect(copy.back, sampleCard.back);
    expect(copy.flag, sampleCard.flag);
    expect(copy.suspended, sampleCard.suspended);
    expect(copy.reviewState, sampleCard.reviewState);
  });

  test('copyWith replaces only the provided fields', () {
    final nextState = initialState.copyWith(
      repetitions: 1,
      intervalDays: 1,
      dueAt: DateTime.utc(2026, 12, 22),
    );
    final updated = sampleCard.copyWith(
      suspended: true,
      flag: CardFlag.extra,
      reviewState: nextState,
    );

    expect(updated.id, sampleCard.id);
    expect(updated.courseId, sampleCard.courseId);
    expect(updated.type, sampleCard.type);
    expect(updated.context, sampleCard.context);
    expect(updated.front, sampleCard.front);
    expect(updated.back, sampleCard.back);
    expect(updated.flag, CardFlag.extra);
    expect(updated.suspended, isTrue);
    expect(updated.reviewState, nextState);
  });
}
