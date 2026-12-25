import 'dart:io';
import 'dart:typed_data';

import 'package:big_brain/data/services/files/generation_files.dart';
import 'package:big_brain/domain/models/ai_request.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory folder;
  late GenerationFiles files;
  setUp(() {
    folder = Directory.systemTemp.createTempSync('generation_files');
    files = GenerationFiles(() async => folder);
  });
  tearDown(() => folder.deleteSync(recursive: true));

  AiFile file(AiFileType type, int byte) =>
      AiFile(type, Uint8List.fromList([byte]));

  test('reads what was saved, in the same order, even after 9 pages', () async {
    final paths = await files.save([
      for (var i = 0; i < 12; i++) file(AiFileType.jpeg, i),
      file(AiFileType.pdf, 99),
    ]);
    final read = await files.read(paths);
    expect(read.map((f) => f.bytes.single), [
      for (var i = 0; i < 12; i++) i,
      99,
    ]);
    expect(read.first.type, AiFileType.jpeg);
    expect(read.last.type, AiFileType.pdf);
  });

  test('deleteAllExcept only keeps the folders in use', () async {
    await files.deleteAllExcept([]); // Nothing saved yet: no error.
    final kept = await files.save([file(AiFileType.png, 1)]);
    final deleted = await files.save([file(AiFileType.png, 2)]);

    await files.deleteAllExcept(kept);

    expect(await files.read(kept), hasLength(1));
    expect(files.read(deleted), throwsA(isA<FileSystemException>()));
  });
}
