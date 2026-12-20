import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/api_exception.dart';
import '../core/file_helper.dart';
import '../models/api_models.dart';
import '../models/demo_models.dart';
import '../state/app_state.dart';
import '../state/demo_ui_state.dart';
import '../theme/app_theme.dart';
import '../widgets/kinetic.dart';
import '../widgets/common_widgets.dart';
import '../widgets/conversation.dart';
import 'community_screen.dart';

final _attachments = Expando<Map<String, PickedFileData>>();
final _links = Expando<Map<String, String>>();
final _removed = Expando<Set<String>>();
final _extraCertReviews = Expando<Map<String, (String, String)>>();

String _status(String status) => switch (status) {
  'APPROVED' => '승인 완료',
  'NEEDS_SUPPLEMENT' => '보완 요청',
  'REJECTED' => '반려',
  'REVOKED' => '승인 철회',
  _ => '미승인',
};

(String, String?) _effectiveReview(
  DemoUiState demo,
  LocalCertSubmission proof,
) {
  final extra = _extraCertReviews[demo]?[proof.id];
  if (extra != null) return (extra.$1, extra.$2);
  return (proof.status, proof.rejectionReason);
}

String _catalogMeta(CertificationCatalogItem item) => [
  item.category,
  item.field,
  item.grade,
].where((part) => part.isNotEmpty).join(' · ');

/// Shared iOS Glass subpage layout matching Figma section 10 & 12 frames:
/// white header (glass back button + optional 12px caption, gap14, 27px bold
/// title; pt8 pb12 px24), white body ([bodyPadding]), bottom CTA pt12 pb16
/// px24.
class _CertSubPage extends StatelessWidget {
  const _CertSubPage({
    required this.title,
    required this.children,
    this.backLabel,
    this.backLabelColor = AppColors.p1TextSub,
    this.bottom,
    this.bottomTopPadding = 12,
    this.bodyPadding = const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
  });

  final String title;
  final List<Widget> children;
  final String? backLabel;

  /// Section 10 frames draw the caption in #191A23; section 12 in #5F6372.
  final Color backLabelColor;
  final Widget? bottom;

  /// Figma places some CTAs 37px below the bottom bar's top (h106 하단).
  final double bottomTopPadding;
  final EdgeInsets bodyPadding;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(
              24,
              MediaQuery.paddingOf(context).top + 8,
              24,
              12,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const IosBackButton(),
                    if (backLabel case final label?) ...[
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          label,
                          style: TextStyle(
                            fontSize: 12,
                            height: 18 / 12,
                            color: backLabelColor,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 27,
                    fontWeight: FontWeight.w700,
                    height: 1.5,
                    color: AppColors.p1Text,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              key: ValueKey(title),
              padding: bodyPadding,
              children: children,
            ),
          ),
          if (bottom case final action?)
            SafeArea(
              top: false,
              child: Padding(
                padding: EdgeInsets.fromLTRB(24, bottomTopPadding, 24, 16),
                child: action,
              ),
            ),
        ],
      ),
    );
  }
}

const _ink12 = TextStyle(
  fontSize: 12,
  height: 18 / 12,
  color: AppColors.p1Text,
);
const _ink11 = TextStyle(
  fontSize: 11,
  height: 17 / 11,
  color: AppColors.p1Text,
);
const _bold13 = TextStyle(
  fontSize: 13,
  fontWeight: FontWeight.w700,
  height: 20 / 13,
  color: AppColors.p1Text,
);
const _bold14 = TextStyle(
  fontSize: 14,
  fontWeight: FontWeight.w700,
  height: 21 / 14,
  color: AppColors.p1Text,
);

/// Figma `#F7F7FA` empty box without radius (232:744, 252:968, 252:996).
Widget _emptyBox({
  required String title,
  String? body,
  EdgeInsets padding = const EdgeInsets.fromLTRB(12, 14, 12, 0),
  double? height,
  TextStyle titleStyle = _bold14,
  double gap = 11,
}) => AppleGlassBox(
  // 높이를 고정하지 않아 글자가 잘리지 않는다.
  radius: 16,
  selected: true,
  padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 22),
  child: SizedBox(
    width: double.infinity,
    child: Column(
      children: [
        const GlassIcon(icon: Icons.workspace_premium_rounded, size: 46),
        const SizedBox(height: 12),
        Text(title, style: titleStyle, textAlign: TextAlign.center),
        if (body != null) ...[
          const SizedBox(height: 6),
          Text(body, style: _ink11, textAlign: TextAlign.center),
        ],
      ],
    ),
  ),
);

/// Figma '등록한 자격증 N 개' count row (232:739 / 252:964 / 252:993).
Widget _countRow(
  String label,
  int count, {
  double size = 15,
  String? unit = '개',
  double unitSize = 13,
}) => Row(
  crossAxisAlignment: CrossAxisAlignment.baseline,
  textBaseline: TextBaseline.alphabetic,
  children: [
    Text(
      label,
      style: TextStyle(
        fontSize: size,
        fontWeight: FontWeight.w700,
        height: 1.5,
        color: AppColors.p1Text,
      ),
    ),
    const SizedBox(width: 6),
    Text(
      '$count',
      style: TextStyle(
        fontSize: size,
        fontWeight: FontWeight.w700,
        height: 1.5,
        color: AppColors.p1Text,
      ),
    ),
    if (unit != null) ...[
      const SizedBox(width: 6),
      Text(
        unit,
        style: TextStyle(
          fontSize: unitSize,
          height: 1.5,
          color: AppColors.p1Text,
        ),
      ),
    ],
  ],
);

/// White 1px #ECECF1 bordered box used by the section 10 rows and sheets.
Widget _borderBox({
  required Widget child,
  required double radius,
  VoidCallback? onTap,
  double? height,
  Color borderColor = AppColors.p1CardBorder,
  Color color = AppColors.surface,
  EdgeInsets padding = EdgeInsets.zero,
}) => Material(
  color: color,
  shape: RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(radius),
    side: BorderSide(color: borderColor),
  ),
  clipBehavior: Clip.antiAlias,
  child: InkWell(
    onTap: onTap,
    child: SizedBox(
      height: height,
      child: Padding(padding: padding, child: child),
    ),
  ),
);

/// Figma section 10 bottom sheets (16-G2/G3/G6–G10): black 28% dim, white
/// r32 sheet, grabber 36×5 #D9DAE1 at top 8, 20px bold title at 24/22 and a
/// 52×36 '닫기' pill at top 16; content starts 24px below the pill.
Future<T?> _showCertSheet<T>(
  BuildContext context, {
  required String title,
  required Widget Function(BuildContext sheetContext) builder,
  double? height,
}) => showModalBottomSheet<T>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  backgroundColor: AppColors.sheet,
  barrierColor: const Color(0x47000000), // Figma 232:1317 black 28%
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
  ),
  clipBehavior: Clip.antiAlias,
  builder: (sheetContext) {
    final body = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    height: 1.5,
                    color: AppColors.p1Text,
                  ),
                ),
              ),
            ),
            _borderBox(
              radius: 18,
              height: 36,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              onTap: () => Navigator.pop(sheetContext),
              child: const Center(child: Text('닫기', style: _bold13)),
            ),
          ],
        ),
        const SizedBox(height: 24),
        if (height != null)
          Expanded(child: builder(sheetContext))
        else
          builder(sheetContext),
      ],
    );
    return Stack(
      children: [
        SafeArea(
          top: false,
          minimum: const EdgeInsets.only(bottom: 34),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
            child: height == null
                ? body
                : SizedBox(
                    height: math.min(
                      height,
                      MediaQuery.sizeOf(sheetContext).height * 0.85,
                    ),
                    child: body,
                  ),
          ),
        ),
        Positioned(
          top: 8,
          left: 0,
          right: 0,
          child: Center(
            child: Container(
              width: 36,
              height: 5,
              decoration: BoxDecoration(
                color: const Color(0xFFD9DAE1),
                borderRadius: BorderRadius.circular(3),
              ),
            ),
          ),
        ),
      ],
    );
  },
);

/// Figma sheet action button: r14, 13px bold lh20 centered; white with 1px
/// #ECECF1 or #6C4DC4 filled.
Widget _sheetButton(
  String label,
  VoidCallback? onTap, {
  required double height,
  bool primary = false,
}) => _borderBox(
  radius: 14,
  height: height,
  color: primary ? AppColors.p1Purple : AppColors.surface,
  borderColor: primary ? AppColors.p1Purple : AppColors.p1CardBorder,
  onTap: onTap,
  child: Center(
    child: Text(
      label,
      style: _bold13.copyWith(color: primary ? Colors.white : null),
    ),
  ),
);

/// Figma 232:1368 / 252:2356 list row: h44 r14, label at 11/11, trailing
/// 11px note right-aligned.
Widget _sheetRow(
  String label,
  String trailing,
  VoidCallback onTap, {
  TextStyle labelStyle = _bold13,
}) => _borderBox(
  radius: 14,
  height: 44,
  padding: const EdgeInsets.only(left: 10, right: 12),
  onTap: onTap,
  child: Row(
    children: [
      Expanded(child: AppleRadioText(label, style: labelStyle)),
      Text(trailing, style: _ink11),
    ],
  ),
);

class CertificationsScreen extends StatefulWidget {
  const CertificationsScreen({
    super.key,
    required this.appState,
    required this.demoState,
  });
  final AppState appState;
  final DemoUiState demoState;
  @override
  State<CertificationsScreen> createState() => _CertificationsScreenState();
}

class _CertificationsScreenState extends State<CertificationsScreen> {
  List<Certification> _items = [];
  bool _loading = true;
  bool _result = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.demoState.ensureAssetsLoaded();
    });
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final items = await widget.appState.api.getCertifications();
      if (mounted) setState(() => _items = items);
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _edit(Set<String> existing) async {
    final result = await openSection<List<Certification>>(
      context,
      _CatalogScreen(
        demo: widget.demoState,
        app: widget.appState,
        existing: existing,
      ),
    );
    if (!mounted || result == null || result.isEmpty) return;
    setState(() {
      _items = [
        ...result,
        ..._items.where(
          (item) => !result.any(
            (saved) => saved.certificationId == item.certificationId,
          ),
        ),
      ];
      _result = true;
    });
  }

  Future<void> _delete(Certification item, LocalCertSubmission? linked) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('등록한 자격증을 삭제할까요?'),
        content: Text(item.name),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('취소'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('삭제'),
          ),
        ],
      ),
    );
    if (!mounted || confirmed != true) return;
    setState(() => _loading = true);
    try {
      await widget.appState.api.deleteCertification(item.certificationId);
      if (!mounted) return;
      if (linked != null) (_removed[widget.demoState] ??= {}).add(linked.id);
      setState(
        () => _items.removeWhere(
          (entry) => entry.certificationId == item.certificationId,
        ),
      );
      await widget.appState.refreshMe();
    } on ApiException catch (error) {
      if (mounted) showAppSnackBar(context, error.message, isError: true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  /// App-only 자격증 상세 page (no Figma frame), restyled with section 10
  /// tokens.
  Widget _detail(Certification cert, LocalCertSubmission? proof) =>
      _CertSubPage(
        title: '자격증 상세',
        bottom: P1OutlineButton(
          label: '등록 삭제',
          onTap: () {
            Navigator.pop(context);
            _delete(cert, proof);
          },
        ),
        children: [
          _borderBox(
            radius: 20,
            padding: const EdgeInsets.all(15),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        cert.name,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          height: 1.5,
                          color: AppColors.p1Text,
                        ),
                      ),
                    ),
                    StatusPill(
                      label: _status(proof?.status ?? 'PENDING'),
                      filled: proof?.status == 'APPROVED',
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(cert.category, style: _ink12),
                if (proof?.acquiredYear case final year?) ...[
                  const SizedBox(height: 10),
                  Text('취득연도 · $year년', style: _ink12),
                ] else if (cert.acquiredAt case final date?) ...[
                  const SizedBox(height: 10),
                  Text('취득일 · $date', style: _ink12),
                ],
              ],
            ),
          ),
          if (proof != null) ...[
            const SizedBox(height: 14),
            _proofPreview(widget.demoState, proof),
          ],
          const SizedBox(height: 14),
          // App-only entry to Figma 16-G12 자격증 심사 결과 (650:7164).
          P1OutlineButton(
            label: '심사 결과 보기',
            onTap: () => openSection<void>(
              context,
              _CertReviewResultScreen(
                appState: widget.appState,
                demoState: widget.demoState,
                focusSubmissionId: proof?.id,
              ),
            ),
          ),
        ],
      );

  /// Figma 16-G 자격증 (45:1623) and 16-G11 자격증 등록 결과 (252:921).
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([widget.appState, widget.demoState]),
    builder: (context, _) {
      final demo = widget.demoState;
      final name = widget.appState.me?.name;
      final local = demo.certSubmissions.where((submission) {
        if (_removed[demo]?.contains(submission.id) ?? false) return false;
        final serverId = _links[demo]?[submission.id];
        return serverId != null
            ? _items.any((item) => item.certificationId == serverId)
            : submission.applicantName == name;
      }).toList();
      final rows = <Widget>[];
      final used = <String>{};
      for (final cert in _items) {
        final proof = local
            .where(
              (item) =>
                  !used.contains(item.id) &&
                  (_links[demo]?[item.id] == cert.certificationId ||
                      (_links[demo]?[item.id] == null &&
                          item.name == cert.name)),
            )
            .firstOrNull;
        if (proof != null) used.add(proof.id);
        rows.add(
          _certificateCard(
            cert.name,
            proof == null
                ? cert.category
                : [
                    proof.category,
                    proof.field,
                    proof.grade,
                  ].where((value) => value.isNotEmpty).join(' · '),
            proof?.acquiredYear?.toString() ??
                cert.acquiredAt?.split('-').first,
            proof?.status ?? 'PENDING',
            reason: proof?.rejectionReason,
            onTap: () => openSection<void>(context, _detail(cert, proof)),
          ),
        );
      }
      for (final proof in local.where((item) => !used.contains(item.id))) {
        rows.add(
          _certificateCard(
            proof.name,
            proof.category,
            proof.acquiredYear?.toString(),
            proof.status,
            reason: proof.rejectionReason,
          ),
        );
      }
      final empty = rows.isEmpty && !_loading && _error == null;

      return _CertSubPage(
        title: _result ? '자격증 등록 결과' : '자격증',
        bottomTopPadding: _result ? 37 : 12,
        bottom: P1PrimaryButton(
          label: _result ? '자격증 수정하기' : '수정하기',
          onTap: _loading
              ? null
              : () => _edit({
                  ..._items.map((item) => item.name),
                  ...local.map((item) => item.name),
                }),
        ),
        children: [
          if (_result) ...[
            // Figma 252:991 / 252:992.
            const Text('등록한 자격증의 취득 정보와 승인 상태를 확인해요.', style: _ink12),
            const SizedBox(height: 12),
            const Text(
              '확인 전에는 미승인, 심사 후에는 승인 완료 · 보완 요청 · 반려 · 승인 철회로 표시돼요.',
              style: _ink11,
            ),
            const SizedBox(height: 2),
          ] else ...[
            // Figma 232:738.
            const Text(
              '보유한 자격증을 등록하고 관리해요.',
              style: TextStyle(
                fontSize: 13,
                height: 20 / 13,
                color: AppColors.p1Text,
              ),
            ),
            const SizedBox(height: 12),
          ],
          if (_error case final error?) ...[
            ErrorBanner(message: error, onRetry: _load),
            const SizedBox(height: 12),
          ],
          if (_loading) ...[
            const LinearProgressIndicator(),
            const SizedBox(height: 10),
          ],
          if (_result)
            _countRow('등록한 자격증', rows.length, size: 14, unit: null)
          else
            _countRow('등록한 자격증', rows.length),
          SizedBox(height: _result ? 13 : 12),
          if (empty)
            _result
                ? _emptyBox(
                    title: '등록된 자격증이 없어요.',
                    titleStyle: _bold13,
                    height: 90,
                    padding: const EdgeInsets.fromLTRB(12, 30, 12, 0),
                  )
                : _emptyBox(
                    title: '아직 등록된 자격증이 없어요.',
                    body: '아래 수정하기에서 자격증을 찾아 등록해 주세요.',
                    padding: const EdgeInsets.fromLTRB(16, 24, 16, 0),
                    gap: 8,
                  ),
          for (final (index, card) in rows.indexed) ...[
            if (index > 0) const SizedBox(height: 8),
            card,
          ],
          // App-only footnote on the result page.
          if (_result) ...[
            const SizedBox(height: 12),
            const Text('관리자 확인 전에는 미승인으로 표시돼요.', style: _ink11),
          ],
        ],
      );
    },
  );
}

/// Registered certificate card (app data; Figma frames only show the empty
/// state), drawn like the 16-G1 catalog row: white, 1px #ECECF1, r20.
Widget _certificateCard(
  String title,
  String meta,
  String? year,
  String status, {
  String? reason,
  String? actionLabel,
  VoidCallback? onTap,
}) => _borderBox(
  radius: 20,
  onTap: onTap,
  padding: const EdgeInsets.fromLTRB(10, 9, 14, 12),
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        children: [
          Expanded(child: Text(title, style: _bold13)),
          const SizedBox(width: 8),
          StatusPill(label: _status(status), filled: status == 'APPROVED'),
        ],
      ),
      const SizedBox(height: 6),
      Text(
        meta,
        style: const TextStyle(
          fontSize: 10,
          height: 15 / 10,
          color: AppColors.p1Text,
        ),
      ),
      if (year != null || actionLabel != null) ...[
        const SizedBox(height: 6),
        Row(
          children: [
            Expanded(
              child: year == null
                  ? const SizedBox.shrink()
                  : Text('취득연도 · $year년', style: _ink11),
            ),
            if (actionLabel != null)
              Text(
                actionLabel,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  height: 1.5,
                  color: AppColors.p1Purple,
                ),
              ),
          ],
        ),
      ],
      if (reason != null && reason.isNotEmpty) ...[
        const SizedBox(height: 6),
        Text(
          '반려 사유 · $reason',
          style: const TextStyle(
            fontSize: 11,
            height: 17 / 11,
            color: AppColors.danger,
          ),
        ),
      ],
    ],
  ),
);

class _CatalogScreen extends StatefulWidget {
  const _CatalogScreen({
    required this.demo,
    required this.app,
    required this.existing,
  });
  final DemoUiState demo;
  final AppState app;
  final Set<String> existing;
  @override
  State<_CatalogScreen> createState() => _CatalogScreenState();
}

class _CatalogScreenState extends State<_CatalogScreen> {
  final _query = TextEditingController();
  final _selected = <String, CertificationCatalogItem>{};
  String _field = '전체 분야';

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  /// Figma 16-G3 직무 분야 선택 (232:562).
  Future<void> _chooseField() async {
    final counts = <String, int>{'전체 분야': widget.demo.certifications.length};
    for (final item in widget.demo.certifications) {
      counts.update(item.field, (count) => count + 1, ifAbsent: () => 1);
    }
    final field = await _showCertSheet<String>(
      context,
      title: '직무 분야 선택',
      height: 758 - 34 - 16,
      builder: (sheet) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text('분야를 선택하면 해당 자격증만 보여드려요.', style: _ink12),
          const SizedBox(height: 20),
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.only(bottom: 40),
              itemCount: counts.length,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (_, index) {
                final entry = counts.entries.elementAt(index);
                return _sheetRow(
                  entry.key,
                  '${entry.value}개  ›',
                  () => Navigator.pop(sheet, entry.key),
                  labelStyle: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    height: 18 / 12,
                    color: AppColors.p1Text,
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
    if (mounted && field != null) setState(() => _field = field);
  }

  /// Figma 16-G2 자격증 검색어 선택 (232:561).
  Future<void> _search() async {
    final value = await _showCertSheet<String>(
      context,
      title: '자격증 검색',
      builder: (sheet) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            height: 46,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            alignment: Alignment.centerLeft,
            decoration: BoxDecoration(
              color: AppColors.p1Fill,
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Text(
              '예: 정보, 전기, SQLD',
              style: TextStyle(
                fontSize: 13,
                height: 20 / 13,
                color: AppColors.p1Text,
              ),
            ),
          ),
          const SizedBox(height: 20),
          const Text('검색어를 선택하면 관련 자격증을 보여드려요.', style: _ink12),
          const SizedBox(height: 24),
          LayoutBuilder(
            builder: (context, constraints) {
              final width = (constraints.maxWidth - 36) / 3;
              return Wrap(
                spacing: 18,
                runSpacing: 10,
                children: [
                  for (final word in [
                    '정보',
                    '전기',
                    '회계',
                    'SQLD',
                    '분석',
                    '안전',
                    '건축',
                    '조리',
                    '세무',
                  ])
                    SizedBox(
                      width: width,
                      child: _sheetButton(
                        word,
                        () => Navigator.pop(sheet, word),
                        height: 40,
                      ),
                    ),
                ],
              );
            },
          ),
          const SizedBox(height: 40),
          Text(
            '목록의 ${widget.demo.certifications.length}개 자격증에서 검색해요.',
            style: _ink11,
          ),
          const SizedBox(height: 35),
          const Text(
            '직무 분야를 선택해 관련 자격증을 찾을 수도 있어요.',
            textAlign: TextAlign.center,
            style: _ink11,
          ),
          const SizedBox(height: 8),
          _sheetButton(
            '전체 자격증 보기',
            () => Navigator.pop(sheet, ''),
            height: 48,
            primary: true,
          ),
          const SizedBox(height: 95),
        ],
      ),
    );
    if (!mounted || value == null) return;
    setState(() {
      _query.text = value;
      if (value.isEmpty) _field = '전체 분야';
    });
  }

  Future<void> _custom() async {
    final name = await showDialog<String>(
      context: context,
      builder: (_) => const _CustomCertification(),
    );
    if (!mounted || name == null) return;
    if (widget.existing.contains(name) || _selected.containsKey(name)) {
      showAppSnackBar(context, '이미 선택했거나 등록된 자격증이에요.');
      return;
    }
    final item =
        widget.demo.certifications
            .where((cert) => cert.name == name)
            .firstOrNull ??
        CertificationCatalogItem(
          number: -1,
          name: name,
          category: '기타',
          field: '',
          grade: '',
          difficulty: '',
          difficultyScore: 1,
          usage: '',
        );
    setState(() => _selected[name] = item);
  }

  Future<void> _next() async {
    final saved = await openSection<List<Certification>>(
      context,
      _EvidenceEditor(
        app: widget.app,
        demo: widget.demo,
        items: _selected.values.toList(),
      ),
    );
    if (mounted && saved != null) Navigator.pop(context, saved);
  }

  /// Figma 16-G1 자격증 설정 · 검색·선택 (232:545): body gap12.
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.demo,
    builder: (context, _) {
      final query = _query.text.trim().toLowerCase();
      final matches = widget.demo.certifications
          .where(
            (item) =>
                (_field == '전체 분야' || _field == item.field) &&
                '${item.name} ${item.field}'.toLowerCase().contains(query),
          )
          .toList();
      return _CertSubPage(
        title: '자격증 설정',
        // Figma 232:556: count row, gap6, CTA.
        bottom: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Text('선택한 자격증', style: _ink11),
                const SizedBox(width: 5),
                Text(
                  '${_selected.length}',
                  style: _ink11.copyWith(fontWeight: FontWeight.w700),
                ),
                const SizedBox(width: 5),
                const Text('개', style: _ink11),
              ],
            ),
            const SizedBox(height: 6),
            P1PrimaryButton(
              label: '취득·증빙 입력으로',
              onTap: _selected.isEmpty ? null : _next,
            ),
          ],
        ),
        children: [
          const Text('자격증명을 검색하거나 직무 분야로 찾아보세요.', style: _ink12),
          const SizedBox(height: 12),
          // Figma 232:750: #F7F7FA (no radius) h46 px12; app keeps typing.
          Container(
            height: 44,
            decoration: BoxDecoration(
              color: AppColors.iosFill,
              borderRadius: BorderRadius.circular(12),
            ),
            padding: const EdgeInsets.only(left: 10),
            child: Row(
              children: [
                const Icon(
                  Icons.search_rounded,
                  size: 20,
                  color: Color(0xFF8E8E93),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: TextField(
                    controller: _query,
                    onChanged: (_) => setState(() {}),
                    style: _ink12,
                    decoration: const InputDecoration(
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      filled: false,
                      isDense: true,
                      contentPadding: EdgeInsets.zero,
                      hintText: '자격증명 또는 직무 분야 검색',
                      hintStyle: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w500,
                        color: Color(0xFF8E8E93),
                      ),
                    ),
                  ),
                ),
                InkWell(
                  onTap: _search,
                  borderRadius: BorderRadius.circular(12),
                  child: const SizedBox(
                    height: 44,
                    child: Padding(
                      padding: EdgeInsets.only(left: 8, right: 14),
                      child: Center(
                        child: Text(
                          '검색',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            height: 18 / 12,
                            color: AppColors.p1Purple,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          // Figma 232:753: 1px #D1D1D1, no radius, h40 px12.
          Material(
            color: AppColors.iosFill,
            borderRadius: BorderRadius.circular(12),
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: _chooseField,
              child: SizedBox(
                height: 44,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.category_rounded,
                        size: 18,
                        color: AppColors.p1Purple,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _field,
                          style: _ink12.copyWith(fontSize: 13),
                        ),
                      ),
                      Text(
                        '분야 선택',
                        style: _ink11.copyWith(
                          fontWeight: FontWeight.w700,
                          fontSize: 12,
                          color: AppColors.p1Purple,
                        ),
                      ),
                      const SizedBox(width: 2),
                      const Icon(
                        Icons.chevron_right_rounded,
                        size: 18,
                        color: AppColors.p1Purple,
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              const Text('검색 결과', style: _bold13),
              const SizedBox(width: 6),
              Text('${matches.length}', style: _bold13),
              const SizedBox(width: 6),
              const Expanded(child: Text('개 · 여러 개 선택 가능', style: _ink11)),
              // App-only: custom certificate entry.
              InkWell(
                onTap: _custom,
                child: Text(
                  '+ 직접 입력',
                  style: _ink11.copyWith(
                    fontWeight: FontWeight.w700,
                    color: AppColors.p1Purple,
                  ),
                ),
              ),
            ],
          ),
          // App-only: selected certificate chips.
          if (_selected.isNotEmpty) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final name in _selected.keys)
                  _borderBox(
                    radius: 999,
                    color: AppColors.p1ModePillBg,
                    borderColor: AppColors.p1Purple,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 5,
                    ),
                    onTap: () => setState(() => _selected.remove(name)),
                    child: Text(
                      '$name  ×',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        height: 1.5,
                        color: Color(0xFF5B43A6),
                      ),
                    ),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 12),
          if (widget.demo.assetsLoading) ...[
            const LinearProgressIndicator(),
            const SizedBox(height: 10),
          ],
          for (final (index, item) in matches.indexed) ...[
            if (index > 0) const SizedBox(height: 8),
            _catalogRow(
              item: item,
              selected:
                  _selected.containsKey(item.name) ||
                  widget.existing.contains(item.name),
              disabled: widget.existing.contains(item.name),
              onToggle: () {
                if (widget.existing.contains(item.name)) return;
                setState(() {
                  if (_selected.containsKey(item.name)) {
                    _selected.remove(item.name);
                  } else {
                    _selected[item.name] = item;
                  }
                });
              },
            ),
          ],
        ],
      );
    },
  );

  /// Figma 232:765 row: white, 1px #ECECF1, r20, h72; 13px bold name at
  /// 11/10, 10px meta at 11/40, 18px r2 checkbox (1px #9E9E9E) at right 15.
  /// The checked look is not in Figma: #6C4DC4 fill with a white ✓.
  Widget _catalogRow({
    required CertificationCatalogItem item,
    required bool selected,
    required bool disabled,
    required VoidCallback onToggle,
  }) {
    final textColor = disabled ? const Color(0xFF8E92A0) : AppColors.p1Text;
    return _borderBox(
      radius: 20,
      height: 72,
      borderColor: selected && !disabled
          ? AppColors.p1Purple
          : AppColors.p1CardBorder,
      padding: const EdgeInsets.fromLTRB(10, 9, 14, 0),
      onTap: disabled ? null : onToggle,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _bold13.copyWith(color: textColor),
                ),
                const SizedBox(height: 10),
                Text(
                  _catalogMeta(item),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10,
                    height: 15 / 10,
                    color: textColor,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Opacity(
              opacity: disabled ? 0.4 : 1,
              child: AppleCheck(checked: selected, size: 22),
            ),
          ),
        ],
      ),
    );
  }
}

class _CustomCertification extends StatefulWidget {
  const _CustomCertification();
  @override
  State<_CustomCertification> createState() => _CustomCertificationState();
}

class _CustomCertificationState extends State<_CustomCertification> {
  String _name = '';
  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('자격증 직접 입력'),
    content: TextField(
      autofocus: true,
      maxLength: 100,
      decoration: const InputDecoration(hintText: '자격증명'),
      onChanged: (name) => setState(() => _name = name.trim()),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('취소'),
      ),
      FilledButton(
        onPressed: _name.isEmpty ? null : () => Navigator.pop(context, _name),
        child: const Text('선택'),
      ),
    ],
  );
}

class _CertificateDraft {
  _CertificateDraft(this.item);
  final CertificationCatalogItem item;
  int? year;
  String? method;
  PickedFileData? file;
  Certification? saved;
}

class _EvidenceEditor extends StatefulWidget {
  const _EvidenceEditor({
    required this.app,
    required this.demo,
    required this.items,
  });
  final AppState app;
  final DemoUiState demo;
  final List<CertificationCatalogItem> items;
  @override
  State<_EvidenceEditor> createState() => _EvidenceEditorState();
}

class _EvidenceEditorState extends State<_EvidenceEditor> {
  late final _drafts = widget.items.map(_CertificateDraft.new).toList();
  bool _checking = false;
  bool _busy = false;
  String? _error;

  /// Figma 16-G6 취득연도 선택 (252:916).
  Future<void> _chooseYear(_CertificateDraft draft) async {
    final current = DateTime.now().year;
    final year = await _showCertSheet<int>(
      context,
      title: '취득연도 선택',
      height: 758 - 34 - 16,
      builder: (sheet) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '자격증 유효기간 안의 연도만 선택할 수 있어요.\n유효기간이 없는 자격증은 2010–$current년에서 골라 주세요.',
            style: _ink11,
          ),
          const SizedBox(height: 4),
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.only(bottom: 40),
              itemCount: current - 2010 + 1,
              separatorBuilder: (_, _) => const SizedBox(height: 8),
              itemBuilder: (_, index) {
                final year = current - index;
                return _sheetRow(
                  '${draft.year == year ? '●' : '○'}  $year년${year == current ? ' · 올해' : ''}',
                  '선택',
                  () => Navigator.pop(sheet, year),
                  labelStyle: year == current
                      ? _bold13
                      : _bold13.copyWith(fontWeight: FontWeight.w500),
                );
              },
            ),
          ),
        ],
      ),
    );
    if (mounted && year != null) setState(() => draft.year = year);
  }

  /// Figma 16-G7 증빙 첨부 방법 (252:917) → 16-G8 사진 보관함 (252:918) /
  /// 16-G9 증빙 촬영 (252:919) / 16-G10 파일 선택 (252:920). The second
  /// sheet opens the system picker (the app uploads a real file).
  Future<void> _attach(_CertificateDraft draft) async {
    final method = await _showCertSheet<String>(
      context,
      title: '증빙 첨부 방법',
      builder: (sheet) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 8),
          for (final (index, option) in [
            '사진 보관함',
            '촬영하기',
            '파일 선택',
          ].indexed) ...[
            if (index > 0) const SizedBox(height: 10),
            _sheetButton(
              option,
              () => Navigator.pop(sheet, option),
              height: 54,
            ),
          ],
          const SizedBox(height: 26),
          _sheetButton('취소', () => Navigator.pop(sheet), height: 44),
          const SizedBox(height: 24),
        ],
      ),
    );
    if (!mounted || method == null) return;
    final accept = method == '파일 선택' ? 'image/*,.pdf' : 'image/*';
    Future<void> pick(BuildContext sheet) async {
      final file = await pickLocalFile(accept: accept);
      if (sheet.mounted && file != null) Navigator.pop(sheet, file);
    }

    final file = await _showCertSheet<PickedFileData>(
      context,
      title: switch (method) {
        '촬영하기' => '증빙 촬영',
        _ => method,
      },
      builder: (sheet) => switch (method) {
        '촬영하기' => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('와이어프레임 · 촬영 예시', style: _ink11),
            const SizedBox(height: 23),
            Container(
              height: 300,
              decoration: BoxDecoration(
                color: AppColors.p1Fill,
                borderRadius: BorderRadius.circular(20),
              ),
              alignment: Alignment.center,
              child: const Text(
                '자격증이 보이도록\n화면 안에 맞춰주세요.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  height: 23 / 15,
                  color: AppColors.p1Text,
                ),
              ),
            ),
            const SizedBox(height: 46),
            const Text(
              '실제 카메라 대신 촬영 후 첨부되는 상태를 보여줍니다.',
              textAlign: TextAlign.center,
              style: _ink11,
            ),
            const SizedBox(height: 8),
            _sheetButton(
              '촬영한 사진 사용',
              () => pick(sheet),
              height: 52,
              primary: true,
            ),
            const SizedBox(height: 131),
          ],
        ),
        '파일 선택' => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('와이어프레임 · 파일 선택 예시', style: _ink11),
            const SizedBox(height: 21),
            _borderBox(
              radius: 20,
              height: 72,
              padding: const EdgeInsets.fromLTRB(10, 11, 10, 0),
              onTap: () => pick(sheet),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('내 파일 선택', style: _bold13),
                  SizedBox(height: 10),
                  Text('이 파일 첨부  ›', style: _ink11),
                ],
              ),
            ),
            const SizedBox(height: 38),
            const Text('자격증명과 취득연도를 확인할 수 있는 자료를 선택해 주세요.', style: _ink11),
            const SizedBox(height: 67),
            _sheetButton('취소', () => Navigator.pop(sheet), height: 48),
            const SizedBox(height: 102),
          ],
        ),
        _ => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('와이어프레임 · 사진 선택 예시', style: _ink11),
            const SizedBox(height: 27),
            _borderBox(
              radius: 20,
              height: 94,
              padding: const EdgeInsets.all(10),
              onTap: () => pick(sheet),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 72,
                    height: 70,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1F1F5), // Figma 252:2452
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: const Text(
                      '사진 1',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        height: 18 / 12,
                        color: AppColors.p1Text,
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  const Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(top: 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('내 사진 선택', style: _bold13),
                          SizedBox(height: 12),
                          Text('이 사진 첨부  ›', style: _ink11),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 44),
            const Text('실제 사진 업로드 대신 선택·첨부 상태를 보여줍니다.', style: _ink11),
            const SizedBox(height: 85),
          ],
        ),
      },
    );
    if (!mounted || file == null) return;
    if (file.bytes.isEmpty || file.bytes.length > 10 * 1024 * 1024) {
      showAppSnackBar(context, '증빙 파일은 10MB 이하로 첨부해 주세요.', isError: true);
      return;
    }
    setState(() {
      draft.method = method;
      draft.file = file;
    });
  }

  Future<void> _submit() async {
    final user = widget.app.me;
    if (user == null || _busy) return;
    final app = widget.app;
    final demo = widget.demo;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      for (final draft in _drafts.where((draft) => draft.saved == null)) {
        final item = draft.item;
        final cert = await app.api.createCertification(
          name: item.name,
          category: item.category,
          difficultyScore: item.difficultyScore,
          acquiredAt: draft.year == null ? null : '${draft.year}-01-01',
        );
        draft.saved = cert;
        final proof = demo.addCertSubmission(
          name: item.name,
          category: item.category,
          field: item.field,
          grade: item.grade,
          acquiredYear: draft.year,
          evidenceFileName: draft.file?.name ?? '',
          evidenceMethod: draft.method ?? '',
          applicantName: user.name,
        );
        (_links[demo] ??= {})[proof.id] = cert.certificationId;
        if (draft.file case final file?) {
          (_attachments[demo] ??= {})[proof.id] = file;
        }
        if (mounted) setState(() {});
      }
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    }
    if (_drafts.any((draft) => draft.saved != null)) {
      try {
        await app.refreshMe();
      } on ApiException catch (error) {
        if (mounted) showAppSnackBar(context, error.message, isError: true);
      }
    }
    if (!mounted) return;
    setState(() => _busy = false);
    if (_drafts.every((draft) => draft.saved != null)) {
      Navigator.pop(context, _saved());
    }
  }

  List<Certification> _saved() => [for (final draft in _drafts) ?draft.saved];

  // Draft input box (app data; Figma frames only show the empty state):
  // #F7F7FA r14 h44, 13px text + 13px bold trailing glyph.
  Widget _inputBox(String label, String trailing, VoidCallback onTap) =>
      _borderBox(
        radius: 14,
        height: 44,
        color: AppColors.p1Fill,
        borderColor: AppColors.p1Fill,
        padding: const EdgeInsets.symmetric(horizontal: 11),
        onTap: onTap,
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 13,
                  height: 20 / 13,
                  color: AppColors.p1Text,
                ),
              ),
            ),
            Text(trailing, style: _bold13.copyWith(color: AppColors.p1Purple)),
          ],
        ),
      );

  Widget _textLink(String label, VoidCallback? onTap) => InkWell(
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Text(
        label,
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w700,
          height: 1.5,
          color: AppColors.p1Purple,
        ),
      ),
    ),
  );

  Widget _draftCard(_CertificateDraft draft) => _borderBox(
    radius: 20,
    padding: const EdgeInsets.fromLTRB(10, 9, 14, 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(draft.item.name, style: _bold13),
        const SizedBox(height: 10),
        Text(
          _catalogMeta(draft.item),
          style: const TextStyle(
            fontSize: 10,
            height: 15 / 10,
            color: AppColors.p1Text,
          ),
        ),
        if (draft.saved != null) ...[
          const SizedBox(height: 10),
          AppleCheckLine(
            '등록 완료',
            style: _bold13.copyWith(color: AppColors.p1Purple),
          ),
        ] else if (_checking) ...[
          const SizedBox(height: 10),
          Text(
            '취득연도 · ${draft.year == null ? '미입력' : '${draft.year}년'}',
            style: _ink12,
          ),
          const SizedBox(height: 4),
          Text('증빙 자료 · ${draft.file?.name ?? '증빙 미첨부'}', style: _ink12),
          Align(
            alignment: Alignment.centerLeft,
            child: _textLink(
              '입력 수정',
              _busy ? null : () => setState(() => _checking = false),
            ),
          ),
        ] else ...[
          const SizedBox(height: 12),
          _inputBox(
            draft.year == null ? '취득연도 선택' : '취득연도 · ${draft.year}년',
            '›',
            () => _chooseYear(draft),
          ),
          const SizedBox(height: 8),
          _inputBox(
            draft.file?.name ?? '사진 또는 파일 첨부',
            '+',
            () => _attach(draft),
          ),
          if (draft.file != null)
            Align(
              alignment: Alignment.centerRight,
              child: _textLink(
                '첨부 삭제',
                () => setState(() {
                  draft.file = null;
                  draft.method = null;
                }),
              ),
            ),
        ],
      ],
    ),
  );

  /// Figma 16-G5 자격증 취득 정보 입력 (252:902) and 16-G4 취득·증빙 확인
  /// (252:888).
  @override
  Widget build(BuildContext context) => PopScope<List<Certification>>(
    canPop: !_busy && _saved().isEmpty,
    onPopInvokedWithResult: (didPop, _) {
      if (!didPop && !_busy && _saved().isNotEmpty) {
        Navigator.pop(context, _saved());
      }
    },
    child: _CertSubPage(
      title: _checking ? '취득·증빙 확인' : '자격증 취득 정보 입력',
      backLabel: '이전',
      backLabelColor: AppColors.p1Text,
      bottomTopPadding: _checking ? 12 : 37,
      bodyPadding: _checking
          ? const EdgeInsets.symmetric(horizontal: 24, vertical: 12)
          : const EdgeInsets.fromLTRB(24, 8, 24, 16),
      bottom: _checking
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  '등록 후에는 관리자 확인 전까지 미승인으로 표시돼요.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 10,
                    height: 15 / 10,
                    color: AppColors.p1Text,
                  ),
                ),
                const SizedBox(height: 8),
                P1PrimaryButton(
                  label: _busy ? '등록 중…' : '최종 등록하기',
                  onTap: _busy ? null : _submit,
                ),
              ],
            )
          : P1PrimaryButton(
              label: '입력 완료 · 취득·증빙 확인',
              onTap: _busy ? null : () => setState(() => _checking = true),
            ),
      children: [
        if (_checking) ...[
          const Text('선택한 자격증을 확인하고 최종 등록해 주세요.', style: _ink12),
          const SizedBox(height: 32),
          _countRow('선택한 자격증', _drafts.length, size: 14, unitSize: 11),
          const SizedBox(height: 19),
        ] else ...[
          const Text(
            '선택한 자격증마다 취득연도와 증빙을 입력해 주세요.\n아래로 내리면 다음 자격증이 나와요.',
            style: TextStyle(
              fontSize: 13,
              height: 1.5,
              color: AppColors.p1TextSub,
            ),
          ),
          const SizedBox(height: 12),
        ],
        if (_error case final error?) ...[
          ErrorBanner(message: error),
          const SizedBox(height: 8),
        ],
        if (_drafts.isEmpty)
          _emptyBox(
            title: '선택한 자격증이 없어요.',
            body: '이전 화면에서 자격증을 선택해 주세요.',
            height: 94,
          ),
        for (final (index, draft) in _drafts.indexed) ...[
          if (index > 0) const SizedBox(height: 8),
          _draftCard(draft),
        ],
      ],
    ),
  );
}

/// Figma 252:1011 증빙 미리보기: #F7F7FA box (no radius), h132, title at
/// 14/18 (13px bold lh20), caption 10px lh15.
Widget _proofPreview(DemoUiState demo, LocalCertSubmission proof) {
  final file = _attachments[demo]?[proof.id];
  return ConstrainedBox(
    constraints: const BoxConstraints(minHeight: 132),
    child: ColoredBox(
      color: AppColors.p1Fill,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 18, 14, 17),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('제출된 증빙 자료', style: _adminBold13),
            const SizedBox(height: 8),
            Text(
              proof.evidenceFileName.isEmpty
                  ? '첨부된 증빙이 없어요.'
                  : proof.evidenceFileName,
              style: const TextStyle(
                fontSize: 13,
                height: 20 / 13,
                color: AppColors.p1Text,
              ),
            ),
            if (proof.evidenceMethod.isNotEmpty)
              Text(proof.evidenceMethod, style: _adminCaption11),
            if (file != null) ...[
              if (file.mimeType.startsWith('image/')) ...[
                const SizedBox(height: 10),
                Image.memory(
                  file.bytes,
                  height: 150,
                  fit: BoxFit.contain,
                  semanticLabel: file.name,
                  errorBuilder: (_, _, _) =>
                      const Text('이미지를 미리 볼 수 없어요.', style: _adminCaption11),
                ),
              ],
              TextButton(
                onPressed: () => triggerBytesDownload(file.bytes, file.name),
                child: const Text('증빙 내려받기'),
              ),
            ] else if (proof.evidenceFileName.isNotEmpty) ...[
              const SizedBox(height: 22),
              const Text(
                '실제 증빙 대신 선택한 예시 파일명을 표시합니다.',
                style: TextStyle(
                  fontSize: 10,
                  height: 15 / 10,
                  color: AppColors.p1Text,
                ),
              ),
            ],
          ],
        ),
      ),
    ),
  );
}

const _adminBold13 = TextStyle(
  fontSize: 13,
  fontWeight: FontWeight.w700,
  height: 20 / 13,
  color: AppColors.p1Text,
);
const _adminCaption11 = TextStyle(
  fontSize: 11,
  height: 17 / 11,
  color: AppColors.p1Text,
);

/// Figma 252:1009 / 252:1015 label row: 13px bold label, value at x+80.
Widget _adminRow(String label, String value) => Row(
  crossAxisAlignment: CrossAxisAlignment.start,
  children: [
    SizedBox(width: 80, child: Text(label, style: _adminBold13)),
    Expanded(child: Text(value, style: _adminBold13)),
  ],
);

/// Figma 12 · 관리자 · 자격증 심사 목록 (252:935).
class AdminCertReviewScreen extends StatelessWidget {
  const AdminCertReviewScreen({
    super.key,
    required this.appState,
    required this.demoState,
  });
  final AppState appState;
  final DemoUiState demoState;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([appState, demoState]),
    builder: (context, _) {
      final reviewer = appState.me?.isReviewer == true;
      final items =
          demoState.certSubmissions
              .where(
                (item) => !(_removed[demoState]?.contains(item.id) ?? false),
              )
              .toList()
            ..sort((a, b) {
              if ((a.status == 'PENDING') != (b.status == 'PENDING')) {
                return a.status == 'PENDING' ? -1 : 1;
              }
              return b.submittedAt.compareTo(a.submittedAt);
            });
      return _CertSubPage(
        title: '자격증 심사',
        bottomTopPadding: 37,
        // Figma shows the caption `관리자 전용` without a back button; the
        // button is kept so the pushed screen can still be closed.
        backLabel: '관리자 전용',
        bottom: reviewer
            ? P1PrimaryButton(
                label: '사용자 등록 결과 보기',
                onTap: () => openSection<void>(
                  context,
                  CertificationsScreen(
                    appState: appState,
                    demoState: demoState,
                  ),
                ),
              )
            : null,
        children: [
          if (!reviewer)
            const Text('관리자만 심사 화면을 열 수 있어요.', style: _adminBold13)
          else ...[
            const Text(
              '관리자 전용 · 증빙 검토 후 승인해 주세요.',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                height: 18 / 12,
                color: AppColors.p1Text,
              ),
            ),
            const SizedBox(height: 12),
            const Text('사용자는 직접 승인 상태를 변경할 수 없어요.', style: _adminCaption11),
            const SizedBox(height: 19),
            Row(
              children: [
                const SizedBox(
                  width: 102,
                  child: Text(
                    '등록한 자격증',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      height: 1.5,
                      color: AppColors.p1Text,
                    ),
                  ),
                ),
                Text(
                  '${items.length}',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    height: 1.5,
                    color: AppColors.p1Text,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 13),
            if (items.isEmpty)
              const SizedBox(
                height: 90,
                child: ColoredBox(
                  color: AppColors.p1Fill,
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(12, 30, 12, 0),
                    child: Text('등록된 자격증이 없어요.', style: _adminBold13),
                  ),
                ),
              ),
            for (final (index, item) in items.indexed) ...[
              if (index > 0) const SizedBox(height: 8),
              _certificateCard(
                item.name,
                '${item.category} · ${item.field} · ${item.applicantName}',
                item.acquiredYear?.toString(),
                item.status,
                reason: item.rejectionReason,
                actionLabel: '심사하기 ›',
                onTap: () => openSection<void>(
                  context,
                  AdminCertDetailScreen(
                    appState: appState,
                    demoState: demoState,
                    submissionId: item.id,
                  ),
                ),
              ),
            ],
          ],
        ],
      );
    },
  );
}

class AdminCertDetailScreen extends StatefulWidget {
  const AdminCertDetailScreen({
    super.key,
    required this.appState,
    required this.demoState,
    required this.submissionId,
  });
  final AppState appState;
  final DemoUiState demoState;
  final String submissionId;
  @override
  State<AdminCertDetailScreen> createState() => _AdminCertDetailScreenState();
}

/// Figma 12 · 관리자 · 개별 증빙 심사 (252:949).
class _AdminCertDetailScreenState extends State<AdminCertDetailScreen> {
  void _decide(String status) {
    if (widget.appState.me?.isReviewer != true) return;
    _extraCertReviews[widget.demoState]?.remove(widget.submissionId);
    widget.demoState.reviewCertSubmission(widget.submissionId, status);
    showAppSnackBar(
      context,
      status == 'APPROVED' ? '승인 완료 처리했어요.' : '반려 처리했어요.',
    );
    Navigator.pop(context);
  }

  Future<void> _openDecisionScreen(LocalCertSubmission proof) async {
    final completed = await openSection<bool>(
      context,
      _AdminCertDecisionScreen(
        appState: widget.appState,
        demoState: widget.demoState,
        proof: proof,
        initialDecision: '반려',
      ),
    );
    if (mounted && completed == true) {
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([widget.appState, widget.demoState]),
    builder: (context, _) {
      final proof = widget.demoState.certSubmissions
          .where((item) => item.id == widget.submissionId)
          .firstOrNull;
      if (widget.appState.me?.isReviewer != true || proof == null) {
        return const _CertSubPage(
          title: '증빙 심사',
          backLabel: '심사 목록',
          children: [Text('심사 정보를 열 수 없어요.', style: _adminBold13)],
        );
      }
      final (effectiveStatus, effectiveReason) = _effectiveReview(
        widget.demoState,
        proof,
      );
      final pending = effectiveStatus == 'PENDING';
      return _CertSubPage(
        title: '증빙 심사',
        backLabel: '심사 목록',
        bottomTopPadding: 37,
        bottom: pending
            ? Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // App-only: 반려 → opens Figma 650:7219 처리 선택 screen.
                  P1OutlineButton(
                    label: '반려',
                    onTap: () => _openDecisionScreen(proof),
                  ),
                  const SizedBox(height: 10),
                  P1PrimaryButton(
                    label: '승인 완료 처리',
                    onTap: proof.evidenceFileName.isEmpty
                        ? null
                        : () => _decide('APPROVED'),
                  ),
                ],
              )
            : null,
        children: [
          // Figma 252:1005: #6C4DC4 bar h32, white 12px bold at 12/7.
          const SizedBox(
            height: 32,
            child: ColoredBox(
              color: AppColors.p1Purple,
              child: Padding(
                padding: EdgeInsets.fromLTRB(12, 7, 12, 0),
                child: Text(
                  '관리자 전용 · 심사 화면 예시',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    height: 18 / 12,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 28),
          Text(
            proof.name,
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              height: 26 / 17,
              color: AppColors.p1Text,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            [
              proof.category,
              proof.field,
              proof.grade,
            ].where((text) => text.isNotEmpty).join(' · '),
            style: _adminCaption11,
          ),
          const SizedBox(height: 41),
          // App-only row: 신청자.
          _adminRow('신청자', proof.applicantName),
          const SizedBox(height: 12),
          _adminRow(
            '취득연도',
            proof.acquiredYear == null ? '미입력' : '${proof.acquiredYear}년',
          ),
          const SizedBox(height: 56),
          _proofPreview(widget.demoState, proof),
          const SizedBox(height: 40),
          _adminRow('현재 상태', _status(effectiveStatus)),
          if (effectiveReason case final reason? when reason.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              '사유 · $reason',
              style: const TextStyle(
                fontSize: 12,
                height: 1.5,
                color: AppColors.danger,
              ),
            ),
          ],
          if (pending) ...[
            const SizedBox(height: 28),
            const Text('내용이 확인된 자격증만 승인 완료 처리해 주세요.', style: _adminCaption11),
          ],
        ],
      );
    },
  );
}

/// Figma 16-G12 자격증 심사 결과 · 반려·보완·철회 (650:7164).
class _CertReviewResultScreen extends StatefulWidget {
  const _CertReviewResultScreen({
    required this.appState,
    required this.demoState,
    this.focusSubmissionId,
  });

  final AppState appState;
  final DemoUiState demoState;
  final String? focusSubmissionId;

  @override
  State<_CertReviewResultScreen> createState() =>
      _CertReviewResultScreenState();
}

class _CertReviewResultScreenState extends State<_CertReviewResultScreen> {
  static const _demoRows = [
    ('SQLD', 'APPROVED', '2025년 취득 · 경험치에 반영됐어요'),
    ('정보처리기사', 'NEEDS_SUPPLEMENT', '증빙 사진이 흐려요. 취득연도가 보이게 다시 첨부해 주세요.'),
    ('ADsP', 'REJECTED', '유효기간이 지난 자격증이에요.'),
    ('컴퓨터활용능력 1급', 'REVOKED', '제출 서류 재확인 결과 승인이 철회됐어요.'),
  ];

  Future<void> _attachSupplement() async {
    final file = await pickLocalFile(accept: 'image/*,.pdf,.doc,.docx');
    if (!mounted || file == null) return;
    if (widget.focusSubmissionId case final id?) {
      (_attachments[widget.demoState] ??= {})[id] = file;
    }
    showAppSnackBar(context, '보완 자료(${file.name})를 첨부했어요.');
    setState(() {});
  }

  (String, P1TagTone) _tagFor(String status) => switch (status) {
    'APPROVED' => ('승인 완료', P1TagTone.green),
    'NEEDS_SUPPLEMENT' => ('보완 요청', P1TagTone.amber),
    'REJECTED' => ('반려', P1TagTone.red),
    'REVOKED' => ('승인 철회', P1TagTone.grey),
    _ => ('심사 대기', P1TagTone.amber),
  };

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.demoState,
    builder: (context, _) {
      final myName = widget.appState.me?.name;
      final mine = widget.demoState.certSubmissions
          .where((item) => myName == null || item.applicantName == myName)
          .toList();
      final cards = <Widget>[];
      if (mine.isNotEmpty) {
        for (final item in mine) {
          final (status, reason) = _effectiveReview(widget.demoState, item);
          final (label, tone) = _tagFor(status);
          final detail = switch (status) {
            'APPROVED' =>
              item.acquiredYear != null
                  ? '${item.acquiredYear}년 취득 · 경험치에 반영됐어요'
                  : '경험치에 반영됐어요',
            'NEEDS_SUPPLEMENT' || 'REJECTED' || 'REVOKED' =>
              (reason != null && reason.isNotEmpty) ? reason : '사유를 확인해 주세요.',
            _ => '심사 대기 중이에요.',
          };
          cards.add(
            P1ListCard(
              title: item.name,
              detail: detail,
              tag: P1Tag(label: label, tone: tone),
            ),
          );
        }
      } else {
        for (final (name, status, detail) in _demoRows) {
          final (label, tone) = _tagFor(status);
          cards.add(
            P1ListCard(
              title: name,
              detail: detail,
              tag: P1Tag(label: label, tone: tone),
            ),
          );
        }
      }
      return P1FlowPage(
        title: '자격증 심사 결과',
        bottom: P1PrimaryButton(label: '보완 자료 첨부하기', onTap: _attachSupplement),
        children: [
          const P1Note('심사 결과에 따라 승인 완료 · 보완 요청 · 반려 · 승인 철회로 표시돼요.'),
          ...cards,
        ],
      );
    },
  );
}

/// Figma 관리자 · 개별 증빙 심사 · 처리 선택 (650:7219).
class _AdminCertDecisionScreen extends StatefulWidget {
  const _AdminCertDecisionScreen({
    required this.appState,
    required this.demoState,
    required this.proof,
    this.initialDecision = '반려',
  });

  final AppState appState;
  final DemoUiState demoState;
  final LocalCertSubmission proof;
  final String initialDecision;

  @override
  State<_AdminCertDecisionScreen> createState() =>
      _AdminCertDecisionScreenState();
}

class _AdminCertDecisionScreenState extends State<_AdminCertDecisionScreen> {
  static const _options = ['승인', '보완 요청', '반려', '승인 철회'];
  late String _selected = widget.initialDecision;
  final _reason = TextEditingController();

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  void _submit() {
    if (widget.appState.me?.isReviewer != true) return;
    final reason = _reason.text.trim();
    if (_selected != '승인' && reason.isEmpty) {
      showAppSnackBar(context, '사유를 입력해 주세요.', isError: true);
      return;
    }
    final demo = widget.demoState;
    switch (_selected) {
      case '승인':
        _extraCertReviews[demo]?.remove(widget.proof.id);
        demo.reviewCertSubmission(widget.proof.id, 'APPROVED');
      case '반려':
        _extraCertReviews[demo]?.remove(widget.proof.id);
        demo.reviewCertSubmission(widget.proof.id, 'REJECTED', reason: reason);
      case '보완 요청':
        (_extraCertReviews[demo] ??= {})[widget.proof.id] = (
          'NEEDS_SUPPLEMENT',
          reason,
        );
      case '승인 철회':
        (_extraCertReviews[demo] ??= {})[widget.proof.id] = ('REVOKED', reason);
    }
    showAppSnackBar(context, '$_selected 처리했어요.');
    Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) {
    final proof = widget.proof;
    final meta = [
      proof.category,
      proof.field,
      if (proof.acquiredYear != null) '${proof.acquiredYear}년 취득',
    ].where((part) => part.isNotEmpty).join(' · ');
    return P1FlowPage(
      title: '증빙 심사',
      bottom: P1PrimaryButton(label: '처리 완료', onTap: _submit),
      children: [
        const P1Note('관리자 전용 · 심사 화면 예시'),
        P1InfoCard(title: proof.name, body: '$meta\n유효기간 안의 취득연도인지 확인해 주세요.'),
        const P1Label('처리 결과 선택'),
        P1ChoiceRow(
          options: _options,
          selected: _selected,
          onSelect: (value) => setState(() => _selected = value),
        ),
        const P1Label('사유 · 보완 요청·반려·철회 시 필수', size: 13),
        P1Field(
          controller: _reason,
          hint: '예: 증빙 사진이 흐려요. 다시 첨부해 주세요.',
          maxLines: 3,
        ),
      ],
    );
  }
}
