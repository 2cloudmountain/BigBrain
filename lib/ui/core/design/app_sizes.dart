import 'package:material_ui/material_ui.dart';

/// Spacing, sizing, shape, breakpoint, and motion tokens (DESIGN.md sections 4-11).
abstract final class AppSizes {
  // Spacing scale (section 4).
  static const double spaceNone = 0;
  static const double spaceXs = 4;
  static const double spaceS = 8;
  static const double spaceM = 14;
  static const double spaceL = 20;
  static const double spaceXl = 28;
  static const double spaceXxl = 44;

  /// Horizontal reading margin (section 4).
  static const double pageMargin = spaceL;

  /// Horizontal margin of the text of a card (section 6 D).
  static const double cardMargin = 22;

  /// Dialog margin (section 7).
  static const double dialogPadding = 24;

  /// Between the title and the content of a dialog, as in AlertDialog.
  static const double dialogContentTop = 16;

  // Shape and borders (sections 4, 7, 8).
  static const double hairline = 1;
  static const double fieldUnderline = 2;
  static const double fieldUnderlineFocused = 4;
  static const double focusOutline = 3;
  static const double artStroke = 1.6;

  // Accessibility (section 11).
  static const double minTouchTarget = 48;
  static const double maxDisplayTextScale = 1.3;

  // Breakpoints and responsive dimensions (section 6).
  static const double mediumBreakpoint = 600;
  static const double wideBreakpoint = 1000;
  static const double maxReadingWidth = 680;
  static const double wideHeaderWidth = 380;

  // Tab header (template A, section 6).
  static const double giantWordTop = 14;
  static const double giantWordBottom = 16;
  static const double giantWordCapHeight = 84;
  static const double giantWordCapHeightWide = 168;
  static const double collapsedBarHeight = 64;

  // Header B / C dimensions (sections 5, 6).
  static const double headerTopBarHeight = 48;
  static const double headerBodyMinHeight = 128; // 48 + 128 = 176 total
  static const double artMinSize = 84;
  static const double headerArtMinFraction = 0.35;
  static const double headerArtDefaultFraction = 0.40;
  static const double headerArtMaxFraction = 0.50;

  /// Below this width, or above this text scale, the path of a folder leaves
  /// the top row of the header for its own line (section 7, "Chemin").
  static const double pathMinWidth = 160;
  static const double pathMaxInlineTextScale = 1.3;

  // Tree of folders (section 7): shift per level, and how many levels shift.
  static const double treeIndent = spaceL;
  static const int treeMaxIndents = 4;

  // Template F frieze (section 6).
  static const double friezeHeight = 210;

  /// Under this window height, there is little room (section 6 A).
  static const double lowWindowHeight = 420;

  // Navigation (sections 6, 7).
  static const double navBarHeight = 78;
  static const double navActiveBarHeight = 5;
  static const double navPillHeight = 48;
  static const double badgeHeight = 20;

  // Subject bands and wide vertical posters (sections 6, 7).
  static const double bandHeight = 92;
  static const double bandCompactHeight = 84;
  static const int bandCompactThreshold = 6;
  static const double widePosterWidth = 212;
  static const List<double> widePosterHeights = [330, 382, 300, 356];
  static const double widePosterTextAreaReserve = 122;
  static const double wideMinHeightForFixedLayout = 560;
  static const double minBlueFlatTextSize = 17;
  static const double wideActionMinWidth = 280;
  static const double wideActionMinHeight = 180;

  // Component minimum heights and icon sizes (section 7).
  static const double actionMinHeight = 66;
  static const double actionBottomMinHeight = 92;
  static const double choiceMinHeight = 92;
  static const double gradeMinHeight = 100;
  static const double rowMinHeight = 66;
  static const double fieldMinHeight = 64;
  static const double menuRowMinHeight = 48;
  static const double statusIndicatorSize = 40;
  static const double statusRingStroke = 4;
  static const double iconSize = 24;
  static const double choiceIconSize = 28;
  static const double actionIconSize = 32;

  // Conversation with the AI (section 7). Large text: the question needs the
  // width more than its shift.
  static const double questionIndent = minTouchTarget;
  static const int questionMaxLines = 6;
  static const double questionPhotoHeight = 200;
  static const double messageBarHeight = 66;
  static const double messageBarLeadingWidth = 56;
  static const double messageBarMaxFraction = 0.4;

  // Page thumbnails in the new course list (section 7).
  static const double thumbnailWidth = 72;
  static const double thumbnailHeight = 96;

  // Motion (sections 7, 9).
  static const Duration motionDuration = Duration(milliseconds: 220);
  static const Curve motionCurve = Curves.easeOutCubic;
  static const Duration ringSpinDuration = Duration(milliseconds: 1200);
}
