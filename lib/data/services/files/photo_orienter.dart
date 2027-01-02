import 'dart:async';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show compute, debugPrint;

import 'photo_orientation.dart';
import 'photo_shrinker.dart';
import 'text_reader.dart';

/// Long side of the copy to read. ML Kit wants letters of 16 pixels: about the
/// small letters of a handwritten page at this size.
const _readSide = 1600;

/// Finds which way up a photo is, from its text. A phone held flat above a
/// sheet often notes a wrong rotation.
class PhotoOrienter {
  const PhotoOrienter(
    this._openReader, {
    this._timeout = const Duration(seconds: 6),
    this._readPixels = _readReduced,
    this._turnPixels = _turnInBackground,
  });

  final TextReader Function() _openReader;

  /// For the whole photo. After it, the photo stays as it is.
  final Duration _timeout;
  final Future<PhotoPixels> Function(Uint8List photo) _readPixels;
  final Future<PhotoPixels> Function(PhotoPixels picture) _turnPixels;

  /// By how many quarter turns clockwise to turn [photo], 0 to 3. Never fails:
  /// 0 if anything goes wrong.
  Future<int> findQuarterTurns(Uint8List photo) async {
    TextReader? reader;
    var isOver = false;
    try {
      final opened = reader = _openReader();
      return await _find(photo, opened, () => isOver).timeout(_timeout);
    } catch (error) {
      debugPrint('PhotoOrienter: ${error.runtimeType}');
      return 0;
    } finally {
      isOver = true;
      // Not awaited: a stuck recognizer must not hold the photo back.
      if (reader != null) unawaited(_close(reader));
    }
  }

  Future<int> _find(
    Uint8List photo,
    TextReader reader,
    bool Function() isOver,
  ) async {
    var picture = await _readPixels(photo);
    final readings = <List<ReadLine>>[];
    while (true) {
      // Too late: nobody waits for the answer.
      if (isOver()) return 0;
      readings.add(await reader.read(picture));
      // The usual case: one reading is enough.
      if (readings.length == 1 && isClearlyUpright(readings.single)) return 0;
      if (readings.length == 4) return chooseQuarterTurns(readings);
      if (isOver()) return 0;
      picture = await _turnPixels(picture);
    }
  }

  Future<void> _close(TextReader reader) async {
    try {
      await reader.close();
    } catch (error) {
      debugPrint('PhotoOrienter.close: ${error.runtimeType}');
    }
  }
}

Future<PhotoPixels> _readReduced(Uint8List photo) =>
    readPixels(photo, (width, height) {
      final scale = min(1.0, _readSide / max(width, height));
      return (
        width: max(1, (width * scale).round()),
        height: max(1, (height * scale).round()),
      );
    });

Future<PhotoPixels> _turnInBackground(PhotoPixels picture) =>
    compute(turnPixels, picture);

/// A quarter turn clockwise.
PhotoPixels turnPixels(PhotoPixels picture) {
  final (:pixels, :width, :height) = picture;
  // One number per pixel instead of 4 bytes.
  final from = pixels.buffer.asUint32List(pixels.offsetInBytes, width * height);
  final to = Uint32List(width * height);
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      to[x * height + height - 1 - y] = from[y * width + x];
    }
  }
  return (pixels: to.buffer.asUint8List(), width: height, height: width);
}
