import 'package:material_ui/material_ui.dart';

/// Color tokens of the "Mot géant" design system (DESIGN.md section 2).
///
/// The four flat poster colors ([coral], [blue], [apricot], [cream]) and
/// [onFlat] never change between light and dark themes.
class AppColors extends ThemeExtension<AppColors> {
  const AppColors({
    required this.page,
    required this.paper,
    required this.ink,
    required this.inkSoft,
    required this.action,
    required this.onAction,
    required this.line,
    required this.error,
    required this.snackBarAction,
    required this.question,
  });

  /// Tab background.
  final Color page;

  /// Reading area, navigation, dialogs, and forms.
  final Color paper;

  /// Primary text and icons on [page] and [paper].
  final Color ink;

  /// Secondary text on [page] and [paper] only.
  final Color inkSoft;

  /// Primary action block background.
  final Color action;

  /// Text and icon on [action].
  final Color onAction;

  /// 1 dp hairlines between lines in the same reading area.
  final Color line;

  /// Error text and underlines on [page] and [paper].
  final Color error;

  /// Action text color inside a snack bar.
  final Color snackBarAction;

  /// Block of a question in a conversation, with [ink] text: [page] in light
  /// mode, [line] over [paper] in dark mode.
  final Color question;

  // Flat poster colors: identical in light and dark modes.
  static const Color coral = Color(0xFFF3A89C);
  static const Color blue = Color(0xFF4F8FD0);
  static const Color apricot = Color(0xFFF7CF9E);
  static const Color cream = Color(0xFFFBF8F2);

  /// Text, icons, and black shapes on any flat color or art panel.
  static const Color onFlat = Color(0xFF111111);

  static const Color _lightInk = Color(0xFF111111);
  static const Color _darkInk = Color(0xFFF5EFE4);

  static const AppColors light = AppColors(
    page: Color(0xFFE8E1D6),
    paper: Color(0xFFFBF8F2),
    ink: _lightInk,
    inkSoft: Color(0xFF4A453D),
    action: _lightInk,
    onAction: Color(0xFFFFFFFF),
    line: Color(0x2E111111), // ink at 18 %
    error: Color(0xFFA3281B),
    snackBarAction: coral,
    question: Color(0xFFE8E1D6),
  );

  static const AppColors dark = AppColors(
    page: Color(0xFF171512),
    paper: Color(0xFF24211C),
    ink: _darkInk,
    inkSoft: Color(0xFFC4BCAE),
    action: _darkInk,
    onAction: Color(0xFF111111),
    line: Color(0x33F5EFE4), // ink at 20 %
    error: Color(0xFFFF9E8F),
    snackBarAction: Color(0xFF111111), // onAction in dark mode
    question: Color(0xFF4E4A44),
  );

  /// Derived interaction and state colors from DESIGN.md sections 7 and 8.
  Color get actionPressed => action.withValues(alpha: 0.85);
  Color get actionDisabledBackground => ink.withValues(alpha: 0.12);
  Color get actionDisabledForeground => ink.withValues(alpha: 0.55);
  Color get disabledContent => ink.withValues(alpha: 0.40);
  Color get pressedVeil => ink.withValues(alpha: 0.08);
  Color get ringTrack => ink.withValues(alpha: 0.15);
  Color get switchInactiveTrack => ink.withValues(alpha: 0.25);
  Color get menuShadow => onFlat.withValues(alpha: 0.20);

  static AppColors of(BuildContext context) {
    final theme = Theme.of(context);
    return theme.extension<AppColors>() ??
        (theme.brightness == Brightness.dark ? dark : light);
  }

  @override
  AppColors copyWith({
    Color? page,
    Color? paper,
    Color? ink,
    Color? inkSoft,
    Color? action,
    Color? onAction,
    Color? line,
    Color? error,
    Color? snackBarAction,
    Color? question,
  }) {
    return AppColors(
      page: page ?? this.page,
      paper: paper ?? this.paper,
      ink: ink ?? this.ink,
      inkSoft: inkSoft ?? this.inkSoft,
      action: action ?? this.action,
      onAction: onAction ?? this.onAction,
      line: line ?? this.line,
      error: error ?? this.error,
      snackBarAction: snackBarAction ?? this.snackBarAction,
      question: question ?? this.question,
    );
  }

  @override
  AppColors lerp(ThemeExtension<AppColors>? other, double t) {
    if (other is! AppColors) return this;
    return AppColors(
      page: Color.lerp(page, other.page, t)!,
      paper: Color.lerp(paper, other.paper, t)!,
      ink: Color.lerp(ink, other.ink, t)!,
      inkSoft: Color.lerp(inkSoft, other.inkSoft, t)!,
      action: Color.lerp(action, other.action, t)!,
      onAction: Color.lerp(onAction, other.onAction, t)!,
      line: Color.lerp(line, other.line, t)!,
      error: Color.lerp(error, other.error, t)!,
      snackBarAction: Color.lerp(snackBarAction, other.snackBarAction, t)!,
      question: Color.lerp(question, other.question, t)!,
    );
  }
}
