import 'package:material_ui/material_ui.dart';

import '../core/formatters.dart';
import '../theme/app_theme.dart';

/// Centers the 402px Figma canvas while staying edge-to-edge on narrow screens.
class MobileViewportFrame extends StatelessWidget {
  const MobileViewportFrame({super.key, required this.child});

  static const double canvasWidth = 402;

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth <= canvasWidth) {
          return child;
        }
        return ColoredBox(
          color: AppColors.desktopBackdrop,
          child: Center(
            child: Container(
              width: canvasWidth,
              margin: const EdgeInsets.symmetric(vertical: 12),
              decoration: BoxDecoration(
                color: AppColors.background,
                borderRadius: BorderRadius.circular(AppRadii.viewport),
                border: Border.all(color: AppColors.border),
              ),
              clipBehavior: Clip.antiAlias,
              child: child,
            ),
          ),
        );
      },
    );
  }
}

class FigmaTabHeader extends StatelessWidget {
  const FigmaTabHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
  });

  final String title;
  final String? subtitle;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: AppColors.surface,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 14, 20, 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _FigmaHeaderText(
                title: title,
                subtitle: subtitle,
                titleSize: 23,
              ),
            ),
            ?trailing,
          ],
        ),
      ),
    );
  }
}

class FigmaSubPageHeader extends StatelessWidget {
  const FigmaSubPageHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
    this.onBack,
    this.backLabel,
  });

  final String title;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onBack;
  final String? backLabel;

  @override
  Widget build(BuildContext context) {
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
      color: AppColors.surface,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 20, 8),
        child: Row(
          children: [
            if (backLabel case final label?)
              TextButton.icon(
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
            const SizedBox(width: 4),
            Expanded(
              child: _FigmaHeaderText(
                title: title,
                subtitle: subtitle,
                titleSize: 20,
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
  });

  final String title;
  final String? subtitle;
  final double titleSize;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          title,
          style: TextStyle(
            fontSize: titleSize,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
        ),
        if (subtitle case final text?) ...[
          const SizedBox(height: 3),
          Text(
            text,
            style: const TextStyle(
              fontSize: 12,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ],
    );
  }
}

class FigmaCard extends StatelessWidget {
  const FigmaCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
    this.color = AppColors.surface,
    this.borderColor = AppColors.border,
    this.radius = AppRadii.control,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final Color color;
  final Color borderColor;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final content = Padding(padding: padding, child: child);
    return Material(
      color: color,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(radius),
        side: borderColor == Colors.transparent
            ? BorderSide.none
            : BorderSide(color: borderColor),
      ),
      clipBehavior: Clip.antiAlias,
      child: onTap == null ? content : InkWell(onTap: onTap, child: content),
    );
  }
}

class FigmaMutedBox extends StatelessWidget {
  const FigmaMutedBox({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.onTap,
    this.bordered = true,
    this.radius = AppRadii.control,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final VoidCallback? onTap;
  final bool bordered;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return FigmaCard(
      padding: padding,
      onTap: onTap,
      color: AppColors.surfaceMuted,
      borderColor: bordered ? AppColors.border : Colors.transparent,
      radius: radius,
      child: child,
    );
  }
}

class FigmaTagPill extends StatelessWidget {
  const FigmaTagPill({
    super.key,
    required this.label,
    this.selected = false,
    this.onTap,
    this.onRemove,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final color = selected ? AppColors.textPrimary : AppColors.textSecondary;
    final horizontalPadding = selected ? 10.0 : 8.0;
    return Semantics(
      selected: selected,
      child: FigmaCard(
        color: selected ? AppColors.surfaceSelected : AppColors.surfaceMuted,
        borderColor: selected ? AppColors.primary : AppColors.border,
        radius: AppRadii.pill,
        padding: EdgeInsets.zero,
        onTap: onRemove == null ? onTap : null,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            InkWell(
              onTap: onRemove == null ? null : onTap,
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  horizontalPadding,
                  selected ? 6 : 4,
                  onRemove == null ? horizontalPadding : 4,
                  selected ? 6 : 4,
                ),
                child: Text(
                  label,
                  style: TextStyle(
                    color: color,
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
                      style: TextStyle(color: color, fontSize: 11),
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

class FigmaDarkBadge extends StatelessWidget {
  const FigmaDarkBadge({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: const BoxDecoration(
        color: AppColors.primary,
        borderRadius: BorderRadius.all(Radius.circular(AppRadii.badge)),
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
    return FigmaMutedBox(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      onTap: onTap,
      child: Row(
        children: [
          Expanded(
            child: Text(
              showPlaceholder ? placeholder! : value,
              style: TextStyle(
                color: showPlaceholder
                    ? AppColors.placeholder
                    : AppColors.textPrimary,
                fontSize: 13,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
          const Icon(
            Icons.keyboard_arrow_down,
            size: 18,
            color: AppColors.textPrimary,
          ),
        ],
      ),
    );
  }
}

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
                      ? AppColors.primary
                      : AppColors.borderLight,
                  child: const SizedBox.expand(),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Builds sheet contents inside the sheet's scroll view.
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
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 12, 8),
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

/// Wireframe-style large tab header matching Figma Section 1 (홈, 매칭, 커뮤니티, 일정·할 일, 마이페이지).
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
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 14),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border: Border(bottom: BorderSide(color: AppColors.borderLight)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          ?trailing,
        ],
      ),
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
        (filled ? AppColors.primary : AppColors.surfaceMuted);
    final fg = foreground ??
        (filled ? Colors.white : AppColors.textPrimary);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(4),
        border: filled ? null : Border.all(color: AppColors.border),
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

/// Collapsible demo / pending-API notice so the main screen stays faithful
/// to the monochrome Figma wireframe while keeping demo IDs & API status accessible.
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
      color: AppColors.surfaceMuted,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(8),
        side: const BorderSide(color: AppColors.border),
      ),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          initiallyExpanded: initiallyExpanded,
          tilePadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 0),
          childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
          dense: true,
          leading: const Icon(
            Icons.info_outline,
            size: 16,
            color: AppColors.textSecondary,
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
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surfaceMuted,
        borderRadius: BorderRadius.circular(8),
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
                  fontSize: 15,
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
        backgroundColor: isError ? AppColors.primaryDark : AppColors.secondary,
        behavior: SnackBarBehavior.floating,
        duration: const Duration(seconds: 3),
      ),
    );
}
