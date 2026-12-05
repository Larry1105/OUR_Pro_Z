import 'package:material_ui/material_ui.dart';

import '../core/api_exception.dart';
import '../core/file_helper.dart';
import '../models/api_models.dart';
import '../models/demo_models.dart';
import '../state/app_state.dart';
import '../state/demo_ui_state.dart';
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
              SectionPage(
                title: '자격증 상세',
                bottom: OutlinedButton(
                  onPressed: () {
                    Navigator.pop(context);
                    _delete(cert, proof);
                  },
                  child: const Text('등록 삭제'),
                ),
                children: [
                  sectionTitle(cert.name, size: 18),
                  const SizedBox(height: 8),
                  sectionNote(cert.category),
                  if (proof != null) ...[
                    const SizedBox(height: 12),
                    _proofPreview(demo, proof),
                  ],
                  if (proof?.acquiredYear case final year?) ...[
                    const SizedBox(height: 12),
                    sectionNote('취득연도 · $year년'),
                  ] else if (cert.acquiredAt case final date?) ...[
                    const SizedBox(height: 12),
                    sectionNote('취득일 · $date'),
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

      return SectionPage(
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
            _result ? '등록한 자격증의 취득 정보와 승인 상태를 확인해요.' : '보유한 자격증을 등록하고 관리해요.',
            style: const TextStyle(fontSize: 13),
          ),
          const SizedBox(height: 14),
          if (_error case final error?) ...[
            ErrorBanner(message: error, onRetry: _load),
            const SizedBox(height: 12),
          ],
          if (_loading) const LinearProgressIndicator(),
          sectionTitle('등록한 자격증  ${rows.length} 개'),
          const SizedBox(height: 12),
          if (rows.isEmpty && !_loading && _error == null)
            sectionBlock('아직 등록된 자격증이 없어요.', '아래 수정하기에서 자격증을 찾아 등록해 주세요.'),
          for (final card in rows) ...[card, const SizedBox(height: 10)],
          if (_result) sectionNote('관리자 확인 전에는 미승인으로 표시돼요.'),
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
  VoidCallback? onTap,
}) => FigmaCard(
  onTap: onTap,
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        children: [
          Expanded(child: sectionTitle(title)),
          FigmaTagPill(label: _status(status), selected: status == 'APPROVED'),
        ],
      ),
      const SizedBox(height: 6),
      sectionNote(meta),
      if (year != null) ...[
        const SizedBox(height: 6),
        sectionNote('취득연도 · $year년'),
      ],
      if (reason != null && reason.isNotEmpty) ...[
        const SizedBox(height: 6),
        sectionNote('반려 사유 · $reason'),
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
              trailing: Text('${entry.value}개 ›'),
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
      return SectionPage(
        title: '자격증 설정',
        backLabel: '자격증',
        topSpacing: 32,
        bottom: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            sectionNote('선택한 자격증 ${_selected.length}개'),
            const SizedBox(height: 6),
            FilledButton(
              onPressed: _selected.isEmpty ? null : _next,
              child: const Text('취득·증빙 입력으로'),
            ),
          ],
        ),
        children: [
          sectionNote('자격증명을 검색하거나 직무 분야로 찾아보세요.'),
          const SizedBox(height: 10),
          TextField(
            controller: _query,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: '자격증명 또는 직무 분야 검색',
              suffixIcon: IconButton(
                tooltip: '검색어 선택',
                onPressed: _search,
                icon: const Icon(Icons.search),
              ),
            ),
          ),
          const SizedBox(height: 8),
          OutlinedButton(onPressed: _chooseField, child: Text('$_field  ▾')),
          const SizedBox(height: 12),
          sectionTitle('검색 결과 ${matches.length}개 · 여러 개 선택 가능'),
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
          TextButton(onPressed: _custom, child: const Text('+ 직접 입력')),
          if (widget.demo.assetsLoading) const LinearProgressIndicator(),
          for (final item in matches)
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(item.name),
              subtitle: sectionNote(_catalogMeta(item)),
              value:
                  _selected.containsKey(item.name) ||
                  widget.existing.contains(item.name),
              onChanged: widget.existing.contains(item.name)
                  ? null
                  : (selected) => setState(() {
                      if (selected == true) {
                        _selected[item.name] = item;
                      } else {
                        _selected.remove(item.name);
                      }
                    }),
            ),
        ],
      );
    },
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
    child: SectionPage(
      title: _checking ? '취득·증빙 확인' : '자격증 취득 정보 입력',
      topSpacing: 32,
      bottom: FilledButton(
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
      children: [
        sectionNote(
          _checking
              ? '선택한 자격증을 확인하고 최종 등록해 주세요.'
              : '선택한 자격증마다 취득연도와 증빙을 입력해 주세요.',
        ),
        const SizedBox(height: 12),
        sectionTitle('선택한 자격증 ${_drafts.length}개'),
        const SizedBox(height: 10),
        if (_error case final error?) ...[
          ErrorBanner(message: error),
          const SizedBox(height: 10),
        ],
        for (final draft in _drafts)
          Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: FigmaCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  sectionTitle(draft.item.name),
                  const SizedBox(height: 6),
                  sectionNote(_catalogMeta(draft.item)),
                  if (draft.saved != null) ...[
                    const SizedBox(height: 8),
                    sectionNote('✓ 등록 완료'),
                  ] else if (_checking) ...[
                    const SizedBox(height: 8),
                    sectionNote(
                      draft.year == null ? '취득연도 미입력' : '${draft.year}년',
                    ),
                    sectionNote(draft.file?.name ?? '증빙 미첨부'),
                    TextButton(
                      onPressed: _busy
                          ? null
                          : () => setState(() => _checking = false),
                      child: const Text('입력 수정'),
                    ),
                  ] else ...[
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        draft.year == null
                            ? '취득연도 선택'
                            : '취득연도 · ${draft.year}년',
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => _chooseYear(draft),
                    ),
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(draft.file?.name ?? '사진 또는 파일 첨부'),
                      trailing: const Icon(Icons.add),
                      onTap: () => _attach(draft),
                    ),
                    if (draft.file != null)
                      TextButton(
                        onPressed: () => setState(() {
                          draft.file = null;
                          draft.method = null;
                        }),
                        child: const Text('첨부 삭제'),
                      ),
                  ],
                ],
              ),
            ),
          ),
        if (_checking) sectionNote('등록 후에는 관리자 확인 전까지 미승인으로 표시돼요.'),
      ],
    ),
  );
}

Widget _proofPreview(DemoUiState demo, LocalCertSubmission proof) {
  final file = _attachments[demo]?[proof.id];
  return FigmaMutedBox(
    bordered: false,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        sectionTitle('제출된 증빙 자료'),
        const SizedBox(height: 8),
        Text(
          proof.evidenceFileName.isEmpty
              ? '첨부된 증빙이 없어요.'
              : proof.evidenceFileName,
        ),
        if (proof.evidenceMethod.isNotEmpty) sectionNote(proof.evidenceMethod),
        if (file != null) ...[
          if (file.mimeType.startsWith('image/')) ...[
            const SizedBox(height: 10),
            Image.memory(
              file.bytes,
              height: 150,
              fit: BoxFit.contain,
              semanticLabel: file.name,
              errorBuilder: (_, _, _) => sectionNote('이미지를 미리 볼 수 없어요.'),
            ),
          ],
          TextButton(
            onPressed: () => triggerBytesDownload(file.bytes, file.name),
            child: const Text('증빙 내려받기'),
          ),
        ] else if (proof.evidenceFileName.isNotEmpty) ...[
          const SizedBox(height: 6),
          sectionNote('예시 증빙 파일명'),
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
      return SectionPage(
        title: '관리자 · 자격증 심사',
        bottom: reviewer
            ? OutlinedButton(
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
            sectionNote('관리자 전용 · 증빙 검토 후 승인해 주세요.'),
            sectionNote('사용자는 직접 승인 상태를 변경할 수 없어요.'),
            const SizedBox(height: 14),
            if (items.isEmpty) sectionNote('심사할 자격증이 없어요.'),
            for (final item in items)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _certificateCard(
                  item.name,
                  '${item.category} · ${item.field} · ${item.applicantName}',
                  item.acquiredYear?.toString(),
                  item.status,
                  reason: item.rejectionReason,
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
        return const SectionPage(
          title: '증빙 심사',
          children: [Text('심사 정보를 열 수 없어요.')],
        );
      }
      final pending = proof.status == 'PENDING';
      return SectionPage(
        title: '증빙 심사',
        bottom: pending
            ? Row(
                children: [
                  Expanded(
                    child: FilledButton(
                      style: sectionSecondaryButton,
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
          sectionTitle(proof.name, size: 19),
          const SizedBox(height: 6),
          sectionNote(
            [
              proof.category,
              proof.field,
              proof.grade,
            ].where((text) => text.isNotEmpty).join(' · '),
          ),
          const SizedBox(height: 12),
          Text('신청자 · ${proof.applicantName}'),
          Text('취득연도 · ${proof.acquiredYear ?? '미입력'}'),
          const SizedBox(height: 14),
          _proofPreview(widget.demoState, proof),
          const SizedBox(height: 14),
          Text('현재 상태 · ${_status(proof.status)}'),
          const SizedBox(height: 8),
          if (proof.rejectionReason case final reason?) sectionNote(reason),
          if (pending) ...[
            sectionNote('내용이 확인된 자격증만 승인 완료 처리해 주세요.'),
            const SizedBox(height: 10),
            TextField(
              controller: _reason,
              maxLines: 3,
              decoration: const InputDecoration(labelText: '반려 사유'),
            ),
          ],
        ],
      );
    },
  );
}
