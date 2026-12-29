import 'package:material_ui/material_ui.dart';

/// Text styles of the "Mot géant" design system (DESIGN.md sections 3, 6, 7).
///
/// Uses only the bundled Outfit font in weights 400, 500, and 600.
abstract final class AppText {
  static const String fontFamily = 'Outfit';

  /// For a big text that can end with "…": it is then clipped to its own box,
  /// and the lines of the big styles are lower than their letters. The first
  /// line keeps room for its accents ("É"), the last one for its descenders.
  static const TextHeightBehavior wholeLetters = TextHeightBehavior(
    applyHeightToFirstAscent: false,
    applyHeightToLastDescent: false,
  );

  /// Giant word of tab headers on phones and tablets (62 / 1.0, w500, -2.5).
  static const TextStyle giant = TextStyle(
    fontFamily: fontFamily,
    fontSize: 62,
    height: 1.0,
    fontWeight: FontWeight.w500,
    letterSpacing: -2.5,
  );

  /// Giant word of tab headers on wide screens >= 1000 dp (DESIGN.md section 6).
  static const TextStyle giantWide = TextStyle(
    fontFamily: fontFamily,
    fontSize: 194,
    height: 1.0,
    fontWeight: FontWeight.w500,
    letterSpacing: -7.8,
  );

  /// Title of a colored header (43 / 0.98, w500, -1.7).
  static const TextStyle poster = TextStyle(
    fontFamily: fontFamily,
    fontSize: 43,
    height: 0.98,
    fontWeight: FontWeight.w500,
    letterSpacing: -1.7,
  );

  /// Full-screen verdict / summary title (57 / 0.92, w500, -2.5).
  static const TextStyle verdict = TextStyle(
    fontFamily: fontFamily,
    fontSize: 57,
    height: 0.92,
    fontWeight: FontWeight.w500,
    letterSpacing: -2.5,
  );

  /// Title of a colored header on wide screens >= 1000 dp (88 / 0.95, w500, -3.4).
  static const TextStyle posterWide = TextStyle(
    fontFamily: fontFamily,
    fontSize: 88,
    height: 0.95,
    fontWeight: FontWeight.w500,
    letterSpacing: -3.4,
  );

  /// Large primary action text on wide screens >= 1000 dp (DESIGN.md section 6).
  static const TextStyle wideAction = TextStyle(
    fontFamily: fontFamily,
    fontSize: 50,
    height: 1.0,
    fontWeight: FontWeight.w500,
    letterSpacing: -1.5,
  );

  /// Reduced title after scrolling (28 / 1.1, w500, -0.7).
  static const TextStyle bar = TextStyle(
    fontFamily: fontFamily,
    fontSize: 28,
    height: 1.1,
    fontWeight: FontWeight.w500,
    letterSpacing: -0.7,
  );

  /// Subject name, primary action block, and dialog title (26 / 1.05, w500, -0.3).
  static const TextStyle band = TextStyle(
    fontFamily: fontFamily,
    fontSize: 26,
    height: 1.05,
    fontWeight: FontWeight.w500,
    letterSpacing: -0.3,
  );

  /// Block heading, form value, empty-state message (21 / 1.2, w500, 0).
  static const TextStyle heading = TextStyle(
    fontFamily: fontFamily,
    fontSize: 21,
    height: 1.2,
    fontWeight: FontWeight.w500,
    letterSpacing: 0,
  );

  /// Question and answer of a card (21 / 1.55, w400, 0).
  static const TextStyle reading = TextStyle(
    fontFamily: fontFamily,
    fontSize: 21,
    height: 1.55,
    fontWeight: FontWeight.w400,
    letterSpacing: 0,
  );

  /// Course text and explanations (17 / 1.5, w400, 0).
  static const TextStyle body = TextStyle(
    fontFamily: fontFamily,
    fontSize: 17,
    height: 1.5,
    fontWeight: FontWeight.w400,
    letterSpacing: 0,
  );

  /// Row title and choice block label (18 / 1.25, w600, 0).
  static const TextStyle strong = TextStyle(
    fontFamily: fontFamily,
    fontSize: 18,
    height: 1.25,
    fontWeight: FontWeight.w600,
    letterSpacing: 0,
  );

  /// Name of a rating block (DESIGN.md section 7: 17, w600).
  static const TextStyle gradeLabel = TextStyle(
    fontFamily: fontFamily,
    fontSize: 17,
    height: 1.25,
    fontWeight: FontWeight.w600,
    letterSpacing: 0,
  );

  /// Secondary text, field label, and snack bar text (16 / 1.35, w400, 0).
  static const TextStyle small = TextStyle(
    fontFamily: fontFamily,
    fontSize: 16,
    height: 1.35,
    fontWeight: FontWeight.w400,
    letterSpacing: 0,
  );

  /// Menu item text (DESIGN.md section 7: 16, w500).
  static const TextStyle menuItem = TextStyle(
    fontFamily: fontFamily,
    fontSize: 16,
    height: 1.25,
    fontWeight: FontWeight.w500,
    letterSpacing: 0,
  );

  /// Inactive navigation label (15 / 1.2, w400, 0).
  static const TextStyle label = TextStyle(
    fontFamily: fontFamily,
    fontSize: 15,
    height: 1.2,
    fontWeight: FontWeight.w400,
    letterSpacing: 0,
  );

  /// Active navigation label (15 / 1.2, w600, 0).
  static const TextStyle labelActive = TextStyle(
    fontFamily: fontFamily,
    fontSize: 15,
    height: 1.2,
    fontWeight: FontWeight.w600,
    letterSpacing: 0,
  );

  /// Uppercase tag (14 / 1.2, w600, 0.8).
  static const TextStyle tag = TextStyle(
    fontFamily: fontFamily,
    fontSize: 14,
    height: 1.2,
    fontWeight: FontWeight.w600,
    letterSpacing: 0.8,
  );

  /// Count badge text: the only text below 14 dp (DESIGN.md section 7: 12, w600).
  static const TextStyle badge = TextStyle(
    fontFamily: fontFamily,
    fontSize: 12,
    height: 1.0,
    fontWeight: FontWeight.w600,
    letterSpacing: 0,
  );
}
