import 'dart:typed_data';

import 'package:big_brain/data/repositories/page_repository.dart';
import 'package:big_brain/data/services/files/photo_turner.dart';
import 'package:big_brain/domain/models/ai_request.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

import '../../../helpers/test_files.dart';

/// Landscape, with another color in each corner: red, green, blue and white,
/// clockwise from the top left.
Uint8List _photo() {
  final image = img.Image(width: 64, height: 32);
  for (final pixel in image) {
    final isLeft = pixel.x < 32;
    final isTop = pixel.y < 16;
    pixel.setRgb(isLeft ? 255 : 0, isLeft == isTop ? 0 : 255, isTop ? 0 : 255);
    if (!isTop) pixel.setRgb(isLeft ? 255 : 0, isLeft ? 255 : 0, 255);
  }
  return img.encodeJpg(image, quality: 100);
}

/// The size, then the colors of the corners, clockwise from the top left.
String _describe(Uint8List bytes) {
  final image = img.decodeJpg(bytes)!;
  String colorAt(int x, int y) {
    final pixel = image.getPixel(x, y);
    return [
      pixel.r,
      pixel.g,
      pixel.b,
    ].map((value) => value > 127 ? '1' : '0').join();
  }

  final (right, bottom) = (image.width - 5, image.height - 5);
  final corners = [
    colorAt(4, 4),
    colorAt(right, 4),
    colorAt(right, bottom),
    colorAt(4, bottom),
  ];
  const names = {'100': 'red', '010': 'green', '001': 'blue', '111': 'white'};
  return '${image.width}x${image.height} '
      '${corners.map((color) => names[color] ?? color).join(' ')}';
}

void main() {
  final pages = PageRepository(FakePagePicker());

  test('turnJpeg really moves the pixels, clockwise', () async {
    final photo = _photo();
    expect(_describe(photo), '64x32 red green blue white');
    expect(_describe(await turnJpeg(photo, 1)), '32x64 white red green blue');
    expect(_describe(await turnJpeg(photo, 2)), '64x32 blue white red green');
    expect(_describe(await turnJpeg(photo, 3)), '32x64 green blue white red');
  });

  test('a rotation noted in the file is not added to ours', () async {
    final image = img.decodeJpg(_photo())!..exif.imageIfd.orientation = 6;
    final turned = await turnJpeg(img.encodeJpg(image), 1);
    expect(_describe(turned), '64x32 blue white red green');
    expect(img.decodeJpg(turned)!.exif.imageIfd.orientation ?? 1, 1);
  });

  test('a file that is not an image is refused', () {
    expect(turnJpeg(Uint8List.fromList([1, 2, 3]), 1), throwsA(anything));
  });

  test('turnPhoto starts from the original each time', () async {
    final original = AiFile(AiFileType.jpeg, _photo());
    AiFile photo = original;
    for (var turns = 1; turns <= 3; turns++) {
      photo = await pages.turnPhoto(photo, 1);
      expect(photo.quarterTurns, turns);
      expect(photo.original, same(original));
      // Exactly as if it had been turned only once.
      expect(photo.bytes, await turnJpeg(original.bytes, turns));
    }
    // Four turns: the same bytes as before, nothing was lost.
    expect(await pages.turnPhoto(photo, 1), same(original));
    expect(await pages.turnPhoto(photo, 4), same(photo));
  });
}
