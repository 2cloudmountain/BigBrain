import '../models/ai_request.dart';
import '../models/document_kind.dart';
import '../models/generation.dart';
import '../models/generation_output.dart';

/// The instructions of one call to the AI. [load] reads a file of assets/.
///
/// The prompts of a course are used as they are. Those of a correction have
/// their own rules, followed by the end of the prompt of the course, so that
/// the rules on which the app depends (formulas, JSON) are written only once.
/// An exam and an exercise sheet share them, except for a few words.
Future<String> buildPrompt(
  AiTask task,
  DocumentKind kind,
  Future<String> Function(String path) load,
) async {
  final base = await load('$_folder/${task.name}.md');
  final (document, titleExample) = switch (kind) {
    DocumentKind.course => (null, ''),
    DocumentKind.exam => (
      'une annale (sujet d\'examen ou de contrôle)',
      '# Examen d\'analyse – janvier 2025',
    ),
    DocumentKind.exercises => (
      'une feuille de TD (travaux dirigés)',
      '# TD 3 – Suites réelles',
    ),
  };
  if (document == null) return base;

  final (file, sharedStart) = switch (task) {
    AiTask.course => ('correction.md', _courseFormat),
    AiTask.review => ('correction_review.md', 'Réponds seulement par ce JSON'),
    AiTask.cards => ('method_cards.md', 'Texte, **gras** et formules'),
  };
  final own = (await load('$_folder/$file'))
      .replaceAll('{document}', document)
      .replaceAll('{titre}', titleExample);
  final start = base.indexOf(sharedStart);
  // Only possible if a prompt was changed without this file: see the tests.
  if (start == -1) throw StateError('"$sharedStart" is not in ${task.name}.md');
  return '${own.trimRight()}\n\n${base.substring(start)}';
}

/// The instructions of one step of [generation]: those of [buildPrompt], and
/// what the AI must know when it receives the pages themselves.
Future<String> buildGenerationPrompt(
  AiTask task,
  Generation generation,
  Future<String> Function(String path) load,
) async {
  final base = await buildPrompt(task, generation.kind, load);
  if (!generation.readsPages(task)) return base;
  final makesCards = generation.output == GenerationOutput.cardsOnly;
  final parts = [
    base,
    if (makesCards)
      (await load('$_folder/page_cards.md'))
          .replaceAll('{titre}', switch (generation.kind) {
            DocumentKind.course => 'Chapitre 3 : Suites réelles',
            DocumentKind.exam => 'Examen d\'analyse – janvier 2025',
            DocumentKind.exercises => 'TD 3 – Suites réelles',
          }),
    if (generation.isContentConfirmed)
      'L\'étudiant a vérifié ses pages : elles contiennent bien un contenu à '
          'étudier. Fais le travail demandé avec ce que tu peux lire.'
    else ...[
      await load('$_folder/page_check.md'),
      // Cards have no place for such a message.
      if (!makesCards) await load('$_folder/page_check_text.md'),
    ],
  ];
  return parts.map((part) => part.trim()).join('\n\n');
}

/// The instructions of the chat: its own rules, then the rules of the text of a
/// course (code, tables, formulas), which the app needs to show an answer.
Future<String> buildChatPrompt(
  Future<String> Function(String path) load,
) async {
  final own = await load('$_folder/chat.md');
  final course = await load('$_folder/course.md');
  final start = course.indexOf(_courseFormat);
  if (start == -1) throw StateError('"$_courseFormat" is not in course.md');
  return '${own.trimRight()}\n\n${course.substring(start)}';
}

/// Where the rules shared by all the texts start in course.md.
const _courseFormat = 'Mots-clés en **gras**.';

const _folder = 'assets/prompts';
