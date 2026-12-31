import 'dart:io';

import 'package:flutter_math_fork/flutter_math.dart' show ParseException;
import 'package:flutter_math_fork/tex.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:markdown/markdown.dart' as md;
import 'package:big_brain/domain/models/card_draft.dart';
import 'package:big_brain/ui/core/markdown/math_syntax.dart';

/// Returns the LaTeX code of every formula of a Markdown text, in order.
List<String> formulasOf(String text) {
  final document = md.Document(
    extensionSet: md.ExtensionSet.gitHubFlavored,
    blockSyntaxes: [MathBlockSyntax()],
    inlineSyntaxes: [MathInlineSyntax()],
  );
  final formulas = <String>[];
  // The document is a tree: a node can have children (a quote contains
  // paragraphs, a paragraph contains texts and formulas...).
  void visit(md.Node node) {
    if (node is! md.Element) return;
    if (node.tag == mathTag) {
      formulas.add(node.textContent);
      return;
    }
    node.children?.forEach(visit);
  }

  document.parse(text).forEach(visit);
  return formulas;
}

/// The formulas that the engine (flutter_math_fork) cannot read, with the
/// reason, as "code -> error".
List<String> unreadable(List<String> formulas) {
  final errors = <String>[];
  for (final tex in formulas) {
    try {
      TexParser(tex, const TexParserSettings()).parse();
    } on ParseException catch (e) {
      errors.add('$tex -> ${e.message}');
    }
  }
  return errors;
}

void main() {
  for (final path in [
    'assets/examples/course.md',
    'assets/examples/latex.md',
    'assets/examples/exam.md',
    'assets/examples/exercises.md',
  ]) {
    test('every formula of $path can be read', () {
      final formulas = formulasOf(File(path).readAsStringSync());

      expect(formulas, isNotEmpty);
      expect(unreadable(formulas), isEmpty);
    });
  }

  for (final name in ['cards', 'exam_cards', 'exercises_cards']) {
    test('every formula of $name.json can be read', () {
      final json = File('assets/examples/$name.json').readAsStringSync();
      final formulas = [
        for (final card in CardDraft.listFromJson(json)) ...[
          ...formulasOf(card.front),
          ...formulasOf(card.back),
        ],
      ];

      expect(formulas, isNotEmpty);
      expect(unreadable(formulas), isEmpty);
    });
  }

  test('a broken formula is reported', () {
    expect(unreadable([r'\frac{1}', r'x^', r'\foo']), hasLength(3));
  });
}
