import 'dart:math';

import '../models/course.dart';

/// The longest outline sent to the AI, in characters: about 2,000 tokens.
const maxOutlineLength = 6000;

const _intro =
    'Plan des cours de l’étudiant (ce n’est pas une partie du document) :\n';

/// The titles, headings and callout titles of [courses], for the AI that writes
/// a correction: it can then name the results as in the student's own courses.
///
/// Empty if there is no course. Never longer than [maxLength]: when all does
/// not fit, each course keeps its first lines, the same number for all, so the
/// last courses are not forgotten.
String courseOutline(List<Course> courses, {int maxLength = maxOutlineLength}) {
  final outlines = [for (final course in courses) _linesOf(course)];
  final kept = [for (final _ in outlines) <String>[]];
  var left = maxLength - _intro.length;
  final longest = outlines.fold(0, (length, o) => max(length, o.length));
  for (var i = 0; i < longest; i++) {
    for (final (index, lines) in outlines.indexed) {
      // A line without its course would mean nothing.
      if (i >= lines.length || (i > 0 && kept[index].isEmpty)) continue;
      // + 1: the line break.
      if (lines[i].length + 1 > left) continue;
      kept[index].add(lines[i]);
      left -= lines[i].length + 1;
    }
  }
  final lines = kept.expand((lines) => lines);
  return lines.isEmpty ? '' : '$_intro${lines.join('\n')}';
}

/// "# Title", then "## Heading" and "- Callout title", in the order of the text.
List<String> _linesOf(Course course) {
  final title = _clean(course.title);
  final lines = ['# $title'];
  String? fence;
  for (final line in course.content.split('\n')) {
    final text = line.replaceFirst(_quote, '').trim();
    // In a code block, "# text" is a comment.
    final mark = _fence.firstMatch(text)?[0];
    if (fence != null) {
      if (mark != null && text == mark && mark.startsWith(fence)) fence = null;
      continue;
    }
    if (mark != null) {
      fence = mark;
      continue;
    }
    if (_heading.firstMatch(text) case final heading?) {
      final name = _clean(heading[2]!);
      if (name.isEmpty || name == title || _isGeneric(name)) continue;
      lines.add('${heading[1]} $name');
    } else if (_callout.firstMatch(text) case final callout?
        when text.length < line.trim().length) {
      final name = _clean(callout[2]!);
      if (name.isEmpty ||
          _skippedCallouts.contains(callout[1]!.toLowerCase()) ||
          _isGeneric(name)) {
        continue;
      }
      lines.add('- $name');
    }
  }
  return lines;
}

/// The > at the start of a line, for any number of nested quotes.
final _quote = RegExp(r'^\s*(?:>\s?)+');
final _fence = RegExp(r'^(?:`{3,}|~{3,})');

/// Down to the third level: below, a course only has examples and proofs.
final _heading = RegExp(r'^(#{1,3})\s+(.+)$');
final _callout = RegExp(r'^\[!([a-zA-Z]+)\][+-]?(.*)$');

/// What they contain is never the name of a result.
const _skippedCallouts = {'abstract', 'warning', 'question', 'success'};

/// The names that assets/prompts/course.md gives to parts of every course.
bool _isGeneric(String name) => const {
  'récapitulatif',
  'remarque',
  'complément (ajout)',
  'points de vigilance',
}.contains(name.toLowerCase());

String _clean(String text) =>
    text.replaceAll('**', '').replaceAll(RegExp(r'\s+'), ' ').trim();
