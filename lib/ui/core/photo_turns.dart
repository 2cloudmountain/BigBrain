import 'package:flutter/foundation.dart';

import '../../domain/models/ai_request.dart';

/// [photos] with [turned] in the place of the same photo before its turn.
List<AiFile> replacePhoto(List<AiFile> photos, AiFile turned) => [
  for (final photo in photos)
    identical(photo.original, turned.original) ? turned : photo,
];

/// The turns asked by the user, for the new course and the chat.
///
/// Turning the pixels takes a moment. Every tap is counted at once, shown with
/// [shownTurns], then the photos are really turned, one at a time. A photo is
/// known by its original: it can be moved or removed meanwhile.
class PhotoTurns {
  PhotoTurns({
    required this._turnPhoto,
    required this._photos,
    required this._onTurned,
    required this._onChanged,
  });

  final Future<AiFile> Function(AiFile photo, int quarterTurns) _turnPhoto;

  /// The photos that can be turned, as they are now.
  final List<AiFile> Function() _photos;

  /// To put the turned photo in the place of the old one: see [replacePhoto].
  final void Function(AiFile turned) _onTurned;
  final VoidCallback _onChanged;

  /// For each original, the quarter turns that its bytes do not have yet.
  final _pending = Map<AiFile, int>.identity();
  bool _isRunning = false;

  /// True while the bytes of a photo are not what the screen shows: nothing
  /// must be sent.
  bool get isTurning => _pending.isNotEmpty;

  /// By how many quarter turns to draw the original of [photo].
  int shownTurns(AiFile photo) =>
      (photo.quarterTurns + (_pending[photo.original] ?? 0)) % 4;

  /// Adds a quarter turn clockwise. Returns the message to show if a photo
  /// could not be turned.
  Future<String?> turn(AiFile photo) async {
    if (_find(photo.original) == null) return null;
    _pending.update(photo.original, (count) => count + 1, ifAbsent: () => 1);
    _onChanged();
    // The loop already running will do it.
    if (_isRunning) return null;
    _isRunning = true;
    var hasFailed = false;
    while (_pending.isNotEmpty) {
      final MapEntry(key: original, value: count) = _pending.entries.first;
      // Not [photo]: it may have been turned since the screen was drawn.
      final current = _find(original);
      try {
        // Null: it left the screen while it waited.
        final turned = current == null
            ? null
            : await _turnPhoto(current, count);
        final asked = _pending.remove(original);
        // Null: removed by the user meanwhile.
        if (asked == null) continue;
        if (turned != null) {
          _onTurned(turned);
          if (asked > count) _pending[original] = asked - count;
        }
      } catch (error) {
        debugPrint('PhotoTurns: ${error.runtimeType}');
        // The screen shows again what would be sent.
        if (_pending.remove(original) != null) hasFailed = true;
      }
      _onChanged();
    }
    _isRunning = false;
    return hasFailed ? 'Impossible de pivoter cette photo.' : null;
  }

  AiFile? _find(AiFile original) => _photos()
      .where((photo) => identical(photo.original, original))
      .firstOrNull;

  /// To call when [photo] is removed.
  void forget(AiFile photo) => _pending.remove(photo.original);

  /// To call when the screen is closed.
  void close() => _pending.clear();
}
