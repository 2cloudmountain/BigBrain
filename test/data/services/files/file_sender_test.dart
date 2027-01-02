import 'dart:io';

import 'package:big_brain/data/services/files/file_sender.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  // The one of share_plus.
  const shareChannel = MethodChannel('dev.fluttercommunity.plus/share');

  late Directory temporary;
  late FileSender sender;
  setUp(() {
    temporary = Directory.systemTemp.createTempSync('file_sender');
    sender = FileSender(() async => temporary);
  });
  tearDown(() {
    messenger.setMockMethodCallHandler(shareChannel, null);
    temporary.deleteSync(recursive: true);
  });

  group('share', () {
    const name = 'Été – 1.md';

    test('gives the file, then deletes it', () async {
      (String, List<int>, Object?)? shared;
      messenger.setMockMethodCallHandler(shareChannel, (call) async {
        final {'paths': [String path], 'mimeTypes': types} =
            call.arguments as Map;
        shared = (path, File(path).readAsBytesSync(), types);
        return 'other.app';
      });
      await sender.share(name, [65, 0xC3, 0xA9], mimeType: 'text/markdown');

      final (path, bytes, types) = shared!;
      expect(path, startsWith(temporary.path));
      expect(path, endsWith('/$name'));
      expect(bytes, [65, 0xC3, 0xA9]);
      expect(types, ['text/markdown']);
      expect(temporary.listSync(), isEmpty);
    });

    test('deletes the file even after an error', () async {
      messenger.setMockMethodCallHandler(
        shareChannel,
        (call) async => throw PlatformException(code: 'broken'),
      );
      await expectLater(
        sender.share(name, [65], mimeType: 'text/markdown'),
        throwsA(isA<PlatformException>()),
      );
      expect(temporary.listSync(), isEmpty);
    });
  });

  group('save', () {
    late _FakeFilePicker picker;
    setUp(() {
      final before = FilePickerPlatform.instance;
      addTearDown(() => FilePickerPlatform.instance = before);
      picker = FilePickerPlatform.instance = _FakeFilePicker();
    });

    Future<bool> save() =>
        sender.save('a.md', [65, 66], mimeType: 'text/markdown');

    test('true, or false if the user gives up', () async {
      picker.answer = Uri.parse('content://a/a.md');
      expect(await save(), isTrue);
      final (name, bytes, mimeType) = picker.saved!;
      expect((name, mimeType), ('a.md', 'text/markdown'));
      expect(bytes, [65, 66]);

      picker.answer = null;
      expect(await save(), isFalse);
    });

    test('a failure before the replacement: the old file is intact', () async {
      picker.errorDuring = StateError('full');
      await expectLater(save(), throwsStateError);
    });

    test('a failure during the replacement: the old file may be lost', () {
      picker.errorAtEnd = StateError('full');
      expect(save(), throwsA(isA<InterruptedSaveException>()));
    });
  });
}

/// Plays the role of the window that asks where to save. Like the real one, it
/// only touches a replaced file once all the data has arrived.
class _FakeFilePicker extends FilePickerPlatform {
  Uri? answer;
  (String, List<int>, String)? saved;
  Object? errorDuring;
  Object? errorAtEnd;

  @override
  bool get supportsSaveFileFromStream => true;

  @override
  Future<Uri?> saveFileFromStream({
    required String fileName,
    required Stream<Uint8List> data,
    required String mimeType,
    String? dialogTitle,
    String? initialDirectory,
    Function(FilePickerStatus)? onFileSaving,
    DarwinOptions darwinOptions = const DarwinOptions(),
    WindowsOptions windowsOptions = const WindowsOptions(),
    LinuxOptions linuxOptions = const LinuxOptions(),
    WebOptions webOptions = const WebOptions(),
  }) async {
    final bytes = <int>[];
    await for (final chunk in data) {
      if (errorDuring case final error?) throw error;
      bytes.addAll(chunk);
    }
    if (errorAtEnd case final error?) throw error;
    saved = (fileName, bytes, mimeType);
    return answer;
  }
}
