import 'package:big_brain/data/services/files/file_sender.dart';
import 'package:big_brain/data/services/notes/note_picker.dart';
import 'package:big_brain/data/services/notes/note_writer.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late _FakeSender sender;
  late NoteWriter writer;
  late List<MethodCall> calls;

  /// What the Android side answers to each method.
  void answer(Map<String, Object? Function()> answers) {
    calls = [];
    messenger.setMockMethodCallHandler(NotePicker.channel, (call) async {
      calls.add(call);
      return answers[call.method]?.call();
    });
  }

  setUp(() {
    sender = _FakeSender();
    writer = NoteWriter(sender);
  });
  tearDown(() => messenger.setMockMethodCallHandler(NotePicker.channel, null));

  Object chosen() => {'tree': 'content://a', 'name': 'Documents'};
  final bytes = Uint8List.fromList([65, 0xC3, 0xA9]);

  test('no folder chosen', () async {
    answer({});
    expect(await writer.chooseFolder(), isNull);
    expect(calls.single.method, 'chooseFolder');
  });

  test('folders and notes, at the top and inside', () async {
    var created = 0;
    answer({
      'chooseFolder': chosen,
      // Android can give another name than the one asked.
      'createFolder': () => {'id': 'f${++created}', 'name': 'Réel ($created)'},
    });
    final top = (await writer.chooseFolder())!;
    expect(top.name, 'Documents');
    final folder = await top.createFolder('Export');
    expect(folder.name, 'Réel (1)');
    final inside = await folder.createFolder('Analyse');
    expect(inside.name, 'Réel (2)');
    await inside.createNote('Suites.md', bytes);
    await folder.delete();

    expect(
      [for (final call in calls.skip(1)) (call.method, call.arguments)],
      [
        (
          'createFolder',
          {'tree': 'content://a', 'folder': null, 'name': 'Export'},
        ),
        (
          'createFolder',
          {'tree': 'content://a', 'folder': 'f1', 'name': 'Analyse'},
        ),
        (
          'createNote',
          {
            'tree': 'content://a',
            'folder': 'f2',
            'name': 'Suites.md',
            'bytes': bytes,
          },
        ),
        ('deleteFolder', {'tree': 'content://a', 'folder': 'f1'}),
      ].map(_sameCall),
    );
  });

  test('each error of Android says why', () async {
    for (final (code, problem) in [
      ('noSpace', NoteWriteProblem.noSpace),
      ('refused', NoteWriteProblem.refused),
      ('native', NoteWriteProblem.other),
    ]) {
      Object fail() => throw PlatformException(code: code);
      answer({
        'chooseFolder': chosen,
        'createFolder': fail,
        'createNote': fail,
        'deleteFolder': fail,
      });
      final folder = (await writer.chooseFolder())!;
      for (final write in [
        () => folder.createFolder('a'),
        () => folder.createNote('a.md', bytes),
        folder.delete,
      ]) {
        await expectLater(
          write(),
          throwsA(
            isA<NoteWriteException>().having((e) => e.problem, code, problem),
          ),
        );
      }
    }
  });

  test('one note is saved or shared as Markdown', () async {
    expect(await writer.save('a.md', bytes), isTrue);
    sender.givesUp = true;
    expect(await writer.save('b.md', bytes), isFalse);
    await writer.share('c.md', bytes);
    expect(sender.sent, [
      ('save', 'a.md', bytes, 'text/markdown'),
      ('save', 'b.md', bytes, 'text/markdown'),
      ('share', 'c.md', bytes, 'text/markdown'),
    ]);
  });
}

/// Two maps in a record are never equal: compared one by one.
Matcher _sameCall((String, Map<String, Object?>) expected) =>
    isA<(String, dynamic)>()
        .having((call) => call.$1, 'method', expected.$1)
        .having((call) => call.$2, 'arguments', expected.$2);

class _FakeSender implements FileSender {
  bool givesUp = false;
  final sent = <(String, String, List<int>, String)>[];

  @override
  Future<bool> save(
    String name,
    List<int> bytes, {
    required String mimeType,
  }) async {
    sent.add(('save', name, bytes, mimeType));
    return !givesUp;
  }

  @override
  Future<void> share(
    String name,
    List<int> bytes, {
    required String mimeType,
  }) async => sent.add(('share', name, bytes, mimeType));
}
