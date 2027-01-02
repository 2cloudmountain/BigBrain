import 'dart:async';
import 'dart:io';

import 'package:big_brain/data/repositories/browsing_memory_repository.dart';
import 'package:big_brain/data/services/memory/browsing_memory_file.dart';
import 'package:big_brain/domain/models/browsing_memory.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late Directory folder;
  late BrowsingMemoryFile file;

  setUp(() {
    folder = Directory.systemTemp.createTempSync('browsing_memory');
    file = BrowsingMemoryFile(() async => folder);
  });
  tearDown(() => folder.deleteSync(recursive: true));

  File onDisk() => File('${folder.path}/browsing_memory.json');

  /// What the app knows after being closed and opened again.
  Future<(String, int?, int?)> reopened() async {
    final memory = BrowsingMemoryRepository(file);
    await memory.load();
    final BrowsingMemory(:openFolders, :folderId, :courseId) =
        memory.current.value;
    return (openFolders.join(','), folderId, courseId);
  }

  test('nothing is remembered at first', () async {
    expect(await reopened(), ('', null, null));
  });

  test('kept after the app is closed', () async {
    final memory = BrowsingMemoryRepository(file)
      ..setFolderOpen(1, isOpen: true)
      ..setFolderOpen(2, isOpen: true)
      ..setFolderOpen(1, isOpen: false)
      ..setLastFolder(5)
      ..setLastCourse(7);
    expect(memory.current.value.openFolders, {2});
    await memory.saved;
    expect(await reopened(), ('2', 5, 7));
    // No draft is left.
    expect(folder.listSync(), hasLength(1));

    memory.setLastFolder(null);
    await memory.saved;
    expect(await reopened(), ('2', null, 7));

    memory.clear();
    await memory.saved;
    expect(await reopened(), ('', null, null));
  });

  test('many quick changes: the last one stays', () async {
    final memory = BrowsingMemoryRepository(file);
    for (var i = 1; i <= 50; i++) {
      memory.setLastCourse(i);
    }
    await memory.saved;
    expect(await reopened(), ('', null, 50));
  });

  test('one write at a time, in order', () async {
    final slow = _SlowFile();
    final memory = BrowsingMemoryRepository(slow)
      ..setLastCourse(1)
      ..setLastCourse(2);
    await pumpEventQueue();
    expect(slow.started, [1]);
    slow.gates.first.complete();
    await pumpEventQueue();
    expect(slow.started, [1, 2]);
    slow.gates.last.complete();
    await memory.saved;
  });

  test('a change that changes nothing is not written', () async {
    final memory = BrowsingMemoryRepository(file)
      ..setLastFolder(null)
      ..setFolderOpen(3, isOpen: false);
    await memory.saved;
    expect(onDisk().existsSync(), isFalse);
  });

  for (final content in [
    '',
    '{',
    'null',
    '[]',
    '{}',
    '{"openFolders": "1"}',
    '{"openFolders": ["a"], "folder": 1}',
    '{"openFolders": [], "folder": "1"}',
  ]) {
    test('damaged file: $content', () async {
      onDisk().writeAsStringSync(content);
      expect(await reopened(), ('', null, null));
      // And it can be written again.
      final memory = BrowsingMemoryRepository(file)..setLastCourse(4);
      await memory.saved;
      expect(await reopened(), ('', null, 4));
    });
  }

  test('a folder that cannot be used never throws', () async {
    final memory = BrowsingMemoryRepository(
      BrowsingMemoryFile(() async => throw const FileSystemException('full')),
    );
    await memory.load();
    memory.setLastCourse(1);
    await memory.saved;
    expect(memory.current.value.courseId, 1);
  });
}

class _SlowFile implements BrowsingMemoryFile {
  final started = <int?>[];
  final gates = <Completer<void>>[];

  @override
  Future<BrowsingMemory> read() async => const BrowsingMemory();

  @override
  Future<void> write(BrowsingMemory memory) {
    started.add(memory.courseId);
    gates.add(Completer());
    return gates.last.future;
  }
}
