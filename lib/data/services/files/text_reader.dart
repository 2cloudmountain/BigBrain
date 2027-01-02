import 'dart:io';

import 'package:google_mlkit_text_recognition/google_mlkit_text_recognition.dart';

import 'photo_orientation.dart';
import 'photo_shrinker.dart';

/// Finds the text of a picture, on the phone.
abstract interface class TextReader {
  Future<List<ReadLine>> read(PhotoPixels picture);

  /// Frees the memory. To call when nothing more will be read.
  Future<void> close();
}

/// ML Kit is only set up for Android here.
TextReader createTextReader() =>
    Platform.isAndroid ? MlKitTextReader() : const NoTextReader();

/// Google ML Kit, with the Latin model packed in the app: it works offline.
class MlKitTextReader implements TextReader {
  final _recognizer = TextRecognizer();
  bool _isClosed = false;

  @override
  Future<List<ReadLine>> read(PhotoPixels picture) async {
    // The plugin would silently open another recognizer, never closed.
    if (_isClosed) throw StateError('Closed.');
    final text = await _recognizer.processImage(
      // The pixels themselves: no temporary file to write.
      InputImage.fromBitmap(
        bitmap: picture.pixels,
        width: picture.width,
        height: picture.height,
      ),
    );
    return [
      for (final block in text.blocks)
        for (final line in block.lines)
          ReadLine([
            for (final word in line.elements)
              ReadWord(word.text, confidence: word.confidence),
          ], angle: line.angle),
    ];
  }

  @override
  Future<void> close() {
    _isClosed = true;
    return _recognizer.close();
  }
}

/// Where there is no ML Kit: finds nothing, so no photo is turned.
class NoTextReader implements TextReader {
  const NoTextReader();

  @override
  Future<List<ReadLine>> read(PhotoPixels picture) async => const [];

  @override
  Future<void> close() async {}
}
