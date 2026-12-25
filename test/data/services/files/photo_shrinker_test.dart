import 'dart:typed_data';

import 'package:big_brain/data/services/files/photo_shrinker.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('shrunkSize stays within the limits of the API', () {
    expect(shrunkSize(800, 600), (width: 800, height: 600));
    for (final (width, height) in [
      (4000, 3000),
      (3000, 4000),
      (4080, 3060),
      (12000, 9000),
      (6000, 1000),
      (2576, 2576),
      (1, 9000),
    ]) {
      final size = shrunkSize(width, height);
      expect(size.width, inInclusiveRange(1, 2576));
      expect(size.height, inInclusiveRange(1, 2576));
      final squares = (size.width / 28).ceil() * (size.height / 28).ceil();
      expect(squares, lessThanOrEqualTo(4784), reason: '$width x $height');
      if (width > 1) {
        expect(size.width / size.height, closeTo(width / height, 0.02));
      }
    }
  });

  test('a big photo becomes a smaller JPEG', () async {
    final photo = img.encodeJpg(img.Image(width: 4000, height: 3000));
    final result = await shrinkPhoto(photo);
    expect(result.take(2), [0xFF, 0xD8]); // Start of any JPEG.
    final image = img.decodeJpg(result)!;
    expect((image.width, image.height), (2190, 1643));
  });

  test('a photo taken sideways is turned the right way up', () async {
    // Stored lying down, red on the left, with the note "turn it a quarter
    // turn clockwise" (orientation 6): this is what phones do.
    final photo = img.Image(width: 400, height: 200);
    img.fill(photo, color: img.ColorRgb8(0, 0, 255));
    img.fillRect(
      photo,
      x1: 0,
      y1: 0,
      x2: 199,
      y2: 199,
      color: img.ColorRgb8(255, 0, 0),
    );
    photo.exif.imageIfd.orientation = 6;
    final image = img.decodeJpg(await shrinkPhoto(img.encodeJpg(photo)))!;
    expect((image.width, image.height), (200, 400));
    expect(image.exif.imageIfd.orientation ?? 1, 1); // Not turned twice.
    expect(image.getPixel(100, 50).r, greaterThan(200)); // Red at the top.
    expect(image.getPixel(100, 350).b, greaterThan(200));
  });

  test('a transparent background becomes white', () async {
    final page = img.Image(width: 40, height: 40, numChannels: 4);
    final image = img.decodeJpg(await shrinkPhoto(img.encodePng(page)))!;
    expect(image.getPixel(20, 20).r, greaterThan(250));
  });

  test('a file that is not an image is refused', () {
    expect(shrinkPhoto(Uint8List.fromList([1, 2, 3])), throwsException);
  });
}
