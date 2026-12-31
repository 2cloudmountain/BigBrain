import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';

/// Opens the camera, the gallery and the file picker of Android.
///
/// These are other apps, which only hand over what the user chose: BigBrain
/// needs no permission for the camera, the photos or the files.
///
/// Android may close BigBrain while the camera or the gallery is in front (it
/// does so when memory runs short). The photos can then be recovered, but only
/// by the screen that asked for them: its name, the "asker", is kept in a small
/// file until the photos arrive.
class PagePicker {
  PagePicker(
    this._appFolder, {
    ImagePicker? imagePicker,
    this._now = DateTime.now,
  }) : _images = imagePicker ?? ImagePicker();

  /// getApplicationSupportDirectory in the app, a temporary folder in tests.
  final Future<Directory> Function() _appFolder;
  final ImagePicker _images;
  final DateTime Function() _now;

  /// Later, the user no longer expects these photos.
  static const _recoveryDelay = Duration(hours: 1);

  Future<File> _askerFile() async =>
      File('${(await _appFolder()).path}/photo_asker.txt');

  /// null if the user came back without a photo.
  Future<XFile?> takePhoto(String asker) =>
      _askFor(asker, () => _images.pickImage(source: ImageSource.camera));

  /// Empty if the user chose nothing.
  Future<List<XFile>> choosePhotos(String asker) =>
      _askFor(asker, _images.pickMultiImage);

  Future<T> _askFor<T>(String asker, Future<T> Function() pick) async {
    try {
      await (await _askerFile()).writeAsString(asker, flush: true);
    } on FileSystemException {
      // Phone full: only the recovery is lost.
    }
    try {
      return await pick();
    } finally {
      await _forgetAsker();
    }
  }

  Future<void> _forgetAsker() async {
    try {
      await (await _askerFile()).delete();
    } on FileSystemException {
      // Already gone.
    }
  }

  /// The photos of the last call, if BigBrain was closed during it and if it was
  /// made by [asker].
  Future<List<XFile>> recoverPhotos(String asker) async {
    try {
      final file = await _askerFile();
      if (await file.readAsString() != asker) return const [];
      final askedAt = await file.lastModified();
      await _forgetAsker();
      if (_now().difference(askedAt) > _recoveryDelay) return const [];
    } on FileSystemException {
      // The usual case: nothing was interrupted.
      return const [];
    }
    return (await _images.retrieveLostData()).files ?? const [];
  }

  /// null if the user chose nothing.
  Future<XFile?> choosePdf() async => (await FilePicker.pickFile(
    type: FileType.custom,
    allowedExtensions: const ['pdf'],
  ))?.xFile;
}
