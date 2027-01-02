import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart' show XFile;

import '../../domain/models/ai_request.dart';
import '../services/files/page_picker.dart';
import '../services/files/photo_orienter.dart';
import '../services/files/photo_shrinker.dart';
import '../services/files/photo_turner.dart';

/// Thrown when the chosen PDF cannot be sent.
class UnusablePdfException implements Exception {
  const UnusablePdfException({required this.isTooLarge});

  /// False: the file is not a PDF.
  final bool isTooLarge;
}

/// The pages chosen by the user, ready to be sent to the AI.
class PageRepository {
  const PageRepository(
    this._picker, {
    this._shrink = shrinkPhoto,
    this._turn = turnJpeg,
    this._orienter,
  });

  final PagePicker _picker;
  final Future<Uint8List> Function(Uint8List bytes) _shrink;
  final Future<Uint8List> Function(Uint8List bytes, int quarterTurns) _turn;

  /// null: the photos are left as the phone took them.
  final PhotoOrienter? _orienter;

  /// The API accepts more, but the whole PDF has to fit in the memory of the
  /// phone, several times during the sending.
  static const maxPdfMegabytes = 30;

  /// [asker]: the name of the screen, for [recoverPhotos].
  Future<List<XFile>> takePhoto(String asker) async => [
    ?await _picker.takePhoto(asker),
  ];

  Future<List<XFile>> choosePhotos(String asker) => _picker.choosePhotos(asker);

  /// See PagePicker.recoverPhotos.
  Future<List<XFile>> recoverPhotos(String asker) =>
      _picker.recoverPhotos(asker);

  /// Reads a photo, shrinks it and puts it the right way up if its text clearly
  /// says how. Throws an Exception if it is unreadable.
  Future<AiFile> preparePhoto(XFile photo) async {
    final file = AiFile(
      AiFileType.jpeg,
      await _shrink(await photo.readAsBytes()),
    );
    final orienter = _orienter;
    if (orienter == null) return file;
    try {
      return await turnPhoto(file, await orienter.findQuarterTurns(file.bytes));
    } catch (error) {
      // The photo is readable: the user can still turn it.
      debugPrint('PageRepository: ${error.runtimeType}');
      return file;
    }
  }

  /// Turns the pixels of [photo] clockwise. Always starts from the original, so
  /// that many turns cost no more quality than one, and four cost nothing.
  Future<AiFile> turnPhoto(AiFile photo, int quarterTurns) async {
    final original = photo.original;
    final turns = (photo.quarterTurns + quarterTurns) % 4;
    if (turns == photo.quarterTurns) return photo;
    if (turns == 0) return original;
    return TurnedPhoto(
      AiFileType.jpeg,
      await _turn(original.bytes, turns),
      original: original,
      quarterTurns: turns,
    );
  }

  /// null if the user chose nothing.
  /// Throws an UnusablePdfException if the file cannot be sent.
  Future<({String name, AiFile file})?> choosePdf() async {
    final pdf = await _picker.choosePdf();
    if (pdf == null) return null;
    // Checked before reading: a huge file would fill the memory.
    if (await pdf.length() > maxPdfMegabytes * 1024 * 1024) {
      throw const UnusablePdfException(isTooLarge: true);
    }
    final bytes = await pdf.readAsBytes();
    // Every PDF starts with "%PDF", sometimes after a few other bytes.
    if (!latin1.decode(bytes.take(1024).toList()).contains('%PDF')) {
      throw const UnusablePdfException(isTooLarge: false);
    }
    return (name: pdf.name, file: AiFile(AiFileType.pdf, bytes));
  }
}
