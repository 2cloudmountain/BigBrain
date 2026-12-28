import 'package:big_brain/data/services/notes/note_picker.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const picker = NotePicker();
  late List<MethodCall> calls;

  /// What the Android side answers to each method.
  void answer(Map<String, Object? Function()> answers) {
    calls = [];
    messenger.setMockMethodCallHandler(NotePicker.channel, (call) async {
      calls.add(call);
      return answers[call.method]?.call();
    });
  }

  tearDown(() => messenger.setMockMethodCallHandler(NotePicker.channel, null));

  Object chosen() => {'tree': 'content://a', 'name': 'Coffre'};

  test('no folder chosen', () async {
    answer({});
    expect(await picker.chooseFolder(), isNull);
  });

  test('a folder: its notes, then their text', () async {
    answer({
      'chooseFolder': chosen,
      'list': () => {
        'notes': [
          {
            'id': 'n1',
            'name': 'a.md',
            'folders': ['S1', 'Analyse'],
            'size': null,
          },
        ],
        'unreadable': ['S2'],
      },
      'read': () => Uint8List.fromList([65]),
    });
    final folder = (await picker.chooseFolder())!;
    expect(folder.name, 'Coffre');
    final (:files, :unreadable) = await folder.list();
    expect(unreadable, ['S2']);
    expect(
      (files.single.name, files.single.folders.join('/'), files.single.size),
      ('a.md', 'S1/Analyse', null),
    );
    expect(await files.single.read(), [65]);
    expect(calls.last.arguments, {
      'tree': 'content://a',
      'id': 'n1',
      'maxBytes': NotePicker.maxBytes + 1,
    });
  });

  test('a folder that is too large, or cancelled', () async {
    for (final (code, matcher) in [
      ('tooMany', isA<TooManyNotesException>()),
      ('cancelled', isA<NotesCancelledException>()),
      ('native', isA<PlatformException>()),
    ]) {
      answer({
        'chooseFolder': chosen,
        'list': () => throw PlatformException(code: code),
      });
      final folder = (await picker.chooseFolder())!;
      await expectLater(folder.list(), throwsA(matcher));
    }
  });
}
