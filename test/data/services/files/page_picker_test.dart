import 'dart:io';

import 'package:big_brain/data/services/files/page_picker.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';

/// Android: the camera and the gallery, and the photos they gave to an app that
/// was closed.
class _FakeImages extends Fake implements ImagePicker {
  Future<XFile?> Function() photo = () async => XFile('new.jpg');
  int recoveries = 0;

  @override
  Future<XFile?> pickImage({
    required ImageSource source,
    double? maxWidth,
    double? maxHeight,
    int? imageQuality,
    CameraDevice preferredCameraDevice = CameraDevice.rear,
    bool requestFullMetadata = true,
  }) => photo();

  @override
  Future<List<XFile>> pickMultiImage({
    double? maxWidth,
    double? maxHeight,
    int? imageQuality,
    int? limit,
    bool requestFullMetadata = true,
  }) async => [?await photo()];

  @override
  Future<LostDataResponse> retrieveLostData() async {
    recoveries++;
    return LostDataResponse(files: [XFile('lost.jpg')]);
  }
}

void main() {
  late Directory folder;
  late _FakeImages images;
  late DateTime now;

  PagePicker open() =>
      PagePicker(() async => folder, imagePicker: images, now: () => now);

  setUp(() {
    folder = Directory.systemTemp.createTempSync('page_picker');
    images = _FakeImages();
    now = DateTime.now();
  });
  tearDown(() => folder.deleteSync(recursive: true));

  /// Android closes the app while the camera is open: the call never ends.
  Future<void> closeDuring(String asker) async {
    images.photo = () => Future.any([]);
    open().takePhoto(asker).ignore();
    while (folder.listSync().isEmpty ||
        (folder.listSync().single as File).lengthSync() == 0) {
      await Future<void>.delayed(const Duration(milliseconds: 1));
    }
  }

  test('nothing interrupted: nothing to recover', () async {
    final picker = open();
    expect((await picker.takePhoto('a'))!.path, 'new.jpg');
    expect(await picker.choosePhotos('a'), hasLength(1));
    expect(await picker.recoverPhotos('a'), isEmpty);
    images.photo = () async => throw Exception('refused');
    await expectLater(picker.takePhoto('a'), throwsException);
    expect(await picker.recoverPhotos('a'), isEmpty);
    expect(images.recoveries, 0);
  });

  test('only the screen that asked gets the photos, once', () async {
    await closeDuring('conversation:1');
    expect(await open().recoverPhotos('new-course'), isEmpty);
    expect(await open().recoverPhotos('conversation:2'), isEmpty);
    expect(
      (await open().recoverPhotos('conversation:1')).single.path,
      'lost.jpg',
    );
    expect(await open().recoverPhotos('conversation:1'), isEmpty);
    expect(images.recoveries, 1);
  });

  test('too late: forgotten', () async {
    await closeDuring('conversation:1');
    now = now.add(const Duration(hours: 2));
    expect(await open().recoverPhotos('conversation:1'), isEmpty);
    now = DateTime.now();
    expect(await open().recoverPhotos('conversation:1'), isEmpty);
    expect(images.recoveries, 0);
  });
}
