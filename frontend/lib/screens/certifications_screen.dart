import 'package:material_ui/material_ui.dart';

import '../core/api_exception.dart';
import '../core/file_helper.dart';
import '../models/api_models.dart';
import '../models/demo_models.dart';
import '../state/app_state.dart';
import '../state/demo_ui_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common_widgets.dart';
import 'community_screen.dart';

final _attachments = Expando<Map<String, PickedFileData>>();
final _links = Expando<Map<String, String>>();
final _removed = Expando<Set<String>>();

String _status(String status) => switch (status) {
  'APPROVED' => '승인 완료',
  'REJECTED' => '반려',
  _ => '미승인',
};

String _catalogMeta(CertificationCatalogItem item) => [
  item.category,
  item.field,
  item.grade,
].where((part) => part.isNotEmpty).join(' · ');

/// Shared iOS Glass subpage layout matching Figma section 10 & 12 frames:
/// white header seamlessly extending across the 62px status bar (`← label`
/// + `27px` bold title), `#F7F6FB` body, and `SafeArea(top: false)` bottom CTA.
class _CertSubPage extends StatelessWidget {
  const _CertSubPage({
    required this.title,
    required this.children,
    this.backLabel,
    this.bottom,
  });

  final String title;
  final List<Widget> children;
  final String? backLabel;
  final Widget? bottom;

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ColoredBox(
            color: AppColors.surface,
            child: Padding(
              padding: EdgeInsets.fromLTRB(24, topInset + 10, 24, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  InkWell(
                    onTap: () => Navigator.maybePop(context),
                    borderRadius: BorderRadius.circular(8),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        vertical: 4,
                        horizontal: 2,
                      ),
                      child: Text(
                        backLabel == null ? '‹' : '←  $backLabel',
                        style: TextStyle(
                          fontSize: backLabel == null ? 28 : 12,
                          height: backLabel == null ? 1.1 : 1.5,
                          color: backLabel == null
                              ? const Color(0xFF494454)
                              : AppColors.textPrimary,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 27,
                      fontWeight: FontWeight.w700,
                      height: 1.4,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: ListView(
              key: ValueKey(title),
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
              children: children,
            ),
          ),
          if (bottom case final action?)
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
                child: action,
              ),
            ),
        ],
      ),
    );
  }
}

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
            onTap: () => openSection<void>(
              context,
              _CertSubPage(
                title: '자격증 상세',
                backLabel: '자격증',
                bottom: OutlinedButton(
                  onPressed: () {
                    Navigator.pop(context);
                    _delete(cert, proof);
                  },
                  child: const Text('등록 삭제'),
                ),
                children: [
                  FigmaCard(
                    padding: const EdgeInsets.all(16),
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
                                  color: AppColors.textPrimary,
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
                        Text(
                          cert.category,
                          style: const TextStyle(
                            fontSize: 13,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        if (proof?.acquiredYear case final year?) ...[
                          const SizedBox(height: 10),
                          Text(
                            '취득연도 · $year년',
                            style: const TextStyle(
                              fontSize: 13,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ] else if (cert.acquiredAt case final date?) ...[
                          const SizedBox(height: 10),
                          Text(
                            '취득일 · $date',
                            style: const TextStyle(
                              fontSize: 13,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  if (proof != null) ...[
                    const SizedBox(height: 14),
                    _proofPreview(demo, proof),
                  ],
                ],
              ),
            ),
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

      return _CertSubPage(
        title: _result ? '자격증 등록 결과' : '자격증',
        backLabel: '마이페이지',
        bottom: FilledButton(
          onPressed: _loading
              ? null
              : () => _edit({
                  ..._items.map((item) => item.name),
                  ...local.map((item) => item.name),
                }),
          child: Text(_result ? '자격증 수정하기' : '수정하기'),
        ),
        children: [
          Text(
            _result
                ? '등록한 자격증의 취득 정보와 승인 상태를 확인해요.'
                : '보유한 자격증을 등록하고 관리해요.',
            style: TextStyle(
              fontSize: _result ? 12 : 13,
              height: 1.5,
              color: AppColors.textPrimary,
            ),
          ),
          if (_result) ...[
            const SizedBox(height: 6),
            const Text(
              '확인 전에는 미승인, 심사 후에는 승인 완료 · 보완 요청 · 반려 · 승인 철회로 표시돼요.',
              style: TextStyle(
                fontSize: 11,
                height: 1.5,
                color: AppColors.textSecondary,
              ),
            ),
          ],
          const SizedBox(height: 14),
          if (_error case final error?) ...[
            ErrorBanner(message: error, onRetry: _load),
            const SizedBox(height: 12),
          ],
          if (_loading) ...[
            const LinearProgressIndicator(),
            const SizedBox(height: 10),
          ],
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              const Text(
                '등록한 자격증',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(width: 6),
              Text(
                '${rows.length}',
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(width: 4),
              const Text(
                '개',
                style: TextStyle(fontSize: 13, color: AppColors.textPrimary),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (rows.isEmpty && !_loading && _error == null)
            Container(
              padding: const EdgeInsets.fromLTRB(16, 22, 16, 20),
              decoration: BoxDecoration(
                color: AppColors.surfaceMuted,
                borderRadius: BorderRadius.circular(AppRadii.control),
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '아직 등록된 자격증이 없어요.',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  SizedBox(height: 8),
                  Text(
                    '아래 수정하기에서 자격증을 찾아 등록해 주세요.',
                    style: TextStyle(
                      fontSize: 11,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
          for (final card in rows) ...[card, const SizedBox(height: 10)],
          if (_result)
            const Padding(
              padding: EdgeInsets.only(top: 4),
              child: Text(
                '관리자 확인 전에는 미승인으로 표시돼요.',
                style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
              ),
            ),
        ],
      );
    },
  );
}

Widget _certificateCard(
  String title,
  String meta,
  String? year,
  String status, {
  String? reason,
  String? actionLabel,
  VoidCallback? onTap,
}) => FigmaCard(
  onTap: onTap,
  padding: const EdgeInsets.all(14),
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
          ),
          const SizedBox(width: 8),
          StatusPill(label: _status(status), filled: status == 'APPROVED'),
        ],
      ),
      const SizedBox(height: 6),
      Text(
        meta,
        style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
      ),
      if (year != null || actionLabel != null) ...[
        const SizedBox(height: 8),
        Row(
          children: [
            if (year != null)
              Expanded(
                child: Text(
                  '취득연도 · $year년',
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.textSecondary,
                  ),
                ),
              )
            else
              const Spacer(),
            if (actionLabel != null)
              Text(
                actionLabel,
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AppColors.accent,
                ),
              ),
          ],
        ),
      ],
      if (reason != null && reason.isNotEmpty) ...[
        const SizedBox(height: 6),
        Text(
          '반려 사유 · $reason',
          style: const TextStyle(fontSize: 11, color: AppColors.danger),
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

  Future<void> _chooseField() async {
    final counts = <String, int>{'전체 분야': widget.demo.certifications.length};
    for (final item in widget.demo.certifications) {
      counts.update(item.field, (count) => count + 1, ifAbsent: () => 1);
    }
    final field = await showFigmaBottomSheet<String>(
      context: context,
      title: '직무 분야 선택',
      subtitle: '분야를 선택하면 해당 자격증만 보여드려요.',
      builder: (context) => Column(
        children: [
          for (final entry in counts.entries)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(entry.key),
              trailing: Text(
                '${entry.value}개 ›',
                style: const TextStyle(
                  fontSize: 13,
                  color: AppColors.textSecondary,
                ),
              ),
              onTap: () => Navigator.pop(context, entry.key),
            ),
        ],
      ),
    );
    if (mounted && field != null) setState(() => _field = field);
  }

  Future<void> _search() async {
    final value = await showFigmaBottomSheet<String>(
      context: context,
      title: '자격증 검색',
      subtitle: '검색어를 선택하면 관련 자격증을 보여드려요.',
      builder: (context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            spacing: 7,
            runSpacing: 7,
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
                FigmaTagPill(
                  label: word,
                  onTap: () => Navigator.pop(context, word),
                ),
            ],
          ),
          const SizedBox(height: 12),
          TextButton(
            onPressed: () => Navigator.pop(context, ''),
            child: const Text('전체 자격증 보기'),
          ),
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
        backLabel: '자격증',
        bottom: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            FilledButton(
              onPressed: _selected.isEmpty ? null : _next,
              child: const Text('취득·증빙 입력으로'),
            ),
            const SizedBox(height: 6),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Text(
                  '선택한 자격증',
                  style: TextStyle(fontSize: 11, color: AppColors.textPrimary),
                ),
                const SizedBox(width: 5),
                Text(
                  '${_selected.length}',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(width: 5),
                const Text(
                  '개',
                  style: TextStyle(fontSize: 11, color: AppColors.textPrimary),
                ),
              ],
            ),
          ],
        ),
        children: [
          const Text(
            '자격증명을 검색하거나 직무 분야로 찾아보세요.',
            style: TextStyle(fontSize: 12, color: AppColors.textPrimary),
          ),
          const SizedBox(height: 12),
          Container(
            height: 46,
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(AppRadii.control),
              border: Border.all(color: AppColors.border),
            ),
            padding: const EdgeInsets.only(left: 12, right: 6),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _query,
                    onChanged: (_) => setState(() {}),
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textPrimary,
                    ),
                    decoration: const InputDecoration(
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      filled: false,
                      isDense: true,
                      contentPadding: EdgeInsets.zero,
                      hintText: '자격증명 또는 직무 분야 검색',
                      hintStyle: TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                ),
                TextButton(
                  onPressed: _search,
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.textPrimary,
                    minimumSize: const Size(44, 34),
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    textStyle: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  child: const Text('검색'),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          FigmaCard(
            onTap: _chooseField,
            radius: AppRadii.control,
            elevated: false,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    _field,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
                const Text(
                  '분야 선택  ›',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Text.rich(
                  TextSpan(
                    children: [
                      const TextSpan(
                        text: '검색 결과 ',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      TextSpan(
                        text: '${matches.length}',
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const TextSpan(
                        text: ' 개 · 여러 개 선택 가능',
                        style: TextStyle(
                          fontSize: 11,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              TextButton(
                onPressed: _custom,
                style: TextButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  minimumSize: const Size(0, 30),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                child: const Text('+ 직접 입력'),
              ),
            ],
          ),
          if (_selected.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final name in _selected.keys)
                  FigmaTagPill(
                    label: name,
                    selected: true,
                    onRemove: () => setState(() => _selected.remove(name)),
                  ),
              ],
            ),
          ],
          const SizedBox(height: 10),
          if (widget.demo.assetsLoading) ...[
            const LinearProgressIndicator(),
            const SizedBox(height: 10),
          ],
          for (final item in matches)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _catalogRow(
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
            ),
        ],
      );
    },
  );

  Widget _catalogRow({
    required CertificationCatalogItem item,
    required bool selected,
    required bool disabled,
    required VoidCallback onToggle,
  }) => FigmaCard(
    onTap: disabled ? null : onToggle,
    radius: AppRadii.card,
    elevated: false,
    color: selected && !disabled ? AppColors.primarySoft : AppColors.surface,
    borderColor: selected && !disabled ? AppColors.primary : AppColors.border,
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                item.name,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  height: 1.5,
                  color: disabled ? AppColors.textMuted : AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              Text(
                _catalogMeta(item),
                style: TextStyle(
                  fontSize: 10,
                  height: 1.5,
                  color: disabled ? AppColors.textMuted : AppColors.textPrimary,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Container(
          width: 18,
          height: 18,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: selected
                ? (disabled ? AppColors.border : AppColors.primary)
                : Colors.transparent,
            border: Border.all(
              color: selected
                  ? (disabled ? AppColors.border : AppColors.primary)
                  : const Color(0xFF9E9E9E),
            ),
          ),
          alignment: Alignment.center,
          child: selected
              ? const Icon(Icons.check, size: 12, color: Colors.white)
              : null,
        ),
      ],
    ),
  );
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
      decoration: const InputDecoration(labelText: '자격증명'),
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

  Future<void> _chooseYear(_CertificateDraft draft) async {
    final current = DateTime.now().year;
    final year = await showFigmaBottomSheet<int>(
      context: context,
      title: '취득연도 선택',
      subtitle: '2010년부터 $current년까지 선택해 주세요.',
      builder: (context) => Column(
        children: [
          for (var year = current; year >= 2010; year--)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text('$year년${year == current ? ' · 올해' : ''}'),
              trailing: Icon(
                draft.year == year
                    ? Icons.radio_button_checked
                    : Icons.radio_button_off,
                color: draft.year == year
                    ? AppColors.primary
                    : AppColors.textMuted,
              ),
              onTap: () => Navigator.pop(context, year),
            ),
        ],
      ),
    );
    if (mounted && year != null) setState(() => draft.year = year);
  }

  Future<void> _attach(_CertificateDraft draft) async {
    final method = await showFigmaBottomSheet<String>(
      context: context,
      title: '증빙 첨부 방법',
      builder: (context) => Column(
        children: [
          for (final option in ['사진 보관함', '촬영하기', '파일 선택'])
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(option),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.pop(context, option),
            ),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('취소'),
          ),
        ],
      ),
    );
    if (!mounted || method == null) return;
    final file = await showFigmaBottomSheet<PickedFileData>(
      context: context,
      title: method == '촬영하기' ? '증빙 촬영' : method,
      subtitle: '자격증명과 취득연도를 확인할 수 있는 자료를 골라 주세요.',
      builder: (context) => SizedBox(
        width: double.infinity,
        child: FilledButton(
          onPressed: () async {
            final file = await pickLocalFile(
              accept: method == '파일 선택' ? 'image/*,.pdf' : 'image/*',
            );
            if (context.mounted && file != null) Navigator.pop(context, file);
          },
          child: Text(
            method == '촬영하기'
                ? '촬영한 사진 선택'
                : '내 ${method == '파일 선택' ? '파일' : '사진'} 선택',
          ),
        ),
      ),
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
      bottom: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          FilledButton(
            onPressed: _busy
                ? null
                : _checking
                ? _submit
                : () => setState(() => _checking = true),
            child: Text(
              _busy
                  ? '등록 중…'
                  : _checking
                  ? '최종 등록하기'
                  : '입력 완료 · 취득·증빙 확인',
            ),
          ),
          if (_checking) ...[
            const SizedBox(height: 8),
            const Text(
              '등록 후에는 관리자 확인 전까지 미승인으로 표시돼요.',
              style: TextStyle(fontSize: 10, color: AppColors.textPrimary),
            ),
          ],
        ],
      ),
      children: [
        Text(
          _checking
              ? '선택한 자격증을 확인하고 최종 등록해 주세요.'
              : '선택한 자격증마다 취득연도와 증빙을 입력해 주세요.\n아래로 내리면 다음 자격증이 나와요.',
          style: const TextStyle(
            fontSize: 12,
            height: 1.5,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 12),
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            const Text(
              '선택한 자격증',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(width: 6),
            Text(
              '${_drafts.length}',
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(width: 4),
            const Text(
              '개',
              style: TextStyle(fontSize: 11, color: AppColors.textPrimary),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (_error case final error?) ...[
          ErrorBanner(message: error),
          const SizedBox(height: 10),
        ],
        if (_drafts.isEmpty)
          const FigmaCard(
            radius: AppRadii.control,
            elevated: false,
            padding: EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '선택한 자격증이 없어요.',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                SizedBox(height: 8),
                Text(
                  '이전 화면에서 자격증을 선택해 주세요.',
                  style: TextStyle(
                    fontSize: 11,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
        for (final draft in _drafts)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: FigmaCard(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    draft.item.name,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    _catalogMeta(draft.item),
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  if (draft.saved != null) ...[
                    const SizedBox(height: 10),
                    const Text(
                      '✓ 등록 완료',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppColors.accent,
                      ),
                    ),
                  ] else if (_checking) ...[
                    const SizedBox(height: 10),
                    Text(
                      '취득연도 · ${draft.year == null ? '미입력' : '${draft.year}년'}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '증빙 자료 · ${draft.file?.name ?? '증빙 미첨부'}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton(
                        onPressed: _busy
                            ? null
                            : () => setState(() => _checking = false),
                        style: TextButton.styleFrom(
                          padding: EdgeInsets.zero,
                          minimumSize: const Size(0, 32),
                        ),
                        child: const Text('입력 수정'),
                      ),
                    ),
                  ] else ...[
                    const SizedBox(height: 12),
                    FigmaCard(
                      onTap: () => _chooseYear(draft),
                      radius: AppRadii.control,
                      elevated: false,
                      color: AppColors.background,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 11,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              draft.year == null
                                  ? '취득연도 선택'
                                  : '취득연도 · ${draft.year}년',
                              style: const TextStyle(
                                fontSize: 13,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ),
                          const Text(
                            '›',
                            style: TextStyle(
                              fontSize: 18,
                              color: AppColors.accent,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 8),
                    FigmaCard(
                      onTap: () => _attach(draft),
                      radius: AppRadii.control,
                      elevated: false,
                      color: AppColors.background,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 11,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              draft.file?.name ?? '사진 또는 파일 첨부',
                              style: const TextStyle(
                                fontSize: 13,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ),
                          const Icon(
                            Icons.add,
                            size: 18,
                            color: AppColors.accent,
                          ),
                        ],
                      ),
                    ),
                    if (draft.file != null)
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: () => setState(() {
                            draft.file = null;
                            draft.method = null;
                          }),
                          child: const Text('첨부 삭제'),
                        ),
                      ),
                  ],
                ],
              ),
            ),
          ),
      ],
    ),
  );
}

Widget _proofPreview(DemoUiState demo, LocalCertSubmission proof) {
  final file = _attachments[demo]?[proof.id];
  return FigmaCard(
    radius: AppRadii.control,
    elevated: false,
    color: AppColors.lavenderBanner,
    borderColor: AppColors.borderLavender,
    padding: const EdgeInsets.all(14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text(
          '제출된 증빙 자료',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          proof.evidenceFileName.isEmpty
              ? '첨부된 증빙이 없어요.'
              : proof.evidenceFileName,
          style: const TextStyle(fontSize: 13, color: AppColors.textPrimary),
        ),
        if (proof.evidenceMethod.isNotEmpty) ...[
          const SizedBox(height: 4),
          Text(
            proof.evidenceMethod,
            style: const TextStyle(
              fontSize: 12,
              color: AppColors.textSecondary,
            ),
          ),
        ],
        if (file != null) ...[
          if (file.mimeType.startsWith('image/')) ...[
            const SizedBox(height: 10),
            ClipRRect(
              borderRadius: BorderRadius.circular(AppRadii.banner),
              child: Image.memory(
                file.bytes,
                height: 150,
                fit: BoxFit.contain,
                semanticLabel: file.name,
                errorBuilder: (_, _, _) => const Text(
                  '이미지를 미리 볼 수 없어요.',
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            ),
          ],
          TextButton(
            onPressed: () => triggerBytesDownload(file.bytes, file.name),
            child: const Text('증빙 내려받기'),
          ),
        ] else if (proof.evidenceFileName.isNotEmpty) ...[
          const SizedBox(height: 6),
          const Text(
            '실제 증빙 대신 선택한 예시 파일명이에요.',
            style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
          ),
        ],
      ],
    ),
  );
}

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
        backLabel: '마이페이지',
        bottom: reviewer
            ? FilledButton(
                onPressed: () => openSection<void>(
                  context,
                  CertificationsScreen(
                    appState: appState,
                    demoState: demoState,
                  ),
                ),
                child: const Text('사용자 등록 결과 보기'),
              )
            : null,
        children: [
          if (!reviewer)
            const Text('관리자만 심사 화면을 열 수 있어요.')
          else ...[
            const Text(
              '관리자 전용 · 증빙 검토 후 승인해 주세요.',
              style: TextStyle(fontSize: 12, color: AppColors.textPrimary),
            ),
            const SizedBox(height: 4),
            const Text(
              '사용자는 직접 승인 상태를 변경할 수 없어요.',
              style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 14),
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                const Text(
                  '등록한 자격증',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '${items.length}',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (items.isEmpty)
              const FigmaCard(
                radius: AppRadii.control,
                elevated: false,
                padding: EdgeInsets.symmetric(horizontal: 14, vertical: 24),
                child: Text(
                  '등록된 자격증이 없어요.',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
            for (final item in items)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _certificateCard(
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
              ),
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

class _AdminCertDetailScreenState extends State<AdminCertDetailScreen> {
  final _reason = TextEditingController();

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  void _decide(String status) {
    if (widget.appState.me?.isReviewer != true) return;
    final reason = _reason.text.trim();
    if (status == 'REJECTED' && reason.isEmpty) {
      showAppSnackBar(context, '반려 사유를 입력해 주세요.', isError: true);
      return;
    }
    widget.demoState.reviewCertSubmission(
      widget.submissionId,
      status,
      reason: reason,
    );
    showAppSnackBar(
      context,
      status == 'APPROVED' ? '승인 완료 처리했어요.' : '반려 처리했어요.',
    );
    Navigator.pop(context);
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
          backLabel: '이전',
          children: [Text('심사 정보를 열 수 없어요.')],
        );
      }
      final pending = proof.status == 'PENDING';
      return _CertSubPage(
        title: '증빙 심사',
        backLabel: '이전',
        bottom: pending
            ? Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => _decide('REJECTED'),
                      child: const Text('반려'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton(
                      onPressed: proof.evidenceFileName.isEmpty
                          ? null
                          : () => _decide('APPROVED'),
                      child: const Text('승인'),
                    ),
                  ),
                ],
              )
            : null,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              color: AppColors.lavenderBanner,
              borderRadius: BorderRadius.circular(AppRadii.banner),
            ),
            child: const Text(
              '관리자 전용 · 심사 화면',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AppColors.accent,
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            proof.name,
            style: const TextStyle(
              fontSize: 19,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            [
              proof.category,
              proof.field,
              proof.grade,
            ].where((text) => text.isNotEmpty).join(' · '),
            style: const TextStyle(
              fontSize: 12,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 14),
          FigmaCard(
            radius: AppRadii.control,
            elevated: false,
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                InfoKeyValueRow(label: '신청자', value: proof.applicantName),
                InfoKeyValueRow(
                  label: '취득연도',
                  value: proof.acquiredYear == null
                      ? '미입력'
                      : '${proof.acquiredYear}년',
                ),
                InfoKeyValueRow(label: '현재 상태', value: _status(proof.status)),
              ],
            ),
          ),
          const SizedBox(height: 14),
          _proofPreview(widget.demoState, proof),
          if (proof.rejectionReason case final reason?
              when reason.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              '반려 사유 · $reason',
              style: const TextStyle(fontSize: 12, color: AppColors.danger),
            ),
          ],
          if (pending) ...[
            const SizedBox(height: 14),
            const Text(
              '내용이 확인된 자격증만 승인 완료 처리해 주세요.',
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _reason,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: '반려 사유',
                hintText: '반려 시 사유를 입력해 주세요.',
              ),
            ),
          ],
        ],
      );
    },
  );
}
