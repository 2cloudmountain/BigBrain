import 'dart:async';

import 'package:big_brain/data/repositories/page_repository.dart';
import 'package:big_brain/data/services/files/photo_orientation.dart';
import 'package:big_brain/data/services/files/photo_orienter.dart';
import 'package:big_brain/data/services/files/photo_shrinker.dart';
import 'package:big_brain/data/services/files/photo_turner.dart';
import 'package:big_brain/data/services/files/text_reader.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:image_picker/image_picker.dart' show XFile;

import '../../../helpers/test_files.dart';

/// Finds a page of text when the red side of the picture is at the top.
class _FakeReader implements TextReader {
  _FakeReader({this.onRead});

  /// Called before each answer: it can throw, or wait.
  final Future<void> Function()? onRead;
  final sizes = <(int, int)>[];
  int closeCount = 0;

  @override
  Future<List<ReadLine>> read(PhotoPixels picture) async {
    sizes.add((picture.width, picture.height));
    await onRead?.call();
    // The middle of the top side.
    final top = (3 * picture.width + picture.width ~/ 2) * 4;
    final isUpright =
        picture.pixels[top] > 200 && picture.pixels[top + 2] < 100;
    if (!isUpright) return const [];
    return [
      for (var i = 0; i < 4; i++)
        ReadLine([
          for (final word in 'toute suite croissante majorée'.split(' '))
            ReadWord(word, confidence: 0.9),
        ], angle: 1),
    ];
  }

  @override
  Future<void> close() async => closeCount++;
}

/// Red at the top, blue below.
Uint8List _page({int width = 300, int height = 400}) {
  final image = img.Image(width: width, height: height);
  img.fill(image, color: img.ColorRgb8(0, 0, 255));
  img.fillRect(
    image,
    x1: 0,
    y1: 0,
    x2: width - 1,
    y2: height ~/ 4,
    color: img.ColorRgb8(255, 0, 0),
  );
  return img.encodeJpg(image);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('turnPixels: a quarter turn clockwise, four give the original', () {
    final picture = (
      pixels: Uint8List.fromList([for (var i = 0; i < 6 * 4; i++) i]),
      width: 3,
      height: 2,
    );
    List<int> firsts(PhotoPixels picture) => [
      for (var i = 0; i < picture.pixels.length; i += 4) picture.pixels[i] ~/ 4,
    ];
    // 0 1 2        3 0
    // 3 4 5   ->   4 1
    //              5 2
    var turned = turnPixels(picture);
    expect((turned.width, turned.height), (2, 3));
    expect(firsts(turned), [3, 0, 4, 1, 5, 2]);
    for (var i = 0; i < 3; i++) {
      turned = turnPixels(turned);
    }
    expect((turned.width, turned.height), (3, 2));
    expect(turned.pixels, picture.pixels);
  });

  test('each orientation is found, on a reduced copy', () async {
    final upright = _page(width: 1500, height: 2000);
    for (final (turnsMade, expected) in [(0, 0), (1, 3), (2, 2), (3, 1)]) {
      final photo = turnsMade == 0
          ? upright
          : await turnJpeg(upright, turnsMade);
      final reader = _FakeReader();
      expect(
        await PhotoOrienter(() => reader).findQuarterTurns(photo),
        expected,
      );
      expect(reader.closeCount, 1);
      // Already right: read only once.
      expect(reader.sizes, hasLength(turnsMade == 0 ? 1 : 4));
      expect(
        reader.sizes.first,
        turnsMade.isEven ? (1200, 1600) : (1600, 1200),
      );
    }
  });

  test('any failure leaves the photo as it is', () async {
    final photo = await turnJpeg(_page(), 2);
    final failing = _FakeReader(
      onRead: () async => throw MissingPluginException(),
    );
    expect(await PhotoOrienter(() => failing).findQuarterTurns(photo), 0);
    expect(failing.closeCount, 1);

    expect(
      await PhotoOrienter(() => throw StateError('no reader'))
          .findQuarterTurns(photo),
      0,
    );
    final unused = _FakeReader();
    expect(await PhotoOrienter(() => unused).findQuarterTurns(Uint8List(3)), 0);
    expect(unused.closeCount, 1);
    expect(
      await const PhotoOrienter(NoTextReader.new).findQuarterTurns(photo),
      0,
    );
  });

  test('too slow: the photo stays, and nothing more is read', () async {
    final photo = await turnJpeg(_page(), 2);
    final gate = Completer<void>();
    final slow = _FakeReader(onRead: () => gate.future);
    final orienter = PhotoOrienter(
      () => slow,
      timeout: const Duration(milliseconds: 300),
    );
    expect(await orienter.findQuarterTurns(photo), 0);
    expect(slow.closeCount, 1);
    gate.complete();
    await pumpEventQueue();
    expect(slow.sizes.length, lessThanOrEqualTo(1));
  });

  group('preparePhoto', () {
    XFile file(Uint8List bytes) => XFile.fromData(bytes);

    test('gives a photo really turned, that can be turned again', () async {
      final pages = PageRepository(
        FakePagePicker(),
        orienter: PhotoOrienter(_FakeReader.new),
      );
      final photo = await pages.preparePhoto(file(await turnJpeg(_page(), 1)));
      expect(photo.quarterTurns, 3);
      final image = img.decodeJpg(photo.bytes)!;
      expect((image.width, image.height), (300, 400));
      expect(image.getPixel(150, 10).r, greaterThan(200));
      // By hand, to the photo as the phone took it: no quality is lost.
      expect(await pages.turnPhoto(photo, 1), same(photo.original));
    });

    test('keeps a right photo, and one that cannot be turned', () async {
      final right = await PageRepository(
        FakePagePicker(),
        orienter: PhotoOrienter(_FakeReader.new),
      ).preparePhoto(file(_page()));
      expect(right.quarterTurns, 0);

      final failing = await PageRepository(
        FakePagePicker(),
        orienter: PhotoOrienter(_FakeReader.new),
        turn: (bytes, turns) async => throw const FormatException(),
      ).preparePhoto(file(await turnJpeg(_page(), 2)));
      expect(failing.quarterTurns, 0);
      expect(img.decodeJpg(failing.bytes), isNotNull);
    });
  });

  group('MlKitTextReader', () {
    const channel = MethodChannel('google_mlkit_text_recognizer');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final picture = (pixels: Uint8List(2 * 4), width: 2, height: 1);
    tearDown(() => messenger.setMockMethodCallHandler(channel, null));

    test('sends the pixels, keeps angles and confidences, closes', () async {
      final calls = <MethodCall>[];
      const rect = {'left': 0, 'top': 0, 'right': 1, 'bottom': 1};
      Map<String, Object?> part(String text, double? confidence) => {
        'text': text,
        'rect': rect,
        'points': <Object>[],
        'recognizedLanguages': ['fr'],
        'confidence': confidence,
        'angle': -179.5,
      };
      messenger.setMockMethodCallHandler(channel, (call) async {
        calls.add(call);
        if (call.method != 'vision#startTextRecognizer') return null;
        return {
          'text': 'Une suite',
          'blocks': [
            {
              ...part('Une suite', null),
              'lines': [
                {
                  ...part('Une suite', 0.8),
                  'elements': [
                    {...part('Une', 0.75), 'symbols': <Object>[]},
                    {...part('suite', null), 'symbols': <Object>[]},
                  ],
                },
              ],
            },
          ],
        };
      });
      final reader = MlKitTextReader();
      final line = (await reader.read(picture)).single;
      expect(line.angle, -179.5);
      expect(line.words.map((word) => (word.text, word.confidence)), [
        ('Une', 0.75),
        ('suite', null),
      ]);
      final image = (calls.single.arguments as Map)['imageData'] as Map;
      expect(image['type'], 'bitmap');
      expect(image['bitmapData'], picture.pixels);
      expect((image['metadata'] as Map)['width'], 2);

      await reader.close();
      expect(calls.last.method, 'vision#closeTextRecognizer');
      await expectLater(reader.read(picture), throwsStateError);
      expect(calls, hasLength(2));
    });

    test('without the plugin, the photo is left as it is', () async {
      expect(
        await PhotoOrienter(MlKitTextReader.new).findQuarterTurns(_page()),
        0,
      );
    });
  });
}
