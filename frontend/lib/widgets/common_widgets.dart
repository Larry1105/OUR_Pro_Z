import 'dart:ui';
import 'dart:math' as math;

import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../core/formatters.dart';
import '../theme/app_theme.dart';
import 'kinetic.dart';
import '../preview/preview_backend.dart';

/// Shared layout constants matching the Figma Page 1 iPhone 17 (402×874) frames.
class IosChromeMetrics {
  static const double canvasWidth = 402;
  static const double canvasHeight = 874;
  static const double statusBarHeight = 62;
  static const double homeIndicatorHeight = 34;
  static const double glassTabBarHeight = 64;
  static const double glassTabBarBottomGap = 10;
  static const double glassTabBarClearance =
      glassTabBarHeight + glassTabBarBottomGap + 16;
}

/// Centers the 402×874 iPhone 17 Figma canvas on desktop and overlays the
/// iOS 26 status bar (Dynamic Island, 9:41, signal/Wi-Fi/battery) and
/// bottom home indicator across every route in the app.
class MobileViewportFrame extends StatelessWidget {
  const MobileViewportFrame({super.key, required this.child});

  static const double canvasWidth = IosChromeMetrics.canvasWidth;

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final mq = MediaQuery.of(context);
        final isCompactViewport = constraints.maxWidth < canvasWidth + 44;

        Widget buildFramedContent(MediaQueryData mediaQuery) => MediaQuery(
          data: mediaQuery.copyWith(
            padding: mediaQuery.padding.copyWith(
              top: IosChromeMetrics.statusBarHeight,
              bottom: IosChromeMetrics.homeIndicatorHeight,
            ),
            viewPadding: mediaQuery.viewPadding.copyWith(
              top: IosChromeMetrics.statusBarHeight,
              bottom: IosChromeMetrics.homeIndicatorHeight,
            ),
          ),
          child: Stack(
            fit: StackFit.expand,
            children: [
              const AuroraBackdrop(),
              child,
              const Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: IgnorePointer(child: IosStatusBarOverlay()),
              ),
              const Positioned(
                bottom: 0,
                left: 0,
                right: 0,
                child: IgnorePointer(child: IosHomeIndicatorOverlay()),
              ),
            ],
          ),
        );

        if (isCompactViewport) {
          return buildFramedContent(mq);
        }

        const bezelWidth = 6.0;
        const outerMargin = 16.0;
        final phoneMediaQuery = mq.copyWith(
          size: const Size(
            IosChromeMetrics.canvasWidth,
            IosChromeMetrics.canvasHeight,
          ),
        );

        return ColoredBox(
          color: AppColors.desktopBackdrop,
          child: Padding(
            padding: const EdgeInsets.all(outerMargin),
            child: Center(
              child: FittedBox(
                fit: BoxFit.contain,
                child: Container(
                  width: canvasWidth + bezelWidth * 2,
                  height: IosChromeMetrics.canvasHeight + bezelWidth * 2,
                  padding: const EdgeInsets.all(bezelWidth),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1E1E24),
                    borderRadius: BorderRadius.circular(AppRadii.viewport),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x241B1928),
                        offset: Offset(0, 18),
                        blurRadius: 42,
                      ),
                    ],
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(
                      AppRadii.viewport - bezelWidth,
                    ),
                    child: buildFramedContent(phoneMediaQuery),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Page 1 status bar `상태바` (45:433, 62px): `Status bar - iPhone` with
/// `pt-[21px] px-[24px] gap-[154px]` and two equal halves — `9:41` (SF Pro
/// Semibold 17, `leading-[22px]`) centered on the left, cellular 19.2×12.226 /
/// Wi-Fi 17.142×12.328 / battery 27.328×13 (`gap-[7px]`) centered on the
/// right — plus the 126×37 Dynamic Island at top 11.
class IosStatusBarOverlay extends StatelessWidget {
  const IosStatusBarOverlay({
    super.key,
    this.foregroundColor = const Color(0xFF17161D),
  });

  final Color foregroundColor;

  @override
  Widget build(BuildContext context) {
    final iconColor = ColorFilter.mode(foregroundColor, BlendMode.srcIn);
    return SizedBox(
      height: IosChromeMetrics.statusBarHeight,
      width: double.infinity,
      child: Stack(
        children: [
          Align(
            alignment: Alignment.topCenter,
            child: Container(
              margin: const EdgeInsets.only(top: 11),
              width: 126,
              height: 37,
              decoration: BoxDecoration(
                color: Colors.black,
                borderRadius: BorderRadius.circular(18.5),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 21, 24, 0),
            child: SizedBox(
              height: 22,
              child: Row(
                spacing: 154,
                children: [
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 1.5),
                      child: Center(
                        child: Text(
                          '9:41',
                          style: TextStyle(
                            fontFamily: 'SF Pro Text',
                            fontFamilyFallback: const [
                              '-apple-system',
                              'Noto Sans KR',
                              'sans-serif',
                            ],
                            fontSize: 17,
                            fontWeight: FontWeight.w600,
                            height: 22 / 17,
                            color: foregroundColor,
                            decoration: TextDecoration.none,
                          ),
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(top: 1, right: 1),
                      child: Row(
                        spacing: 7,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          SvgPicture.asset(
                            'assets/icons/status_cellular.svg',
                            width: 19.2,
                            height: 12.226,
                            colorFilter: iconColor,
                          ),
                          SvgPicture.asset(
                            'assets/icons/status_wifi.svg',
                            width: 17.142,
                            height: 12.328,
                            colorFilter: iconColor,
                          ),
                          SvgPicture.asset(
                            'assets/icons/status_battery.svg',
                            width: 27.328,
                            height: 13,
                            colorFilter: iconColor,
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// iOS bottom home indicator bar (`34px` height, centered `134×5` black pill).
class IosHomeIndicatorOverlay extends StatelessWidget {
  const IosHomeIndicatorOverlay({
    super.key,
    this.color = const Color(0xFF17161D),
  });

  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: IosChromeMetrics.homeIndicatorHeight,
      width: double.infinity,
      child: Align(
        alignment: Alignment.topCenter,
        child: Container(
          margin: const EdgeInsets.only(top: 21),
          width: 134,
          height: 5,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(2.5),
          ),
        ),
      ),
    );
  }
}

/// Page 1 floating tab bar `하단` (45:469): `backdrop-blur-[12px]`,
/// `bg-[#ffffffad]`, border `#00000012`, `rounded-[32px]`, `p-[6px]`,
/// `gap-[2px]`, 358×64 with 22px side margins, 10px above the home indicator.
/// Selected tab: `bg-[#6c4dc424]` `rounded-[26px]`, label `#6c4dc4` bold.
class IosGlassTabBar extends StatelessWidget {
  const IosGlassTabBar({
    super.key,
    required this.selectedIndex,
    required this.onSelectTab,
  });

  final int selectedIndex;
  final ValueChanged<int> onSelectTab;

  static const _items = [
    (
      Key('nav-home'),
      'assets/icons/tab_home_active.svg',
      'assets/icons/tab_home_inactive.svg',
      '홈',
    ),
    (
      Key('nav-matching'),
      'assets/icons/tab_matching_active.svg',
      'assets/icons/tab_matching_inactive.svg',
      '매칭',
    ),
    (
      Key('nav-community'),
      'assets/icons/tab_community_active.svg',
      'assets/icons/tab_community_inactive.svg',
      '커뮤니티',
    ),
    (
      Key('nav-calendar'),
      'assets/icons/tab_calendar_active.svg',
      'assets/icons/tab_calendar_inactive.svg',
      '캘린더',
    ),
    (
      Key('nav-mypage'),
      'assets/icons/tab_mypage_active.svg',
      'assets/icons/tab_mypage_inactive.svg',
      '마이페이지',
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    // 애플식 투명 글래스 탭 바: 떠 있는 캡슐, 강한 블러 + 얇은 반투명 흰 면,
    // 위쪽 하이라이트 테두리. 선택 탭 뒤에 유리 렌즈 알약이 미끄러진다.
    final radius = BorderRadius.circular(34);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        14,
        0,
        14,
        bottomInset + IosChromeMetrics.glassTabBarBottomGap,
      ),
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: radius,
          boxShadow: const [
            BoxShadow(
              color: Color(0x1F1B1338),
              blurRadius: 28,
              offset: Offset(0, 10),
            ),
          ],
        ),
        child: ClipRRect(
          borderRadius: radius,
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
            child: Container(
              height: IosChromeMetrics.glassTabBarHeight + 6,
              padding: const EdgeInsets.all(5),
              decoration: BoxDecoration(
                borderRadius: radius,
                gradient: const LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x8CFFFFFF), Color(0x59FFFFFF)],
                ),
                border: Border.all(color: const Color(0x99FFFFFF), width: 1),
              ),
              child: LayoutBuilder(
                builder: (context, box) {
                  final w = box.maxWidth / _items.length;
                  return Stack(
                    children: [
                      AnimatedPositioned(
                        duration: const Duration(milliseconds: 420),
                        curve: Curves.easeOutBack,
                        left: w * selectedIndex,
                        top: 0,
                        bottom: 0,
                        width: w,
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(28),
                            gradient: const LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [Color(0xD9FFFFFF), Color(0xA6FFFFFF)],
                            ),
                            border: Border.all(color: const Color(0xE6FFFFFF)),
                            boxShadow: const [
                              BoxShadow(
                                color: Color(0x146B50C4),
                                blurRadius: 10,
                                offset: Offset(0, 2),
                              ),
                            ],
                          ),
                        ),
                      ),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          for (final (index, item) in _items.indexed)
                            Expanded(
                              child: _GlassTabButton(
                                key: item.$1,
                                activeAsset: item.$2,
                                inactiveAsset: item.$3,
                                label: item.$4,
                                selected: selectedIndex == index,
                                onTap: () => onSelectTab(index),
                              ),
                            ),
                        ],
                      ),
                    ],
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _GlassTabButton extends StatelessWidget {
  const _GlassTabButton({
    super.key,
    required this.activeAsset,
    required this.inactiveAsset,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String activeAsset;
  final String inactiveAsset;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      child: PressableScale(
        child: GestureDetector(
          onTap: onTap,
          behavior: HitTestBehavior.opaque,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SvgPicture.asset(
                selected ? activeAsset : inactiveAsset,
                width: 22,
                height: 22,
                colorFilter: ColorFilter.mode(
                  selected ? AppColors.p1Purple : AppColors.textMuted,
                  BlendMode.srcIn,
                ),
              ),
              const SizedBox(height: 4),
              Flexible(
                child: AnimatedDefaultTextStyle(
                  duration: const Duration(milliseconds: 300),
                  style: TextStyle(
                    color: selected ? AppColors.p1Purple : AppColors.textMuted,
                    fontSize: 10.5,
                    height: 1.4,
                    letterSpacing: -0.2,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  ),
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Page 1 tab header `헤더` (45:437): `pt-[6px] pb-[10px] px-[24px]`, row
/// height 44, title 23px bold `leading-[35px]` `#191a23`, white fill covering
/// the 62px status bar.
/// 메인 탭 제목은 영문 익스팬디드 서체로 표기한다.
const _displayTitles = {
  '매칭': 'MATCHING',
  '커뮤니티': 'COMMUNITY',
  '캘린더': 'CALENDAR',
  '마이페이지': 'MY PAGE',
};

class FigmaTabHeader extends StatelessWidget {
  const FigmaTabHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
    this.titleStyle,
    this.backgroundColor = Colors.transparent,
    this.includeStatusBarInset = true,
  });

  final String title;
  final String? subtitle;
  final Widget? trailing;
  final TextStyle? titleStyle;
  final Color backgroundColor;
  final bool includeStatusBarInset;

  @override
  Widget build(BuildContext context) {
    final topInset = includeStatusBarInset
        ? MediaQuery.paddingOf(context).top
        : 0.0;
    return ColoredBox(
      color: backgroundColor,
      child: Padding(
        padding: EdgeInsets.fromLTRB(24, topInset + 6, 24, 10),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: _displayTitles.containsKey(title)
                    ? Semantics(
                        label: title,
                        child: ExcludeSemantics(
                          child: Text(
                            _displayTitles[title]!,
                            style: displayTitleStyle.copyWith(fontSize: 22),
                          ),
                        ),
                      )
                    : _FigmaHeaderText(
                        title: title,
                        subtitle: subtitle,
                        titleSize: 26,
                        titleHeight: 1.25,
                        titleStyle: titleStyle,
                      ),
              ),
              ?trailing,
            ],
          ),
        ),
      ),
    );
  }
}

/// Page 1 iOS back button `뒤로가기 버튼 (iOS)` (529:2667): 36×36,
/// `rounded-[18px]`, `bg-[#ffffffb3]` blur 8, border `#00000014`,
/// drop shadow `0 2 4 #0000001a`, `chevron.left` 11×18 with `pr-[2px]`.
class IosBackButton extends StatelessWidget {
  const IosBackButton({super.key, this.onPressed});

  final VoidCallback? onPressed;

  /// 흰 원형 버튼 + 왼쪽 화살표. 누르면 살짝 작아진다.
  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: MaterialLocalizations.of(context).backButtonTooltip,
      child: PressableScale(
        scale: 0.9,
        child: Material(
          color: AppColors.surface,
          shape: const CircleBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onPressed ?? () => Navigator.maybePop(context),
            child: const SizedBox(
              width: 40,
              height: 40,
              child: Icon(
                Icons.arrow_back_rounded,
                size: 21,
                color: AppColors.p1Text,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Page 1 subpage header `헤더` (16-A 45:1556 / 03 45:85):
/// `pt-[8px] pb-[12px] px-[24px]`; back button (optionally followed by a
/// 12px `#5f6372` caption with `gap-[10px]`), then `gap-[14px]` and a 27px
/// bold `leading-[1.5]` `#191a23` title.
class FigmaSubPageHeader extends StatelessWidget {
  const FigmaSubPageHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onBack,
    this.backLabel,
    this.backgroundColor = Colors.transparent,
    this.includeStatusBarInset = true,
  });

  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onBack;

  /// Caption shown right of the back button (e.g. `회원가입 · 1 / 10`).
  final String? backLabel;
  final Color backgroundColor;
  final bool includeStatusBarInset;

  @override
  Widget build(BuildContext context) {
    final topInset = includeStatusBarInset
        ? MediaQuery.paddingOf(context).top
        : 0.0;
    return ColoredBox(
      color: backgroundColor,
      child: Padding(
        padding: EdgeInsets.fromLTRB(24, topInset + 8, 24, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                IosBackButton(onPressed: onBack),
                const Spacer(),
                ?trailing,
              ],
            ),
            const SizedBox(height: 14),
            _FigmaHeaderText(
              title: title,
              subtitle: subtitle,
              titleSize: 29,
              titleHeight: 1.22,
            ),
          ],
        ),
      ),
    );
  }
}

class _FigmaHeaderText extends StatelessWidget {
  const _FigmaHeaderText({
    required this.title,
    required this.subtitle,
    required this.titleSize,
    this.titleHeight = 1.5,
    this.titleStyle,
  });

  final String title;
  final String? subtitle;
  final double titleSize;
  final double titleHeight;
  final TextStyle? titleStyle;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          title,
          style:
              titleStyle ??
              TextStyle(
                fontSize: titleSize,
                fontWeight: FontWeight.w800,
                height: titleHeight,
                letterSpacing: -0.8,
                color: AppColors.p1Text,
              ),
        ),
        if (subtitle case final text?) ...[
          const SizedBox(height: 6),
          Text(
            text,
            style: const TextStyle(
              fontSize: 13,
              height: 1.45,
              color: AppColors.p1TextSub,
            ),
          ),
        ],
      ],
    );
  }
}

/// Page 1 card: `bg-white`, `border-[#ececf1]`, `rounded-[20px]`, no shadow
/// (e.g. 홈 `나의 팀 채팅` 45:464, `p-[14px]`/`p-[16px]`).
class FigmaCard extends StatelessWidget {
  const FigmaCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
    this.color = AppColors.surface,
    this.borderColor = AppColors.border,
    this.radius = AppRadii.card,
    this.elevated = true,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color color;
  final Color borderColor;
  final double radius;
  final bool elevated;

  @override
  Widget build(BuildContext context) {
    final content = Padding(padding: padding, child: child);
    final r = BorderRadius.circular(math.min(radius, AppRadii.card));
    // 기본 흰 카드는 애플 라이트 글래스로. 색을 따로 지정한 카드는 그 색 그대로.
    if (color == AppColors.surface) {
      return AppleGlassBox(
        radius: math.min(radius, 20),
        onTap: onTap,
        // 누를 수 없는 안내·확인용 상자는 연보라 유리로 강조한다.
        selected: onTap == null,
        padding: padding,
        child: child,
      );
    }
    final card = Material(
      color: color,
      shape: RoundedRectangleBorder(
        borderRadius: r,
        side: borderColor == Colors.transparent
            ? BorderSide.none
            : BorderSide(color: borderColor),
      ),
      clipBehavior: Clip.antiAlias,
      child: onTap == null ? content : InkWell(onTap: onTap, child: content),
    );
    return onTap == null ? card : PressableScale(scale: 0.975, child: card);
  }
}

/// Soft lavender or muted container box (`#EDEAF7` or `#F6F6F6`).
class FigmaMutedBox extends StatelessWidget {
  const FigmaMutedBox({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(14),
    this.onTap,
    this.bordered = true,
    this.radius = AppRadii.control,
    this.color = AppColors.lavenderBanner,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final bool bordered;
  final double radius;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return FigmaCard(
      padding: padding,
      onTap: onTap,
      color: color,
      borderColor: bordered ? AppColors.border : Colors.transparent,
      radius: radius,
      elevated: false,
      child: child,
    );
  }
}

/// Page 1 tags.
/// - Unselected `기획 태그` (75:269): `bg-[#f7f7fa]`, `rounded-[999px]`,
///   `px-[8px] py-[3px]`, 11px regular `#5f6372` `leading-[17px]`.
/// - Selected keyword chip `모바일 앱` (349:692): `bg-[#eaeaea]`,
///   border `#242424`, `px-[10px] py-[5px]`, 12px bold `#242424`
///   `leading-[1.5]`, text `라벨  ✕` when removable.
class FigmaTagPill extends StatelessWidget {
  const FigmaTagPill({
    super.key,
    required this.label,
    this.selected = false,
    this.filledPrimary = false,
    this.onTap,
    this.onRemove,
  });

  final String label;
  final bool selected;
  final bool filledPrimary;
  final VoidCallback? onTap;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final usePurpleFill = filledPrimary && selected;
    final Color fg;
    if (usePurpleFill) {
      fg = Colors.white;
    } else if (selected) {
      fg = AppColors.p1Purple;
    } else {
      fg = AppColors.p1Text;
    }
    final textStyle = TextStyle(
      color: fg,
      fontSize: 12.5,
      height: 1.5,
      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
    );
    const padding = EdgeInsets.symmetric(horizontal: 12, vertical: 6);
    // 선택 = 투명 보라 글래스(빛 번짐), 미선택 = iOS 회색 채움.
    final decoration = usePurpleFill
        ? BoxDecoration(
            color: AppColors.p1Purple,
            borderRadius: BorderRadius.circular(AppRadii.pill),
          )
        : selected
        ? appleGlass(AppRadii.pill, selected: true)
        : BoxDecoration(
            color: AppColors.iosFill,
            borderRadius: BorderRadius.circular(AppRadii.pill),
          );
    return Semantics(
      selected: selected,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
        decoration: decoration,
        child: Material(
          type: MaterialType.transparency,
          borderRadius: BorderRadius.circular(AppRadii.pill),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap ?? onRemove,
            child: Padding(
              padding: padding,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(label, style: textStyle),
                  if (onRemove != null)
                    Tooltip(
                      message: '$label 삭제',
                      child: GestureDetector(
                        onTap: onRemove,
                        behavior: HitTestBehavior.opaque,
                        child: Text('  ✕', style: textStyle),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Pastel rounded icon tile matching Figma `아이콘 타일 · *`
/// Page 1: 24px -> `rounded-[7px]` / icon 13 (671:6132), 26px -> `rounded-[8px]` /
/// icon 15 (671:6135); 30px -> radius 9 / icon 17.
class FigmaIconTile extends StatelessWidget {
  const FigmaIconTile({
    super.key,
    required this.assetPath,
    required this.backgroundColor,
    this.size = 26,
    this.iconSize,
    this.radius,
  });

  final String assetPath;
  final Color backgroundColor;
  final double size;
  final double? iconSize;
  final double? radius;

  @override
  Widget build(BuildContext context) {
    // 아이콘 체계: 모든 리스트 아이콘은 투명 보라 글래스 + 보라 선 아이콘.
    // 원래 크기보다 한 단계 키워 한눈에 알아보게 한다.
    final glass = math.max(size + 8, 36.0);
    return GlassIcon(
      size: glass,
      child: SvgPicture.asset(
        assetPath,
        width: (iconSize ?? glass * 0.48),
        height: (iconSize ?? glass * 0.48),
        colorFilter: const ColorFilter.mode(
          AppColors.p1Purple,
          BlendMode.srcIn,
        ),
      ),
    );
  }
}

/// Brand purple filled badge (`#685D9F`, white bold text).
class FigmaDarkBadge extends StatelessWidget {
  const FigmaDarkBadge({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: const BoxDecoration(
        color: AppColors.primary,
        borderRadius: BorderRadius.all(Radius.circular(AppRadii.pill)),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: Colors.white,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

/// Page 1 `선택창` (150:329): `bg-[#f4f4f4]`, border `#e5e5ea`, `rounded-[12px]`,
/// `px-[14px] py-[12px]`, 13px bold `#242424` `leading-[1.5]`, 16px chevron.
class FigmaDropdownField extends StatelessWidget {
  const FigmaDropdownField({
    super.key,
    required this.value,
    this.onTap,
    this.placeholder,
  });

  final String value;
  final VoidCallback? onTap;
  final String? placeholder;

  @override
  Widget build(BuildContext context) {
    final showPlaceholder = value.isEmpty && placeholder != null;
    return FigmaCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      onTap: onTap,
      color: AppColors.p1FieldBg,
      borderColor: AppColors.p1FieldBorder,
      radius: 12,
      elevated: false,
      child: Row(
        spacing: 8,
        children: [
          Expanded(
            child: Text(
              showPlaceholder ? placeholder! : value,
              style: TextStyle(
                color: showPlaceholder
                    ? AppColors.p1Placeholder
                    : AppColors.p1Ink,
                fontSize: 13,
                height: 1.5,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          SvgPicture.asset(
            'assets/icons/dropdown_chevron.svg',
            width: 16,
            height: 16,
            colorFilter: const ColorFilter.mode(
              AppColors.p1TextSub,
              BlendMode.srcIn,
            ),
          ),
        ],
      ),
    );
  }
}

/// Page 1 `진행 단계` (45:97): 3px bars, `gap-[4px]`, done `#6c4dc4`, rest `#d9dae1`.
class FigmaStepProgressBar extends StatelessWidget {
  const FigmaStepProgressBar({
    super.key,
    required this.currentStep,
    required this.totalSteps,
  });

  /// One-based current step. Zero leaves all segments empty.
  final int currentStep;
  final int totalSteps;

  @override
  Widget build(BuildContext context) {
    if (totalSteps <= 0) return const SizedBox.shrink();
    final step = currentStep.clamp(0, totalSteps);
    return Semantics(
      label: '진행 단계',
      value: '$step / $totalSteps',
      child: SizedBox(
        height: 4,
        child: Row(
          spacing: 5,
          children: [
            for (var index = 0; index < totalSteps; index++)
              Expanded(
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(4),
                  child: Stack(
                    children: [
                      const Positioned.fill(
                        child: ColoredBox(color: AppColors.progressTrack),
                      ),
                      TweenAnimationBuilder<double>(
                        tween: Tween(end: index < step ? 1 : 0),
                        duration: const Duration(milliseconds: 620),
                        curve: Curves.easeOutQuart,
                        builder: (context, v, _) => FractionallySizedBox(
                          widthFactor: v,
                          child: const DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: AppGradients.primary,
                              boxShadow: [
                                BoxShadow(
                                  color: Color(0xAA9B7DFF),
                                  blurRadius: 8,
                                ),
                              ],
                            ),
                            child: SizedBox.expand(),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Page 1 picker pages (e.g. `게시판 정렬` 161:1190) are full screens, not
/// sheets: title 22px bold `leading-[1.5]` at x24 next to a 56×44 `닫기`
/// button (`bg-[#f7f7fa]`, `rounded-[12px]`, 13px regular), a 12px subtitle
/// box (h40) below, and content from y185 with 24px side padding.
/// Keeps the old helper name and `Navigator.pop(context, value)` contract.
Future<T?> showFigmaBottomSheet<T>({
  required BuildContext context,
  required String title,
  String? subtitle,
  required WidgetBuilder builder,
}) {
  return Navigator.of(context).push<T>(
    MaterialPageRoute<T>(
      fullscreenDialog: true,
      builder: (pageContext) => FigmaPickerPage(
        title: title,
        subtitle: subtitle,
        child: Builder(builder: builder),
      ),
    ),
  );
}

/// Full-screen picker layout used by [showFigmaBottomSheet].
class FigmaPickerPage extends StatelessWidget {
  const FigmaPickerPage({
    super.key,
    required this.title,
    this.subtitle,
    required this.child,
    this.bottom,
  });

  final String title;
  final String? subtitle;
  final Widget child;

  /// Optional pinned bottom action (e.g. `적용하기`).
  final Widget? bottom;

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;
    final bottomInset = MediaQuery.paddingOf(context).bottom;
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Padding(
        padding: EdgeInsets.only(
          top: topInset + 15,
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      title,
                      style: const TextStyle(
                        fontSize: 26,
                        height: 1.3,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.7,
                        color: AppColors.p1Text,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Material(
                    color: AppColors.p1Fill,
                    borderRadius: BorderRadius.circular(12),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () => Navigator.maybePop(context),
                      child: const SizedBox(
                        width: 56,
                        height: 44,
                        child: Padding(
                          padding: EdgeInsets.symmetric(horizontal: 12),
                          child: Align(
                            alignment: Alignment.center,
                            child: Text(
                              '닫기',
                              style: TextStyle(
                                fontSize: 13,
                                height: 1.5,
                                color: AppColors.p1Text,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            if (subtitle case final text?)
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 40),
                  child: Text(
                    text,
                    style: const TextStyle(
                      fontSize: 12,
                      height: 1.5,
                      color: AppColors.p1Text,
                    ),
                  ),
                ),
              )
            else
              const SizedBox(height: 16),
            Expanded(
              child: SingleChildScrollView(
                padding: EdgeInsets.fromLTRB(
                  24,
                  0,
                  24,
                  bottom == null ? bottomInset + 16 : 16,
                ),
                child: child,
              ),
            ),
            if (bottom case final action?)
              Padding(
                padding: EdgeInsets.fromLTRB(24, 0, 24, bottomInset + 2),
                child: action,
              ),
          ],
        ),
      ),
    );
  }
}

/// Legacy alias updated to iOS Glass tab header style.
class WireframeTabHeader extends StatelessWidget {
  const WireframeTabHeader({
    super.key,
    required this.title,
    required this.subtitle,
    this.trailing,
  });

  final String title;
  final String subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return FigmaTabHeader(title: title, subtitle: subtitle, trailing: trailing);
  }
}

class StatusPill extends StatelessWidget {
  const StatusPill({
    super.key,
    required this.label,
    this.filled = false,
    this.background,
    this.foreground,
    this.icon,
  });

  final String label;
  final bool filled;
  final Color? background;
  final Color? foreground;
  final IconData? icon;

  factory StatusPill.fromStatus(String status) {
    final isSolid =
        status == 'CONFIRMED' || status == 'ACCEPTED' || status == 'APPROVED';
    return StatusPill(label: statusLabel(status), filled: isSolid);
  }

  @override
  Widget build(BuildContext context) {
    final bg =
        background ?? (filled ? AppColors.primary : AppColors.lavenderTag);
    final fg = foreground ?? (filled ? Colors.white : AppColors.accent);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(AppRadii.pill),
        border: filled ? null : Border.all(color: AppColors.borderLavender),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: fg),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              color: fg,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

/// Collapsible demo / pending-API notice styled in iOS Glass tokens.
class CollapsibleDemoInfo extends StatelessWidget {
  const CollapsibleDemoInfo({
    super.key,
    this.title = '시연 정보 · 연동 상태',
    required this.children,
    this.initiallyExpanded = false,
  });

  final String title;
  final List<Widget> children;
  final bool initiallyExpanded;

  @override
  Widget build(BuildContext context) {
    if (PreviewBackend.finalPrototype) return const SizedBox.shrink();
    return Material(
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadii.control),
        side: const BorderSide(color: AppColors.border),
      ),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          initiallyExpanded: initiallyExpanded,
          tilePadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 0),
          childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
          dense: true,
          leading: const Icon(
            Icons.info_outline,
            size: 16,
            color: AppColors.accent,
          ),
          title: Text(
            title,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: AppColors.textSecondary,
            ),
          ),
          children: children,
        ),
      ),
    );
  }
}

/// Compact inline notice inside `CollapsibleDemoInfo` for UI-only local flows.
class DemoOnlyBanner extends StatelessWidget {
  const DemoOnlyBanner({
    super.key,
    required this.title,
    required this.description,
  });

  final String title;
  final String description;

  @override
  Widget build(BuildContext context) {
    return CollapsibleDemoInfo(
      title: '시연 정보 · $title (로컬 전용)',
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: Text(
            description,
            style: const TextStyle(
              fontSize: 12,
              color: AppColors.textSecondary,
              height: 1.4,
            ),
          ),
        ),
      ],
    );
  }
}

class ErrorBanner extends StatelessWidget {
  const ErrorBanner({
    super.key,
    required this.message,
    this.onRetry,
    this.onDismiss,
  });

  final String message;
  final VoidCallback? onRetry;
  final VoidCallback? onDismiss;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadii.control),
        border: Border.all(color: AppColors.primary, width: 1.2),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.error_outline, size: 18, color: AppColors.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                color: AppColors.textPrimary,
                fontSize: 13,
                height: 1.35,
              ),
            ),
          ),
          if (onRetry != null)
            TextButton(onPressed: onRetry, child: const Text('재시도')),
          if (onDismiss != null)
            IconButton(
              icon: const Icon(Icons.close, size: 16, color: AppColors.primary),
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(),
              onPressed: onDismiss,
            ),
        ],
      ),
    );
  }
}

class SectionHeader extends StatelessWidget {
  const SectionHeader({
    super.key,
    required this.title,
    this.trailing,
    this.subtitle,
  });

  final String title;
  final Widget? trailing;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 2),
                Text(
                  subtitle!,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ],
          ),
        ),
        ?trailing,
      ],
    );
  }
}

class InfoKeyValueRow extends StatelessWidget {
  const InfoKeyValueRow({super.key, required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 96,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.textSecondary,
              ),
            ),
          ),
          Expanded(
            child: SelectableText(
              value,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

void showAppSnackBar(
  BuildContext context,
  String message, {
  bool isError = false,
}) {
  if (!context.mounted) return;
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError
            ? AppColors.primaryDark
            : AppColors.textPrimary,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.banner),
        ),
        duration: const Duration(seconds: 3),
      ),
    );
}

/// 홈·마이페이지 공용 레이아웃: 접히는 보라 메쉬 헤더 + 그 위로 겹쳐 올라오는 시트.
/// 스크롤하면 헤더가 위로 줄어 고정되고, 시트가 그 자리를 채운다.
/// 하단 탭 전환 정보: 헤더(보라)는 제자리에서 글자만 교차로 바뀌고,
/// 흰 시트 안의 내용만 이동 방향으로 스와이프된다.
class TabSwitchMotion extends InheritedWidget {
  const TabSwitchMotion({
    super.key,
    required this.animation,
    required this.direction,
    required this.incoming,
    required super.child,
  });

  /// 들어오는 화면: 0→1, 나가는 화면: 1→0.
  final Animation<double> animation;
  final double direction;
  final bool incoming;

  static TabSwitchMotion? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<TabSwitchMotion>();

  @override
  bool updateShouldNotify(TabSwitchMotion old) =>
      old.animation != animation ||
      old.direction != direction ||
      old.incoming != incoming;
}

/// 시트 내용 한 줄을 탭 전환 방향으로 밀어 넣는다(페인트 단계 이동만).
class _TabSwipe extends StatelessWidget {
  const _TabSwipe({required this.motion, required this.child});
  final TabSwitchMotion motion;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: motion.animation,
    child: child,
    builder: (context, child) {
      final t = motion.animation.value;
      final w = MediaQuery.sizeOf(context).width;
      final dx = (motion.incoming ? motion.direction : -motion.direction) *
          w *
          (1 - t);
      return Transform.translate(offset: Offset(dx, 0), child: child);
    },
  );
}

/// 튜토리얼 미리보기에서 BrandSheetScaffold를 원하는 위치까지 내려 보여 주기 위한 값.
class BrandSheetPreviewOffset extends InheritedWidget {
  const BrandSheetPreviewOffset({
    super.key,
    required this.offset,
    required super.child,
  });

  final double offset;

  static double? maybeOf(BuildContext context) => context
      .dependOnInheritedWidgetOfExactType<BrandSheetPreviewOffset>()
      ?.offset;

  @override
  bool updateShouldNotify(BrandSheetPreviewOffset old) => old.offset != offset;
}

class BrandSheetScaffold extends StatefulWidget {
  const BrandSheetScaffold({
    super.key,
    required this.displayTitle,
    required this.children,
    this.semanticsTitle,
    this.subtitle,
    this.action,
    this.onRefresh,
    this.bottomBar,
    this.bottomBarHeight = 0,
  });

  /// 하단 탭 바 바로 위에 상시 고정되는 행동 버튼.
  final Widget? bottomBar;
  final double bottomBarHeight;

  /// 영문 익스팬디드 제목(ProZ, MY PAGE 등).
  final String displayTitle;
  final String? semanticsTitle;
  final String? subtitle;
  final Widget? action;
  final List<Widget> children;
  final Future<void> Function()? onRefresh;

  @override
  State<BrandSheetScaffold> createState() => _BrandSheetScaffoldState();
}

class _BrandSheetScaffoldState extends State<BrandSheetScaffold> {
  ScrollController? _previewController;
  double? _lastPreviewOffset;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final previewOffset = BrandSheetPreviewOffset.maybeOf(context);
    if (previewOffset == null) {
      _previewController?.dispose();
      _previewController = null;
      _lastPreviewOffset = null;
      return;
    }
    if (_previewController == null) {
      _previewController = ScrollController(initialScrollOffset: previewOffset);
      _lastPreviewOffset = previewOffset;
    } else if (_lastPreviewOffset != previewOffset) {
      _lastPreviewOffset = previewOffset;
      if (_previewController!.hasClients) {
        _previewController!.jumpTo(previewOffset);
      } else {
        _previewController!.dispose();
        _previewController = ScrollController(
          initialScrollOffset: previewOffset,
        );
      }
    }
  }

  @override
  void dispose() {
    _previewController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;
    final motion = TabSwitchMotion.maybeOf(context);
    final tabClearance =
        MediaQuery.paddingOf(context).bottom +
        IosChromeMetrics.glassTabBarClearance;
    // 고정 버튼이 있으면 그 높이만큼 더 띄워, 마지막 항목이 버튼 바로 위에 보이게 한다.
    final bottomPad =
        tabClearance +
        16 +
        (widget.bottomBar == null ? 0 : widget.bottomBarHeight + 12);
    final scroll = CustomScrollView(
      controller: _previewController,
      physics: const BouncingScrollPhysics(
        parent: AlwaysScrollableScrollPhysics(),
      ),
      slivers: [
        SliverPersistentHeader(
          pinned: true,
          delegate: _BrandHeaderDelegate(
            topInset: topInset,
            title: widget.displayTitle,
            semanticsTitle: widget.semanticsTitle,
            subtitle: widget.subtitle,
            action: widget.action,
            motion: motion,
          ),
        ),
        SliverPadding(
          padding: EdgeInsets.fromLTRB(16, 0, 16, bottomPad),
          sliver: SliverList.list(
            children: motion == null
                ? widget.children
                : [
                    for (final child in widget.children)
                      _TabSwipe(motion: motion, child: child),
                  ],
          ),
        ),
      ],
    );
    final body = widget.onRefresh == null
        ? scroll
        : RefreshIndicator(
            onRefresh: widget.onRefresh!,
            color: AppColors.p1Purple,
            backgroundColor: AppColors.sheet,
            edgeOffset: topInset + 64,
            child: scroll,
          );
    // Material: 안쪽 ListTile·InkWell의 물결 효과가 이 바탕 위에 그려지도록.
    // 들어오는 화면은 전환 중에 바탕을 비워, 나가는 화면의 내용이 옆으로
    // 밀려나는 모습이 같은 흰 시트 위에서 이어져 보이게 한다.
    return Material(
      type: motion != null && motion.incoming
          ? MaterialType.transparency
          : MaterialType.canvas,
      color: motion != null && motion.incoming ? null : AppColors.canvas,
      child: widget.bottomBar == null
          ? body
          : Stack(
              children: [
                Positioned.fill(child: body),
                Positioned(
                  left: 16,
                  right: 16,
                  bottom: tabClearance - 6,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x336B50C4),
                          blurRadius: 18,
                          offset: Offset(0, 6),
                        ),
                      ],
                    ),
                    child: motion == null
                        ? widget.bottomBar
                        : _TabSwipe(motion: motion, child: widget.bottomBar!),
                  ),
                ),
              ],
            ),
    );
  }
}

class _BrandHeaderDelegate extends SliverPersistentHeaderDelegate {
  _BrandHeaderDelegate({
    required this.topInset,
    required this.title,
    required this.semanticsTitle,
    required this.subtitle,
    required this.action,
    this.motion,
  });

  final double topInset;
  final String title;
  final String? semanticsTitle;
  final String? subtitle;
  final Widget? action;
  final TabSwitchMotion? motion;

  static const _sheetLip = 22.0;

  @override
  double get maxExtent => topInset + (subtitle == null ? 118 : 150);

  @override
  double get minExtent => topInset + 66 + _sheetLip - 8;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlaps) {
    final range = maxExtent - minExtent;
    final t = range <= 0 ? 1.0 : (shrinkOffset / range).clamp(0.0, 1.0);
    final eased = Curves.easeOutCubic.transform(t);
    final stack = _headerStack(t, eased);
    final m = motion;
    if (m == null) return stack;
    return AnimatedBuilder(
      animation: m.animation,
      builder: (context, _) {
        final v = m.animation.value;
        // 들어오는 헤더: 보라 바탕은 그대로 겹치며, 글자만 살짝 떠오르며 나타남.
        // 나가는 헤더: 바탕은 유지, 글자만 빠르게 사라짐.
        final textOpacity = m.incoming
            ? Curves.easeOut.transform(((v - 0.25) / 0.75).clamp(0.0, 1.0))
            : ((v - 0.45) / 0.55).clamp(0.0, 1.0);
        final lift = m.incoming ? 8 * (1 - v) : 0.0;
        return _headerStack(
          t,
          eased,
          meshOpacity: m.incoming ? v.clamp(0.0, 1.0) : 1,
          titleOpacity: textOpacity,
          subOpacity: textOpacity,
          lift: lift,
        );
      },
    );
  }

  Widget _headerStack(
    double t,
    double eased, {
    double meshOpacity = 1,
    double titleOpacity = 1,
    double titleDx = 0,
    double subOpacity = 1,
    double subDx = 0,
    double lift = 0,
  }) {
    return Stack(
      fit: StackFit.expand,
      children: [
        // 메쉬는 시트 아랫단까지 내려가지 않게 해서, 화면 배율이 소수일 때
        // 시트 경계에 보라 실선이 비치는 문제를 막는다.
        Positioned(
          left: 0,
          right: 0,
          top: 0,
          bottom: 8,
          child: Opacity(opacity: meshOpacity, child: const MeshGradientBackdrop()),
        ),
        Positioned(
          left: 22,
          right: 16,
          top: topInset + 14 - 6 * eased + lift,
          child: Opacity(
            opacity: titleOpacity,
            child: Row(
            children: [
              Transform.translate(
                offset: Offset(titleDx, 0),
                child: Semantics(
                header: true,
                label: semanticsTitle ?? title,
                child: ExcludeSemantics(
                  child: Text(
                    title,
                    style: displayTitleStyle.copyWith(
                      fontSize:
                          (title.length > 6 ? 25 : 32) -
                          (title.length > 6 ? 5 : 10) * eased,
                      color: Colors.white,
                      letterSpacing: -0.6,
                    ),
                  ),
                ),
              ),
              ),
              const Spacer(),
              ?action,
            ],
          ),
          ),
        ),
        if (subtitle != null)
          Positioned(
            left: 22,
            right: 22,
            top: topInset + 70 - 22 * eased + lift,
            child: Transform.translate(
              offset: Offset(subDx, 0),
              child: Opacity(
              opacity: (1 - t * 1.7).clamp(0.0, 1.0) * subOpacity,
              child: Text(
                subtitle!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                  height: 1.4,
                  letterSpacing: -0.3,
                  color: Colors.white,
                ),
              ),
            ),
            ),
          ),
        const Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          height: _sheetLip,
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: AppColors.canvas,
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
          ),
        ),
      ],
    );
  }

  @override
  bool shouldRebuild(covariant _BrandHeaderDelegate old) =>
      old.topInset != topInset ||
      old.title != title ||
      old.subtitle != subtitle ||
      old.action != action ||
      old.motion != motion;
}

/// 보라 헤더 위의 반투명 사각 아이콘 버튼.
class BrandHeaderIconButton extends StatelessWidget {
  const BrandHeaderIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.dot = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final bool dot;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip,
    child: PressableScale(
      scale: 0.9,
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: SizedBox(
          width: 44,
          height: 44,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              // iOS 26 원형 리퀴드 글라스 버튼.
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0x47FFFFFF), Color(0x1FFFFFFF)],
                  ),
                  border: Border.all(color: const Color(0x66FFFFFF), width: 0.8),
                  boxShadow: const [
                    BoxShadow(color: Color(0x1A1E1240), blurRadius: 12, offset: Offset(0, 4)),
                  ],
                ),
                alignment: Alignment.center,
                child: Icon(icon, size: 22, color: Colors.white),
              ),
              if (dot)
                // iOS 알림 배지: 시스템 레드, 흰 테두리, 버튼 모서리에 걸침.
                Positioned(
                  top: 1,
                  right: 1,
                  child: Container(
                    width: 12,
                    height: 12,
                    decoration: BoxDecoration(
                      color: const Color(0xFFFF3B30),
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}
