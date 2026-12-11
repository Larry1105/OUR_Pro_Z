import 'package:material_ui/material_ui.dart';

/// Exact iOS Glass design tokens extracted from Figma
/// `iOS 글라스 · 인터랙티브 프로토타입` (node 452:2665).
class AppColors {
  // Brand purple accents
  static const Color primary = Color(0xFF685D9F);
  static const Color primaryDark = Color(0xFF514577);
  static const Color heroBanner = Color(0xFF625898);
  static const Color accent = Color(0xFF605197);
  static const Color brandPurpleBright = Color(0xFF6C4DC4);
  static const Color tabActivePill = Color(0xFF736AAD);
  static const Color onboardingAccent = Color(0xFF3159D9);
  static const Color secondary = Color(0xFF685D9F);

  // Social auth brand buttons (Figma 452:5625)
  static const Color kakaoBg = Color(0xFFFEE500);
  static const Color appleBg = Color(0xFF191A23);

  // Semantic highlight & 5-color pastel icon tiles (Figma WsebWkB7wGTU5C0MmyzS1y)
  static const Color coralAccent = Color(0xFFFF7A59);
  static const Color amberText = Color(0xFFB7791F);
  static const Color tileAmberBg = Color(0xFFFFF5DF);
  static const Color tileCoralBg = Color(0xFFFFEFE9);
  static const Color tileBlueBg = Color(0xFFE7F0FF);
  static const Color tileMintBg = Color(0xFFE3F7F2);
  static const Color tileLavenderBg = Color(0xFFF2EEFF);

  // Surfaces & backgrounds
  static const Color background = Color(0xFFF7F6FB);
  static const Color settingsBackground = Color(0xFFF2F2F7);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color primarySoft = Color(0xFFEDEAF7);
  static const Color lavenderBanner = Color(0xFFEDEAF7);
  static const Color lavenderTag = Color(0xFFEAE7F8);
  static const Color surfaceMuted = Color(0xFFF6F6F6);
  static const Color surfaceSelected = Color(0xFFEBEBEF);
  static const Color chatSent = Color(0xFFE6E6E6);
  static const Color chatDatePill = Color(0xFFEEEEEE);
  static const Color avatarBg = Color(0xFFBDBDBD);
  static const Color desktopBackdrop = Color(0xFFE5E3EE);

  // Borders & dividers
  static const Color border = Color(0xFFE3E0EB);
  static const Color borderLight = Color(0xFFE8E7ED);
  static const Color borderSubtle = Color(0xFFE2DFE9);
  static const Color borderLavender = Color(0xFFCDC7E8);
  static const Color borderControl = Color(0xFFCCCCCC);
  static const Color borderDark = Color(0xFF242424);
  static const Color iosDivider = Color(0xFFEBEBEF);

  // Typography
  static const Color textPrimary = Color(0xFF252833);
  static const Color textIosPrimary = Color(0xFF1C1C1E);
  static const Color textSettingsHeader = Color(0xFF26262B);
  static const Color textSecondary = Color(0xFF595766);
  static const Color textSubtle = Color(0xFF66666D);
  static const Color textMuted = Color(0xFF8C8C8C);
  static const Color chevronMuted = Color(0xFFA4A4AB);
  static const Color placeholder = Color(0xFF969696);
  static const Color heroSubtext = Color(0xFFE5E0FA);

  // Frosted glass tab bar
  static const Color glassBarBg = Color(0xC9252833);
  static const Color glassBarBorder = Color(0x36FFFFFF);
  static const Color glassTabInactive = Color(0xFFE5E2F1);

  // Progress bar (matches Figma login/signup step indicator)
  static const Color progressFilled = Color(0xFF242424);
  static const Color progressTrack = Color(0xFFD5D5D5);

  // Semantic mappings
  static const Color success = Color(0xFF685D9F);
  static const Color successSoft = Color(0xFFEAE7F8);
  static const Color warning = Color(0xFF595766);
  static const Color warningSoft = Color(0xFFEDEAF7);
  static const Color danger = Color(0xFFC93B4B);
  static const Color dangerSoft = Color(0xFFFDF0F2);
  static const Color info = Color(0xFF605197);
  static const Color infoSoft = Color(0xFFEDEAF7);
}

class AppRadii {
  static const double card = 21;
  static const double hero = 17;
  static const double button = 18;
  static const double control = 15;
  static const double banner = 12;
  static const double settingsGroup = 13;
  static const double badge = 6;
  static const double pill = 999;
  static const double chatBubble = 14;
  static const double avatar = 14;
  static const double bottomSheet = 21;
  static const double glassBar = 33;
  static const double glassTab = 26;
  static const double viewport = 44;
}

class AppShadows {
  static const List<BoxShadow> card = [
    BoxShadow(
      color: Color(0x0F262333),
      offset: Offset(0, 3),
      blurRadius: 9,
    ),
  ];

  static const List<BoxShadow> hero = [
    BoxShadow(
      color: Color(0x0A302C44),
      offset: Offset(0, 3),
      blurRadius: 8,
    ),
  ];

  static const List<BoxShadow> glassBar = [
    BoxShadow(
      color: Color(0x14222332),
      offset: Offset(0, 2),
      blurRadius: 8,
    ),
  ];
}

ThemeData buildAppTheme() {
  const fontFamily = 'Noto Sans KR';
  const fontFallback = [
    'Noto Sans KR',
    'Apple SD Gothic Neo',
    'Malgun Gothic',
    'sans-serif',
  ];

  const colorScheme = ColorScheme.light(
    primary: AppColors.primary,
    onPrimary: Colors.white,
    secondary: AppColors.accent,
    onSecondary: Colors.white,
    surface: AppColors.surface,
    onSurface: AppColors.textPrimary,
    error: AppColors.danger,
    onError: Colors.white,
  );

  const controlRadius = BorderRadius.all(Radius.circular(AppRadii.control));
  const buttonRadius = BorderRadius.all(Radius.circular(AppRadii.button));
  const cardRadius = BorderRadius.all(Radius.circular(AppRadii.card));
  const controlShape = RoundedRectangleBorder(borderRadius: controlRadius);
  const buttonShape = RoundedRectangleBorder(borderRadius: buttonRadius);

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
    contentPadding: EdgeInsets.symmetric(horizontal: 16, vertical: 14),
    border: inputBorder,
    enabledBorder: inputBorder,
    focusedBorder: focusedInputBorder,
    errorBorder: OutlineInputBorder(
      borderRadius: controlRadius,
      borderSide: BorderSide(color: AppColors.danger, width: 1.2),
    ),
    focusedErrorBorder: OutlineInputBorder(
      borderRadius: controlRadius,
      borderSide: BorderSide(color: AppColors.danger, width: 1.5),
    ),
    labelStyle: TextStyle(color: AppColors.textSecondary, fontSize: 13),
    hintStyle: TextStyle(color: AppColors.placeholder, fontSize: 14),
  );

  final baseTextTheme = ThemeData.light().textTheme.apply(
    fontFamily: fontFamily,
    fontFamilyFallback: fontFallback,
    bodyColor: AppColors.textPrimary,
    displayColor: AppColors.textPrimary,
  );

  return ThemeData(
    useMaterial3: true,
    fontFamily: fontFamily,
    fontFamilyFallback: fontFallback,
    textTheme: baseTextTheme,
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
        fontFamily: fontFamily,
        color: AppColors.textPrimary,
        fontSize: 20,
        fontWeight: FontWeight.w700,
      ),
    ),
    cardTheme: const CardThemeData(
      color: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: cardRadius,
        side: BorderSide(color: AppColors.border),
      ),
    ),
    inputDecorationTheme: inputTheme,
    dropdownMenuTheme: DropdownMenuThemeData(
      inputDecorationTheme: inputTheme.copyWith(
        fillColor: AppColors.surface,
      ),
    ),
    searchBarTheme: SearchBarThemeData(
      backgroundColor: const WidgetStatePropertyAll(AppColors.surface),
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
        disabledBackgroundColor: AppColors.border,
        disabledForegroundColor: AppColors.textMuted,
        minimumSize: const Size(0, 51),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
        shape: buttonShape,
        elevation: 0,
        textStyle: const TextStyle(
          fontFamily: fontFamily,
          fontSize: 15,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.textPrimary,
        backgroundColor: AppColors.surface,
        minimumSize: const Size(0, 51),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
        side: const BorderSide(color: AppColors.border),
        shape: controlShape,
        textStyle: const TextStyle(
          fontFamily: fontFamily,
          fontSize: 15,
          fontWeight: FontWeight.w700,
        ),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: AppColors.accent,
        textStyle: const TextStyle(
          fontFamily: fontFamily,
          fontSize: 13,
          fontWeight: FontWeight.w600,
        ),
      ),
    ),
    segmentedButtonTheme: SegmentedButtonThemeData(
      style: ButtonStyle(
        backgroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return AppColors.primary;
          }
          return AppColors.surfaceMuted;
        }),
        foregroundColor: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return Colors.white;
          }
          return AppColors.textPrimary;
        }),
        side: const WidgetStatePropertyAll(
          BorderSide(color: AppColors.borderControl),
        ),
        shape: WidgetStateProperty.resolveWith((states) {
          if (states.contains(WidgetState.selected)) {
            return buttonShape;
          }
          return const RoundedRectangleBorder(
            borderRadius: BorderRadius.all(Radius.circular(6)),
          );
        }),
      ),
    ),
    chipTheme: const ChipThemeData(
      backgroundColor: AppColors.lavenderTag,
      selectedColor: AppColors.primary,
      secondarySelectedColor: AppColors.primary,
      side: BorderSide(color: AppColors.borderLavender),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(AppRadii.pill)),
      ),
      labelStyle: TextStyle(fontSize: 11, color: AppColors.textSecondary),
      secondaryLabelStyle: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w700,
        color: Colors.white,
      ),
    ),
    checkboxTheme: CheckboxThemeData(
      fillColor: WidgetStateProperty.resolveWith((states) {
        return states.contains(WidgetState.selected)
            ? AppColors.textPrimary
            : Colors.transparent;
      }),
      checkColor: const WidgetStatePropertyAll(Colors.white),
      side: const BorderSide(color: AppColors.textPrimary, width: 1.5),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(4)),
    ),
    radioTheme: const RadioThemeData(
      fillColor: WidgetStatePropertyAll(AppColors.primary),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: const WidgetStatePropertyAll(Colors.white),
      trackColor: WidgetStateProperty.resolveWith((states) {
        return states.contains(WidgetState.selected)
            ? AppColors.primary
            : AppColors.border;
      }),
      trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
    ),
    dividerTheme: const DividerThemeData(
      color: AppColors.borderLight,
      thickness: 1,
    ),
  );
}
