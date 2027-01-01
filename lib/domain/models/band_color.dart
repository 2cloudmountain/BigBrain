import 'subject.dart';

/// Color of the band of a main folder in the lists (DESIGN.md section 5).
///
/// It is saved with the folder, so adding another folder never changes it. The
/// names are stored in the database and in the backups: do not rename them.
/// The order is the one followed to avoid the color of a neighbor.
enum BandColor {
  coral,
  blue,
  apricot,
  cream;

  /// The color that goes with the art panel [index] (modulo 8). The panel of a
  /// folder is its id.
  static BandColor ofArt(int index) => switch (index % 8) {
    0 || 5 => coral,
    1 || 7 => blue,
    2 || 6 => apricot,
    _ => cream,
  };
}

/// Chooses a color for each of the main folders [roots] that has none, by id
/// of the folder. [roots] must be in the order of the screen.
///
/// Each one takes the color of its art panel, or the next one that neither of
/// its neighbors has. The colors already chosen never change.
Map<int, BandColor> missingBandColors(List<Subject> roots) {
  final chosen = <int, BandColor>{};
  BandColor? previous;
  for (final (index, subject) in roots.indexed) {
    var color = subject.bandColor;
    if (color == null) {
      final next = index + 1 < roots.length ? roots[index + 1].bandColor : null;
      color = BandColor.ofArt(subject.id);
      // Four colors and two neighbors: one is always free.
      while (color == previous || color == next) {
        color = BandColor.values[(color!.index + 1) % BandColor.values.length];
      }
      chosen[subject.id] = color!;
    }
    previous = color;
  }
  return chosen;
}
