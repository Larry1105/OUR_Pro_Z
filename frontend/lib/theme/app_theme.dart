import 'package:material_ui/material_ui.dart';

/// Pure monochrome wireframe palette matching the Figma wireframes.
class AppColors {
  static const Color primary = Color(0xFF242424);
  static const Color primaryDark = Color(0xFF171717);
  static const Color primarySoft = Color(0xFFF4F4F4);
  static const Color secondary = Color(0xFF242424);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color background = Color(0xFFFFFFFF);
  static const Color surfaceMuted = Color(0xFFF4F4F4);
  static const Color surfaceSelected = Color(0xFFEAEAEA);
  static const Color avatarBg = Color(0xFFBDBDBD);
  static const Color desktopBackdrop = Color(0xFFE5E5E5);
  static const Color border = Color(0xFFD5D5D5);
  static const Color borderLight = Color(0xFFE6E6E6);
  static const Color textPrimary = Color(0xFF242424);
  static const Color textSecondary = Color(0xFF696969);
  static const Color textMuted = Color(0xFF8C8C8C);
  static const Color placeholder = Color(0xFF969696);

  // Monochrome semantic mappings for wireframe consistency
  static const Color success = primaryDark;
  static const Color successSoft = surfaceMuted;
  static const Color warning = Color(0xFF404040);
  static const Color warningSoft = surfaceMuted;
  static const Color danger = primaryDark;
  static const Color dangerSoft = surfaceMuted;
  static const Color info = Color(0xFF404040);
  static const Color infoSoft = surfaceMuted;
}

class AppRadii {
  static const double control = 6;
  static const double badge = 4;
  static const double pill = 999;
  static const double chatBubble = 14;
  static const double bottomSheet = 14;
  static const double viewport = 18;
}

ThemeData buildAppTheme() {
  const colorScheme = ColorScheme.light(
    primary: AppColors.primary,
    onPrimary: Colors.white,
    secondary: AppColors.secondary,
    onSecondary: Colors.white,
    surface: AppColors.surface,
    onSurface: AppColors.textPrimary,
    error: AppColors.danger,
    onError: Colors.white,
  );
  const controlRadius = BorderRadius.all(Radius.circular(AppRadii.control));
  const controlShape = RoundedRectangleBorder(borderRadius: controlRadius);
  const inputBorder = OutlineInputBorder(
    borderRadius: controlRadius,
    borderSide: BorderSide(color: AppColors.border),
  );
  const focusedInputBorder = OutlineInputBorder(
    borderRadius: controlRadius,
    borderSide: BorderSide(color: AppColors.primary, width: 1.5),
  );
  const inputTheme = InputDecorationThemeData(
    filled: true,
    fillColor: AppColors.surface,
    contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 13),
    border: inputBorder,
    enabledBorder: inputBorder,
    focusedBorder: focusedInputBorder,
    errorBorder: focusedInputBorder,
    focusedErrorBorder: focusedInputBorder,
    labelStyle: TextStyle(color: AppColors.textSecondary, fontSize: 14),
    hintStyle: TextStyle(color: AppColors.placeholder, fontSize: 14),
  );

  return ThemeData(
    useMaterial3: true,
    colorScheme: colorScheme,
    scaffoldBackgroundColor: AppColors.background,
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.surface,
      foregroundColor: AppColors.textPrimary,
      elevation: 0,
      scrolledUnderElevation: 0,
      surfaceTintColor: Colors.transparent,
      centerTitle: false,
      titleTextStyle: TextStyle(
        color: AppColors.textPrimary,
        fontSize: 17,
        fontWeight: FontWeight.w700,
      ),
    ),
    cardTheme: const CardThemeData(
      color: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: controlRadius,
        side: BorderSide(color: AppColors.border),
      ),
    ),
    inputDecorationTheme: inputTheme,
    dropdownMenuTheme: DropdownMenuThemeData(
      inputDecorationTheme: inputTheme.copyWith(
        fillColor: AppColors.surfaceMuted,
      ),
    ),
    searchBarTheme: SearchBarThemeData(
      backgroundColor: const WidgetStatePropertyAll(AppColors.surfaceMuted),
      elevation: const WidgetStatePropertyAll(0),
      shape: const WidgetStatePropertyAll(controlShape),
      side: WidgetStateProperty.resolveWith(
        (states) => states.contains(WidgetState.focused)
            ? focusedInputBorder.borderSide
            : inputBorder.borderSide,
      ),
      hintStyle: const WidgetStatePropertyAll(
        TextStyle(color: AppColors.placeholder, fontSize: 14),
      ),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        minimumSize: const Size(0, 50),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        shape: controlShape,
        textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.textPrimary,
        backgroundColor: AppColors.surface,
        minimumSize: const Size(0, 48),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
        side: const BorderSide(color: AppColors.border),
        shape: controlShape,
        textStyle: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: AppColors.textPrimary,
        textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
      ),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        backgroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return AppColors.primary;
          }
          return AppColors.surface;
        }),
        foregroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return Colors.white;
          }
          return AppColors.textPrimary;
        }),
        side: const WidgetStatePropertyAll(BorderSide(color: AppColors.border)),
        shape: const WidgetStatePropertyAll(controlShape),
      ),
    ),
    chipTheme: const ChipThemeData(
      backgroundColor: AppColors.surfaceMuted,
      selectedColor: AppColors.surfaceSelected,
      secondarySelectedColor: AppColors.surfaceSelected,
      side: BorderSide(color: AppColors.border),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(AppRadii.pill)),
      ),
      labelStyle: TextStyle(fontSize: 11, color: AppColors.textSecondary),
      secondaryLabelStyle: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w700,
        color: AppColors.textPrimary,
      ),
    ),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: AppColors.surface,
      indicatorColor: AppColors.surfaceSelected,
      surfaceTintColor: Colors.transparent,
      labelTextStyle: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        return TextStyle(
          fontSize: 10,
          fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
          color: selected ? AppColors.textPrimary : AppColors.textSecondary,
        );
      }),
      iconTheme: WidgetStateProperty.resolveWith((states) {
        final selected = states.contains(WidgetState.selected);
        return IconThemeData(
          size: 22,
          color: selected ? AppColors.textPrimary : AppColors.textSecondary,
        );
      }),
    ),
    checkboxTheme: CheckboxThemeData(
      fillColor: WidgetStateProperty.resolveWith((states) {
        return states.contains(WidgetState.selected)
            ? AppColors.primary
            : Colors.transparent;
      }),
      checkColor: const WidgetStatePropertyAll(Colors.white),
      side: const BorderSide(color: AppColors.textSecondary, width: 1.5),
    ),
    radioTheme: const RadioThemeData(
      fillColor: WidgetStatePropertyAll(AppColors.primary),
    ),
    dividerTheme: const DividerThemeData(
      color: AppColors.borderLight,
      thickness: 1,
    ),
  );
}
