import 'package:material_ui/material_ui.dart';

import 'design/app_colors.dart';
import 'design/app_sizes.dart';
import 'design/app_text.dart';

/// Theme used when the phone is in light mode (DESIGN.md sections 2-7, 13).
final ThemeData lightTheme = _buildTheme(Brightness.light, AppColors.light);

/// Theme used when the phone is in dark mode (DESIGN.md sections 2-7, 13).
final ThemeData darkTheme = _buildTheme(Brightness.dark, AppColors.dark);

ThemeData _buildTheme(Brightness brightness, AppColors colors) {
  const zeroShape = RoundedRectangleBorder(borderRadius: BorderRadius.zero);

  final colorScheme = ColorScheme(
    brightness: brightness,
    primary: colors.action,
    onPrimary: colors.onAction,
    secondary: AppColors.blue,
    onSecondary: AppColors.onFlat,
    error: colors.error,
    onError: colors.onAction,
    surface: colors.paper,
    onSurface: colors.ink,
    onSurfaceVariant: colors.inkSoft,
    surfaceContainerLowest: colors.paper,
    surfaceContainerLow: colors.paper,
    surfaceContainer: colors.paper,
    surfaceContainerHigh: colors.paper,
    surfaceContainerHighest: colors.page,
    surfaceTint: Colors.transparent,
    outline: colors.ink,
    outlineVariant: colors.line,
    shadow: AppColors.onFlat,
    scrim: AppColors.onFlat,
    inverseSurface: colors.action,
    onInverseSurface: colors.onAction,
    inversePrimary: AppColors.coral,
  );

  UnderlineInputBorder fieldBorder(Color color, double width) =>
      UnderlineInputBorder(
        borderRadius: BorderRadius.zero,
        borderSide: BorderSide(color: color, width: width),
      );

  final textTheme = TextTheme(
    displayLarge: AppText.poster.copyWith(color: colors.ink),
    headlineMedium: AppText.bar.copyWith(color: colors.ink),
    titleLarge: AppText.band.copyWith(color: colors.ink),
    titleMedium: AppText.strong.copyWith(color: colors.ink),
    titleSmall: AppText.small.copyWith(color: colors.inkSoft),
    bodyLarge: AppText.heading.copyWith(color: colors.ink),
    bodyMedium: AppText.body.copyWith(color: colors.ink),
    bodySmall: AppText.small.copyWith(color: colors.inkSoft),
    labelLarge: AppText.strong.copyWith(color: colors.ink),
    labelMedium: AppText.label.copyWith(color: colors.ink),
    labelSmall: AppText.tag.copyWith(color: colors.ink),
  );

  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    fontFamily: AppText.fontFamily,
    colorScheme: colorScheme,
    scaffoldBackgroundColor: colors.paper,
    canvasColor: colors.paper,
    dividerColor: colors.line,
    textTheme: textTheme,
    extensions: [colors],
    appBarTheme: AppBarTheme(
      backgroundColor: colors.paper,
      foregroundColor: colors.ink,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
      titleTextStyle: AppText.bar.copyWith(color: colors.ink),
      iconTheme: IconThemeData(color: colors.ink, size: AppSizes.iconSize),
    ),
    iconTheme: IconThemeData(color: colors.ink, size: AppSizes.iconSize),
    dividerTheme: DividerThemeData(
      color: colors.line,
      thickness: AppSizes.hairline,
      space: AppSizes.hairline,
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: colors.paper,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shape: zeroShape,
      insetPadding: const EdgeInsets.all(AppSizes.dialogPadding),
      titleTextStyle: AppText.band.copyWith(color: colors.ink),
      contentTextStyle: AppText.body.copyWith(color: colors.ink),
      actionsPadding: const EdgeInsets.fromLTRB(
        AppSizes.dialogPadding,
        AppSizes.spaceS,
        AppSizes.dialogPadding,
        AppSizes.dialogPadding,
      ),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: false,
      floatingLabelBehavior: FloatingLabelBehavior.always,
      constraints: const BoxConstraints(minHeight: AppSizes.fieldMinHeight),
      contentPadding: const EdgeInsets.symmetric(vertical: AppSizes.spaceM),
      border: fieldBorder(colors.ink, AppSizes.fieldUnderline),
      enabledBorder: fieldBorder(colors.ink, AppSizes.fieldUnderline),
      focusedBorder: fieldBorder(
        AppColors.blue,
        AppSizes.fieldUnderlineFocused,
      ),
      errorBorder: fieldBorder(colors.error, AppSizes.fieldUnderline),
      focusedErrorBorder: fieldBorder(
        colors.error,
        AppSizes.fieldUnderlineFocused,
      ),
      disabledBorder: fieldBorder(
        colors.disabledContent,
        AppSizes.fieldUnderline,
      ),
      labelStyle: AppText.small.copyWith(color: colors.inkSoft),
      floatingLabelStyle: WidgetStateTextStyle.resolveWith((states) {
        final color = states.contains(WidgetState.error)
            ? colors.error
            : colors.inkSoft;
        return AppText.small.copyWith(color: color);
      }),
      errorStyle: AppText.small.copyWith(color: colors.error),
      hintStyle: AppText.heading.copyWith(color: colors.inkSoft),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: ButtonStyle(
        elevation: const WidgetStatePropertyAll(0),
        shadowColor: const WidgetStatePropertyAll(Colors.transparent),
        surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
        shape: const WidgetStatePropertyAll(zeroShape),
        minimumSize: const WidgetStatePropertyAll(
          Size(AppSizes.minTouchTarget, AppSizes.minTouchTarget),
        ),
        padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(
            horizontal: AppSizes.spaceL,
            vertical: AppSizes.spaceM,
          ),
        ),
        textStyle: const WidgetStatePropertyAll(AppText.strong),
        backgroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) {
            return colors.actionDisabledBackground;
          }
          if (states.contains(WidgetState.pressed)) {
            return colors.actionPressed;
          }
          return colors.action;
        }),
        foregroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) {
            return colors.actionDisabledForeground;
          }
          return colors.onAction;
        }),
        overlayColor: const WidgetStatePropertyAll(Colors.transparent),
        side: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.focused)) {
            return BorderSide(
              color: colors.onAction,
              width: AppSizes.focusOutline,
            );
          }
          return BorderSide.none;
        }),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: ButtonStyle(
        elevation: const WidgetStatePropertyAll(0),
        shape: const WidgetStatePropertyAll(zeroShape),
        minimumSize: const WidgetStatePropertyAll(
          Size(AppSizes.minTouchTarget, AppSizes.minTouchTarget),
        ),
        padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(
            horizontal: AppSizes.spaceM,
            vertical: AppSizes.spaceM,
          ),
        ),
        textStyle: const WidgetStatePropertyAll(AppText.strong),
        foregroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) {
            return colors.disabledContent;
          }
          return colors.ink;
        }),
        overlayColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.pressed)) {
            return colors.pressedVeil;
          }
          return Colors.transparent;
        }),
        side: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.focused)) {
            return BorderSide(color: colors.ink, width: AppSizes.focusOutline);
          }
          return BorderSide.none;
        }),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: ButtonStyle(
        elevation: const WidgetStatePropertyAll(0),
        shape: const WidgetStatePropertyAll(zeroShape),
        minimumSize: const WidgetStatePropertyAll(
          Size(AppSizes.minTouchTarget, AppSizes.minTouchTarget),
        ),
        textStyle: const WidgetStatePropertyAll(AppText.strong),
        foregroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) {
            return colors.disabledContent;
          }
          return colors.ink;
        }),
        overlayColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.pressed)) {
            return colors.pressedVeil;
          }
          return Colors.transparent;
        }),
        side: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.focused)) {
            return BorderSide(color: colors.ink, width: AppSizes.focusOutline);
          }
          return BorderSide(color: colors.line, width: AppSizes.hairline);
        }),
      ),
    ),
    iconButtonTheme: IconButtonThemeData(
      style: ButtonStyle(
        shape: const WidgetStatePropertyAll(zeroShape),
        minimumSize: const WidgetStatePropertyAll(
          Size(AppSizes.minTouchTarget, AppSizes.minTouchTarget),
        ),
        iconSize: const WidgetStatePropertyAll(AppSizes.iconSize),
        foregroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.disabled)) {
            return colors.disabledContent;
          }
          return colors.ink;
        }),
        overlayColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.pressed)) {
            return colors.pressedVeil;
          }
          return Colors.transparent;
        }),
        side: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.focused)) {
            return BorderSide(color: colors.ink, width: AppSizes.focusOutline);
          }
          return BorderSide.none;
        }),
      ),
    ),
    popupMenuTheme: PopupMenuThemeData(
      color: colors.paper,
      surfaceTintColor: Colors.transparent,
      shadowColor: colors.menuShadow,
      elevation: 10,
      shape: zeroShape,
      textStyle: AppText.menuItem.copyWith(color: colors.ink),
      labelTextStyle: WidgetStatePropertyAll(
        AppText.menuItem.copyWith(color: colors.ink),
      ),
    ),
    menuTheme: MenuThemeData(
      style: MenuStyle(
        backgroundColor: WidgetStatePropertyAll(colors.paper),
        surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
        shadowColor: WidgetStatePropertyAll(colors.menuShadow),
        elevation: const WidgetStatePropertyAll(10),
        shape: const WidgetStatePropertyAll(zeroShape),
        padding: const WidgetStatePropertyAll(EdgeInsets.zero),
      ),
    ),
    menuButtonTheme: MenuButtonThemeData(
      style: ButtonStyle(
        minimumSize: const WidgetStatePropertyAll(
          Size(AppSizes.minTouchTarget, AppSizes.menuRowMinHeight),
        ),
        shape: const WidgetStatePropertyAll(zeroShape),
        textStyle: const WidgetStatePropertyAll(AppText.menuItem),
        foregroundColor: WidgetStatePropertyAll(colors.ink),
      ),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStatePropertyAll(colors.paper),
      trackColor: WidgetStateProperty.resolveWith((states) {
        if (states.contains(WidgetState.selected)) return colors.ink;
        return colors.switchInactiveTrack;
      }),
      trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: colors.action,
      contentTextStyle: AppText.small.copyWith(color: colors.onAction),
      actionTextColor: colors.snackBarAction,
      disabledActionTextColor: colors.actionDisabledForeground,
      elevation: 0,
      shape: zeroShape,
      behavior: SnackBarBehavior.fixed,
      insetPadding: EdgeInsets.zero,
    ),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: AppColors.blue,
      selectionColor: AppColors.blue.withValues(alpha: 0.25),
      selectionHandleColor: AppColors.blue,
    ),
    cardTheme: CardThemeData(
      color: colors.paper,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      shape: zeroShape,
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: colors.paper,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      height: AppSizes.navBarHeight,
      indicatorColor: Colors.transparent,
      indicatorShape: zeroShape,
      labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
      iconTheme: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        return IconThemeData(
          color: selected ? colors.ink : colors.inkSoft,
          size: AppSizes.iconSize,
        );
      }),
      labelTextStyle: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        return (selected ? AppText.labelActive : AppText.label).copyWith(
          color: selected ? colors.ink : colors.inkSoft,
        );
      }),
    ),
    badgeTheme: const BadgeThemeData(
      backgroundColor: AppColors.coral,
      textColor: AppColors.onFlat,
      textStyle: AppText.badge,
      largeSize: AppSizes.badgeHeight,
    ),
    splashFactory: NoSplash.splashFactory,
    hoverColor: colors.pressedVeil,
    highlightColor: colors.pressedVeil,
    focusColor: Colors.transparent,
    actionIconTheme: ActionIconThemeData(
      backButtonIconBuilder: (_) =>
          const Icon(Icons.arrow_back, size: AppSizes.iconSize),
    ),
  );
}
