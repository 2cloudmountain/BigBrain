// Tries the prompts of assets/prompts/ on a real course, outside the app.
//
//   dart run tool/try_prompts.dart <folder of tool/input/> <claude|gemini>
//
// It uses the command line tools `claude` and `agy` (Gemini), so the usage is
// counted on the subscription of the logged in account: no API key.
// Results go to tool/output/<folder>/<claude|gemini>/ (ignored by Git).
import 'dart:convert';
import 'dart:io';

import 'package:big_brain/domain/models/card_draft.dart';

const _claudeModel = 'sonnet';
const _geminiModel = 'gemini-4-neon-medium';

/// `agy` is an agent: without this it may write files instead of answering.
const _geminiNote =
    'Donne la réponse complète directement dans ton message, '
    'sans créer de fichier ni de plan.';

const _mediaTypes = {
  'jpg': 'image/jpeg',
  'jpeg': 'image/jpeg',
  'png': 'image/png',
  'webp': 'image/webp',
  'pdf': 'application/pdf',
};

Future<void> main(List<String> args) async {
  if (args.length != 2 || !const {'claude', 'gemini'}.contains(args[1])) {
    stderr.writeln(
      'Usage: dart run tool/try_prompts.dart <folder> <claude|gemini>',
    );
    exitCode = 64;
    return;
  }
  final [folder, provider] = args;
  final pages =
      Directory('tool/input/$folder')
          .listSync()
          .whereType<File>()
          .where((file) => _mediaTypes.containsKey(_extension(file)))
          .toList()
        ..sort((a, b) => a.path.compareTo(b.path));
  if (pages.isEmpty) throw StateError('No photo or PDF in tool/input/$folder.');

  final output = Directory('tool/output/$folder/$provider')
    ..createSync(recursive: true);
  void save(String name, String text) =>
      File('${output.path}/$name').writeAsStringSync(text);
  Future<String> ask(String prompt, {String text = '', List<File>? files}) {
    final instructions = File('assets/prompts/$prompt.md').readAsStringSync();
    return provider == 'claude'
        ? _askClaude(prompt, instructions, text, files ?? const [])
        : _askGemini(prompt, instructions, text, files ?? const []);
  }

  final draft = _withoutFence(await ask('course', files: pages));
  save('course_draft.md', draft);

  final review = _withoutFence(await ask('review', text: draft));
  save('review.json', review);
  final course = _applyFixes(draft, review);
  save('course.md', course);

  final cardsJson = _withoutFence(await ask('cards', text: course));
  save('cards.json', cardsJson);
  final decoded = jsonDecode(cardsJson) as Map<String, Object?>;
  // Same check as in the app: throws if a card is malformed.
  final cards = CardDraft.listFromJson(jsonEncode(decoded['cards']));
  stdout.writeln('cards: ${cards.length} valid');
}

String _extension(File file) => file.path.split('.').last.toLowerCase();

/// Removes the ``` lines that some models put around the whole answer.
String _withoutFence(String answer) {
  final match = RegExp(r'^```(?:json|markdown|md)?\n([\s\S]*)\n```$')
      .firstMatch(answer.trim());
  return match?.group(1) ?? answer.trim();
}

/// Applies each fix whose "find" text is in the course exactly once.
String _applyFixes(String course, String review) {
  final fixes = (jsonDecode(review) as Map<String, Object?>)['fixes']! as List;
  var applied = 0;
  for (final fix in fixes.cast<Map<String, Object?>>()) {
    final find = fix['find']! as String;
    if (find.isEmpty || find.allMatches(course).length != 1) {
      stdout.writeln('  fix ignored (text not found exactly once): $find');
      continue;
    }
    course = course.replaceFirst(find, fix['replace']! as String);
    applied++;
  }
  stdout.writeln('  fixes: $applied applied out of ${fixes.length}');
  return course;
}

/// Sends one request to Claude, without tools: close to a plain API call.
Future<String> _askClaude(
  String label,
  String instructions,
  String text,
  List<File> files,
) async {
  final message = {
    'type': 'user',
    'message': {
      'role': 'user',
      'content': [
        for (final file in files)
          {
            'type': _extension(file) == 'pdf' ? 'document' : 'image',
            'source': {
              'type': 'base64',
              'media_type': _mediaTypes[_extension(file)],
              'data': base64Encode(file.readAsBytesSync()),
            },
          },
        {'type': 'text', 'text': text.isEmpty ? 'Voici le cours.' : text},
      ],
    },
  };
  final watch = Stopwatch()..start();
  final out = await _run('claude', [
    '-p', '--safe-mode', '--no-session-persistence', '--verbose', //
    '--model', _claudeModel, '--effort', 'medium', '--tools', '',
    '--system-prompt', instructions,
    '--input-format', 'stream-json', '--output-format', 'stream-json',
  ], input: '${jsonEncode(message)}\n');
  final result = const LineSplitter()
      .convert(out)
      .where((line) => line.startsWith('{'))
      .map((line) => jsonDecode(line) as Map<String, Object?>)
      .lastWhere((event) => event['type'] == 'result');
  if (result['is_error'] == true) {
    throw StateError('claude: ${result['result']}');
  }
  stdout.writeln(
    '$label: ${watch.elapsed.inSeconds} s, models ${jsonEncode(result['modelUsage'])}',
  );
  return result['result']! as String;
}

/// Sends one request to Gemini. `agy` is an agent: it opens the photos itself,
/// from an empty folder that contains nothing else.
Future<String> _askGemini(
  String label,
  String instructions,
  String text,
  List<File> files,
) async {
  final folder = Directory.systemTemp.createTempSync('try_prompts');
  try {
    final names = <String>[];
    for (final file in files) {
      final name = file.uri.pathSegments.last;
      file.copySync('${folder.path}/$name');
      names.add(name);
    }
    final source = names.isEmpty
        ? '# Cours\n\n$text'
        : 'Cours à lire dans le dossier courant : ${names.join(', ')}. '
              'Ouvre seulement ces fichiers, sans commande shell.';
    final watch = Stopwatch()..start();
    final out = await _run('agy', [
      '-p', '$instructions\n\n---\n\n$source\n\n$_geminiNote', //
      '--model', _geminiModel,
      '--print-timeout', '300s', '--output-format', 'json',
    ], folder: folder.path);
    final result = jsonDecode(out) as Map<String, Object?>;
    final answer = result.remove('response') ?? result.remove('result');
    stdout.writeln(
      '$label: ${watch.elapsed.inSeconds} s, ${jsonEncode(result)}',
    );
    if (answer is! String || answer.trim().isEmpty) {
      throw StateError('agy: no answer');
    }
    return answer;
  } finally {
    folder.deleteSync(recursive: true);
  }
}

Future<String> _run(
  String command,
  List<String> args, {
  String? input,
  String? folder,
}) async {
  final process = await Process.start(command, args, workingDirectory: folder);
  final out = process.stdout.transform(utf8.decoder).join();
  final err = process.stderr.transform(utf8.decoder).join();
  if (input != null) process.stdin.write(input);
  await process.stdin.close();
  final code = await process.exitCode;
  if (code != 0) {
    throw ProcessException(command, const [], await err + await out, code);
  }
  return out;
}
