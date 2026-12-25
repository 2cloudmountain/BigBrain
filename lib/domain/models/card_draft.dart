import 'dart:convert';

import '../text/broken_latex.dart';
import 'card_flag.dart';
import 'card_type.dart';

/// A card that is not in the database yet: only what the AI writes.
///
/// It has no id and no review state: the database gives the id, and
/// CardRepository gives the first review state when it saves the card.
/// The same JSON format is used for the sample cards (step 1.2) and for the
/// cards written by the AI (phase 3).
class CardDraft {
  const CardDraft({
    required this.type,
    required this.context,
    required this.front,
    required this.back,
    this.flag = CardFlag.none,
  });

  final CardType type;
  final String context;
  final String front;
  final String back;
  final CardFlag flag;

  /// Builds a draft from one decoded JSON object, e.g.
  /// {"type": "memorize", "context": "...", "front": "...", "back": "...",
  ///  "flag": "none"}.
  ///
  /// "flag" may be missing (then it is none). Any other problem (missing key,
  /// value that is not a text, unknown type or flag) throws a FormatException.
  factory CardDraft.fromJson(Map<String, Object?> json) {
    final flagName = json['flag'];
    return CardDraft(
      type: _readEnum(CardType.values, json, 'type'),
      context: _readString(json, 'context'),
      front: _readString(json, 'front'),
      back: _readString(json, 'back'),
      flag: flagName == null
          ? CardFlag.none
          : _readEnum(CardFlag.values, json, 'flag'),
    );
  }

  /// Reads a whole JSON text that contains a list of cards.
  static List<CardDraft> listFromJson(String source) {
    // jsonDecode turns the text into Dart values: List, Map, String, ...
    final decoded = jsonDecode(source);
    if (decoded is! List) {
      throw const FormatException('Cards: the JSON must be a list.');
    }
    return [
      for (final item in decoded)
        if (item is Map<String, Object?>)
          CardDraft.fromJson(item)
        else
          throw FormatException('Cards: each card must be an object.', item),
    ];
  }

  static String _readString(Map<String, Object?> json, String key) {
    final value = json[key];
    if (value is! String) {
      throw FormatException('Card: "$key" is missing or is not a text.', json);
    }
    if (hasBrokenLatex(value)) {
      throw FormatException(
        'Card: "$key" contains a control character. In JSON, the \\ of a '
        'LaTeX command must be doubled.',
        json,
      );
    }
    return value;
  }

  /// Finds the enum value whose name is json[key], e.g. "memorize".
  static T _readEnum<T extends Enum>(
    List<T> values,
    Map<String, Object?> json,
    String key,
  ) {
    final name = _readString(json, key);
    for (final value in values) {
      if (value.name == name) return value;
    }
    throw FormatException('Card: unknown $key "$name".', json);
  }
}
