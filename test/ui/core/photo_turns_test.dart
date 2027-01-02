import 'dart:async';
import 'dart:typed_data';

import 'package:big_brain/domain/models/ai_request.dart';
import 'package:big_brain/ui/core/photo_turns.dart';
import 'package:flutter_test/flutter_test.dart';

AiFile _photo() => AiFile(AiFileType.jpeg, Uint8List(1));

void main() {
  late List<AiFile> photos;
  late List<Completer<void>> steps;
  late PhotoTurns turns;

  setUp(() {
    photos = [_photo(), _photo()];
    steps = [];
    turns = PhotoTurns(
      turnPhoto: (photo, count) async {
        final step = Completer<void>();
        steps.add(step);
        await step.future;
        return TurnedPhoto(
          photo.type,
          photo.bytes,
          original: photo.original,
          quarterTurns: (photo.quarterTurns + count) % 4,
        );
      },
      photos: () => photos,
      onTurned: (turned) => photos = replacePhoto(photos, turned),
      onChanged: () {},
    );
  });

  Future<void> finish(int step) async {
    steps[step].complete();
    await pumpEventQueue();
  }

  List<int> done() => [for (final photo in photos) photo.quarterTurns];

  test('quick taps all count, even on a photo drawn before its turn', () async {
    final drawn = photos.first;
    unawaited(turns.turn(drawn));
    unawaited(turns.turn(drawn));
    unawaited(turns.turn(drawn));
    expect(turns.shownTurns(photos.first), 3);
    expect(turns.isTurning, isTrue);
    await finish(0);
    expect(done(), [1, 0]);
    expect(turns.shownTurns(photos.first), 3, reason: 'never goes back');
    unawaited(turns.turn(drawn));
    await finish(1);
    await finish(2);
    expect(done(), [0, 0]);
    expect(turns.isTurning, isFalse);
    expect(steps, hasLength(3));
  });

  test('a photo moved while it turns keeps its turn', () async {
    final [first, second] = photos;
    unawaited(turns.turn(first));
    unawaited(turns.turn(second));
    expect(steps, hasLength(1), reason: 'one at a time');
    photos = [second, first];
    await finish(0);
    expect(done(), [0, 1]);
    await finish(1);
    expect(done(), [1, 1]);
  });

  test('a photo removed while it turns does not come back', () async {
    final [first, second] = photos;
    unawaited(turns.turn(first));
    turns.forget(first);
    photos = [second];
    expect(turns.isTurning, isFalse);
    // Asked before the end of the turn that is no longer wanted.
    unawaited(turns.turn(second));
    await finish(0);
    expect(photos, [second]);
    await finish(1);
    expect(done(), [1]);
    expect(await turns.turn(first), isNull);
    expect(turns.isTurning, isFalse);
  });

  test('a photo that left while it waited is not an error', () async {
    final result = turns.turn(photos.first);
    unawaited(turns.turn(photos.last));
    photos = [photos.first];
    await finish(0);
    expect(await result, isNull);
    expect(done(), [1]);
    expect(turns.isTurning, isFalse);
  });

  test('after a failure, the photo is shown as it will be sent', () async {
    final result = turns.turn(photos.first);
    unawaited(turns.turn(photos.last));
    steps[0].completeError(const FormatException());
    await pumpEventQueue();
    expect(turns.shownTurns(photos.first), 0);
    await finish(1);
    expect(await result, 'Impossible de pivoter cette photo.');
    expect(done(), [0, 1]);
    expect(turns.isTurning, isFalse);
  });

  test('closing the screen stops everything', () async {
    unawaited(turns.turn(photos.first));
    unawaited(turns.turn(photos.last));
    turns.close();
    await finish(0);
    expect(steps, hasLength(1));
    expect(done(), [0, 0]);
  });
}
