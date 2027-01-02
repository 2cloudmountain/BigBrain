import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

/// Turns the pixels of a photo by [quarterTurns] clockwise and writes them as
/// a JPEG, outside the thread that draws the screen.
///
/// Throws an Exception if [bytes] is not a readable image.
Future<Uint8List> turnJpeg(Uint8List bytes, int quarterTurns) =>
    compute(_turn, (bytes: bytes, quarterTurns: quarterTurns));

Uint8List _turn(({Uint8List bytes, int quarterTurns}) photo) {
  final image = img.decodeImage(photo.bytes);
  if (image == null) throw const FormatException('Unreadable image.');
  return img.encodeJpg(
    // bakeOrientation: a rotation noted in the file would be added to ours.
    img.copyRotate(img.bakeOrientation(image), angle: 90 * photo.quarterTurns),
    // A little more than the first time (see shrinkPhoto): it is the second
    // compression of the same picture.
    quality: 90,
  );
}
