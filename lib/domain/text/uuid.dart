import 'dart:math';

/// A new random identifier (UUID version 4, RFC 9562), such as
/// "3f2b8c1e-9d47-4a6b-8f05-6c1d2e3a4b5c". Two devices never make the same one.
///
/// Random.secure: an ordinary Random could start the same way on two devices.
String newUuid([Random? random]) {
  random ??= Random.secure();
  final bytes = List.generate(16, (_) => random!.nextInt(256));
  // The version and the variant, at the places the standard gives them.
  bytes[6] = bytes[6] & 0x0F | 0x40;
  bytes[8] = bytes[8] & 0x3F | 0x80;
  final hex = [for (final byte in bytes) byte.toRadixString(16).padLeft(2, '0')]
      .join();
  return [
    hex.substring(0, 8),
    hex.substring(8, 12),
    hex.substring(12, 16),
    hex.substring(16, 20),
    hex.substring(20),
  ].join('-');
}

/// True if [text] is written as [newUuid] does, for any version of UUID.
bool isUuid(String text) => _uuid.hasMatch(text);

final _uuid = RegExp(
  r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
);
