import 'package:big_brain/domain/text/search_words.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  void check(String text, List<String> words) =>
      expect(searchWords(text), words, reason: text);

  test('case, accents and punctuation do not count', () {
    check('Théorème de L’Hôpital', ['theoreme', 'de', 'l', 'hopital']);
    check('sous-groupe distingué', ['sous', 'groupe', 'distingue']);
    // The accent alone, after its letter.
    check('e\u0301le\u0300ve', ['eleve']);
    check('ÇA Œuvre cœur Æ ß Ø', ['ca', 'oeuvre', 'coeur', 'ae', 'ss', 'o']);
    check('3 × 4 ÷ 2', ['3', '4', '2']);
    check('', []);
  });

  test('Markdown', () {
    check('> [!info] **Définition** (`noyau`)', [
      'info',
      'definition',
      'noyau',
    ]);
    check('| a | b |', ['a', 'b']);
  });

  test('LaTeX: a formula is found by its words', () {
    check(r'$\ker(f)$', ['ker', 'f']);
    check(r'$\operatorname{pgcd}(a, b)$', ['pgcd', 'a', 'b']);
    check(r'$\operatorname {Im} f$', ['im', 'f']);
    check(r'$\mathbb{Z}/n\mathbb{Z}$', ['z', 'nz']);
    check('Z/nZ', ['z', 'nz']);
    check(r'$\frac{a}{b}$', ['frac', 'a', 'b']);
    check(r'$\text{noyau de } f$', ['noyau', 'de', 'f']);
    check(r'$\varepsilon > 0$', ['epsilon', '0']);
    check(r'$e^{i\pi}$', ['e', 'i', 'pi']);
    check(r'$\mathbf{1_{A}}$', ['1', 'a']);
  });

  test('broken LaTeX does not stop the search', () {
    check(r'}} \', []);
    check(r'\mathbb', []);
    check(r'\mathbb{', []);
    check(r'\{ x \}', ['x']);
    check(r'\$5', ['5']);
  });
}
