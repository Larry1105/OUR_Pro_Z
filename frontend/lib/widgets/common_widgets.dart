import 'dart:ui';

import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../core/formatters.dart';
import '../theme/app_theme.dart';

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
                    child: ColoredBox(
                      color: AppColors.background,
                      child: buildFramedContent(phoneMediaQuery),
                    ),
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
  const IosStatusBarOverlay({super.key, this.foregroundColor = Colors.black});

  final Color foregroundColor;

  @override
  Widget build(BuildContext context) {
    final iconColor = foregroundColor == Colors.black
        ? null
        : ColorFilter.mode(foregroundColor, BlendMode.srcIn);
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
  const IosHomeIndicatorOverlay({super.key, this.color = Colors.black});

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
    final radius = BorderRadius.circular(AppRadii.glassBar);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        22,
        0,
        22,
        bottomInset + IosChromeMetrics.glassTabBarBottomGap,
      ),
      child: Container(
        height: IosChromeMetrics.glassTabBarHeight,
        decoration: BoxDecoration(
          borderRadius: radius,
          boxShadow: AppShadows.p1TabBar,
        ),
        child: ClipRRect(
          borderRadius: radius,
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 12, sigmaY: 12),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: AppColors.p1TabBarBg,
                borderRadius: radius,
                border: Border.all(color: AppColors.p1TabBarBorder),
              ),
              child: Padding(
                padding: const EdgeInsets.all(6),
                child: Row(
                  spacing: 2,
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
    final radius = BorderRadius.circular(AppRadii.glassTab);
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? AppColors.p1PurpleTint : Colors.transparent,
        borderRadius: radius,
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          child: Padding(
            padding: const EdgeInsets.all(4),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SvgPicture.asset(
                  selected ? activeAsset : inactiveAsset,
                  width: 24,
                  height: 24,
                ),
                const SizedBox(height: 4),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: selected ? AppColors.p1Purple : AppColors.p1TextSub,
                      fontSize: 10,
                      height: 1.5,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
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
}

/// Page 1 tab header `헤더` (45:437): `pt-[6px] pb-[10px] px-[24px]`, row
/// height 44, title 23px bold `leading-[35px]` `#191a23`, white fill covering
/// the 62px status bar.
class FigmaTabHeader extends StatelessWidget {
  const FigmaTabHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
    this.titleStyle,
    this.backgroundColor = AppColors.surface,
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
                child: _FigmaHeaderText(
                  title: title,
                  subtitle: subtitle,
                  titleSize: 23,
                  titleHeight: 35 / 23,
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

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(18);
    return Semantics(
      button: true,
      label: MaterialLocalizations.of(context).backButtonTooltip,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: radius,
          boxShadow: AppShadows.p1BackButton,
        ),
        child: ClipRRect(
          borderRadius: radius,
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
            child: Material(
              color: AppColors.p1BackButtonBg,
              shape: RoundedRectangleBorder(
                borderRadius: radius,
                side: const BorderSide(color: AppColors.p1BackButtonBorder),
              ),
              child: InkWell(
                onTap: onPressed ?? () => Navigator.maybePop(context),
                child: SizedBox(
                  width: 36,
                  height: 36,
                  child: Padding(
                    padding: const EdgeInsets.only(right: 2),
                    child: Center(
                      child: SvgPicture.asset(
                        'assets/icons/back_chevron_left.svg',
                        width: 11,
                        height: 18,
                      ),
                    ),
                  ),
                ),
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
    this.backgroundColor = AppColors.surface,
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
                if (backLabel case final label?) ...[
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      label,
                      style: const TextStyle(
                        fontSize: 12,
                        height: 18 / 12,
                        color: AppColors.p1TextSub,
                      ),
                    ),
                  ),
                ] else
                  const Spacer(),
                ?trailing,
              ],
            ),
            const SizedBox(height: 14),
            _FigmaHeaderText(
              title: title,
              subtitle: subtitle,
              titleSize: 27,
              titleHeight: 1.5,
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
                fontWeight: FontWeight.w700,
                height: titleHeight,
                color: AppColors.p1Text,
              ),
        ),
        if (subtitle case final text?) ...[
          const SizedBox(height: 3),
          Text(
            text,
            style: const TextStyle(
              fontSize: 12,
              height: 18 / 12,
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
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        boxShadow: elevated ? AppShadows.card : null,
      ),
      child: Material(
        color: color,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radius),
          side: borderColor == Colors.transparent
              ? BorderSide.none
              : BorderSide(color: borderColor),
        ),
        clipBehavior: Clip.antiAlias,
        child: onTap == null ? content : InkWell(onTap: onTap, child: content),
      ),
    );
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
    final Color bg;
    final Color? border;
    final Color fg;
    if (usePurpleFill) {
      bg = AppColors.p1Purple;
      border = null;
      fg = Colors.white;
    } else if (selected) {
      bg = AppColors.p1ChipSelectedBg;
      border = AppColors.p1Ink;
      fg = AppColors.p1Ink;
    } else {
      bg = AppColors.p1Fill;
      border = null;
      fg = AppColors.p1TextSub;
    }
    final textStyle = TextStyle(
      color: fg,
      fontSize: selected ? 12 : 11,
      height: selected ? 1.5 : 17 / 11,
      fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
    );
    final padding = selected
        ? const EdgeInsets.symmetric(horizontal: 10, vertical: 5)
        : const EdgeInsets.symmetric(horizontal: 8, vertical: 3);
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadii.pill),
      side: border == null ? BorderSide.none : BorderSide(color: border),
    );
    return Semantics(
      selected: selected,
      child: Material(
        color: bg,
        shape: shape,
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
    final resolvedRadius =
        radius ?? (size >= 30 ? 9.0 : (size <= 24 ? 7.0 : 8.0));
    final resolvedIconSize =
        iconSize ?? (size >= 30 ? 17.0 : (size <= 24 ? 13.0 : 15.0));
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(resolvedRadius),
      ),
      alignment: Alignment.center,
      child: SvgPicture.asset(
        assetPath,
        width: resolvedIconSize,
        height: resolvedIconSize,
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
        height: 3,
        child: Row(
          spacing: 4,
          children: [
            for (var index = 0; index < totalSteps; index++)
              Expanded(
                child: ColoredBox(
                  color: index < step
                      ? AppColors.progressFilled
                      : AppColors.progressTrack,
                  child: const SizedBox.expand(),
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
      backgroundColor: AppColors.surface,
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
                        fontSize: 22,
                        height: 1.5,
                        fontWeight: FontWeight.w700,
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
                            alignment: Alignment.centerLeft,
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
    return FigmaTabHeader(
      title: title,
      subtitle: subtitle,
      trailing: trailing,
    );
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
    final isSolid = status == 'CONFIRMED' ||
        status == 'ACCEPTED' ||
        status == 'APPROVED';
    return StatusPill(
      label: statusLabel(status),
      filled: isSolid,
    );
  }

  @override
  Widget build(BuildContext context) {
    final bg = background ??
        (filled ? AppColors.primary : AppColors.lavenderTag);
    final fg = foreground ??
        (filled ? Colors.white : AppColors.accent);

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
            TextButton(
              onPressed: onRetry,
              child: const Text('재시도'),
            ),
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
  const InfoKeyValueRow({
    super.key,
    required this.label,
    required this.value,
  });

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
        backgroundColor: isError ? AppColors.primaryDark : AppColors.textPrimary,
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadii.banner),
        ),
        duration: const Duration(seconds: 3),
      ),
    );
}
