import 'package:flutter/physics.dart';

import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

/// ProZ 모션·표면 부품.
/// 원칙: 장식이 아니라 상태를 설명할 때만 움직인다. 면은 불투명한 층으로 쌓고,
/// 깊이는 밝기 차이와 1px 경계로 표현한다.

/// 반복되는 배경 모션을 켤지. 접근성 설정(동작 줄이기)과 위젯 테스트에서는 끈다.
bool ambientMotion(BuildContext context) {
  if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) return false;
  return !WidgetsBinding.instance.runtimeType.toString().contains('Test');
}

/// 보내 준 로고 이미지 그대로. 모든 로고 자리는 이 위젯을 쓴다.
class ProzLogo extends StatelessWidget {
  const ProzLogo({super.key, this.size = 32});

  final double size;

  @override
  Widget build(BuildContext context) => Image.asset(
    'assets/images/proz_logo.png',
    width: size,
    height: size,
    filterQuality: FilterQuality.high,
  );
}

/// 로고 + ProZ 글자.
class ProzWordmark extends StatelessWidget {
  const ProzWordmark({super.key, this.size = 28, this.fontSize = 19});

  final double size;
  final double fontSize;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      ProzLogo(size: size),
      SizedBox(width: size * 0.2),
      Text(
        'ProZ',
        style: TextStyle(
          fontSize: fontSize,
          fontWeight: FontWeight.w800,
          letterSpacing: -0.5,
          color: AppColors.p1Text,
          height: 1,
        ),
      ),
    ],
  );
}

/// 앱 전체 바탕. 딥 네이비 단색에 위쪽만 아주 얕게 밝힌다. 움직이지 않는다.
class AuroraBackdrop extends StatelessWidget {
  const AuroraBackdrop({super.key});

  @override
  Widget build(BuildContext context) =>
      const ColoredBox(color: AppColors.canvas, child: SizedBox.expand());
}

/// 홈 헤더의 메쉬 그라데이션: 로고 보라 바탕 위로 라벤더·흰 빛이 천천히 흐른다.
class MeshGradientBackdrop extends StatefulWidget {
  const MeshGradientBackdrop({super.key});

  @override
  State<MeshGradientBackdrop> createState() => _MeshGradientBackdropState();
}

class _MeshGradientBackdropState extends State<MeshGradientBackdrop>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 18),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (ambientMotion(context)) {
      if (!_c.isAnimating) _c.repeat();
    } else {
      _c.stop();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(
      painter: _MeshPainter(_c),
      child: const SizedBox.expand(),
    ),
  );
}

class _MeshPainter extends CustomPainter {
  _MeshPainter(this.t) : super(repaint: t);

  final Animation<double> t;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.clipRect(rect);
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF9368EA), Color(0xFF6C53BD), Color(0xFF6B43D0)],
        ).createShader(rect),
    );
    final a = t.value * 2 * math.pi;
    void blob(Color c, double cx, double cy, double r) {
      final center = Offset(size.width * cx, size.height * cy);
      final radius = size.width * r;
      canvas.drawCircle(
        center,
        radius,
        Paint()
          ..shader = RadialGradient(colors: [c, c.withValues(alpha: 0)])
              .createShader(Rect.fromCircle(center: center, radius: radius)),
      );
    }

    blob(const Color(0xB3E9E3F7), 0.92 + 0.05 * math.sin(a), 0.08, 0.62);
    blob(const Color(0x80C9BCEB), 0.55 + 0.12 * math.cos(a), 0.0, 0.5);
    blob(const Color(0x669C86DB), 0.08 + 0.06 * math.sin(a + 1), 0.75, 0.55);
    blob(const Color(0x4DFFFFFF), 0.78 + 0.08 * math.cos(a + 2), 0.9, 0.4);
  }

  @override
  bool shouldRepaint(covariant _MeshPainter old) => false;
}

/// 시작 화면 배경: 흰 바탕 위에 보라·라벤더 빛이 불규칙하게 번진 메쉬.
/// 위쪽은 짙은 보라, 아래로 갈수록 자연스럽게 흰색으로 풀린다.
class SoftMeshBackdrop extends StatefulWidget {
  const SoftMeshBackdrop({super.key});

  @override
  State<SoftMeshBackdrop> createState() => _SoftMeshBackdropState();
}

class _SoftMeshBackdropState extends State<SoftMeshBackdrop>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 22),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (ambientMotion(context)) {
      if (!_c.isAnimating) _c.repeat();
    } else {
      _c.stop();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(
      painter: _SoftMeshPainter(_c),
      child: const SizedBox.expand(),
    ),
  );
}

class _SoftMeshPainter extends CustomPainter {
  _SoftMeshPainter(this.t) : super(repaint: t);

  final Animation<double> t;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.clipRect(rect);
    canvas.drawRect(rect, Paint()..color = const Color(0xFFF7F6FA));
    // 위쪽 보라 기반층.
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF6C53BD), Color(0xCC8A74D4), Color(0x00F7F6FA)],
          stops: [0, 0.3, 0.62],
        ).createShader(rect),
    );
    final a = t.value * 2 * math.pi;
    void blob(Color c, double cx, double cy, double rx, double ry) {
      final center = Offset(size.width * cx, size.height * cy);
      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.scale(1, ry / rx);
      final radius = size.width * rx;
      canvas.drawCircle(
        Offset.zero,
        radius,
        Paint()
          ..shader = RadialGradient(
            colors: [c, c.withValues(alpha: 0)],
            stops: const [0, 1],
          ).createShader(Rect.fromCircle(center: Offset.zero, radius: radius)),
      );
      canvas.restore();
    }

    // 큰 보라 덩어리 둘 + 라벤더 하나 + 흰 빛 하나: 일부러 비대칭.
    blob(const Color(0xF06B50C4), 0.18 + 0.04 * math.sin(a), 0.10, 0.95, 0.75);
    blob(const Color(0xCC8A6FD6), 0.95 + 0.05 * math.cos(a), 0.30, 0.8, 0.6);
    blob(
      const Color(0x99B9A9E6),
      0.35 + 0.08 * math.cos(a + 1),
      0.48,
      0.7,
      0.35,
    );
    blob(
      const Color(0x8CF3EEFF),
      0.72 + 0.06 * math.sin(a + 2),
      0.2,
      0.42,
      0.36,
    );
    blob(const Color(0x804B3496), 0.05 + 0.03 * math.cos(a), 0.02, 0.5, 0.4);
    // 아래쪽은 흰 바탕으로 부드럽게 정리.
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x00F7F6FA), Color(0x00F7F6FA), Color(0xFFF7F6FA)],
          stops: [0, 0.42, 0.66],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(covariant _SoftMeshPainter old) => false;
}

/// 몰입형 상태 화면 배경(오디오 재생 화면 스타일) + 비행 착시.
/// 로고는 가만히 두고, 배경이 기수 반대 방향(오른쪽 위 → 왼쪽 아래)으로 흘러간다.
/// 속도는 느린 순항 → 급가속 돌진 → 서서히 감속을 반복해, 로고가 제트기처럼
/// 날아가는 것처럼 보이게 한다. 돌진할 때 빛줄기가 길어지고 리본이 빨리 일렁인다.
class FluidAuraBackdrop extends StatefulWidget {
  const FluidAuraBackdrop({super.key});

  @override
  State<FluidAuraBackdrop> createState() => _FluidAuraBackdropState();
}

class _FlowState extends ChangeNotifier {
  double travel = 0; // 누적 이동 거리(화면 폭 단위)
  double speed = 0.12; // 현재 속도
  double phase = 0; // 리본 일렁임 위상
  void tick() => notifyListeners();
}

class _FluidAuraBackdropState extends State<FluidAuraBackdrop>
    with SingleTickerProviderStateMixin {
  static const _cycle = 4.6; // 초: 순항 → 돌진 → 감속 한 주기
  late final Ticker _ticker = createTicker(_onTick);
  final _flow = _FlowState();
  Duration _last = Duration.zero;
  double _t = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final on = ambientMotion(context);
    if (on && !_ticker.isActive) _ticker.start();
    if (!on && _ticker.isActive) _ticker.stop();
  }

  /// 0~1 주기 안의 속도: 바닥 0.12, 돌진 정점 약 2.6 (화면 폭/초).
  static double _speedAt(double u) {
    // 빠르게 치솟고(0.30→0.42) 천천히 꺼진다(0.42→0.85).
    double rise(double x) => x <= 0 ? 0 : (x >= 1 ? 1 : x * x * (3 - 2 * x));
    final up = rise((u - 0.30) / 0.12);
    final down = 1 - rise((u - 0.42) / 0.43);
    return 0.12 + 2.8 * math.pow(up * down, 1.4);
  }

  void _onTick(Duration now) {
    final dt = _last == Duration.zero
        ? 1 / 60
        : ((now - _last).inMicroseconds / 1e6).clamp(0.0, 1 / 20);
    _last = now;
    _t += dt;
    final v = _speedAt((_t % _cycle) / _cycle);
    _flow
      ..speed = v
      ..travel += v * dt
      ..phase += (0.35 + 0.9 * v) * dt;
    _flow.tick();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _flow.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(
      painter: _FluidPainter(_flow),
      child: const SizedBox.expand(),
    ),
  );
}

class _FluidPainter extends CustomPainter {
  _FluidPainter(this.flow) : super(repaint: flow);

  final _FlowState flow;

  // 흐름 방향: 기수(오른쪽 위)의 반대 = 왼쪽 아래.
  static const _dir = Offset(-0.7071, 0.7071);
  static final _lanes = List.generate(22, (i) {
    final r = math.Random(i * 7919 + 3);
    return (
      across: r.nextDouble() * 2 - 1, // 진행 방향에 수직인 위치
      seed: r.nextDouble(),
      depth: 0.35 + r.nextDouble() * 0.65, // 가까울수록 빠르고 굵다
    );
  });

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas.clipRect(rect);
    final w = size.width;
    final h = size.height;
    canvas.drawRect(
      rect,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFFB8B0C7), Color(0xFFC4BDD2), Color(0xFFBEB6CC)],
        ).createShader(rect),
    );
    final a = flow.phase;
    final b = flow.phase * 0.63 + 1.3;
    // 리본 전체가 흐름 방향으로 살짝 밀렸다 돌아온다(돌진 때 더 크게).
    final push = _dir * (w * 0.09 * math.min(flow.speed, 2.9));
    canvas.save();
    canvas.translate(push.dx, push.dy);
    canvas.saveLayer(
      rect.inflate(w * 0.3),
      Paint()
        ..imageFilter = ImageFilter.blur(sigmaX: w * 0.11, sigmaY: w * 0.11),
    );
    final ribbon = Path()
      ..moveTo(w * (0.62 + 0.12 * math.sin(a)), -h * 0.1)
      ..cubicTo(
        w * (1.15 + 0.16 * math.cos(a)),
        h * (0.18 + 0.05 * math.sin(b)),
        w * (-0.25 + 0.18 * math.sin(a + 1)),
        h * (0.36 + 0.07 * math.cos(b)),
        w * (0.18 + 0.12 * math.cos(a + 2)),
        h * (0.58 + 0.04 * math.sin(a)),
      )
      ..cubicTo(
        w * (0.42 + 0.14 * math.sin(b)),
        h * (0.78 + 0.05 * math.cos(a)),
        w * (1.1 + 0.12 * math.cos(a + 1)),
        h * (0.74 + 0.05 * math.sin(b + 1)),
        w * (0.55 + 0.12 * math.sin(a + 2)),
        h * 1.12,
      );
    canvas.drawPath(
      ribbon,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = w * (0.6 + 0.06 * math.sin(b))
        ..color = const Color(0xFF6A35C8),
    );
    canvas.drawCircle(
      Offset(w * (0.7 + 0.12 * math.cos(b)), h * (0.42 + 0.06 * math.sin(a))),
      w * (0.26 + 0.04 * math.sin(a)),
      Paint()..color = const Color(0xCC8B5CF0),
    );
    canvas.drawCircle(
      Offset(
        w * (0.25 + 0.1 * math.sin(a + 1)),
        h * (0.9 - 0.05 * math.cos(b)),
      ),
      w * 0.3,
      Paint()..color = const Color(0xB37A3EE0),
    );
    canvas.restore();
    canvas.restore();

    // 반투명 막(베일): 크고 흐린 유리 조각들이 기수 반대 방향으로 질주한다.
    // 돌진할 때 길게 늘어나고 진해져, 공기를 가르며 날아가는 착시를 만든다.
    final diag = math.sqrt(w * w + h * h);
    final normal = Offset(-_dir.dy, _dir.dx);
    final center = Offset(w / 2, h / 2);
    final burst = ((flow.speed - 0.12) / 2.8).clamp(0.0, 1.0);
    final angle = math.atan2(_dir.dy, _dir.dx);
    for (final lane in _lanes) {
      final span = diag * 1.8;
      final along =
          ((lane.seed + flow.travel * (0.9 + 1.4 * lane.depth)) % 1.0) * span -
          span / 2;
      final pos = center + normal * (lane.across * diag * 0.6) + _dir * along;
      final thick = w * (0.06 + 0.16 * (1 - lane.depth) + 0.05 * lane.seed);
      final long = thick * (2.2 + 9.0 * burst * lane.depth);
      final alpha = (0.12 + 0.42 * burst) * (0.55 + 0.45 * lane.depth);
      canvas.save();
      canvas.translate(pos.dx, pos.dy);
      canvas.rotate(angle);
      final oval = Rect.fromCenter(
        center: Offset.zero,
        width: long,
        height: thick,
      );
      canvas.drawOval(
        oval,
        Paint()
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, thick * 0.22)
          ..shader = LinearGradient(
            colors: [
              Colors.white.withValues(alpha: alpha),
              const Color(0xFFE7DEFF).withValues(alpha: alpha * 0.8),
              Colors.white.withValues(alpha: 0),
            ],
            stops: const [0, 0.45, 1],
          ).createShader(oval),
      );
      canvas.restore();
    }

    canvas.drawRect(
      rect,
      Paint()
        ..shader = RadialGradient(
          radius: 0.95,
          colors: const [
            Color(0x00BDB6CB),
            Color(0x00BDB6CB),
            Color(0x8CBDB6CB),
          ],
          stops: const [0, 0.62, 1],
        ).createShader(rect),
    );
  }

  @override
  bool shouldRepaint(covariant _FluidPainter old) => false;
}

/// 투명 보라 글래스 아이콘: 연보라 반투명 면 + 위쪽이 밝은 유리 테두리.
/// 그림자 없이 색과 빛만으로 떠 보이게 한다.
class GlassIcon extends StatelessWidget {
  const GlassIcon({super.key, this.icon, this.child, this.size = 44});

  final IconData? icon;
  final Widget? child;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      borderRadius: BorderRadius.circular(size * 0.32),
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0x388E72E8), Color(0x146B50C4)],
      ),
      border: Border.all(color: const Color(0x297A5AE6)),
      // 살짝 번지는 보라 빛.
      boxShadow: const [
        BoxShadow(
          color: Color(0x2E7A5AE6),
          blurRadius: 14,
          offset: Offset(0, 4),
        ),
      ],
    ),
    foregroundDecoration: BoxDecoration(
      borderRadius: BorderRadius.circular(size * 0.32),
      gradient: const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.center,
        colors: [Color(0x73FFFFFF), Color(0x00FFFFFF)],
      ),
    ),
    alignment: Alignment.center,
    child: child ?? Icon(icon, size: size * 0.5, color: AppColors.p1Purple),
  );
}

/// 애플식 체크: 켜지면 초록 원 + 흰 체크(살짝 튀며 등장), 꺼지면 회색 원 테두리.
class AppleCheck extends StatelessWidget {
  const AppleCheck({super.key, required this.checked, this.size = 22});

  final bool checked;
  final double size;

  static const green = Color(0xFF34C759);

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: size,
    child: AnimatedSwitcher(
      duration: const Duration(milliseconds: 220),
      switchInCurve: Curves.easeOutBack,
      transitionBuilder: (child, anim) => ScaleTransition(
        scale: Tween(begin: 0.6, end: 1.0).animate(anim),
        child: FadeTransition(opacity: anim, child: child),
      ),
      child: checked
          ? Container(
              key: const ValueKey(true),
              width: size,
              height: size,
              decoration: const BoxDecoration(
                color: green,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.check_rounded,
                size: size * 0.68,
                color: Colors.white,
              ),
            )
          : Container(
              key: const ValueKey(false),
              width: size,
              height: size,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: const Color(0xFFC7C7CC), width: 1.6),
              ),
            ),
    ),
  );
}

/// 애플 라이트 글래스 면: 반투명 흰 면 + 흰 테두리 + 아주 옅은 그림자.
BoxDecoration appleGlass(
  double radius, {
  bool selected = false,
  bool soft = false,
}) => soft && !selected
    // 살짝 연보라: 흰 유리에 로고색을 아주 옅게 섞은 면.
    ? BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xF7F8F5FF), Color(0xEDF1ECFD)],
        ),
        border: Border.all(color: const Color(0x337A5AE6), width: 1),
        boxShadow: const [
          BoxShadow(
            color: Color(0x147A5AE6),
            blurRadius: 18,
            offset: Offset(0, 6),
          ),
        ],
      )
    : BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: selected
              ? const [Color(0x2E8E72E8), Color(0x1A6B50C4)]
              : const [Color(0xF2FFFFFF), Color(0xD9FFFFFF)],
        ),
        border: Border.all(
          color: selected ? const Color(0x597A5AE6) : const Color(0xFFFFFFFF),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: selected ? const Color(0x2E7A5AE6) : const Color(0x0D1E1240),
            blurRadius: selected ? 16 : 22,
            offset: const Offset(0, 6),
          ),
        ],
      );

/// 애플식 별점: 로고 보라 그라데이션 별 + 살짝 연보라 유리 받침.
class AppleRatingStars extends StatelessWidget {
  const AppleRatingStars({
    super.key,
    required this.score,
    this.onSelect,
    this.size = 26,
    this.trailing,
  });

  final int score;
  final ValueChanged<int>? onSelect;
  final double size;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: appleGlass(999, soft: true),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var star = 1; star <= 5; star++)
            Semantics(
              button: onSelect != null,
              label: '$star점',
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onSelect == null ? null : () => onSelect!(star),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: AnimatedScale(
                    scale: star <= score ? 1 : 0.92,
                    duration: const Duration(milliseconds: 180),
                    curve: Curves.easeOutBack,
                    child: star <= score
                        ? ShaderMask(
                            blendMode: BlendMode.srcIn,
                            shaderCallback: (r) => const LinearGradient(
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                              colors: [Color(0xFF9B82EE), Color(0xFF6C4DC4)],
                            ).createShader(r),
                            child: Icon(Icons.star_rounded, size: size),
                          )
                        : Icon(
                            Icons.star_rounded,
                            size: size,
                            color: const Color(0x2B7A5AE6),
                          ),
                  ),
                ),
              ),
            ),
          if (trailing case final t?) ...[const SizedBox(width: 6), t],
        ],
      ),
    ),
  );
}

/// 글래스 면 위에 물결 효과를 그리는 카드 틀.
class AppleGlassBox extends StatelessWidget {
  const AppleGlassBox({
    super.key,
    required this.child,
    this.radius = 16,
    this.onTap,
    this.selected = false,
    this.padding = EdgeInsets.zero,
    this.soft = false,
  });

  final Widget child;
  final double radius;
  final VoidCallback? onTap;
  final bool selected;
  final EdgeInsetsGeometry padding;

  /// 살짝 연보라 유리.
  final bool soft;

  @override
  Widget build(BuildContext context) {
    final box = AnimatedContainer(
      duration: const Duration(milliseconds: 220),
      curve: Curves.easeOut,
      decoration: appleGlass(radius, selected: selected, soft: soft),
      child: Material(
        type: MaterialType.transparency,
        borderRadius: BorderRadius.circular(radius),
        clipBehavior: Clip.antiAlias,
        child: onTap == null
            ? Padding(padding: padding, child: child)
            : InkWell(
                onTap: onTap,
                child: Padding(padding: padding, child: child),
              ),
      ),
    );
    return onTap == null ? box : PressableScale(child: box);
  }
}

/// 경험치 궤도 게이지: 반원 궤도 위를 로켓이 점수만큼 날아간다.
/// 0~100 눈금, 지나온 궤도는 보라 그라데이션 + 빛 번짐, 처음 열릴 때 0에서 차오른다.
class OrbitScoreGauge extends StatelessWidget {
  const OrbitScoreGauge({
    super.key,
    required this.score,
    required this.label,
    required this.caption,
    this.max = 100,
  });

  final double score;
  final double max;
  final String label;
  final String caption;

  @override
  Widget build(BuildContext context) {
    final target = (score / max).clamp(0.0, 1.0);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: target),
      duration: const Duration(milliseconds: 1400),
      curve: Curves.easeOutCubic,
      builder: (context, v, _) => LayoutBuilder(
        builder: (context, box) {
          final w = box.maxWidth;
          final h = w * 0.58;
          final center = Offset(w / 2, h * 0.92);
          final r = w * 0.40;
          // 왼쪽(180°)에서 오른쪽(360°)으로.
          final ang = math.pi + math.pi * v;
          final rocketAt = center + Offset(math.cos(ang), math.sin(ang)) * r;
          return SizedBox(
            width: w,
            height: h + 8,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  child: CustomPaint(painter: _OrbitGaugePainter(v, center, r)),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  top: h * 0.46,
                  child: Column(
                    children: [
                      Text(
                        '${(v * max).round()}',
                        style: const TextStyle(
                          fontSize: 44,
                          fontWeight: FontWeight.w800,
                          height: 1.0,
                          letterSpacing: -1,
                          color: AppColors.p1Text,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        label,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: AppColors.p1TextSub,
                        ),
                      ),
                    ],
                  ),
                ),
                Positioned(
                  left: rocketAt.dx - 20,
                  top: rocketAt.dy - 20,
                  child: Transform.rotate(
                    // 궤도 접선 방향으로 기수를 돌린다(로고 기본 기수 = -45°).
                    angle: ang + math.pi / 2 + math.pi / 4,
                    child: Image.asset(
                      'assets/images/proz_logo_rocket.png',
                      width: 40,
                      height: 40,
                      filterQuality: FilterQuality.high,
                    ),
                  ),
                ),
                Positioned(
                  left: center.dx - r - 12,
                  top: center.dy + 10,
                  child: const Text('0', style: _gaugeTick),
                ),
                Positioned(
                  left: center.dx + r - 4,
                  top: center.dy + 10,
                  child: Text('${max.round()}', style: _gaugeTick),
                ),
                Positioned(
                  left: 0,
                  right: 0,
                  top: center.dy + 10,
                  child: Text(
                    caption,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppColors.p1Purple,
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

const _gaugeTick = TextStyle(
  fontSize: 11,
  fontWeight: FontWeight.w600,
  color: AppColors.textMuted,
);

class _OrbitGaugePainter extends CustomPainter {
  _OrbitGaugePainter(this.v, this.center, this.r);

  final double v;
  final Offset center;
  final double r;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromCircle(center: center, radius: r);
    // 바깥 점선 궤도(장식) + 눈금.
    final dash = Paint()
      ..color = AppColors.p1Purple.withValues(alpha: 0.14)
      ..strokeWidth = 1.2
      ..style = PaintingStyle.stroke;
    for (var i = 0; i <= 40; i++) {
      final a = math.pi + math.pi * i / 40;
      final p1 = center + Offset(math.cos(a), math.sin(a)) * (r + 16);
      final p2 =
          center +
          Offset(math.cos(a), math.sin(a)) * (r + (i % 10 == 0 ? 24 : 19));
      canvas.drawLine(p1, p2, dash);
    }
    // 트랙.
    canvas.drawArc(
      rect,
      math.pi,
      math.pi,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 12
        ..color = AppColors.iosFill,
    );
    if (v <= 0.001) return;
    final shader = const SweepGradient(
      startAngle: math.pi,
      endAngle: 2 * math.pi,
      colors: [Color(0xFFC3B4F3), Color(0xFF8A72DF), Color(0xFF6C53BD)],
    ).createShader(rect);
    // 빛 번짐.
    canvas.drawArc(
      rect,
      math.pi,
      math.pi * v,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 18
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8)
        ..color = AppColors.p1Purple.withValues(alpha: 0.28),
    );
    canvas.drawArc(
      rect,
      math.pi,
      math.pi * v,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeCap = StrokeCap.round
        ..strokeWidth = 12
        ..shader = shader,
    );
  }

  @override
  bool shouldRepaint(covariant _OrbitGaugePainter old) => old.v != v;
}

/// 진행 상태 표시: 0 아직 없음(빈 원) · 1 일부(반쯤 찬 보라 원) · 2 채움(초록 체크).
class AppleProgressMark extends StatelessWidget {
  const AppleProgressMark({super.key, required this.state, this.size = 26});

  final int state;
  final double size;

  @override
  Widget build(BuildContext context) {
    if (state >= 2) return AppleCheck(checked: true, size: size);
    if (state <= 0) return AppleCheck(checked: false, size: size);
    return SizedBox.square(
      dimension: size,
      child: CustomPaint(painter: _HalfMarkPainter()),
    );
  }
}

class _HalfMarkPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2 - 1;
    canvas.drawCircle(
      c,
      r,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.8
        ..color = AppColors.p1Purple,
    );
    canvas.drawArc(
      Rect.fromCircle(center: c, radius: r - 3.5),
      -math.pi / 2,
      math.pi,
      true,
      Paint()..color = AppColors.p1Purple,
    );
  }

  @override
  bool shouldRepaint(covariant _HalfMarkPainter oldDelegate) => false;
}

/// '●  라벨' / '○  라벨' 형태의 글자 라디오를 애플식 원형 체크 + 라벨로 그린다.
/// 글자 내용은 그대로 두고(앞 기호는 보이지 않게) 기호 자리에 원형 체크를 놓는다.
class AppleRadioText extends StatelessWidget {
  const AppleRadioText(this.text, {super.key, this.style, this.markSize = 22});

  final String text;
  final TextStyle? style;
  final double markSize;

  @override
  Widget build(BuildContext context) {
    final mark = text.isEmpty ? '' : text[0];
    if (mark != '●' && mark != '○') return Text(text, style: style);
    final label = text.substring(1).trimLeft();
    final hidden = text.substring(0, text.length - label.length);
    return Row(
      children: [
        AppleCheck(checked: mark == '●', size: markSize),
        const SizedBox(width: 10),
        Flexible(
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: hidden,
                  style: const TextStyle(
                    fontSize: 0.1,
                    color: Color(0x00000000),
                  ),
                ),
                TextSpan(text: label),
              ],
            ),
            style: style,
          ),
        ),
      ],
    );
  }
}

/// 정보 모듈 면. 이름은 기존 호출부 호환을 위해 유지(블러·글로우 없음).
class GlassPanel extends StatelessWidget {
  const GlassPanel({
    super.key,
    required this.child,
    this.radius = 20,
    this.padding = const EdgeInsets.all(20),
    this.blur = 0,
    this.tint = const Color(0x00000000),
    this.borderOpacity = 0.08,
    this.glow,
    this.raised = false,
  });

  final Widget child;
  final double radius;
  final EdgeInsetsGeometry padding;
  final double blur;
  final Color tint;
  final double borderOpacity;
  final Color? glow;
  final bool raised;

  @override
  Widget build(BuildContext context) {
    final base = raised ? AppColors.raised : AppColors.surface;
    final color = tint.a > 0.0
        ? Color.alphaBlend(tint.withValues(alpha: tint.a * 0.35), base)
        : base;
    final panel = DecoratedBox(
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: AppColors.p1CardBorder),
      ),
      child: Padding(padding: padding, child: child),
    );
    if (blur <= 0) return panel;
    // 떠 있는 막대(탭 바 등)만 흐림을 쓴다.
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
        child: panel,
      ),
    );
  }
}

/// 누르면 미세하게 눌린다. 탭 처리는 자식이 한다.
class PressableScale extends StatefulWidget {
  const PressableScale({super.key, required this.child, this.scale = 0.98});

  final Widget child;
  final double scale;

  @override
  State<PressableScale> createState() => _PressableScaleState();
}

class _PressableScaleState extends State<PressableScale>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 90),
    reverseDuration: const Duration(milliseconds: 260),
  );
  late final Animation<double> _s =
      Tween(begin: 1.0, end: math.max(widget.scale, 0.975)).animate(
        CurvedAnimation(
          parent: _c,
          curve: Curves.easeOut,
          reverseCurve: Curves.easeOutCubic,
        ),
      );

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Listener(
    onPointerDown: (_) => _c.forward(),
    onPointerUp: (_) => _c.reverse(),
    onPointerCancel: (_) => _c.reverse(),
    child: ScaleTransition(scale: _s, child: widget.child),
  );
}

/// 첫 진입 시 짧게 떠오르며 나타난다. 순서 지연은 짧게 유지한다.
class FadeSlideIn extends StatefulWidget {
  const FadeSlideIn({
    super.key,
    required this.child,
    this.index = 0,
    this.offset = 10,
    this.stagger = 40,
  });

  final Widget child;
  final int index;
  final double offset;
  final int stagger;

  @override
  State<FadeSlideIn> createState() => _FadeSlideInState();
}

class _FadeSlideInState extends State<FadeSlideIn>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 420),
  );
  late final Animation<double> _a = CurvedAnimation(
    parent: _c,
    curve: Curves.easeOutCubic,
  );

  @override
  void initState() {
    super.initState();
    Future.delayed(
      Duration(
        milliseconds: math.min(
          20 + widget.index * widget.stagger.clamp(0, 45),
          280,
        ),
      ),
      () {
        if (mounted) _c.forward();
      },
    );
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _a,
    child: widget.child,
    builder: (context, child) => Opacity(
      opacity: _a.value,
      child: Transform.translate(
        offset: Offset(0, math.min(widget.offset, 12) * (1 - _a.value)),
        child: child,
      ),
    ),
  );
}

/// 화면 전환: iOS식 수평 이동. 새 화면은 오른쪽에서 들어오고
/// 이전 화면은 30% 속도로 물러나며 살짝 어두워진다.
class SmoothPageTransitionsBuilder extends PageTransitionsBuilder {
  const SmoothPageTransitionsBuilder();

  @override
  Duration get transitionDuration => const Duration(milliseconds: 380);

  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 320);

  @override
  Widget buildTransitions<T>(
    PageRoute<T> route,
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    const curve = Cubic(0.2, 0.8, 0.2, 1);
    final inA = CurvedAnimation(
      parent: animation,
      curve: curve,
      reverseCurve: curve.flipped,
    );
    final outA = CurvedAnimation(
      parent: secondaryAnimation,
      curve: curve,
      reverseCurve: curve.flipped,
    );
    return AnimatedBuilder(
      animation: Listenable.merge([inA, outA]),
      child: child,
      builder: (context, child) {
        final i = inA.value;
        final o = outA.value;
        return LayoutBuilder(
          builder: (context, box) {
            final w = box.maxWidth.isFinite ? box.maxWidth : 390.0;
            return Transform.translate(
              offset: Offset(w * (1 - i) - w * 0.3 * o, 0),
              child: Stack(
                children: [
                  // 새 화면은 바탕부터 불투명하게: 미끄러지는 동안 카드만
                  // 먼저 떠 보이고 바탕이 나중에 채워지는 현상을 막는다.
                  const Positioned.fill(child: AuroraBackdrop()),
                  child!,
                  if (o > 0)
                    Positioned.fill(
                      child: IgnorePointer(
                        child: ColoredBox(
                          color: Colors.black.withValues(alpha: 0.35 * o),
                        ),
                      ),
                    ),
                ],
              ),
            );
          },
        );
      },
    );
  }
}

/// 상태 화면의 궤도 배경. 가운데 대상(로켓·확정 표시)을 중심으로
/// 두 개의 얇은 궤도 위를 역할 아이콘 몇 개가 천천히 돈다.
/// "팀원이 모이는 중"이라는 의미를 가진 배경이다.
class FloatingIconField extends StatefulWidget {
  const FloatingIconField({
    super.key,
    this.icons = defaultIcons,
    this.count = 6,
    this.speed = 1,
    this.tint = AppColors.p1Purple,
    this.center = const Alignment(0, -0.36),
    this.onDark = false,
  });

  static const defaultIcons = [
    Icons.code_rounded,
    Icons.brush_outlined,
    Icons.lightbulb_outline_rounded,
    Icons.insights_rounded,
    Icons.campaign_outlined,
    Icons.science_outlined,
  ];

  final List<IconData> icons;
  final int count;
  final double speed;
  final Color tint;
  final Alignment center;

  /// 보라 배경 위: 흰 궤도선과 유리 노드.
  final bool onDark;

  @override
  State<FloatingIconField> createState() => _FloatingIconFieldState();
}

class _FloatingIconFieldState extends State<FloatingIconField>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: (48000 / widget.speed).round()),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (ambientMotion(context)) {
      if (!_c.isAnimating) _c.repeat();
    } else {
      _c.stop();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    child: LayoutBuilder(
      builder: (context, box) {
        final w = box.maxWidth;
        final h = box.maxHeight;
        final c = widget.center.alongSize(Size(w, h));
        final rings = [
          Size(w * 0.40, w * 0.40 * 0.62),
          Size(w * 0.56, w * 0.56 * 0.62),
        ];
        final n = math.min(widget.count, 6);
        return AnimatedBuilder(
          animation: _c,
          builder: (context, _) {
            final t = _c.value * 2 * math.pi;
            return Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  child: CustomPaint(
                    painter: _OrbitPainter(c, rings, onDark: widget.onDark),
                  ),
                ),
                for (var i = 0; i < n; i++)
                  () {
                    final ring = rings[i % 2];
                    final dir = i.isEven ? 1.0 : -0.7;
                    final a = i / n * 2 * math.pi + t * dir;
                    final p =
                        c +
                        Offset(
                          math.cos(a) * ring.width,
                          math.sin(a) * ring.height,
                        );
                    // 궤도 아래쪽(앞)은 또렷하게, 위쪽(뒤)은 흐리게.
                    final depth = 0.5 + 0.5 * math.sin(a);
                    final size = 30 + 6 * depth;
                    return Positioned(
                      left: p.dx - size / 2,
                      top: p.dy - size / 2,
                      child: Opacity(
                        opacity: 0.35 + 0.5 * depth,
                        child: _OrbitNode(
                          size: size,
                          icon: widget.icons[i % widget.icons.length],
                          tint: widget.tint,
                          onDark: widget.onDark,
                        ),
                      ),
                    );
                  }(),
              ],
            );
          },
        );
      },
    ),
  );
}

class _OrbitPainter extends CustomPainter {
  _OrbitPainter(this.c, this.rings, {this.onDark = false});

  final Offset c;
  final List<Size> rings;
  final bool onDark;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1
      ..color = onDark
          ? Colors.white.withValues(alpha: 0.18)
          : AppColors.p1Purple.withValues(alpha: 0.12);
    for (final r in rings) {
      canvas.drawOval(
        Rect.fromCenter(center: c, width: r.width * 2, height: r.height * 2),
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _OrbitPainter old) => old.c != c;
}

class _OrbitNode extends StatelessWidget {
  const _OrbitNode({
    required this.size,
    required this.icon,
    required this.tint,
    this.onDark = false,
  });

  final double size;
  final IconData icon;
  final Color tint;
  final bool onDark;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: onDark ? const Color(0x2EFFFFFF) : AppColors.surface,
      shape: BoxShape.circle,
      border: Border.all(
        color: onDark ? const Color(0x52FFFFFF) : AppColors.p1CardBorder,
      ),
      boxShadow: onDark
          ? null
          : const [
              BoxShadow(
                color: Color(0x0F2A1D5C),
                blurRadius: 10,
                offset: Offset(0, 3),
              ),
            ],
    ),
    child: Icon(
      icon,
      size: size * 0.46,
      color: onDark ? Colors.white : AppColors.p1Purple,
    ),
  );
}

/// 매칭 중 로켓 — 원근 투영으로 그린 3D 비행.
/// 대기(로고 그대로) → 점화(진동·추력 상승) → 천천히 떠올라 가속하며 위쪽 먼 하늘로
/// 넘어가듯 작아지며 사라짐 → 카메라 뒤 왼쪽 아래에서 크게 들어와 감속하며 제자리 착지
/// → 발사대 연기 재형성. 기수는 화면상 진행 방향, 상승 중엔 기체가 뒤로 젖혀진다.
class RocketFlightLoader extends StatefulWidget {
  const RocketFlightLoader({super.key, this.size = 112, this.onDark = false});

  final double size;
  final bool onDark;

  @override
  State<RocketFlightLoader> createState() => _RocketFlightLoaderState();
}

class _Puff {
  _Puff(this.p, this.v, this.life, this.r0, this.kind, this.tone);

  Offset p;
  Offset v;
  double age = 0;
  final double life;
  final double r0;

  /// 0 연기 · 1 불꽃 입자
  final int kind;

  /// 0~1: 연기 색 변주
  final double tone;
}

typedef _RocketPose = ({
  Offset pos,
  double angle,
  double scale,
  double pitch,
  double thrust,
  double smoke,
  bool visible,
});

class _RocketFlightLoaderState extends State<RocketFlightLoader>
    with SingleTickerProviderStateMixin {
  static const _period = 7.4; // 초
  static const _heading = -math.pi / 4; // 로고 기수 방향(오른쪽 위)
  static const _nozzle = Offset(0.43, 0.61);
  static const _focal = 620.0;

  late final Ticker _ticker;
  final _puffs = <_Puff>[];
  final _rnd = math.Random(11);
  final _frame = ValueNotifier<int>(0);
  Duration _last = Duration.zero;
  double _time = 0;
  double _emitDebt = 0;
  Size _box = const Size(360, 300);

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_tick);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final on = ambientMotion(context);
    if (on && !_ticker.isActive) _ticker.start();
    if (!on && _ticker.isActive) _ticker.stop();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _frame.dispose();
    super.dispose();
  }

  /// 월드 좌표(x,y는 px, z는 깊이) → 화면 좌표와 원근 배율.
  (Offset, double) _project(double x, double y, double z) {
    final k = _focal / (_focal + z);
    return (Offset(_box.width / 2 + x * k, _box.height / 2 + y * k), k);
  }

  (Offset, double) _world(double t) {
    final w = _box.width;
    final h = _box.height;
    if (t < 2.0) {
      final lift = t < 1.3 ? 0.0 : (t - 1.3) / 0.7;
      return _project(0, -6 * lift * lift + math.sin(t * 2.2) * 2.4, 0);
    }
    if (t < 4.4) {
      // 상승: 처음엔 거의 안 움직이다 강하게 가속(τ^2.6), 위로 넘어가며 멀어진다.
      final tau = (t - 2.0) / 2.4;
      final p = math.pow(tau, 2.6).toDouble();
      return _project(
        w * 0.55 * p,
        -6 - h * 2.4 * p - 30 * math.sin(tau * math.pi),
        1500 * math.pow(p, 1.25).toDouble(),
      );
    }
    if (t < 4.8) return _project(0, -h * 3, 4000);
    if (t < 6.7) {
      // 귀환: 카메라 가까이(크게)에서 들어와 감속하며 착지.
      final tau = (t - 4.8) / 1.9;
      final e = Curves.easeOutCubic.transform(tau);
      final r = 1 - e;
      return _project(-w * 1.1 * r, h * 0.9 * r, -_focal * 0.62 * r);
    }
    return _project(0, math.sin(t * 2.2) * 2.4 * ((t - 6.7) / 0.7), 0);
  }

  _RocketPose _pose(double t) {
    final (pos, k) = _world(t);
    final (ahead, _) = _world(math.min(t + 0.016, _period - 0.001));
    final (behind, _) = _world(math.max(t - 0.016, 0));
    var dir = ahead - behind;
    double angle = 0;
    double pitch = 0;
    double thrust = 0.2;
    double smoke = 1;
    var visible = true;
    if (t >= 1.3 && t < 2.0) {
      thrust = 0.2 + 0.8 * (t - 1.3) / 0.7;
    } else if (t >= 2.0 && t < 4.4) {
      final tau = (t - 2.0) / 2.4;
      thrust = 1;
      angle = dir.distance > 0.3
          ? (math.atan2(dir.dy, dir.dx) - _heading) *
                Curves.easeOut.transform(math.min(1, tau * 3))
          : 0;
      pitch = 0.9 * Curves.easeIn.transform(tau);
      smoke = 1 - Curves.easeOut.transform(math.min(1, tau / 0.45));
    } else if (t >= 4.4 && t < 4.8) {
      visible = false;
      thrust = 0;
      smoke = 0;
    } else if (t >= 4.8 && t < 6.7) {
      final tau = (t - 4.8) / 1.9;
      thrust = 0.25 + 0.75 * (1 - tau);
      final travel = math.atan2(dir.dy, dir.dx) - _heading;
      angle = dir.distance > 0.3
          ? travel * (1 - Curves.easeIn.transform(tau))
          : 0;
      pitch = -0.55 * (1 - Curves.easeOut.transform(tau));
      smoke = tau > 0.8 ? Curves.easeOut.transform((tau - 0.8) / 0.2) : 0;
    }
    if (dir.distance < 1e-6) dir = const Offset(0.7071, -0.7071);
    return (
      pos: pos,
      angle: angle,
      scale: k.clamp(0.0, 3.4),
      pitch: pitch,
      thrust: thrust,
      smoke: smoke,
      visible: visible,
    );
  }

  /// 노즐 위치와 분사 방향(기수 반대).
  (Offset, Offset) _nozzleOf(_RocketPose st) {
    final s = widget.size * st.scale;
    final local = Offset((_nozzle.dx - 0.5) * s, (_nozzle.dy - 0.5) * s);
    final c = math.cos(st.angle), sn = math.sin(st.angle);
    final noz =
        st.pos +
        Offset(local.dx * c - local.dy * sn, local.dx * sn + local.dy * c);
    final head = _heading + st.angle;
    return (noz, Offset(-math.cos(head), -math.sin(head)));
  }

  void _tick(Duration now) {
    final dt = _last == Duration.zero
        ? 1 / 60
        : ((now - _last).inMicroseconds / 1e6).clamp(0.0, 1 / 20);
    _last = now;
    _time += dt;
    final t = _time % _period;
    final st = _pose(t);
    if (st.visible && st.scale > 0.08) {
      final (noz, back) = _nozzleOf(st);
      final s = widget.size * st.scale;
      final vRocket = (st.pos - _pose(math.max(t - dt, 0)).pos) / dt;
      _emitDebt += (25 + 150 * st.thrust) * dt;
      while (_emitDebt >= 1) {
        _emitDebt -= 1;
        final spread = (_rnd.nextDouble() - 0.5) * 0.5;
        final d = Offset(
          back.dx * math.cos(spread) - back.dy * math.sin(spread),
          back.dx * math.sin(spread) + back.dy * math.cos(spread),
        );
        final spark = _rnd.nextDouble() < 0.28 * st.thrust;
        final speed =
            widget.size *
            st.scale *
            (spark ? 2.6 : 1.0 + 1.6 * st.thrust) *
            (0.6 + 0.8 * _rnd.nextDouble());
        _puffs.add(
          _Puff(
            noz + d * (s * 0.12 * (0.4 + _rnd.nextDouble())),
            d * speed + vRocket * 0.15,
            spark
                ? 0.25 + _rnd.nextDouble() * 0.3
                : 1.1 + _rnd.nextDouble() * (0.9 + 0.6 * st.thrust),
            s *
                (spark
                    ? 0.012 + 0.01 * _rnd.nextDouble()
                    : 0.05 + 0.04 * _rnd.nextDouble()),
            spark ? 1 : 0,
            _rnd.nextDouble(),
          ),
        );
      }
    }
    for (final p in _puffs) {
      p.age += dt;
      p.v = p.v * math.exp(-(p.kind == 1 ? 2.0 : 2.6) * dt);
      if (p.kind == 0) {
        // 난류: 위치 기반 소용돌이 + 약한 부력.
        final swirl = Offset(
          math.sin(p.p.dy * 0.045 + p.age * 1.7 + p.tone * 6),
          math.cos(p.p.dx * 0.04 + p.age * 1.3),
        );
        p.v += swirl * (22 * dt) + Offset(0, -widget.size * 0.18 * dt);
      }
      p.p += p.v * dt;
    }
    _puffs.removeWhere((p) => p.age >= p.life);
    if (_puffs.length > 380) _puffs.removeRange(0, _puffs.length - 380);
    _frame.value++;
  }

  @override
  Widget build(BuildContext context) {
    final s = widget.size;
    return LayoutBuilder(
      builder: (context, box) {
        _box = Size(
          box.maxWidth.isFinite ? box.maxWidth : 360.0,
          box.maxHeight.isFinite ? box.maxHeight : 300.0,
        );
        final home = Offset(_box.width / 2, _box.height / 2);
        return ValueListenableBuilder<int>(
          valueListenable: _frame,
          builder: (context, _, _) {
            final st = _pose(_time % _period);
            final (noz, back) = _nozzleOf(st);
            final flicker =
                0.85 + 0.15 * math.sin(_time * 47) * math.sin(_time * 29);
            return Stack(
              clipBehavior: Clip.none,
              children: [
                if (st.smoke > 0.01)
                  Positioned(
                    left: home.dx - s / 2,
                    top: home.dy - s / 2,
                    child: Opacity(
                      opacity: st.smoke,
                      child: Transform.scale(
                        scale: 1 + (1 - st.smoke) * 0.7,
                        alignment: const Alignment(-0.48, 0.46),
                        child: Image.asset(
                          'assets/images/proz_logo_smoke.png',
                          width: s,
                          height: s,
                          filterQuality: FilterQuality.high,
                        ),
                      ),
                    ),
                  ),
                Positioned.fill(
                  child: CustomPaint(
                    painter: _ExhaustPainter(
                      _puffs,
                      _frame,
                      onDark: widget.onDark,
                      flameAt: st.visible ? noz : null,
                      flameDir: back,
                      flameLength:
                          s * st.scale * (0.18 + 0.55 * st.thrust) * flicker,
                      flameWidth: s * st.scale * 0.11,
                    ),
                  ),
                ),
                if (st.visible)
                  Positioned(
                    left: st.pos.dx - s / 2,
                    top: st.pos.dy - s / 2,
                    child: Opacity(
                      opacity: st.scale > 2.6 ? (3.4 - st.scale) / 0.8 : 1,
                      child: Transform(
                        alignment: Alignment.center,
                        transform: Matrix4.identity()
                          ..setEntry(3, 2, 0.0016)
                          ..rotateZ(st.angle)
                          ..rotateX(st.pitch)
                          ..scaleByDouble(st.scale, st.scale, 1, 1),
                        child: Image.asset(
                          'assets/images/proz_logo_rocket.png',
                          width: s,
                          height: s,
                          filterQuality: FilterQuality.high,
                        ),
                      ),
                    ),
                  ),
              ],
            );
          },
        );
      },
    );
  }
}

class _ExhaustPainter extends CustomPainter {
  _ExhaustPainter(
    this.puffs,
    Listenable repaint, {
    this.onDark = false,
    this.flameAt,
    this.flameDir = Offset.zero,
    this.flameLength = 0,
    this.flameWidth = 0,
  }) : super(repaint: repaint);

  final List<_Puff> puffs;
  final bool onDark;
  final Offset? flameAt;
  final Offset flameDir;
  final double flameLength;
  final double flameWidth;

  @override
  void paint(Canvas canvas, Size size) {
    // 1) 연기: 가장자리가 부드러운 방사형 그라데이션 덩어리를 겹겹이.
    for (final p in puffs) {
      if (p.kind != 0) continue;
      final k = (p.age / p.life).clamp(0.0, 1.0);
      final r = p.r0 * (1.0 + 5.5 * Curves.easeOutCubic.transform(k));
      final fadeIn = math.min(1.0, k * 6);
      final alpha = (onDark ? 0.30 : 0.34) * fadeIn * math.pow(1 - k, 1.5);
      final base = onDark
          ? Color.lerp(
              const Color(0xFFFFFFFF),
              const Color(0xFFE4DCFF),
              p.tone,
            )!
          : Color.lerp(
              const Color(0xFFD6CFEF),
              const Color(0xFFC4BDE2),
              p.tone,
            )!;
      canvas.drawCircle(
        p.p,
        r,
        Paint()
          ..shader = RadialGradient(
            colors: [
              base.withValues(alpha: alpha),
              base.withValues(alpha: alpha * 0.55),
              base.withValues(alpha: 0),
            ],
            stops: const [0, 0.5, 1],
          ).createShader(Rect.fromCircle(center: p.p, radius: r)),
      );
    }
    // 2) 불꽃: 노즐에서 뻗는 가늘어지는 화염 + 흰 코어.
    if (flameAt != null && flameLength > 1) {
      final n = Offset(-flameDir.dy, flameDir.dx);
      Path cone(double len, double wid) {
        final tip = flameAt! + flameDir * len;
        return Path()
          ..moveTo(flameAt!.dx + n.dx * wid, flameAt!.dy + n.dy * wid)
          ..quadraticBezierTo(
            flameAt!.dx + flameDir.dx * len * 0.45 + n.dx * wid * 0.9,
            flameAt!.dy + flameDir.dy * len * 0.45 + n.dy * wid * 0.9,
            tip.dx,
            tip.dy,
          )
          ..quadraticBezierTo(
            flameAt!.dx + flameDir.dx * len * 0.45 - n.dx * wid * 0.9,
            flameAt!.dy + flameDir.dy * len * 0.45 - n.dy * wid * 0.9,
            flameAt!.dx - n.dx * wid,
            flameAt!.dy - n.dy * wid,
          )
          ..close();
      }

      final shaderRect = Rect.fromPoints(
        flameAt!,
        flameAt! + flameDir * flameLength,
      );
      canvas.drawPath(
        cone(flameLength, flameWidth),
        Paint()
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, flameWidth * 0.5)
          ..shader = LinearGradient(
            begin: Alignment(-flameDir.dx, -flameDir.dy),
            end: Alignment(flameDir.dx, flameDir.dy),
            colors: const [
              Color(0xEEC9B8FF),
              Color(0x998A6CF0),
              Color(0x008A6CF0),
            ],
          ).createShader(shaderRect),
      );
      canvas.drawPath(
        cone(flameLength * 0.5, flameWidth * 0.45),
        Paint()
          ..maskFilter = MaskFilter.blur(BlurStyle.normal, flameWidth * 0.2)
          ..shader = LinearGradient(
            begin: Alignment(-flameDir.dx, -flameDir.dy),
            end: Alignment(flameDir.dx, flameDir.dy),
            colors: const [
              Color(0xFFFFFFFF),
              Color(0xCCF2ECFF),
              Color(0x00F2ECFF),
            ],
          ).createShader(shaderRect),
      );
    }
    // 3) 불꽃 입자: 작고 밝게, 빨리 식는다.
    for (final p in puffs) {
      if (p.kind != 1) continue;
      final k = (p.age / p.life).clamp(0.0, 1.0);
      canvas.drawCircle(
        p.p,
        p.r0 * (1 - 0.5 * k),
        Paint()
          ..color = Color.lerp(
            const Color(0xFFFFFFFF),
            const Color(0xFFB7A3FA),
            k,
          )!.withValues(alpha: 0.9 * (1 - k)),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _ExhaustPainter old) => true;
}

/// 확정·도착 순간: 가운데 표시에서 얇은 고리가 천천히 퍼진다.
class PulseBurst extends StatefulWidget {
  const PulseBurst({
    super.key,
    required this.child,
    this.color = AppColors.success,
    this.size = 220,
  });

  final Widget child;
  final Color color;
  final double size;

  @override
  State<PulseBurst> createState() => _PulseBurstState();
}

class _PulseBurstState extends State<PulseBurst>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 3200),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (ambientMotion(context)) {
      if (!_c.isAnimating) _c.repeat();
    } else {
      _c.stop();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizedBox.square(
    dimension: widget.size,
    child: Stack(
      alignment: Alignment.center,
      children: [
        Positioned.fill(
          child: AnimatedBuilder(
            animation: _c,
            builder: (context, _) =>
                CustomPaint(painter: _BurstPainter(_c.value, widget.color)),
          ),
        ),
        widget.child,
      ],
    ),
  );
}

class _BurstPainter extends CustomPainter {
  _BurstPainter(this.t, this.color);

  final double t;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.width / 2;
    for (var i = 0; i < 2; i++) {
      final p = (t + i / 2) % 1.0;
      canvas.drawCircle(
        c,
        r * (0.36 + 0.6 * Curves.easeOutCubic.transform(p)),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..color = color.withValues(alpha: 0.35 * (1 - p)),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _BurstPainter old) => old.t != t;
}

/// 숨 쉬듯 천천히 떠오르고 내려앉는 움직임.
class Hover extends StatefulWidget {
  const Hover({
    super.key,
    required this.child,
    this.amplitude = 3,
    this.ms = 3600,
  });

  final Widget child;
  final double amplitude;
  final int ms;

  @override
  State<Hover> createState() => _HoverState();
}

class _HoverState extends State<Hover> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: Duration(milliseconds: widget.ms),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (ambientMotion(context)) {
      if (!_c.isAnimating) _c.repeat(reverse: true);
    } else {
      _c.stop();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _c,
    child: widget.child,
    builder: (context, child) => Transform.translate(
      offset: Offset(
        0,
        -math.min(widget.amplitude, 4) *
            Curves.easeInOutSine.transform(_c.value),
      ),
      child: child,
    ),
  );
}

/// '✓ 문구' 한 줄을 애플식 초록 원형 체크 + 문구로 그린다.
/// 앞의 '✓'는 빼고 같은 문구를 그대로 보여 준다.
class AppleCheckLine extends StatelessWidget {
  const AppleCheckLine(
    this.text, {
    super.key,
    this.style,
    this.markSize = 16,
    this.crossAxisAlignment = CrossAxisAlignment.center,
    this.showMark = true,
  });

  final String text;
  final TextStyle? style;
  final double markSize;
  final CrossAxisAlignment crossAxisAlignment;

  /// false면 체크 없이 문구만 보여 준다.
  final bool showMark;

  @override
  Widget build(BuildContext context) {
    final label = text.startsWith('✓') ? text.substring(1).trimLeft() : text;
    if (!showMark) return Text(label, style: style);
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: crossAxisAlignment,
      children: [
        AppleCheck(checked: true, size: markSize),
        SizedBox(width: markSize * 0.45),
        Flexible(child: Text(label, style: style)),
      ],
    );
  }
}

/// 애플식 스프링(살짝 튕기며 멈춤) 곡선.
class AppleSpringCurve extends Curve {
  const AppleSpringCurve({this.stiffness = 320, this.damping = 22});
  final double stiffness;
  final double damping;

  @override
  double transformInternal(double t) {
    final sim = SpringSimulation(
      SpringDescription(mass: 1, stiffness: stiffness, damping: damping),
      0,
      1,
      0,
    );
    return sim.x(t * 0.55);
  }
}
