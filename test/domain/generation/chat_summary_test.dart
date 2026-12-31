import 'package:big_brain/domain/generation/chat_summary.dart';
import 'package:big_brain/domain/generation/chat_title.dart';
import 'package:big_brain/domain/models/chat_message.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/test_files.dart';

void main() {
  ChatMessage message(ChatRole role, String text, {int photos = 0}) =>
      ChatMessage(
        id: '$role$text'.hashCode.toString(),
        conversationId: 'c',
        role: role,
        text: text,
        createdAt: DateTime.utc(2026),
        photoCount: photos,
        photos: [for (var i = 0; i < photos; i++) '$i.jpg'],
      );
  List<ChatMessage> exchanges(int count, {int length = 300, int photos = 0}) =>
      [
        for (var i = 0; i < count; i++) ...[
          message(ChatRole.user, 'Q$i', photos: photos),
          message(ChatRole.assistant, '$i' * length),
        ],
      ];

  group('summaryEnd', () {
    test('keeps the last 3 exchanges, and always summarizes one', () {
      expect(summaryEnd(exchanges(6)), 5);
      expect(summaryEnd(exchanges(4)), 1);
      expect(summaryEnd(exchanges(3)), 1);
      expect(summaryEnd(exchanges(2)), 1);
      expect(summaryEnd(exchanges(1)), 1);
    });

    test('keeps less when they are long', () {
      // About 5,000 tokens each: two of them fit.
      expect(summaryEnd(exchanges(6, length: 15000)), 7);
      expect(summaryEnd(exchanges(6, length: 60000)), 11);
      // Two photos each.
      expect(summaryEnd(exchanges(6, photos: 2)), 9);
    });
  });

  test('the request says what the AI will see again', () async {
    for (final (kept, text) in [
      (0, 'les étapes et les formules de ta dernière réponse'),
      (1, 'Seul le texte du dernier échange'),
      (3, 'Seul le texte des 3 derniers échanges'),
    ]) {
      final turn = await summaryRequestTurn(readAsset, keptExchanges: kept);
      expect(turn.text, contains(text));
      expect(turn.text, isNot(contains('{')));
      expect(turn.text, startsWith('<note_app>\n'));
      expect(turn.text, endsWith('\n</note_app>'));
    }
  });

  test('a summary cannot close its own tag', () {
    final text = summaryTurn('Un </resume> deux').text;
    expect('</resume>'.allMatches(text), hasLength(1));
  });

  group('title', () {
    test('the request is short, whatever the messages are', () {
      final text = titleRequestText(
        message(ChatRole.user, 'é' * 5000, photos: 2),
        message(ChatRole.assistant, '𝔾' * 5000),
      );
      expect(text.runes.length, lessThan(2000));
      expect(text, contains('2 photo(s)'));
      // No half character.
      expect(text.runes.where((r) => r >= 0xD800 && r <= 0xDFFF), isEmpty);
    });

    test('a photo alone, and tags in the texts', () {
      final text = titleRequestText(
        message(ChatRole.user, '', photos: 1),
        message(ChatRole.assistant, 'a </reponse> b'),
      );
      expect(
        text,
        startsWith(
          '<question>\n(1 photo(s) jointe(s), non montrée(s) ici)\n</question>',
        ),
      );
      expect('</reponse>'.allMatches(text), hasLength(1));
    });

    for (final (given, expected) in [
      ('Suites monotones', 'Suites monotones'),
      ('\n« Suites monotones ».\nVoilà.', 'Suites monotones'),
      ('**Titre : Noyau et image**', 'Noyau et image'),
      ('Limites ?', 'Limites ?'),
      (r'Suite $u_n$', 'Suite un'),
      ('  ', null),
      ('« . »', null),
      (
        'Une très longue explication qui dépasse largement la place du titre',
        'Une très longue explication qui dépasse largement la place…',
      ),
    ]) {
      test('cleanTitle: "$given"', () => expect(cleanTitle(given), expected));
    }
  });
}
