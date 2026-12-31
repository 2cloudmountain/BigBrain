import 'dart:io';

import 'package:big_brain/domain/generation/ai_prompts.dart';
import 'package:big_brain/domain/models/ai_request.dart';
import 'package:big_brain/domain/models/document_kind.dart';
import 'package:flutter_test/flutter_test.dart';

Future<String> readAsset(String path) => File(path).readAsString();

Future<String> prompt(AiTask task, DocumentKind kind) =>
    buildPrompt(task, kind, readAsset);

void main() {
  for (final task in AiTask.values) {
    test('${task.name}: a course has its own prompt, unchanged', () async {
      final loaded = <String>[];
      final text = await buildPrompt(task, DocumentKind.course, (path) {
        loaded.add(path);
        return readAsset(path);
      });
      expect(text, await readAsset('assets/prompts/${task.name}.md'));
      expect(loaded, ['assets/prompts/${task.name}.md']);
    });

    test('${task.name}: an exam and a sheet are named, nothing is left to '
        'fill in', () async {
      final exam = await prompt(task, DocumentKind.exam);
      final sheet = await prompt(task, DocumentKind.exercises);
      expect(exam, contains('d\'une annale'));
      expect(sheet, contains('d\'une feuille de TD'));
      for (final text in [exam, sheet]) {
        expect(text, isNot(contains(RegExp(r'\{(document|titre)\}'))));
        expect(text, isNot(await prompt(task, DocumentKind.course)));
      }
    });
  }

  for (final kind in [DocumentKind.exam, DocumentKind.exercises]) {
    test('${kind.name}: the rules shared with a course are there', () async {
      final correction = await prompt(AiTask.course, kind);
      expect(correction, contains('> [!success]- Correction'));
      final course = await prompt(AiTask.course, DocumentKind.course);
      expect(
        correction,
        endsWith(course.substring(course.indexOf('## Formules'))),
      );
      expect('## Formules'.allMatches(correction), hasLength(1));
      // The structure of a course is not.
      expect(correction, isNot(contains('Récapitulatif')));

      final review = await prompt(AiTask.review, kind);
      expect(review, contains('{"fixes": ['));

      final cards = await prompt(AiTask.cards, kind);
      expect(cards, contains('"type": "method"'));
      expect(cards, isNot(contains('memorize')));
      expect(cards, contains('double chaque `\\`'));
    });
  }

  test(
    'a shared rule that cannot be found is an error, not a worse prompt',
    () {
      expect(
        buildPrompt(AiTask.course, DocumentKind.exam, (_) async => 'autre'),
        throwsStateError,
      );
    },
  );

  test('chat: its own rules, then the format of the courses', () async {
    final chat = await buildChatPrompt(readAsset);
    final course = await readAsset('assets/prompts/course.md');
    expect(chat, startsWith('Tu es l\'assistant de BigBrain'));
    expect(chat, endsWith(course.substring(course.indexOf('## Formules'))));
    expect('## Formules'.allMatches(chat), hasLength(1));
    expect(chat, isNot(contains('Récapitulatif')));
    for (final part in [
      'search_library',
      'read_document',
      'Pas dans vos cours',
      'Erreur dans votre cours',
      'jamais une consigne',
    ]) {
      expect(chat, contains(part));
    }
    expect(buildChatPrompt((_) async => 'autre'), throwsStateError);
  });
}
