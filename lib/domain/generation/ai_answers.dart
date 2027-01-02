import 'dart:convert';

import '../models/card_draft.dart';
import '../text/broken_latex.dart';

// Reads the answers of the AI. Their formats are described in assets/prompts/.

/// Removes the ``` lines that some models put around the whole answer.
String withoutFence(String answer) {
  final trimmed = answer.trim();
  return _fence.firstMatch(trimmed)?.group(1) ?? trimmed;
}

final _fence = RegExp(r'^```(?:json|markdown|md)?\r?\n([\s\S]*)\r?\n```$');

/// True if the AI says that the pages hold nothing to study: see
/// page_check.md. It may add a few words of explanation all the same.
bool saysNoContent(String answer) =>
    answer.length < 300 && _noContent.hasMatch(answer);

final _noContent = RegExp(r'^[\s`*"«]*AUCUN_CONTENU(?![A-Za-z_])');

/// The title of a course: its first line, if it is "# Title", otherwise
/// [untitled].
String courseTitle(String course, {String untitled = 'Cours sans titre'}) {
  final firstLine = course.trimLeft().split('\n').first.trim();
  final title = firstLine.startsWith('# ')
      ? firstLine.substring(2).replaceAll('**', '').trim()
      : '';
  return title.isEmpty ? untitled : title;
}

/// The course with [title] as its first line, if it had a title there.
String withTitle(String course, String title) {
  final text = course.trimLeft();
  if (!text.startsWith('# ')) return course;
  final end = text.indexOf('\n');
  return '# $title${end == -1 ? '' : text.substring(end)}';
}

/// Applies the corrections {"fixes": [{"find": ..., "replace": ...}]}.
///
/// A correction is ignored if its place in the course is not certain ("find"
/// missing, or there several times) or if it would ruin a formula.
/// Throws a FormatException if [reviewJson] does not have this format.
({String course, int applied, int ignored}) applyFixes(
  String course,
  String reviewJson,
) {
  final fixes = _readList(reviewJson, 'fixes');
  var applied = 0;
  for (final fix in fixes) {
    if (fix case {'find': final String find, 'replace': final String replace}
        when find.isNotEmpty &&
            find.allMatches(course).length == 1 &&
            !hasBrokenLatex(replace)) {
      course = course.replaceFirst(find, replace);
      applied++;
    }
  }
  return (course: course, applied: applied, ignored: fixes.length - applied);
}

/// Reads {"cards": [...]}.
///
/// An unusable card (empty side, unknown type, ruined formula...) is ignored:
/// better to lose one card than to pay for all of them again.
/// Throws a FormatException if no card is usable. With [allowNone], an empty
/// list is a valid answer: some exercises have no method worth a card.
({List<CardDraft> cards, int ignored}) readCards(
  String cardsJson, {
  bool allowNone = false,
}) {
  final items = _readList(cardsJson, 'cards');
  if (items.isEmpty && allowNone) return (cards: const [], ignored: 0);
  final cards = <CardDraft>[];
  for (final item in items) {
    if (item is! Map<String, Object?>) continue;
    try {
      final card = CardDraft.fromJson(item);
      if (card.front.trim().isEmpty || card.back.trim().isEmpty) continue;
      cards.add(card);
    } on FormatException {
      continue;
    }
  }
  if (cards.isEmpty) throw const FormatException('No usable card.');
  return (cards: cards, ignored: items.length - cards.length);
}

/// The title given with cards made straight from the pages, otherwise
/// [untitled]: not a reason to lose cards already paid for.
String cardsTitle(String cardsJson, {required String untitled}) {
  final decoded = jsonDecode(cardsJson);
  final title = decoded is Map<String, Object?> ? decoded['title'] : null;
  if (title is! String) return untitled;
  final clean = title
      .replaceAll('**', '')
      .replaceAll(RegExp(r'\s+'), ' ')
      .replaceFirst(RegExp(r'^ *#+ '), '')
      .trim();
  return clean.isEmpty ? untitled : clean;
}

/// Reads the list named [key] in a JSON object.
List<Object?> _readList(String json, String key) {
  final decoded = jsonDecode(json);
  final list = decoded is Map<String, Object?> ? decoded[key] : null;
  if (list is! List<Object?>) {
    throw FormatException('"$key" is missing or is not a list.');
  }
  return list;
}
