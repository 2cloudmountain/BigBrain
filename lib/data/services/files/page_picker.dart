import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';

/// Opens the camera, the gallery and the file picker of Android.
///
/// These are other apps, which only hand over what the user chose: BigBrain
/// needs no permission for the camera, the photos or the files.
class PagePicker {
  const PagePicker();

  /// null if the user came back without a photo.
  Future<XFile?> takePhoto() =>
      ImagePicker().pickImage(source: ImageSource.camera);

  /// Empty if the user chose nothing.
  Future<List<XFile>> choosePhotos() => ImagePicker().pickMultiImage();

  /// The photos of the last call, if Android closed BigBrain while the camera
  /// or the gallery was in front (it does so when memory runs short).
  Future<List<XFile>> recoverPhotos() async =>
      (await ImagePicker().retrieveLostData()).files ?? const [];

  /// null if the user chose nothing.
  Future<XFile?> choosePdf() async => (await FilePicker.pickFile(
    type: FileType.custom,
    allowedExtensions: const ['pdf'],
  ))?.xFile;
}
