import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../core/api_exception.dart';
import '../core/config.dart';
import '../core/file_helper.dart';
import '../core/formatters.dart';
import '../models/api_models.dart';
import '../models/demo_models.dart';
import '../state/app_state.dart';
import '../state/demo_ui_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common_widgets.dart';
import 'teams_screen.dart';

const _academicStatusLabels = {
  'ENROLLED': '재학',
  'LEAVE_OF_ABSENCE': '휴학',
  'GRADUATED': '졸업',
};

/// Figma 16 마이페이지 (+ 16-A 프로필 수정, 16-C 자기소개서/포트폴리오, 학교 인증, 검수자 관리)
class MyPageScreen extends StatefulWidget {
  const MyPageScreen({
    super.key,
    required this.appState,
    required this.demoState,
  });

  final AppState appState;
  final DemoUiState demoState;

  @override
  State<MyPageScreen> createState() => _MyPageScreenState();
}

class _MyPageScreenState extends State<MyPageScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      widget.appState.loadPortfolio();
      widget.appState.loadSchoolVerifications();
      widget.demoState.ensureAssetsLoaded();
    });
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([widget.appState, widget.demoState]),
      builder: (context, _) {
        final me = widget.appState.me;
        if (me == null) {
          return const Center(child: CircularProgressIndicator());
        }

        final peerText = me.peerRating == null
            ? '평가 없음'
            : '${me.peerRating!.toStringAsFixed(1)} / 5.0';

        return Column(
          children: [
            WireframeTabHeader(
              title: '마이페이지',
              subtitle: '프로필과 프로젝트 기록을 관리해요',
              trailing: TextButton(
                key: const Key('mypage-logout-button'),
                onPressed: () => widget.appState.logout(),
                child: const Text('로그아웃'),
              ),
            ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: () async {
                  await Future.wait([
                    widget.appState.refreshMe(),
                    widget.appState.loadPortfolio(),
                    widget.appState.loadSchoolVerifications(),
                  ]);
                },
                child: ListView(
                  padding: const EdgeInsets.all(18),
                  children: [
                    // Profile summary card matching Figma 16
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                CircleAvatar(
                                  radius: 24,
                                  backgroundColor: AppColors.surfaceMuted,
                                  child: Text(
                                    me.name.isNotEmpty ? me.name[0] : '?',
                                    style: const TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.w800,
                                      color: AppColors.textPrimary,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        me.name,
                                        style: const TextStyle(
                                          fontSize: 17,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        [
                                          me.school ?? '학교 미등록',
                                          me.grade != null ? '${me.grade}학년' : '학년 미등록',
                                          me.department ?? '학과 미등록',
                                          ?_academicStatusLabels[me.academicStatus],
                                        ].join(' · '),
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                TextButton(
                                  onPressed: () => Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) => ProfileEditScreen(
                                        appState: widget.appState,
                                      ),
                                    ),
                                  ),
                                  child: const Text('수정 →'),
                                ),
                              ],
                            ),
                            if (me.bio case final bio? when bio.isNotEmpty) ...[
                              const SizedBox(height: 10),
                              Text(bio, style: const TextStyle(fontSize: 13)),
                            ],
                            const SizedBox(height: 12),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                if (me.primaryRole case final role? when role.isNotEmpty)
                                  StatusPill(label: role),
                                StatusPill(
                                  label:
                                      '학교 인증 ${me.schoolVerificationStatus != null ? statusLabel(me.schoolVerificationStatus!) : "미신청"}',
                                  filled:
                                      me.schoolVerificationStatus == 'APPROVED',
                                ),
                                StatusPill(
                                  label: '친구 코드 ${me.friendCode}',
                                ),
                                if (me.isReviewer)
                                  const StatusPill(label: '검수자', filled: true),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),

                    // Two-column summary matching Figma 16 (personal_score + peer_rating)
                    Row(
                      children: [
                        Expanded(
                          child: Card(
                            child: Padding(
                              padding: const EdgeInsets.all(14),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    '개인 점수',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    '${me.personalScore.toStringAsFixed(0)} / 100',
                                    style: const TextStyle(
                                      fontSize: 17,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Card(
                            child: Padding(
                              padding: const EdgeInsets.all(14),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    '팀원 별점',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    peerText,
                                    style: const TextStyle(
                                      fontSize: 17,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),

                    const SectionHeader(title: '나의 기록과 관리'),
                    const SizedBox(height: 8),
                    Card(
                      child: Column(
                        children: [
                          _MyPageTile(
                            key: const Key('mypage-portfolio-tile'),
                            title: '스펙 · 포트폴리오',
                            subtitle:
                                '등록된 경험 ${widget.appState.portfolioItems.length}건 · 자격증',
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => PortfolioScreen(
                                  appState: widget.appState,
                                  demoState: widget.demoState,
                                ),
                              ),
                            ),
                          ),
                          const Divider(height: 1),
                          _MyPageTile(
                            title: '프로젝트 진행 기록 · 팀원 평가',
                            subtitle: '확정 팀과 제출한 별점 확인',
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => TeamsScreen(appState: widget.appState),
                              ),
                            ),
                          ),
                          const Divider(height: 1),
                          _MyPageTile(
                            key: const Key('mypage-edit-profile-tile'),
                            title: '프로필 · 학적 정보 수정',
                            subtitle: '기본 정보·학적 상태·대표 역할·자기소개',
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => ProfileEditScreen(
                                  appState: widget.appState,
                                ),
                              ),
                            ),
                          ),
                          const Divider(height: 1),
                          _MyPageTile(
                            key: const Key('mypage-school-verify-tile'),
                            title: '학교 인증 신청 및 이력',
                            subtitle:
                                '최근 상태: ${me.schoolVerificationStatus != null ? statusLabel(me.schoolVerificationStatus!) : "미신청"}',
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => SchoolVerificationScreen(
                                  appState: widget.appState,
                                ),
                              ),
                            ),
                          ),
                          if (me.isReviewer) ...[
                            const Divider(height: 1),
                            _MyPageTile(
                              key: const Key('mypage-reviewer-tile'),
                              title: '검수자 학교 인증 심사',
                              subtitle: '학생 증빙 확인 및 승인·반려',
                              onTap: () => Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) => AdminVerificationScreen(
                                    appState: widget.appState,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    CollapsibleDemoInfo(
                      title: '시연 정보 · 친구 코드 및 키워드',
                      children: [
                        InfoKeyValueRow(label: '이메일', value: me.email),
                        InfoKeyValueRow(label: 'user_id', value: me.userId),
                        InfoKeyValueRow(
                          label: '키워드',
                          value: me.keywords.isEmpty
                              ? '-'
                              : me.keywords.join(', '),
                        ),
                        const SizedBox(height: 6),
                        Align(
                          alignment: Alignment.centerRight,
                          child: OutlinedButton(
                            onPressed: () {
                              Clipboard.setData(
                                ClipboardData(text: me.friendCode),
                              );
                              showAppSnackBar(
                                context,
                                '친구 코드(${me.friendCode})를 복사했습니다.',
                              );
                            },
                            child: Text('친구 코드 복사 (${me.friendCode})'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class _MyPageTile extends StatelessWidget {
  const _MyPageTile({
    super.key,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      title: Text(
        title,
        style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
      ),
      subtitle: Text(
        subtitle,
        style: const TextStyle(fontSize: 12, color: AppColors.textSecondary),
      ),
      trailing: const Text('→', style: TextStyle(fontSize: 14)),
      onTap: onTap,
    );
  }
}

/// Figma 16-A 프로필·학적 정보 수정 (`PATCH /v1/me`)
class ProfileEditScreen extends StatefulWidget {
  const ProfileEditScreen({super.key, required this.appState});

  final AppState appState;

  @override
  State<ProfileEditScreen> createState() => _ProfileEditScreenState();
}

class _ProfileEditScreenState extends State<ProfileEditScreen> {
  late final TextEditingController _nameController;
  late final TextEditingController _deptController;
  late String? _selectedSchool;
  late int? _selectedGrade;
  bool _recordConsent = false;
  bool _consentAccepted = true;

  late final TextEditingController _bioController;
  late String? _academicStatus;
  late String? _primaryRole;

  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final me = widget.appState.me;
    _nameController = TextEditingController(text: me?.name ?? '');
    _deptController = TextEditingController(text: me?.department ?? '');
    _selectedSchool = me?.school;
    _selectedGrade = me?.grade;
    _bioController = TextEditingController(text: me?.bio ?? '');
    _academicStatus = me?.academicStatus;
    _primaryRole = me?.primaryRole;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _deptController.dispose();
    _bioController.dispose();
    super.dispose();
  }

  Future<void> _saveProfile() async {
    final me = widget.appState.me;
    if (me == null || _saving) return;

    final patch = <String, dynamic>{};
    final name = _nameController.text.trim();
    final dept = _deptController.text.trim();

    if (name.isNotEmpty && name != me.name) patch['name'] = name;
    if (_selectedSchool != null && _selectedSchool != me.school) {
      patch['school'] = _selectedSchool;
    }
    if (dept.isNotEmpty && dept != (me.department ?? '')) {
      patch['department'] = dept;
    }
    if (_selectedGrade != null && _selectedGrade != me.grade) {
      patch['grade'] = _selectedGrade;
    }
    final bio = _bioController.text.trim();
    if (bio != (me.bio ?? '')) patch['bio'] = bio.isEmpty ? null : bio;
    if (_academicStatus != me.academicStatus) {
      patch['academic_status'] = _academicStatus;
    }
    if (_primaryRole != me.primaryRole) patch['primary_role'] = _primaryRole;
    if (_recordConsent) {
      patch['consent'] = {
        'policy_version': 'v1',
        'accepted': _consentAccepted,
      };
    }

    if (patch.isEmpty) {
      showAppSnackBar(context, '변경된 항목이 없습니다.');
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });

    try {
      await widget.appState.updateProfile(patch);
      if (!mounted) return;
      setState(() => _recordConsent = false);
      showAppSnackBar(context, '프로필이 서버에 저장되었습니다.');
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.code == 'school_change_requires_verification') {
        setState(() => _error = e.message);
        showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('새 학교 인증 필요'),
            content: Text(e.message),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(ctx).pop(),
                child: const Text('닫기'),
              ),
              FilledButton(
                onPressed: () {
                  Navigator.of(ctx).pop();
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) =>
                          SchoolVerificationScreen(appState: widget.appState),
                    ),
                  );
                },
                child: const Text('학교 인증으로 이동'),
              ),
            ],
          ),
        );
      } else {
        setState(() => _error = e.message);
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final me = widget.appState.me;
    return Scaffold(
      appBar: AppBar(title: const Text('프로필·학적 정보 수정')),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          if (_error != null) ...[
            ErrorBanner(
              message: _error!,
              onDismiss: () => setState(() => _error = null),
            ),
            const SizedBox(height: 12),
          ],
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const SectionHeader(title: '기본 프로필'),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _nameController,
                    decoration: const InputDecoration(labelText: '닉네임 / 이름'),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    initialValue: AppConfig.serverSchools.contains(_selectedSchool)
                        ? _selectedSchool
                        : null,
                    decoration: const InputDecoration(labelText: '학교'),
                    items: AppConfig.serverSchools
                        .map(
                          (s) => DropdownMenuItem(
                            value: s,
                            child: Text(AppConfig.serverSchoolLabels[s] ?? s),
                          ),
                        )
                        .toList(),
                    onChanged: (v) => setState(() => _selectedSchool = v),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: _deptController,
                    decoration: const InputDecoration(labelText: '학과'),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<int>(
                    initialValue: _selectedGrade,
                    decoration: const InputDecoration(labelText: '학년 (1~6)'),
                    items: [1, 2, 3, 4, 5, 6]
                        .map((g) => DropdownMenuItem(value: g, child: Text('$g학년')))
                        .toList(),
                    onChanged: (v) => setState(() => _selectedGrade = v),
                  ),
                  const SizedBox(height: 10),
                  CheckboxListTile(
                    contentPadding: EdgeInsets.zero,
                    value: _recordConsent,
                    onChanged: (v) =>
                        setState(() => _recordConsent = v ?? false),
                    title: const Text(
                      '약관 동의 이력(v1) 함께 기록',
                      style: TextStyle(fontSize: 13),
                    ),
                  ),
                  if (_recordConsent)
                    SegmentedButton<bool>(
                      segments: const [
                        ButtonSegment(value: true, label: Text('동의')),
                        ButtonSegment(value: false, label: Text('철회')),
                      ],
                      selected: {_consentAccepted},
                      onSelectionChanged: (s) =>
                          setState(() => _consentAccepted = s.first),
                    ),
                  const SizedBox(height: 14),
                  DropdownButtonFormField<String>(
                    initialValue: _academicStatus,
                    decoration: const InputDecoration(labelText: '학적 상태'),
                    items: [
                      const DropdownMenuItem(value: null, child: Text('선택 안 함')),
                      for (final status in _academicStatusLabels.entries)
                        DropdownMenuItem(value: status.key, child: Text(status.value)),
                    ],
                    onChanged: _saving ? null : (value) => setState(() => _academicStatus = value),
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    initialValue: _primaryRole,
                    decoration: const InputDecoration(labelText: '대표 역할'),
                    items: [
                      const DropdownMenuItem(value: null, child: Text('선택 안 함')),
                      for (final role in {
                        ...AppConfig.primaryRoles,
                        ?me?.primaryRole,
                      })
                        DropdownMenuItem(value: role, child: Text(role)),
                    ],
                    onChanged: _saving ? null : (value) => setState(() => _primaryRole = value),
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    controller: _bioController,
                    maxLines: 2,
                    maxLength: 3000,
                    decoration: const InputDecoration(labelText: '자기소개'),
                  ),
                  const SizedBox(height: 14),
                  FilledButton(
                    onPressed: _saving ? null : _saveProfile,
                    child: _saving
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Text('저장'),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          if (me != null && me.consents.isNotEmpty) ...[
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SectionHeader(title: '약관 동의 이력'),
                    const SizedBox(height: 6),
                    for (final c in me.consents.take(5))
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 3),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                '${c.key.split('/').first} · ${c.accepted ? "동의" : "철회"}',
                                style: const TextStyle(fontSize: 12),
                              ),
                            ),
                            Text(
                              formatDateTime(c.recordedAt),
                              style: const TextStyle(
                                fontSize: 11,
                                color: AppColors.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],
        ],
      ),
    );
  }
}

/// Figma 16-C 자기소개서·활동 이력 (포트폴리오 CRUD + 자격증 CSV)
class PortfolioScreen extends StatefulWidget {
  const PortfolioScreen({
    super.key,
    required this.appState,
    required this.demoState,
  });

  final AppState appState;
  final DemoUiState demoState;

  @override
  State<PortfolioScreen> createState() => _PortfolioScreenState();
}

class _PortfolioScreenState extends State<PortfolioScreen> {
  String _certQuery = '';
  List<Certification> _certifications = [];
  bool _certBusy = false;
  String? _certError;

  @override
  void initState() {
    super.initState();
    widget.appState.loadPortfolio();
    widget.demoState.ensureAssetsLoaded();
    _loadCertifications();
  }

  Future<void> _loadCertifications() async {
    setState(() {
      _certBusy = true;
      _certError = null;
    });
    try {
      final items = await widget.appState.api.getCertifications();
      if (mounted) setState(() => _certifications = items);
    } on ApiException catch (e) {
      if (mounted) setState(() => _certError = e.message);
    } finally {
      if (mounted) setState(() => _certBusy = false);
    }
  }

  Future<void> _addCertification([CertificationCatalogItem? catalogItem]) async {
    final certification = await showDialog<Certification>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _CertificationEditor(
        appState: widget.appState,
        catalogItem: catalogItem,
      ),
    );
    if (!mounted || certification == null) return;
    setState(() => _certifications.insert(0, certification));
    await _refreshCertificationScore();
  }

  Future<void> _deleteCertification(Certification certification) async {
    setState(() => _certBusy = true);
    try {
      await widget.appState.api.deleteCertification(certification.certificationId);
    } on ApiException catch (e) {
      if (!mounted) return;
      showAppSnackBar(context, e.message, isError: true);
      if (!e.isNotFound) {
        setState(() => _certBusy = false);
        return;
      }
    }
    if (!mounted) return;
    setState(() => _certifications.removeWhere(
      (item) => item.certificationId == certification.certificationId,
    ));
    await _refreshCertificationScore();
  }

  Future<void> _refreshCertificationScore() async {
    setState(() => _certBusy = true);
    try {
      await widget.appState.refreshMe();
    } on ApiException catch (e) {
      if (mounted) {
        showAppSnackBar(context, '개인 점수 새로고침에 실패했습니다. ${e.message}', isError: true);
      }
    } finally {
      if (mounted) setState(() => _certBusy = false);
    }
  }

  Future<void> _openEditor({PortfolioItem? existing}) async {
    final titleCtrl = TextEditingController(text: existing?.title ?? '');
    final rawCtrl = TextEditingController(text: existing?.rawText ?? '');
    final refCtrl = TextEditingController(text: existing?.sourceFileRef ?? '');
    String? dialogError;
    bool saving = false;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: EdgeInsets.only(
            left: 18,
            right: 18,
            top: 18,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
          ),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  existing == null ? '포트폴리오 경험 등록' : '포트폴리오 경험 수정',
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 12),
                if (dialogError != null) ...[
                  ErrorBanner(message: dialogError!),
                  const SizedBox(height: 10),
                ],
                TextField(
                  controller: titleCtrl,
                  maxLength: 120,
                  decoration: const InputDecoration(labelText: '제목 (1~120자)'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: rawCtrl,
                  maxLines: 5,
                  maxLength: 8000,
                  decoration: const InputDecoration(
                    labelText: '경험 원문 (1~8,000자)',
                  ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: refCtrl,
                  decoration: const InputDecoration(
                    labelText: '파일 참조 문자열 (선택)',
                  ),
                ),
                const SizedBox(height: 14),
                FilledButton(
                  onPressed: saving
                      ? null
                      : () async {
                          final title = titleCtrl.text.trim();
                          final raw = rawCtrl.text.trim();
                          final ref = refCtrl.text.trim();
                          if (title.isEmpty || raw.isEmpty) {
                            setModalState(() {
                              dialogError = '제목과 경험 원문을 모두 입력해 주세요.';
                            });
                            return;
                          }
                          setModalState(() {
                            saving = true;
                            dialogError = null;
                          });
                          try {
                            if (existing == null) {
                              await widget.appState.addPortfolioItem(
                                title: title,
                                rawText: raw,
                                sourceFileRef: ref.isEmpty ? null : ref,
                              );
                            } else {
                              final patch = <String, dynamic>{
                                'title': title,
                                'raw_text': raw,
                              };
                              if (ref.isNotEmpty) {
                                patch['source_file_ref'] = ref;
                              }
                              await widget.appState.editPortfolioItem(
                                itemId: existing.itemId,
                                patchFields: patch,
                              );
                            }
                            if (ctx.mounted) Navigator.of(ctx).pop();
                            if (mounted) {
                              showAppSnackBar(
                                context,
                                existing == null
                                    ? '경험이 등록되고 정제 키워드가 갱신되었습니다.'
                                    : '경험이 수정되고 정제 키워드가 갱신되었습니다.',
                              );
                            }
                          } on ApiException catch (e) {
                            setModalState(() => dialogError = e.message);
                          } finally {
                            setModalState(() => saving = false);
                          }
                        },
                  child: saving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Text(existing == null ? '등록하기' : '수정하기'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _deleteItem(PortfolioItem item) async {
    try {
      await widget.appState.removePortfolioItem(item.itemId);
      if (mounted) {
        showAppSnackBar(context, '경험이 삭제되고 키워드가 갱신되었습니다.');
      }
    } on ApiException catch (e) {
      if (mounted) showAppSnackBar(context, e.message, isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([widget.appState, widget.demoState]),
      builder: (context, _) {
        final items = widget.appState.portfolioItems;
        final certs = widget.demoState.certifications.where((c) {
          if (_certQuery.trim().isEmpty) return true;
          final q = _certQuery.toLowerCase();
          return c.name.toLowerCase().contains(q) ||
              c.field.toLowerCase().contains(q) ||
              c.category.toLowerCase().contains(q);
        }).toList();

        return DefaultTabController(
          length: 2,
          child: Scaffold(
            appBar: AppBar(
              title: const Text('스펙 · 포트폴리오'),
              bottom: const TabBar(
                tabs: [
                  Tab(text: '활동 이력'),
                  Tab(text: '자격증'),
                ],
              ),
            ),
            body: TabBarView(
              children: [
                Column(
                  children: [
                    Expanded(
                      child: ListView(
                        padding: const EdgeInsets.all(18),
                        children: [
                          if (items.isEmpty)
                            const Card(
                              child: Padding(
                                padding: EdgeInsets.all(24),
                                child: Text(
                                  '등록된 활동 이력이 없습니다.',
                                  textAlign: TextAlign.center,
                                  style:
                                      TextStyle(color: AppColors.textSecondary),
                                ),
                              ),
                            ),
                          for (final item in items) ...[
                            Card(
                              child: Padding(
                                padding: const EdgeInsets.all(14),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            item.title,
                                            style: const TextStyle(
                                              fontSize: 14,
                                              fontWeight: FontWeight.w700,
                                            ),
                                          ),
                                        ),
                                        IconButton(
                                          icon: const Icon(Icons.edit_outlined,
                                              size: 18),
                                          onPressed: () =>
                                              _openEditor(existing: item),
                                        ),
                                        IconButton(
                                          icon: const Icon(Icons.delete_outline,
                                              size: 18),
                                          onPressed: () => _deleteItem(item),
                                        ),
                                      ],
                                    ),
                                    if (item.normalizedText != null) ...[
                                      Container(
                                        width: double.infinity,
                                        padding: const EdgeInsets.all(10),
                                        decoration: BoxDecoration(
                                          color: AppColors.surfaceMuted,
                                          borderRadius:
                                              BorderRadius.circular(8),
                                        ),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              '역할: ${item.normalizedText!.role}',
                                              style:
                                                  const TextStyle(fontSize: 12),
                                            ),
                                            Text(
                                              '기여: ${item.normalizedText!.contribution}',
                                              style:
                                                  const TextStyle(fontSize: 12),
                                            ),
                                            Text(
                                              '결과: ${item.normalizedText!.result}',
                                              style:
                                                  const TextStyle(fontSize: 12),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ] else
                                      Text(
                                        item.rawText,
                                        maxLines: 3,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 8),
                          ],
                        ],
                      ),
                    ),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.fromLTRB(18, 10, 18, 14),
                      decoration: const BoxDecoration(
                        color: AppColors.surface,
                        border: Border(
                          top: BorderSide(color: AppColors.borderLight),
                        ),
                      ),
                      child: FilledButton(
                        onPressed: () => _openEditor(),
                        child: const Text('+ 활동 이력 추가하기'),
                      ),
                    ),
                  ],
                ),
                ListView(
                  padding: const EdgeInsets.all(18),
                  children: [
                    SectionHeader(
                      title: '등록한 자격증',
                      trailing: TextButton(
                        onPressed: _certBusy ? null : () => _addCertification(),
                        child: const Text('직접 입력'),
                      ),
                    ),
                    if (_certError case final error?)
                      ErrorBanner(message: error, onRetry: _loadCertifications),
                    if (_certBusy) const LinearProgressIndicator(),
                    if (_certifications.isEmpty && !_certBusy && _certError == null)
                      const Text('등록한 자격증이 없습니다.'),
                    for (final certification in _certifications)
                      Card(
                        child: ListTile(
                          title: Text(certification.name),
                          subtitle: Text([
                            certification.category,
                            '난이도 ${certification.difficultyScore}점',
                            ?certification.acquiredAt,
                          ].join(' · ')),
                          trailing: IconButton(
                            tooltip: '${certification.name} 삭제',
                            onPressed: _certBusy ? null : () => _deleteCertification(certification),
                            icon: const Icon(Icons.delete_outline, size: 18),
                          ),
                        ),
                      ),
                    const SizedBox(height: 12),
                    TextField(
                      decoration: const InputDecoration(
                        labelText: '자격증 검색 (nationalCerti.csv)',
                        prefixIcon: Icon(Icons.search, size: 18),
                      ),
                      onChanged: (v) => setState(() => _certQuery = v),
                    ),
                    const SizedBox(height: 12),
                    for (final cert in certs.take(40)) ...[
                      Card(
                        child: ListTile(
                          title: Text(
                            cert.name,
                            style: const TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          subtitle: Text(
                            '${cert.field} · ${cert.category} · 난이도 ${cert.difficulty} (${cert.difficultyScore}점)',
                            style: const TextStyle(fontSize: 12),
                          ),
                          trailing: OutlinedButton(
                            onPressed: _certBusy ? null : () => _addCertification(cert),
                            child: const Text('추가'),
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                    ],
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _CertificationEditor extends StatefulWidget {
  const _CertificationEditor({required this.appState, this.catalogItem});

  final AppState appState;
  final CertificationCatalogItem? catalogItem;

  @override
  State<_CertificationEditor> createState() => _CertificationEditorState();
}

class _CertificationEditorState extends State<_CertificationEditor> {
  final _form = GlobalKey<FormState>();
  String _name = '';
  String _category = '';
  double? _difficulty;
  String? _acquiredAt;
  bool _saving = false;
  String? _error;

  Future<void> _save() async {
    if (_saving || !_form.currentState!.validate()) return;
    _form.currentState!.save();
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final item = await widget.appState.api.createCertification(
        name: _name,
        category: _category,
        difficultyScore: _difficulty,
        acquiredAt: _acquiredAt,
      );
      if (mounted) Navigator.of(context).pop(item);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final catalog = widget.catalogItem;
    return PopScope(
      canPop: !_saving,
      child: AlertDialog(
        title: const Text('자격증 등록'),
        scrollable: true,
        content: Form(
          key: _form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (_error case final error?) ErrorBanner(message: error),
              TextFormField(
                initialValue: catalog?.name,
                readOnly: catalog != null,
                maxLength: 120,
                decoration: const InputDecoration(labelText: '자격증명'),
                validator: (value) => value!.trim().isEmpty ? '자격증명을 입력해 주세요.' : null,
                onSaved: (value) => _name = value!.trim(),
              ),
              const SizedBox(height: 8),
              TextFormField(
                initialValue: catalog?.category ?? '기타',
                readOnly: catalog != null,
                maxLength: 60,
                decoration: const InputDecoration(labelText: '자격 구분'),
                validator: (value) => value!.trim().isEmpty ? '자격 구분을 입력해 주세요.' : null,
                onSaved: (value) => _category = value!.trim(),
              ),
              const SizedBox(height: 8),
              TextFormField(
                initialValue: (catalog?.difficultyScore ?? 1).toString(),
                readOnly: catalog != null,
                keyboardType: const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(labelText: '난이도 점수 (1~5)'),
                validator: (value) {
                  final score = double.tryParse(value!.trim());
                  return score != null && score >= 1 && score <= 5
                      ? null : '1~5 사이의 점수를 입력해 주세요.';
                },
                onSaved: (value) => _difficulty = double.parse(value!.trim()),
              ),
              const SizedBox(height: 8),
              TextFormField(
                decoration: const InputDecoration(
                  labelText: '취득일 (선택)',
                  hintText: 'YYYY-MM-DD',
                ),
                validator: (value) {
                  final date = value!.trim();
                  if (date.isEmpty) return null;
                  final parsed = DateTime.tryParse(date);
                  return RegExp(r'^[0-9]{4}-[0-9]{2}-[0-9]{2}$').hasMatch(date) &&
                          !date.startsWith('0000') &&
                          (parsed?.toIso8601String().startsWith('${date}T') ?? false)
                      ? null
                      : '취득일을 YYYY-MM-DD 형식으로 확인해 주세요.';
                },
                onSaved: (value) {
                  final date = value!.trim();
                  _acquiredAt = date.isEmpty ? null : date;
                },
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: _saving ? null : () => Navigator.of(context).pop(),
            child: const Text('취소'),
          ),
          FilledButton(
            onPressed: _saving ? null : _save,
            child: const Text('등록'),
          ),
        ],
      ),
    );
  }
}

/// 학교 인증 신청 및 이력 화면 (흑·백 와이어프레임 일관 스타일)
class SchoolVerificationScreen extends StatefulWidget {
  const SchoolVerificationScreen({super.key, required this.appState});

  final AppState appState;

  @override
  State<SchoolVerificationScreen> createState() =>
      _SchoolVerificationScreenState();
}

class _SchoolVerificationScreenState extends State<SchoolVerificationScreen> {
  String _selectedSchool = AppConfig.serverSchools.first;
  PickedFileData? _pickedFile;
  bool _submitting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final current = widget.appState.me?.school;
    if (current != null && AppConfig.serverSchools.contains(current)) {
      _selectedSchool = current;
    }
    widget.appState.loadSchoolVerifications();
  }

  Future<void> _pickFile() async {
    final file = await pickLocalFile();
    if (file == null) return;
    if (file.bytes.isEmpty || file.bytes.length > 2 * 1024 * 1024) {
      setState(() => _error = '증빙 파일은 1바이트 이상 2MiB 이하여야 합니다.');
      return;
    }
    setState(() {
      _pickedFile = file;
      _error = null;
    });
  }

  Future<void> _submit() async {
    if (_submitting) return;
    if (_pickedFile == null) {
      setState(() => _error = '먼저 증빙 파일을 선택해 주세요.');
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final b64 = base64Encode(_pickedFile!.bytes);
      await widget.appState.submitSchoolVerification(
        school: _selectedSchool,
        evidenceBase64: b64,
      );
      if (!mounted) return;
      setState(() => _pickedFile = null);
      showAppSnackBar(context, '학교 인증 신청이 접수되었습니다.');
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _downloadEvidence(String verificationId) async {
    try {
      final bytes = await widget.appState.downloadEvidence(verificationId);
      triggerBytesDownload(bytes, 'school-evidence-$verificationId.bin');
      if (mounted) {
        showAppSnackBar(context, '증빙 파일(${bytes.length} bytes)을 내려받았습니다.');
      }
    } on ApiException catch (e) {
      if (mounted) showAppSnackBar(context, e.message, isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.appState,
      builder: (context, _) {
        final list = widget.appState.schoolVerifications;
        return Scaffold(
          appBar: AppBar(title: const Text('학교 인증')),
          body: ListView(
            padding: const EdgeInsets.all(18),
            children: [
              if (_error != null) ...[
                ErrorBanner(
                  message: _error!,
                  onDismiss: () => setState(() => _error = null),
                ),
                const SizedBox(height: 12),
              ],
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SectionHeader(title: '학교 인증 신청'),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        initialValue: _selectedSchool,
                        decoration: const InputDecoration(labelText: '학교'),
                        items: AppConfig.serverSchools
                            .map(
                              (s) => DropdownMenuItem(
                                value: s,
                                child: Text(AppConfig.serverSchoolLabels[s] ?? s),
                              ),
                            )
                            .toList(),
                        onChanged: (v) {
                          if (v != null) setState(() => _selectedSchool = v);
                        },
                      ),
                      const SizedBox(height: 10),
                      OutlinedButton(
                        onPressed: _pickFile,
                        child: Text(
                          _pickedFile == null
                              ? '파일 선택 (학생증 또는 합격증)'
                              : '${_pickedFile!.name} (${_pickedFile!.bytes.length} B)',
                        ),
                      ),
                      const SizedBox(height: 10),
                      FilledButton(
                        onPressed: _submitting ? null : _submit,
                        child: _submitting
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Text('인증 요청하기'),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              const SectionHeader(title: '신청 이력'),
              const SizedBox(height: 8),
              if (list.isEmpty)
                const Card(
                  child: Padding(
                    padding: EdgeInsets.all(20),
                    child: Text(
                      '학교 인증 이력이 없습니다.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppColors.textSecondary),
                    ),
                  ),
                ),
              for (final item in list) ...[
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                AppConfig.serverSchoolLabels[item.school] ??
                                    item.school,
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            StatusPill.fromStatus(item.status),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '신청: ${formatDateTime(item.requestedAt)}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        if (item.reviewNote != null &&
                            item.reviewNote!.isNotEmpty)
                          Text(
                            '메모: ${item.reviewNote}',
                            style: const TextStyle(fontSize: 12),
                          ),
                        const SizedBox(height: 8),
                        OutlinedButton(
                          onPressed: () =>
                              _downloadEvidence(item.verificationId),
                          child: const Text('증빙 내려받기'),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 8),
              ],
            ],
          ),
        );
      },
    );
  }
}

/// 검수자 학교 인증 심사 화면 (흑·백 와이어프레임 일관 스타일)
class AdminVerificationScreen extends StatefulWidget {
  const AdminVerificationScreen({super.key, required this.appState});

  final AppState appState;

  @override
  State<AdminVerificationScreen> createState() =>
      _AdminVerificationScreenState();
}

class _AdminVerificationScreenState extends State<AdminVerificationScreen> {
  String _statusFilter = 'PENDING';
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      await widget.appState
          .loadAdminSchoolVerifications(status: _statusFilter);
    } on ApiException catch (e) {
      if (mounted) showAppSnackBar(context, e.message, isError: true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _decide(SchoolVerificationItem item, String decision) async {
    String? note;
    if (decision == 'REJECTED') {
      final ctrl = TextEditingController();
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('반려 사유 입력'),
          content: TextField(
            controller: ctrl,
            decoration: const InputDecoration(hintText: '반려 사유를 입력하세요'),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('취소'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('반려 확정'),
            ),
          ],
        ),
      );
      if (confirmed != true) return;
      note = ctrl.text.trim();
    }

    try {
      await widget.appState.reviewSchoolVerification(
        verificationId: item.verificationId,
        status: decision,
        note: note,
        reloadStatus: _statusFilter,
      );
      if (mounted) {
        showAppSnackBar(context, '검수 결과(${statusLabel(decision)})를 저장했습니다.');
      }
    } on ApiException catch (e) {
      if (mounted) showAppSnackBar(context, e.message, isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.appState,
      builder: (context, _) {
        final items = widget.appState.adminVerifications;
        return Scaffold(
          appBar: AppBar(title: const Text('검수자 학교 인증 심사')),
          body: ListView(
            padding: const EdgeInsets.all(18),
            children: [
              SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'PENDING', label: Text('대기')),
                  ButtonSegment(value: 'APPROVED', label: Text('승인')),
                  ButtonSegment(value: 'REJECTED', label: Text('반려')),
                ],
                selected: {_statusFilter},
                onSelectionChanged: (s) {
                  setState(() => _statusFilter = s.first);
                  _load();
                },
              ),
              const SizedBox(height: 12),
              if (_loading)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: CircularProgressIndicator(),
                  ),
                )
              else if (items.isEmpty)
                const Card(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Text(
                      '해당 상태의 학교 인증 신청이 없습니다.',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: AppColors.textSecondary),
                    ),
                  ),
                )
              else
                for (final item in items) ...[
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  '학교: ${item.school}',
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              StatusPill.fromStatus(item.status),
                            ],
                          ),
                          const SizedBox(height: 6),
                          InfoKeyValueRow(label: '학생 ID', value: item.userId),
                          InfoKeyValueRow(
                            label: '신청 시각',
                            value: formatDateTime(item.requestedAt),
                          ),
                          if (item.reviewNote != null)
                            InfoKeyValueRow(
                              label: '검수 메모',
                              value: item.reviewNote!,
                            ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              OutlinedButton(
                                onPressed: () async {
                                  try {
                                    final bytes = await widget.appState
                                        .downloadEvidence(item.verificationId);
                                    triggerBytesDownload(
                                      bytes,
                                      'evidence-${item.verificationId}.bin',
                                    );
                                  } on ApiException catch (e) {
                                    if (context.mounted) {
                                      showAppSnackBar(
                                        context,
                                        e.message,
                                        isError: true,
                                      );
                                    }
                                  }
                                },
                                child: const Text('증빙 보기'),
                              ),
                              if (item.status == 'PENDING') ...[
                                FilledButton(
                                  onPressed: () => _decide(item, 'APPROVED'),
                                  child: const Text('승인'),
                                ),
                                OutlinedButton(
                                  onPressed: () => _decide(item, 'REJECTED'),
                                  child: const Text('반려'),
                                ),
                              ],
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
            ],
          ),
        );
      },
    );
  }
}
