import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:big_brain/domain/models/card_draft.dart';
import 'package:big_brain/domain/models/card_flag.dart';
import 'package:big_brain/domain/models/card_type.dart';
import 'package:flutter_test/flutter_test.dart';

const _randomStringSeed = 20260501;
const _structuredJsonSeed = 20260502;
const _mutatedSampleSeed = 20260503;
const _fromJsonMapSeed = 20260504;
const _validRoundTripSeed = 20260505;

const _jsonAlphabet =
    'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789'
    '{}[]:,"\\-+. \t\n\r/\$éàèç🔥';

String _formatFailure({
  required int seed,
  required int iteration,
  required Object? input,
  required Object error,
}) {
  final formattedInput = input is String ? jsonEncode(input) : input.toString();
  return 'seed=$seed, iteration=$iteration\n'
      '  input=$formattedInput\n'
      '  unexpected error (${error.runtimeType}): $error';
}

String _randomString(Random rng, {required int maxLength}) {
  final length = rng.nextInt(maxLength + 1);
  final buffer = StringBuffer();
  for (var i = 0; i < length; i++) {
    buffer.write(_jsonAlphabet[rng.nextInt(_jsonAlphabet.length)]);
  }
  return buffer.toString();
}

/// Same, for the text of a valid card: no tab and no \r, which are refused as
/// the remains of a LaTeX command (see CardDraft).
String _randomCardText(Random rng, {required int maxLength}) =>
    _randomString(rng, maxLength: maxLength).replaceAll(RegExp(r'[\t\r]'), ' ');

/// Generates a random JSON-encodable value (primitives, lists, maps).
Object? _randomJsonValue(Random rng, {int depth = 0}) {
  final maxChoice = depth >= 3 ? 5 : 8;
  switch (rng.nextInt(maxChoice)) {
    case 0:
      return null;
    case 1:
      return rng.nextBool();
    case 2:
      return rng.nextInt(100000) - 50000;
    case 3:
      return (rng.nextDouble() - 0.5) * 1e6;
    case 4:
      final special = [
        '',
        'memorize',
        'understand',
        'none',
        'extra',
        'uncertain',
        'MEMORIZE',
        'par_coeur',
        r'$x^2 + 1$',
        'ligne 1\nligne 2',
        'éàç 🔥',
        _randomString(rng, maxLength: 30),
      ];
      return special[rng.nextInt(special.length)];
    case 5:
      final len = rng.nextInt(5);
      return [
        for (var i = 0; i < len; i++) _randomJsonValue(rng, depth: depth + 1),
      ];
    case 6:
      return _randomCardLikeMap(rng, depth: depth + 1);
    default:
      final len = rng.nextInt(5);
      return {
        for (var i = 0; i < len; i++)
          _randomString(rng, maxLength: 10): _randomJsonValue(
            rng,
            depth: depth + 1,
          ),
      };
  }
}

Map<String, Object?> _randomCardLikeMap(Random rng, {int depth = 0}) {
  const knownKeys = ['type', 'context', 'front', 'back', 'flag'];
  final map = <String, Object?>{};
  for (final key in knownKeys) {
    final action = rng.nextInt(4);
    if (action == 0) {
      // Omit key.
      continue;
    } else if (action == 1) {
      // Valid value for this key.
      map[key] = switch (key) {
        'type' => CardType.values[rng.nextInt(CardType.values.length)].name,
        'flag' => CardFlag.values[rng.nextInt(CardFlag.values.length)].name,
        _ => _randomString(rng, maxLength: 40),
      };
    } else {
      // Arbitrary (possibly wrong-typed or invalid) JSON value.
      map[key] = _randomJsonValue(rng, depth: depth + 1);
    }
  }
  if (rng.nextBool()) {
    map['extra_${rng.nextInt(10)}'] = _randomJsonValue(rng, depth: depth + 1);
  }
  return map;
}

/// Generates a random Dart value (including non-JSON types) for direct
/// [CardDraft.fromJson] fuzzing.
Object? _randomDartValue(Random rng) {
  switch (rng.nextInt(11)) {
    case 0:
      return null;
    case 1:
      return rng.nextBool();
    case 2:
      return rng.nextInt(1000) - 500;
    case 3:
      return double.nan;
    case 4:
      return double.infinity;
    case 5:
      return const [1, 'a'];
    case 6:
      return const {'nested': true};
    case 7:
      return Object();
    case 8:
      return CardType.values[rng.nextInt(CardType.values.length)].name;
    case 9:
      return CardFlag.values[rng.nextInt(CardFlag.values.length)].name;
    default:
      return _randomString(rng, maxLength: 30);
  }
}

void _assertValidDraft(CardDraft draft, {required String reason}) {
  expect(CardType.values, contains(draft.type), reason: reason);
  expect(CardFlag.values, contains(draft.flag), reason: reason);
  expect(draft.context, isA<String>(), reason: reason);
  expect(draft.front, isA<String>(), reason: reason);
  expect(draft.back, isA<String>(), reason: reason);
}

String _mutateText(Random rng, String source) {
  var result = source;
  final ops = 1 + rng.nextInt(4);
  for (var i = 0; i < ops; i++) {
    if (result.isEmpty) {
      result = _randomString(rng, maxLength: 20);
      continue;
    }
    switch (rng.nextInt(5)) {
      case 0: // Truncate
        result = result.substring(0, rng.nextInt(result.length));
      case 1: // Delete slice
        final start = rng.nextInt(result.length);
        final end = min(result.length, start + 1 + rng.nextInt(50));
        result = result.substring(0, start) + result.substring(end);
      case 2: // Duplicate slice
        final start = rng.nextInt(result.length);
        final end = min(result.length, start + 1 + rng.nextInt(40));
        result =
            result.substring(0, end) +
            result.substring(start, end) +
            result.substring(end);
      case 3: // Insert random characters
        final pos = rng.nextInt(result.length + 1);
        result =
            result.substring(0, pos) +
            _randomString(rng, maxLength: 15) +
            result.substring(pos);
      case 4: // Swap two slices
        final a = rng.nextInt(result.length);
        final b = rng.nextInt(result.length);
        final low = min(a, b);
        final high = max(a, b);
        result =
            result.substring(high) +
            result.substring(low, high) +
            result.substring(0, low);
    }
  }
  return result;
}

void main() {
  group('CardDraft JSON fuzz tests', () {
    test('1000 random raw strings return valid drafts or FormatException', () {
      final rng = Random(_randomStringSeed);

      for (var i = 0; i < 1000; i++) {
        final input = _randomString(rng, maxLength: 250);
        try {
          final drafts = CardDraft.listFromJson(input);
          for (final draft in drafts) {
            _assertValidDraft(
              draft,
              reason: 'seed=$_randomStringSeed, iteration=$i, input=$input',
            );
          }
        } on FormatException {
          // Expected for malformed JSON or invalid card schema.
        } catch (error) {
          fail(
            _formatFailure(
              seed: _randomStringSeed,
              iteration: i,
              input: input,
              error: error,
            ),
          );
        }
      }
    });

    test('1000 random structured JSON values return valid drafts or FormatException', () {
      final rng = Random(_structuredJsonSeed);

      for (var i = 0; i < 1000; i++) {
        final Object? payload = rng.nextInt(3) == 0
            ? _randomJsonValue(rng)
            : [
                for (var j = 0; j < rng.nextInt(6); j++)
                  rng.nextBool()
                      ? _randomCardLikeMap(rng)
                      : _randomJsonValue(rng),
              ];
        final input = jsonEncode(payload);

        try {
          final drafts = CardDraft.listFromJson(input);
          for (final draft in drafts) {
            _assertValidDraft(
              draft,
              reason: 'seed=$_structuredJsonSeed, iteration=$i, input=$input',
            );
          }
        } on FormatException {
          // Expected when schema constraints are violated.
        } catch (error) {
          fail(
            _formatFailure(
              seed: _structuredJsonSeed,
              iteration: i,
              input: input,
              error: error,
            ),
          );
        }
      }
    });

    test('500 mutations of assets/examples/cards.json return valid drafts or FormatException', () {
      final rng = Random(_mutatedSampleSeed);
      final sampleSource = File('assets/examples/cards.json')
          .readAsStringSync();

      for (var i = 0; i < 500; i++) {
        final input = _mutateText(rng, sampleSource);
        try {
          final drafts = CardDraft.listFromJson(input);
          for (final draft in drafts) {
            _assertValidDraft(
              draft,
              reason:
                  'seed=$_mutatedSampleSeed, iteration=$i, '
                  'input=${jsonEncode(input)}',
            );
          }
        } on FormatException {
          // Expected for corrupted JSON or corrupted fields.
        } catch (error) {
          fail(
            _formatFailure(
              seed: _mutatedSampleSeed,
              iteration: i,
              input: input,
              error: error,
            ),
          );
        }
      }
    });

    test('1000 random maps to CardDraft.fromJson return valid draft or FormatException', () {
      final rng = Random(_fromJsonMapSeed);
      const keys = ['type', 'context', 'front', 'back', 'flag', 'other'];

      for (var i = 0; i < 1000; i++) {
        final map = <String, Object?>{};
        for (final key in keys) {
          if (rng.nextInt(4) != 0) {
            map[key] = _randomDartValue(rng);
          }
        }

        try {
          final draft = CardDraft.fromJson(map);
          _assertValidDraft(
            draft,
            reason: 'seed=$_fromJsonMapSeed, iteration=$i, map=$map',
          );
        } on FormatException {
          // Expected for missing keys, wrong types, or unknown enum values.
        } catch (error) {
          fail(
            _formatFailure(
              seed: _fromJsonMapSeed,
              iteration: i,
              input: map,
              error: error,
            ),
          );
        }
      }
    });

    test('300 random valid card lists parse faithfully without throwing', () {
      final rng = Random(_validRoundTripSeed);

      for (var i = 0; i < 300; i++) {
        final count = rng.nextInt(8);
        final expected = <CardDraft>[];
        final encodedList = <Map<String, Object?>>[];

        for (var j = 0; j < count; j++) {
          final type = CardType.values[rng.nextInt(CardType.values.length)];
          final omitFlag = rng.nextInt(3) == 0;
          final nullFlag = !omitFlag && rng.nextInt(4) == 0;
          final flag = (omitFlag || nullFlag)
              ? CardFlag.none
              : CardFlag.values[rng.nextInt(CardFlag.values.length)];
          final context = _randomCardText(rng, maxLength: 60);
          final front = _randomCardText(rng, maxLength: 120);
          final back = _randomCardText(rng, maxLength: 120);

          expected.add(
            CardDraft(
              type: type,
              context: context,
              front: front,
              back: back,
              flag: flag,
            ),
          );

          final jsonMap = <String, Object?>{
            'type': type.name,
            'context': context,
            'front': front,
            'back': back,
            if (!omitFlag) 'flag': nullFlag ? null : flag.name,
            if (rng.nextBool()) 'ignored': _randomJsonValue(rng),
          };
          encodedList.add(jsonMap);
        }

        final source = jsonEncode(encodedList);
        final parsed = CardDraft.listFromJson(source);
        final ctx = 'seed=$_validRoundTripSeed, iteration=$i, source=$source';

        expect(parsed, hasLength(expected.length), reason: ctx);
        for (var j = 0; j < expected.length; j++) {
          expect(parsed[j].type, expected[j].type, reason: ctx);
          expect(parsed[j].context, expected[j].context, reason: ctx);
          expect(parsed[j].front, expected[j].front, reason: ctx);
          expect(parsed[j].back, expected[j].back, reason: ctx);
          expect(parsed[j].flag, expected[j].flag, reason: ctx);
        }
      }
    });
  });
}
