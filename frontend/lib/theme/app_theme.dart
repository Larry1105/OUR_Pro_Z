import 'package:material_ui/material_ui.dart';

import '../widgets/kinetic.dart';

/// ProZ 디자인 토큰 — Premium Enterprise.
/// 딥 네이비 바탕 위에 뉴트럴 면을 층으로 쌓고, 바이올렛은 행동·선택에만 쓴다.
/// 기존 화면이 그대로 컴파일되도록 이름은 유지하고 값만 새 체계로 매핑했다.
class AppColors {
  // ---- iOS 시스템 색 ----
  static const Color iosFill = Color(0xFFEDEDF2);
  static const Color iosGreen = Color(0xFF34C759);

  // ---- 기본 팔레트 (라이트) ----
  // Canvas F6F6F9 → Surface FFFFFF → Raised F3F1F9
  static const Color canvas = Color(0xFFF4F4F6);
  static const Color raised = Color(0xFFF4F4F6);
  static const Color overlay = Color(0xFFFFFFFF);

  // Violet: 로고에서 뽑은 브랜드 색. 행동·선택·진행에만.
  static const Color p1Purple = Color(0xFF6C53BD);
  static const Color p1PurpleTint = Color(0xFFEFEBF9);
  static const Color p1ModePillBg = Color(0xFFF0EAFD);
  static const Color p1HeroBg = Color(0xFFF0EAFD);
  static const Color p1Text = Color(0xFF111114);
  static const Color p1TextSub = Color(0xFF6E6E76);
  static const Color p1TextBody = Color(0xFF3A3A40);
  static const Color p1CardBorder = Color(0x00FFFFFF);
  static const Color p1Fill = Color(0xFFEDEDF2); // 입력창, 태그
  static const Color p1ProgressTrack = Color(0xFFE4E2EC);
  static const Color p1MintBg = Color(0xFFE5F6F0);
  static const Color p1MintText = Color(0xFF14866C);
  static const Color p1AmberBg = Color(0xFFFFF4DE);
  static const Color p1AmberText = Color(0xFFAD7417);
  static const Color p1CoralBg = Color(0xFFFFEEE8);
  static const Color p1Ink = Color(0xFF24232B);
  static const Color p1FieldBg = Color(0xFFEDEDF2);
  static const Color p1FieldBorder = Color(0xFFD9D9DE);
  static const Color p1OptionSelectedBg = Color(0xFFF0EAFD);
  static const Color p1OptionSelectedBorder = Color(0xFF6C53BD);
  static const Color p1Gray = Color(0xFF63616E);
  static const Color p1ChipSelectedBg = Color(0xFFF0EAFD);
  static const Color p1Placeholder = Color(0xFFAEAEB4);
  static const Color p1Caption = Color(0xFF8D8B98);
  static const Color p1SliderTrack = Color(0xFFE4E2EC);
  static const Color p1TabBarBg = Color(0xE6FFFFFF);
  static const Color p1TabBarBorder = Color(0x14000000);
  static const Color p1TabBarShadow = Color(0x14000000);
  static const Color p1BackButtonBg = Color(0xFFFFFFFF);
  static const Color p1BackButtonBorder = Color(0x00FFFFFF);
  static const Color p1BackButtonShadow = Color(0x00000000);

  static const Color cyan = Color(0xFF3B7BEA);
  static const Color ink = Color(0xFF111114);

  // ---- 기존 이름 ----
  static const Color primary = p1Purple;
  static const Color primaryDark = Color(0xFF5C44A6);
  static const Color heroBanner = Color(0xFF6C53BD);
  static const Color accent = Color(0xFF6C53BD);
  static const Color brandPurpleBright = p1Purple;
  static const Color tabActivePill = p1Purple;
  static const Color onboardingAccent = Color(0xFF3B7BEA);
  static const Color secondary = Color(0xFF8B71DC);

  static const Color kakaoBg = Color(0xFFFEE500);
  static const Color appleBg = Color(0xFF17161D);

  static const Color coralAccent = Color(0xFFEF6A4C);
  static const Color amberText = Color(0xFFAD7417);
  static const Color tileAmberBg = Color(0xFFF4F4F6);
  static const Color tileCoralBg = Color(0xFFEFEBF9);
  static const Color tileBlueBg = Color(0xFFEFEBF9);
  static const Color tileMintBg = Color(0xFFEFEBF9);
  static const Color tileLavenderBg = Color(0xFFEFEBF9);

  // 화면 바탕은 투명: 앱 프레임이 캔버스 색을 깐다.
  static const Color background = Color(0x00000000);
  static const Color settingsBackground = Color(0x00000000);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color sheet = Color(0xFFFFFFFF);
  static const Color primarySoft = Color(0xFFF0EAFD);
  static const Color lavenderBanner = Color(0xFFF5F1FE);
  static const Color lavenderTag = Color(0xFFF0EAFD);
  static const Color surfaceMuted = Color(0xFFF4F4F6);
  static const Color surfaceSelected = Color(0xFFF0EAFD);
  static const Color chatSent = Color(0xFF6C53BD);
  static const Color chatDatePill = Color(0xFFEDECF2);
  static const Color avatarBg = Color(0xFFE9E6F2);
  static const Color desktopBackdrop = Color(0xFFE6E4EE);

  static const Color border = p1CardBorder;
  static const Color borderLight = Color(0xFFEDEDF0);
  static const Color borderSubtle = Color(0xFFE8E8EC);
  static const Color borderLavender = Color(0xFFD6C8F7);
  static const Color borderControl = Color(0xFFDCDCE1);
  static const Color borderDark = Color(0xFFB9B7C4);
  static const Color iosDivider = Color(0xFFEDEDF0);

  static const Color textPrimary = p1Text;
  static const Color textIosPrimary = p1Text;
  static const Color textSettingsHeader = p1Text;
  static const Color textSecondary = p1TextSub;
  static const Color textSubtle = Color(0xFF55535F);
  static const Color textMuted = Color(0xFFA1A1A8);
  static const Color chevronMuted = Color(0xFFB4B2BE);
  static const Color placeholder = p1Placeholder;
  static const Color heroSubtext = Color(0xFFF1ECFF);

  static const Color glassBarBg = p1TabBarBg;
  static const Color glassBarBorder = p1TabBarBorder;
  static const Color glassTabInactive = p1TextSub;

  static const Color progressFilled = p1Purple;
  static const Color progressTrack = p1ProgressTrack;

  static const Color success = Color(0xFF14A37F);
  static const Color successSoft = Color(0xFFE5F6F0);
  static const Color warning = Color(0xFFD9921F);
  static const Color warningSoft = Color(0xFFFFF4DE);
  static const Color danger = Color(0xFFE5484D);
  static const Color dangerSoft = Color(0xFFFDECEC);
  static const Color info = Color(0xFF3B7BEA);
  static const Color infoSoft = Color(0xFFEAF1FD);
}

/// 영문 디스플레이 서체(익스팬디드). 워드마크·탭 제목에만 쓴다.
const displayTitleStyle = TextStyle(
  fontFamily: 'ProZ Display',
  fontWeight: FontWeight.w800,
  letterSpacing: -0.3,
  height: 1.1,
  color: AppColors.p1Text,
);

class AppGradients {
  /// 주 행동 버튼에만: 같은 바이올렛 안에서 아주 얕게 흐르는 면.
  static const LinearGradient primary = LinearGradient(
    begin: Alignment.topCenter,
    end: Alignment.bottomCenter,
    colors: [Color(0xFF8264DB), Color(0xFF6B4EC5)],
  );

  /// 제목 글자: 사실상 단색. 장식용 그라데이션을 쓰지 않는다.
  static const LinearGradient text = LinearGradient(
    colors: [Color(0xFF17161D), Color(0xFF17161D)],
  );
}

/// 간격 체계: 4pt 기반.
class AppSpace {
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 20;
  static const double xxl = 24;
  static const double section = 32;
}

class AppRadii {
  static const double card = 14;
  static const double hero = 16;
  static const double button = 10;
  static const double control = 12;
  static const double banner = 12;
  static const double settingsGroup = 13;
  static const double badge = 6;
  static const double pill = 999;
  static const double chatBubble = 14;
  static const double avatar = 14;
  static const double bottomSheet = 20;
  static const double glassBar = 24;
  static const double glassTab = 18;
  static const double viewport = 44;
}

class AppShadows {
  /// Page 1 cards are flat (border only, no shadow).
  static const List<BoxShadow> card = [];

  /// Page 1 floating tab bar `shadow-[0px_8px_24px_0px_#0000001f]`.
  static const List<BoxShadow> p1TabBar = [
    BoxShadow(
      color: AppColors.p1TabBarShadow,
      offset: Offset(0, 8),
      blurRadius: 24,
    ),
  ];

  /// Page 1 iOS back button `drop-shadow-[0px_2px_4px_#0000001a]`.
  static const List<BoxShadow> p1BackButton = [
    BoxShadow(
      color: AppColors.p1BackButtonShadow,
      offset: Offset(0, 2),
      blurRadius: 4,
    ),
  ];

  static const List<BoxShadow> hero = [
    BoxShadow(color: Color(0x0A302C44), offset: Offset(0, 3), blurRadius: 8),
  ];

  static const List<BoxShadow> glassBar = [
    BoxShadow(color: Color(0x14222332), offset: Offset(0, 2), blurRadius: 8),
  ];
}

ThemeData buildAppTheme() {
  const fontFamily = 'Noto Sans KR';
  const fontFallback = [
    'Noto Sans KR',
    // Page 1 symbols missing from Noto Sans KR, e.g. '✕' (U+2715).
    'Noto Sans Symbols 2',
    'Apple SD Gothic Neo',
    'Malgun Gothic',
    'sans-serif',
  ];

  const colorScheme = ColorScheme.light(
    primary: AppColors.primary,
    onPrimary: Colors.white,
    secondary: AppColors.accent,
    onSecondary: Colors.white,
    surface: AppColors.sheet,
    onSurface: AppColors.textPrimary,
    error: AppColors.danger,
    onError: Colors.white,
  );

  const controlRadius = BorderRadius.all(Radius.circular(AppRadii.control));
  const buttonRadius = BorderRadius.all(Radius.circular(AppRadii.button));
  const cardRadius = BorderRadius.all(Radius.circular(AppRadii.card));
  const controlShape = RoundedRectangleBorder(borderRadius: controlRadius);
  const buttonShape = RoundedRectangleBorder(borderRadius: buttonRadius);

  // Page 1 inputs: `bg-[#f7f7fa]`, no stroke, `rounded-[12px]`, `p-[14px]`.
  const inputBorder = OutlineInputBorder(
    borderRadius: controlRadius,
    borderSide: BorderSide.none,
  );
  const focusedInputBorder = OutlineInputBorder(
    borderRadius: controlRadius,
    borderSide: BorderSide(color: AppColors.primary, width: 1.5),
  );
  // iOS 입력창: 옅은 회색 채움(#EDEDF2), 테두리 없음, 포커스 시 보라 링.
  const inputTheme = InputDecorationThemeData(
    filled: true,
    fillColor: AppColors.iosFill,
    contentPadding: EdgeInsets.all(14),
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
    hintStyle: TextStyle(color: AppColors.p1Placeholder, fontSize: 16),
  );

  // 한국어 본문이 화면에서 얇아 보이지 않도록 기본 굵기를 한 단계(400→500) 올린다.
  TextStyle? heavier(TextStyle? t) => t?.copyWith(
    fontWeight: (t.fontWeight == null || t.fontWeight == FontWeight.w500)
        ? FontWeight.w500
        : t.fontWeight,
  );
  final applied = ThemeData.light().textTheme.apply(
    fontFamily: fontFamily,
    fontFamilyFallback: fontFallback,
    bodyColor: AppColors.textPrimary,
    displayColor: AppColors.textPrimary,
  );
  final baseTextTheme = applied.copyWith(
    displayLarge: heavier(applied.displayLarge),
    displayMedium: heavier(applied.displayMedium),
    displaySmall: heavier(applied.displaySmall),
    headlineLarge: heavier(applied.headlineLarge),
    headlineMedium: heavier(applied.headlineMedium),
    headlineSmall: heavier(applied.headlineSmall),
    titleLarge: heavier(applied.titleLarge),
    bodyLarge: heavier(applied.bodyLarge),
    bodyMedium: heavier(applied.bodyMedium),
    bodySmall: heavier(applied.bodySmall),
  );

  return ThemeData(
    useMaterial3: true,
    // Web defaults to compact density on desktop browsers, which shrinks
    // buttons by 8px; Page 1 is a phone layout, so keep standard density.
    visualDensity: VisualDensity.standard,
    fontFamily: fontFamily,
    fontFamilyFallback: fontFallback,
    textTheme: baseTextTheme,
    colorScheme: colorScheme,
    brightness: Brightness.light,
    scaffoldBackgroundColor: AppColors.background,
    canvasColor: AppColors.sheet,
    splashFactory: InkRipple.splashFactory,
    highlightColor: const Color(0x08000000),
    splashColor: const Color(0x0F7454D6),
    pageTransitionsTheme: const PageTransitionsTheme(
      builders: {
        TargetPlatform.android: SmoothPageTransitionsBuilder(),
        TargetPlatform.iOS: SmoothPageTransitionsBuilder(),
        TargetPlatform.macOS: SmoothPageTransitionsBuilder(),
        TargetPlatform.windows: SmoothPageTransitionsBuilder(),
        TargetPlatform.linux: SmoothPageTransitionsBuilder(),
        TargetPlatform.fuchsia: SmoothPageTransitionsBuilder(),
      },
    ),
    dialogTheme: const DialogThemeData(
      backgroundColor: AppColors.sheet,
      surfaceTintColor: Colors.transparent,
      barrierColor: Color(0x66141220),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(24)),
      ),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: AppColors.sheet,
      modalBackgroundColor: AppColors.sheet,
      surfaceTintColor: Colors.transparent,
      modalBarrierColor: Color(0x66141220),
      showDragHandle: false,
      dragHandleColor: Color(0xFFD9D9DE),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        side: BorderSide(color: AppColors.p1CardBorder),
      ),
    ),
    popupMenuTheme: const PopupMenuThemeData(
      color: AppColors.sheet,
      surfaceTintColor: Colors.transparent,
    ),
    snackBarTheme: const SnackBarThemeData(
      backgroundColor: Color(0xFF24232B),
      contentTextStyle: TextStyle(color: Colors.white, fontSize: 14),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.all(Radius.circular(16)),
      ),
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: AppColors.p1Purple,
      linearTrackColor: AppColors.p1ProgressTrack,
    ),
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
      inputDecorationTheme: inputTheme.copyWith(fillColor: AppColors.surface),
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
      style:
          FilledButton.styleFrom(
            backgroundColor: AppColors.p1Purple,
            foregroundColor: Colors.white,
            disabledBackgroundColor: const Color(0xFFC7C7CC),
            disabledForegroundColor: Colors.white,
            // Page 1 `매칭하기`/`다음`: px14 py15, 15px bold, rounded-[14px].
            minimumSize: const Size(0, 52),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
            shape: buttonShape,
            elevation: 0,
            shadowColor: Colors.transparent,
            textStyle: const TextStyle(
              fontFamily: fontFamily,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ).copyWith(
            elevation: WidgetStateProperty.resolveWith(
              (s) => s.contains(WidgetState.disabled) ? 0 : 0,
            ),
          ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        overlayColor: AppColors.p1Text,
        animationDuration: const Duration(milliseconds: 160),
        foregroundColor: AppColors.textPrimary,
        backgroundColor: AppColors.surface,
        minimumSize: const Size(0, 51),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
        side: const BorderSide(color: AppColors.borderControl),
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
        foregroundColor: AppColors.textSecondary,
        overlayColor: AppColors.p1Purple,
        minimumSize: const Size(44, 44),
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
    // 애플식 원형 체크: 켜지면 초록 원 + 흰 체크.
    checkboxTheme: CheckboxThemeData(
      fillColor: WidgetStateProperty.resolveWith((states) {
        return states.contains(WidgetState.selected)
            ? AppColors.iosGreen
            : Colors.transparent;
      }),
      checkColor: const WidgetStatePropertyAll(Colors.white),
      side: const BorderSide(color: Color(0xFFC7C7CC), width: 1.6),
      shape: const CircleBorder(),
    ),
    radioTheme: const RadioThemeData(
      fillColor: WidgetStatePropertyAll(AppColors.iosGreen),
    ),
    switchTheme: SwitchThemeData(
      thumbColor: const WidgetStatePropertyAll(Colors.white),
      trackColor: WidgetStateProperty.resolveWith((states) {
        return states.contains(WidgetState.selected)
            ? AppColors.iosGreen
            : const Color(0xFFE5E5EA);
      }),
      trackOutlineColor: const WidgetStatePropertyAll(Colors.transparent),
    ),
    dividerTheme: const DividerThemeData(
      color: AppColors.borderLight,
      thickness: 1,
    ),
  );
}
