import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

/// The largest image that recent Claude models look at (platform.claude.com,
/// "Vision" page, December 2026): 2576 pixels on the long side and 4784
/// squares of 28 x 28 pixels. Anything bigger is shrunk by the API, so sending
/// it would only be slower.
const _maxSide = 2576;

/// A little under 4784 x 28 x 28: the squares on the edges count as whole.
const _maxPixels = 3600000;

/// The size to give to a photo: same proportions, never enlarged.
({int width, int height}) shrunkSize(int width, int height) {
  final scale = [
    1.0,
    _maxSide / max(width, height),
    sqrt(_maxPixels / (width * height)),
  ].reduce(min);
  return (
    width: max(1, (width * scale).floor()),
    height: max(1, (height * scale).floor()),
  );
}

/// Turns any photo that Android can read (JPEG, PNG, WebP, HEIC...) into a
/// JPEG of the right size, turned the right way up.
///
/// Throws an Exception if [bytes] is not a readable image.
Future<Uint8List> shrinkPhoto(Uint8List bytes) async {
  // Reading and shrinking: done by Flutter's engine, outside the thread that
  // draws the screen. It also follows the rotation noted by the camera.
  final buffer = await ui.ImmutableBuffer.fromUint8List(bytes);
  final codec = await ui.instantiateImageCodecWithSize(
    buffer,
    getTargetSize: (width, height) {
      final size = shrunkSize(width, height);
      return ui.TargetImageSize(width: size.width, height: size.height);
    },
  );
  final ui.Image image;
  try {
    image = (await codec.getNextFrame()).image;
  } finally {
    codec.dispose();
  }
  final ByteData? pixels;
  final (width, height) = (image.width, image.height);
  try {
    pixels = await image.toByteData();
  } finally {
    image.dispose();
  }
  if (pixels == null) throw const FormatException('Unreadable image.');
  // The engine cannot write JPEG: the image package does it, in Dart. compute
  // runs it in an isolate (a separate thread); otherwise the app would freeze
  // for each photo.
  return compute(_encodeJpeg, (
    pixels: pixels.buffer.asUint8List(),
    width: width,
    height: height,
  ));
}

Uint8List _encodeJpeg(({Uint8List pixels, int width, int height}) photo) {
  final pixels = photo.pixels;
  // JPEG has no transparency. Without this white background, a transparent
  // page of a note-taking app would become black on black.
  for (var i = 0; i < pixels.length; i += 4) {
    final missing = 255 - pixels[i + 3];
    if (missing == 0) continue;
    pixels[i] += missing;
    pixels[i + 1] += missing;
    pixels[i + 2] += missing;
  }
  return img.encodeJpg(
    img.Image.fromBytes(
      width: photo.width,
      height: photo.height,
      bytes: pixels.buffer,
      bytesOffset: pixels.offsetInBytes,
      numChannels: 4,
    ),
    // Light compression: handwriting must stay sharp.
    quality: 85,
  );
}
