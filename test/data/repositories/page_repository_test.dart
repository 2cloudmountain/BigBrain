import 'dart:typed_data';

import 'package:big_brain/data/repositories/page_repository.dart';
import 'package:big_brain/domain/models/ai_request.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart' show XFile;

import '../../helpers/test_files.dart';

/// Says it is huge, without filling the memory of the test.
class _HugeFile extends XFile {
  _HugeFile() : super('huge.pdf');

  @override
  Future<int> length() async => 31 * 1024 * 1024;

  @override
  Future<Uint8List> readAsBytes() => throw StateError('Must not be read');
}

void main() {
  final picker = FakePagePicker();
  final pages = PageRepository(picker);

  Matcher unusable({required bool isTooLarge}) => throwsA(
    isA<UnusablePdfException>().having(
      (e) => e.isTooLarge,
      'isTooLarge',
      isTooLarge,
    ),
  );

  test('choosePdf', () async {
    expect(await pages.choosePdf(), isNull);

    picker.pdf = XFile.fromData(Uint8List.fromList('%PDF-1.7'.codeUnits));
    expect((await pages.choosePdf())!.file.type, AiFileType.pdf);

    picker.pdf = XFile.fromData(Uint8List.fromList('Bonjour'.codeUnits));
    await expectLater(pages.choosePdf(), unusable(isTooLarge: false));

    picker.pdf = _HugeFile();
    await expectLater(pages.choosePdf(), unusable(isTooLarge: true));
  });
}
