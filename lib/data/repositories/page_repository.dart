import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart' show XFile;

import '../../domain/models/ai_request.dart';
import '../services/files/page_picker.dart';
import '../services/files/photo_shrinker.dart';

/// Thrown when the chosen PDF cannot be sent.
class UnusablePdfException implements Exception {
  const UnusablePdfException({required this.isTooLarge});

  /// False: the file is not a PDF.
  final bool isTooLarge;
}

/// The pages chosen by the user, ready to be sent to the AI.
class PageRepository {
  const PageRepository(this._picker, {this._shrink = shrinkPhoto});

  final PagePicker _picker;
  final Future<Uint8List> Function(Uint8List bytes) _shrink;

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

  /// Reads a photo and shrinks it. Throws an Exception if it is unreadable.
  Future<AiFile> preparePhoto(XFile photo) async =>
      AiFile(AiFileType.jpeg, await _shrink(await photo.readAsBytes()));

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
