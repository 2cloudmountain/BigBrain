import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart' show XFile;

import '../../domain/models/ai_request.dart';

/// Lets the user [pick] photos, then prepares them one by one: for the new
/// course and the chat.
///
/// [onToPrepare] receives how many are still being shrunk, and [onReady] each
/// photo once it can be sent. [room]: how many can still be added, null for no
/// limit; the others are left out. Stops without a word once [isClosed].
///
/// Returns null if all went well, otherwise the message to show.
Future<String?> addPhotos({
  required Future<List<XFile>> Function() pick,
  required Future<AiFile> Function(XFile photo) prepare,
  required void Function(int count) onToPrepare,
  required void Function(AiFile photo) onReady,
  required bool Function() isClosed,
  int? room,
  String? tooManyMessage,
}) async {
  var unreadable = 0;
  var isOverLimit = false;
  try {
    var photos = await pick();
    if (room != null && photos.length > room) {
      isOverLimit = true;
      photos = photos.take(room).toList();
    }
    if (isClosed()) return null;
    onToPrepare(photos.length);
    // One at a time: a full-size photo takes a lot of memory.
    for (final (index, photo) in photos.indexed) {
      AiFile? file;
      try {
        file = await prepare(photo);
      } catch (error) {
        debugPrint('addPhotos: ${error.runtimeType}');
        unreadable++;
      }
      if (isClosed()) return null;
      if (file != null) onReady(file);
      onToPrepare(photos.length - 1 - index);
    }
  } catch (error) {
    debugPrint('addPhotos: ${error.runtimeType}');
    return 'Impossible d’ajouter des photos.';
  }
  return switch (unreadable) {
    0 => isOverLimit ? tooManyMessage : null,
    1 => 'Une photo est illisible : elle n’a pas été ajoutée.',
    _ => '$unreadable photos sont illisibles : elles n’ont pas été ajoutées.',
  };
}
