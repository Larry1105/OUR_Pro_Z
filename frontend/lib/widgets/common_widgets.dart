import 'dart:ui';

import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../core/formatters.dart';
import '../theme/app_theme.dart';

/// Shared layout constants matching the Figma iPhone 17 (402×874) iOS Glass frames.
class IosChromeMetrics {
  static const double canvasWidth = 402;
  static const double canvasHeight = 874;
  static const double statusBarHeight = 62;
  static const double homeIndicatorHeight = 34;
  static const double glassTabBarHeight = 66;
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

/// Realistic iPhone 17 iOS 26 status bar overlay (`62px` height):
/// `9:41`, centered Dynamic Island (`126×37`), cellular signal, Wi-Fi, and battery.
class IosStatusBarOverlay extends StatelessWidget {
  const IosStatusBarOverlay({super.key, this.foregroundColor = Colors.black});

  final Color foregroundColor;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: IosChromeMetrics.statusBarHeight,
      width: double.infinity,
      child: Stack(
        children: [
          Positioned(
            left: 34,
            top: 20,
            child: Text(
              '9:41',
              style: TextStyle(
                fontFamily: 'SF Pro Text',
                fontFamilyFallback: const [
                  'Noto Sans KR',
                  '-apple-system',
                  'sans-serif',
                ],
                fontSize: 16,
                fontWeight: FontWeight.w700,
                height: 1.2,
                letterSpacing: -0.3,
                color: foregroundColor,
                decoration: TextDecoration.none,
              ),
            ),
          ),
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
          Positioned(
            right: 24,
            top: 23,
            child: CustomPaint(
              size: const Size(76, 14),
              painter: _IosStatusIconsPainter(color: foregroundColor),
            ),
          ),
        ],
      ),
    );
  }
}

class _IosStatusIconsPainter extends CustomPainter {
  const _IosStatusIconsPainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final fill = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    // 4-bar cellular signal (x: 0..17)
    const barHeights = [4.5, 6.5, 9.0, 11.5];
    for (var i = 0; i < 4; i++) {
      final h = barHeights[i];
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(i * 4.5, 12.5 - h, 3.0, h),
          const Radius.circular(1.0),
        ),
        fill,
      );
    }

    // Wi-Fi arcs (centered at x=31, y=11.5)
    final wifiStroke = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round;
    const wifiCenter = Offset(31.5, 11.2);
    canvas.drawArc(
      Rect.fromCircle(center: wifiCenter, radius: 9.0),
      -2.35,
      1.56,
      false,
      wifiStroke,
    );
    canvas.drawArc(
      Rect.fromCircle(center: wifiCenter, radius: 5.5),
      -2.32,
      1.50,
      false,
      wifiStroke,
    );
    canvas.drawCircle(const Offset(31.5, 10.6), 1.4, fill);

    // Battery shell (x: 47..72)
    final batteryStroke = Paint()
      ..color = color.withValues(alpha: 0.4)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(47.5, 1.0, 24.0, 12.0),
        const Radius.circular(3.5),
      ),
      batteryStroke,
    );
    // Battery charge fill
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(49.5, 3.0, 20.0, 8.0),
        const Radius.circular(1.8),
      ),
      fill,
    );
    // Battery terminal nub
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        const Rect.fromLTWH(72.8, 5.0, 1.8, 4.0),
        const Radius.circular(0.9),
      ),
      Paint()..color = color.withValues(alpha: 0.45),
    );
  }

  @override
  bool shouldRepaint(covariant _IosStatusIconsPainter oldDelegate) =>
      oldDelegate.color != color;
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

/// Floating iOS Glass dark frosted pill bottom navigation bar from Figma
/// (`backdrop-blur-[10px]`, `#252833C9`, border `#FFFFFF36`, `rounded-[33px]`,
/// active tab pill `#736AAD` `rounded-[26px]`, exact Figma SVG icons).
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
    return Padding(
      padding: EdgeInsets.fromLTRB(
        8,
        0,
        8,
        bottomInset + IosChromeMetrics.glassTabBarBottomGap,
      ),
      child: Container(
        height: IosChromeMetrics.glassTabBarHeight,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadii.glassBar),
          boxShadow: AppShadows.glassBar,
        ),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(AppRadii.glassBar),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: AppColors.glassBarBg,
                borderRadius: BorderRadius.circular(AppRadii.glassBar),
                border: Border.all(color: AppColors.glassBarBorder),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                child: Row(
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
        color: selected ? AppColors.tabActivePill : Colors.transparent,
        borderRadius: radius,
        child: InkWell(
          onTap: onTap,
          borderRadius: radius,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                SvgPicture.asset(
                  selected ? activeAsset : inactiveAsset,
                  width: 24,
                  height: 24,
                ),
                const SizedBox(height: 3),
                Flexible(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: selected
                          ? Colors.white
                          : AppColors.glassTabInactive,
                      fontSize: 10,
                      height: 1.3,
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

/// Top tab header matching Figma `헤더` (`bg-white`, seamlessly covering the
/// 62px iOS status bar above it).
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
        padding: EdgeInsets.fromLTRB(24, topInset + 6, 20, 14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: _FigmaHeaderText(
                title: title,
                subtitle: subtitle,
                titleSize: 23,
                titleStyle: titleStyle,
              ),
            ),
            ?trailing,
          ],
        ),
      ),
    );
  }
}

/// Subpage header matching Figma iOS Glass subpages (`← Title`, white fill
/// seamlessly covering the 62px status bar).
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
  final String? backLabel;
  final Color backgroundColor;
  final bool includeStatusBarInset;

  @override
  Widget build(BuildContext context) {
    final topInset = includeStatusBarInset
        ? MediaQuery.paddingOf(context).top
        : 0.0;
    void goBack() {
      if (onBack != null) {
        onBack!();
      } else {
        Navigator.maybePop(context);
      }
    }

    const arrow = Icon(
      Icons.arrow_back,
      size: 20,
      color: AppColors.textPrimary,
    );
    return ColoredBox(
      color: backgroundColor,
      child: Padding(
        padding: EdgeInsets.fromLTRB(12, topInset + 6, 20, 12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            if (backLabel case final label?)
              TextButton.icon(
                style: TextButton.styleFrom(
                  foregroundColor: AppColors.textSecondary,
                ),
                onPressed: goBack,
                icon: arrow,
                label: Text(label),
              )
            else
              IconButton(
                onPressed: goBack,
                tooltip: MaterialLocalizations.of(context).backButtonTooltip,
                icon: arrow,
              ),
            const SizedBox(width: 2),
            Expanded(
              child: _FigmaHeaderText(
                title: title,
                subtitle: subtitle,
                titleSize: 21,
              ),
            ),
            ?trailing,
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
    this.titleStyle,
  });

  final String title;
  final String? subtitle;
  final double titleSize;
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
                height: 1.35,
                color: AppColors.textPrimary,
              ),
        ),
        if (subtitle case final text?) ...[
          const SizedBox(height: 3),
          Text(
            text,
            style: const TextStyle(
              fontSize: 12,
              height: 1.4,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ],
    );
  }
}

/// Elevated white rounded-[21px] card matching Figma iOS Glass cards
/// (`bg-white`, `border-[#E3E0EB]`, `shadow-[0px_3px_9px_0px_#2623330f]`).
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

/// Lavender pill tag (`#EAE7F8` fill, `#CDC7E8` border, full pill radius)
/// matching Figma `기획 태그`, `모바일 앱`, etc.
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
    final bg = usePurpleFill ? AppColors.primary : AppColors.lavenderTag;
    final border = usePurpleFill
        ? AppColors.primary
        : AppColors.borderLavender;
    final fg = usePurpleFill
        ? Colors.white
        : (selected ? AppColors.textPrimary : AppColors.textSecondary);
    final horizontalPadding = selected ? 12.0 : 9.0;
    return Semantics(
      selected: selected,
      child: FigmaCard(
        color: bg,
        borderColor: border,
        radius: AppRadii.pill,
        padding: EdgeInsets.zero,
        elevated: false,
        onTap: onRemove == null ? onTap : null,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            InkWell(
              onTap: onRemove == null ? null : onTap,
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  horizontalPadding,
                  selected ? 7 : 4,
                  onRemove == null ? horizontalPadding : 4,
                  selected ? 7 : 4,
                ),
                child: Text(
                  label,
                  style: TextStyle(
                    color: fg,
                    fontSize: selected ? 12 : 11,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
                  ),
                ),
              ),
            ),
            if (onRemove != null)
              Tooltip(
                message: '$label 삭제',
                child: InkWell(
                  onTap: onRemove,
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(2, 4, horizontalPadding, 4),
                    child: Text(
                      '✕',
                      style: TextStyle(color: fg, fontSize: 11),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Pastel rounded icon tile matching Figma `아이콘 타일 · *`
/// (24px -> radius 8 / icon 14, 26px -> radius 8 / icon 15, 30px -> radius 9 / icon 17).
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
    final resolvedRadius = radius ?? (size >= 30 ? 9.0 : 8.0);
    final resolvedIconSize =
        iconSize ?? (size >= 30 ? 17.0 : (size <= 24 ? 14.0 : 15.0));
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

/// White rounded-[15px] dropdown button matching Figma `지역 무관` selector.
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
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      onTap: onTap,
      color: AppColors.surface,
      borderColor: AppColors.border,
      radius: AppRadii.control,
      elevated: false,
      child: Row(
        children: [
          Expanded(
            child: Text(
              showPlaceholder ? placeholder! : value,
              style: TextStyle(
                color: showPlaceholder
                    ? AppColors.placeholder
                    : AppColors.textPrimary,
                fontSize: 14,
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

/// Step progress bar matching Figma `진행 단계` (`3px` height, `#242424` filled, `#D5D5D5` track).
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

/// Builds sheet contents inside the sheet's scroll view with iOS Glass rounded styling.
Future<T?> showFigmaBottomSheet<T>({
  required BuildContext context,
  required String title,
  String? subtitle,
  required WidgetBuilder builder,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: false,
    backgroundColor: AppColors.surface,
    constraints: const BoxConstraints(
      maxWidth: MobileViewportFrame.canvasWidth,
    ),
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(
        top: Radius.circular(AppRadii.bottomSheet),
      ),
    ),
    clipBehavior: Clip.antiAlias,
    builder: (sheetContext) => Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.viewInsetsOf(sheetContext).bottom,
      ),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                margin: const EdgeInsets.only(top: 10, bottom: 4),
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 6, 12, 8),
              child: Row(
                children: [
                  Expanded(
                    child: _FigmaHeaderText(
                      title: title,
                      subtitle: subtitle,
                      titleSize: 17,
                    ),
                  ),
                  TextButton(
                    onPressed: () => Navigator.pop(sheetContext),
                    child: const Text('닫기'),
                  ),
                ],
              ),
            ),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                child: Builder(builder: builder),
              ),
            ),
          ],
        ),
      ),
    ),
  );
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
