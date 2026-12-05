import 'package:material_ui/material_ui.dart';

import '../core/file_helper.dart';
import '../models/demo_models.dart';
import '../state/demo_ui_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common_widgets.dart';

/// Figma 03~11 회원가입 9단계 시연 (흑·백 와이어프레임 기준)
/// STRICTLY UI-ONLY: ZERO network requests, ZERO account creation, ZERO session changes.
class SignupDemoScreen extends StatefulWidget {
  const SignupDemoScreen({
    super.key,
    required this.demoState,
    required this.onGoToLogin,
  });

  final DemoUiState demoState;
  final VoidCallback onGoToLogin;

  @override
  State<SignupDemoScreen> createState() => _SignupDemoScreenState();
}

class _SignupDemoScreenState extends State<SignupDemoScreen> {
  static const int _formSteps = 9; // 0..8, step 9 is demo completion summary

  int _step = 0;

  final _emailCtrl = TextEditingController();
  final _pwCtrl = TextEditingController();
  final _pwConfirmCtrl = TextEditingController();
  bool _showPassword = false;

  String? _selectedFileName;
  int? _selectedFileBytes;

  final _univSearchCtrl = TextEditingController();
  UniversityCampus? _selectedCampus;
  String? _selectedDepartment;

  int _grade = 3;
  String _academicStatus = '재학';
  String _primaryRole = '서비스 / 비즈니스 기획자';
  final _nicknameCtrl = TextEditingController();

  bool _agreeService = false;
  bool _agreePrivacy = false;
  bool _agreeMarketing = false;

  String? _error;

  static const _nextButtonLabels = [
    '다음 · 비밀번호',
    '다음 · 학교 인증',
    '다음 · 학교 선택',
    '다음 · 학년',
    '다음 · 학적 상태',
    '다음 · 전문 분야',
    '다음 · 닉네임',
    '다음 · 동의',
    '가입 완료 · 홈으로',
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      widget.demoState.ensureAssetsLoaded();
    });
  }

  @override
  void dispose() {
    _emailCtrl.dispose();
    _pwCtrl.dispose();
    _pwConfirmCtrl.dispose();
    _univSearchCtrl.dispose();
    _nicknameCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickEvidenceDemo() async {
    final picked = await pickLocalFile();
    if (picked == null) return;
    setState(() {
      _selectedFileName = picked.name;
      _selectedFileBytes = picked.bytes.length;
      _error = null;
    });
  }

  void _selectSampleEvidence() {
    setState(() {
      _selectedFileName = 'student_card.jpg';
      _selectedFileBytes = 48120;
      _error = null;
    });
  }

  void _nextStep() {
    setState(() => _error = null);
    switch (_step) {
      case 0:
        final email = _emailCtrl.text.trim();
        if (email.isEmpty || !email.contains('@')) {
          setState(() => _error = '유효한 이메일 주소를 입력해 주세요.');
          return;
        }
      case 1:
        if (_pwCtrl.text.length < 8) {
          setState(() => _error = '비밀번호는 8자 이상 입력해 주세요.');
          return;
        }
        if (_pwCtrl.text != _pwConfirmCtrl.text) {
          setState(() => _error = '비밀번호 확인이 일치하지 않습니다.');
          return;
        }
      case 2:
        if (_selectedFileName == null) {
          setState(() => _error = '증빙 파일을 선택하거나 샘플 파일을 선택해 주세요.');
          return;
        }
      case 3:
        if (_selectedCampus == null || _selectedDepartment == null) {
          setState(() => _error = '학교·캠퍼스와 학과를 모두 선택해 주세요.');
          return;
        }
      case 7:
        if (_nicknameCtrl.text.trim().isEmpty) {
          setState(() => _error = '사용할 닉네임을 입력해 주세요.');
          return;
        }
      case 8:
        if (!_agreeService || !_agreePrivacy) {
          setState(() => _error = '필수 약관 2건에 동의해 주세요.');
          return;
        }
    }

    if (_step < _formSteps) {
      setState(() => _step++);
    }
  }

  void _prevStep() {
    setState(() => _error = null);
    if (_step > 0 && _step < _formSteps) {
      setState(() => _step--);
    } else {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.demoState,
      builder: (context, _) {
        final isDone = _step == _formSteps;

        return Scaffold(
          appBar: AppBar(
            leading: IconButton(
              key: const Key('signup-back-button'),
              icon: const Icon(Icons.arrow_back, size: 20),
              onPressed: _prevStep,
            ),
            title: Text(
              isDone ? '회원가입 · 시연 완료' : '회원가입 · ${_step + 1}/$_formSteps',
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
            ),
          ),
          body: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 10, 24, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (_error != null) ...[
                            ErrorBanner(
                              message: _error!,
                              onDismiss: () => setState(() => _error = null),
                            ),
                            const SizedBox(height: 12),
                          ],
                          _buildStepBody(context),
                          const SizedBox(height: 18),
                          const DemoOnlyBanner(
                            title: '신규 회원가입',
                            description:
                                '로컬 CSV(univs.csv)와 화면 상태로만 동작합니다. 서버로 가입 정보·비밀번호·증빙을 전송하거나 계정을 생성하지 않습니다.',
                          ),
                        ],
                      ),
                    ),
                  ),
                  if (!isDone) ...[
                    const SizedBox(height: 10),
                    // 9-segment progress bar matching Figma wireframe
                    Row(
                      children: List.generate(_formSteps, (i) {
                        final active = i <= _step;
                        return Expanded(
                          child: Container(
                            height: 4,
                            margin: EdgeInsets.only(
                              right: i == _formSteps - 1 ? 0 : 3,
                            ),
                            decoration: BoxDecoration(
                              color: active
                                  ? AppColors.primary
                                  : AppColors.borderLight,
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                        );
                      }),
                    ),
                    const SizedBox(height: 12),
                    FilledButton(
                      key: const Key('signup-next-button'),
                      onPressed: _nextStep,
                      child: Text(_nextButtonLabels[_step]),
                    ),
                    const SizedBox(height: 4),
                    TextButton(
                      onPressed: _prevStep,
                      child: const Text(
                        '← 이전 항목으로 돌아가기',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.textMuted,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildStepBody(BuildContext context) {
    switch (_step) {
      case 0:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '어떤 이메일로\n가입할까요?',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                height: 1.35,
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              '이메일',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 6),
            TextField(
              key: const Key('signup-email-field'),
              controller: _emailCtrl,
              keyboardType: TextInputType.emailAddress,
              decoration: const InputDecoration(
                hintText: 'student@hanyang.ac.kr',
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              '로그인과 안내를 받을 이메일이에요.',
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 16),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.surfaceMuted,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppColors.borderLight),
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '하나씩, 차근차근',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                  SizedBox(height: 4),
                  Text(
                    '입력한 정보는 이전 단계에서 다시 수정할 수 있어요.',
                    style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                  ),
                ],
              ),
            ),
          ],
        );

      case 1:
        final hasLen = _pwCtrl.text.length >= 8;
        final hasCombo = RegExp(r'[A-Za-z]').hasMatch(_pwCtrl.text) &&
            RegExp(r'[0-9]').hasMatch(_pwCtrl.text);
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '사용할 비밀번호를\n정해 주세요',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                height: 1.35,
              ),
            ),
            const SizedBox(height: 20),
            const Text(
              '비밀번호',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 6),
            TextField(
              key: const Key('signup-pw-field'),
              controller: _pwCtrl,
              obscureText: !_showPassword,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(hintText: '••••••••••'),
            ),
            const SizedBox(height: 6),
            const Text(
              '영문·숫자·특수문자를 포함해 8자 이상 입력해 주세요.',
              style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Text(
                  hasLen ? '✓ 8자 이상' : '○ 8자 이상',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: hasLen ? FontWeight.w700 : FontWeight.w400,
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  hasCombo ? '✓ 영문·숫자 포함' : '○ 영문·숫자 포함',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: hasCombo ? FontWeight.w700 : FontWeight.w400,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            const Text(
              '비밀번호 확인',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 6),
            TextField(
              key: const Key('signup-pw-confirm-field'),
              controller: _pwConfirmCtrl,
              obscureText: !_showPassword,
              decoration: const InputDecoration(hintText: '비밀번호를 한 번 더 입력'),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                const Text('비밀번호 표시', style: TextStyle(fontSize: 12)),
                const SizedBox(width: 8),
                SizedBox(
                  width: 22,
                  height: 22,
                  child: Checkbox(
                    value: _showPassword,
                    onChanged: (v) => setState(() => _showPassword = v ?? false),
                  ),
                ),
              ],
            ),
          ],
        );

      case 2:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              '학교 인증을\n진행해 주세요',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                height: 1.35,
              ),
            ),
            const SizedBox(height: 20),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.surfaceMuted,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    '학생증 또는 합격증',
                    style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    '민감한 개인정보는 가린 뒤 업로드해 주세요.',
                    style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton(
                    onPressed: _pickEvidenceDemo,
                    child: const Text('파일 선택'),
                  ),
                  const SizedBox(height: 6),
                  TextButton(
                    key: const Key('signup-sample-file-button'),
                    onPressed: _selectSampleEvidence,
                    child: const Text('시연용 샘플 파일 선택 (student_card.jpg)'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.surfaceMuted,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppColors.borderLight),
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '인증 안내',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                  SizedBox(height: 4),
                  Text(
                    '인증은 운영자가 확인해요.\n승인 전에는 일부 기능이 제한될 수 있어요.',
                    style: TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
            if (_selectedFileName != null) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '선택된 파일 $_selectedFileName (${_selectedFileBytes ?? 0} B)',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () => setState(() {
                      _selectedFileName = null;
                      _selectedFileBytes = null;
                    }),
                    child: const Text('삭제'),
                  ),
                ],
              ),
            ],
          ],
        );

      case 3:
        final query = _univSearchCtrl.text.trim().toLowerCase();
        final allUnivs = widget.demoState.universities;
        final filtered = query.isEmpty
            ? allUnivs.take(40).toList()
            : allUnivs
                .where(
                  (u) =>
                      u.universityName.toLowerCase().contains(query) ||
                      u.campus.toLowerCase().contains(query) ||
                      u.sido.toLowerCase().contains(query),
                )
                .take(40)
                .toList();

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              '어느 학교에\n다니고 있나요?',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                height: 1.35,
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              '학교 검색',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 6),
            TextField(
              key: const Key('signup-univ-search'),
              controller: _univSearchCtrl,
              decoration: const InputDecoration(
                hintText: '학교명·지역 검색 (univs.csv)',
                prefixIcon: Icon(Icons.search, size: 18),
              ),
              onChanged: (_) => setState(() {}),
            ),
            const SizedBox(height: 6),
            const Text(
              '학교명과 캠퍼스를 함께 확인해 주세요.',
              style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 10),
            Container(
              height: 180,
              decoration: BoxDecoration(
                border: Border.all(color: AppColors.border),
                borderRadius: BorderRadius.circular(8),
              ),
              child: widget.demoState.assetsLoading
                  ? const Center(child: CircularProgressIndicator())
                  : ListView.separated(
                      itemCount: filtered.length,
                      separatorBuilder: (_, _) => const Divider(height: 1),
                      itemBuilder: (context, idx) {
                        final item = filtered[idx];
                        final selected = _selectedCampus?.key == item.key;
                        return ListTile(
                          dense: true,
                          selected: selected,
                          selectedTileColor: AppColors.surfaceMuted,
                          leading: Icon(
                            selected
                                ? Icons.radio_button_checked
                                : Icons.radio_button_off,
                            size: 18,
                            color: AppColors.primary,
                          ),
                          title: Text(
                            item.displayLabel,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight:
                                  selected ? FontWeight.w700 : FontWeight.w500,
                            ),
                          ),
                          subtitle: Text(
                            '학과 ${item.departments.length}개',
                            style: const TextStyle(fontSize: 11),
                          ),
                          onTap: () {
                            setState(() {
                              if (_selectedCampus?.key != item.key) {
                                _selectedCampus = item;
                                _selectedDepartment = null;
                              }
                            });
                          },
                        );
                      },
                    ),
            ),
            const SizedBox(height: 12),
            if (_selectedCampus != null) ...[
              DropdownButtonFormField<String>(
                key: ValueKey(_selectedCampus!.key),
                initialValue: _selectedDepartment,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: '학과 선택 (${_selectedCampus!.departments.length}개)',
                ),
                items: _selectedCampus!.departments
                    .map(
                      (d) => DropdownMenuItem(
                        value: d,
                        child: Text(d, overflow: TextOverflow.ellipsis),
                      ),
                    )
                    .toList(),
                onChanged: (v) => setState(() => _selectedDepartment = v),
              ),
              const SizedBox(height: 8),
            ],
            const Text(
              '선택한 캠퍼스를 기준으로 팀원을 추천해요.',
              style: TextStyle(fontSize: 11, color: AppColors.textMuted),
            ),
          ],
        );

      case 4:
        final grades = [
          (1, '1학년'),
          (2, '2학년'),
          (3, '3학년'),
          (4, '4학년'),
          (5, '5학년 이상 / 대학원'),
        ];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '현재 학년을\n알려 주세요',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                height: 1.35,
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              '학년 · 1개 선택',
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 8),
            for (final (val, label) in grades) ...[
              _RadioOptionBox(
                label: label,
                selected: _grade == val,
                onTap: () => setState(() => _grade = val),
              ),
              const SizedBox(height: 8),
            ],
          ],
        );

      case 5:
        const statuses = ['재학', '휴학', '졸업', '졸업 예정'];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '현재 학적 상태를\n알려 주세요',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                height: 1.35,
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              '학적 상태 · 1개 선택',
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 8),
            for (final s in statuses) ...[
              _RadioOptionBox(
                label: s,
                selected: _academicStatus == s,
                onTap: () => setState(() => _academicStatus = s),
              ),
              const SizedBox(height: 8),
            ],
            const SizedBox(height: 4),
            const Text(
              '학적 정보는 마이페이지에서 수정할 수 있어요.',
              style: TextStyle(fontSize: 11, color: AppColors.textMuted),
            ),
          ],
        );

      case 6:
        const roles = [
          '서비스 / 비즈니스 기획자',
          'UI/UX 디자이너',
          '프론트엔드 개발자',
          '백엔드 개발자',
          'AI / 데이터 분석',
          '마케팅 / 콘텐츠',
        ];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '어떤 분야에\n자신 있나요?',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                height: 1.35,
              ),
            ),
            const SizedBox(height: 16),
            for (final r in roles) ...[
              _RadioOptionBox(
                label: r,
                selected: _primaryRole == r,
                onTap: () => setState(() => _primaryRole = r),
              ),
              const SizedBox(height: 8),
            ],
            const Text(
              '역할별 상세 업무를 확인하고 선택하세요.',
              style: TextStyle(fontSize: 11, color: AppColors.textMuted),
            ),
          ],
        );

      case 7:
        final nick = _nicknameCtrl.text.trim().isEmpty
            ? '모으는사람'
            : _nicknameCtrl.text.trim();
        final schoolLabel = _selectedCampus?.universityName ?? '대학교';
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '어떤 이름으로\n불러드릴까요?',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                height: 1.35,
              ),
            ),
            const SizedBox(height: 18),
            const Text(
              '닉네임',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 6),
            TextField(
              key: const Key('signup-nickname-field'),
              controller: _nicknameCtrl,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(hintText: '모으는사람'),
            ),
            const SizedBox(height: 6),
            const Text(
              '2~12자 이내로 입력해 주세요.',
              style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 14),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: AppColors.surfaceMuted,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppColors.borderLight),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    '프로필에는 이렇게 보여요',
                    style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    nick,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '$schoolLabel · $_grade학년 · $_primaryRole',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        );

      case 8:
        final allAgreed = _agreeService && _agreePrivacy && _agreeMarketing;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '시작 전,\n동의해 주세요',
              style: TextStyle(
                fontSize: 22,
                fontWeight: FontWeight.w800,
                height: 1.35,
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              '서비스 이용을 위한 동의',
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 8),
            Container(
              decoration: BoxDecoration(
                border: Border.all(color: AppColors.primary),
                borderRadius: BorderRadius.circular(8),
              ),
              child: CheckboxListTile(
                dense: true,
                value: allAgreed,
                onChanged: (v) {
                  final next = v ?? false;
                  setState(() {
                    _agreeService = next;
                    _agreePrivacy = next;
                    _agreeMarketing = next;
                  });
                },
                title: const Text(
                  '전체 동의',
                  style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                ),
                controlAffinity: ListTileControlAffinity.leading,
              ),
            ),
            const SizedBox(height: 8),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              value: _agreeService,
              onChanged: (v) => setState(() => _agreeService = v ?? false),
              controlAffinity: ListTileControlAffinity.leading,
              title: const Text('[필수] 서비스 이용약관', style: TextStyle(fontSize: 13)),
            ),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              value: _agreePrivacy,
              onChanged: (v) => setState(() => _agreePrivacy = v ?? false),
              controlAffinity: ListTileControlAffinity.leading,
              title: const Text(
                '[필수] 개인정보 수집·이용',
                style: TextStyle(fontSize: 13),
              ),
            ),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              dense: true,
              value: _agreeMarketing,
              onChanged: (v) => setState(() => _agreeMarketing = v ?? false),
              controlAffinity: ListTileControlAffinity.leading,
              title: const Text(
                '[선택] 매칭·프로젝트 알림',
                style: TextStyle(fontSize: 13),
              ),
            ),
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.surfaceMuted,
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '가입 후 홈으로 이동해요',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                  ),
                  SizedBox(height: 2),
                  Text(
                    '홈·매칭·커뮤니티·일정·할 일·마이페이지는 가입 이후 하단바에서 이용할 수 있어요.',
                    style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
                  ),
                ],
              ),
            ),
          ],
        );

      default:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Center(
              child: Icon(
                Icons.check_circle_outline,
                size: 48,
                color: AppColors.primary,
              ),
            ),
            const SizedBox(height: 12),
            const Text(
              '회원가입 시연이 완료되었습니다',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            const Text(
              '시연용 UI 흐름이므로 실제 계정이 생성되거나 서버 토큰·점수가 발급되지 않습니다.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            ),
            const SizedBox(height: 16),
            InfoKeyValueRow(label: '이메일', value: _emailCtrl.text.trim()),
            InfoKeyValueRow(label: '닉네임', value: _nicknameCtrl.text.trim()),
            InfoKeyValueRow(
              label: '학교',
              value: _selectedCampus?.displayLabel ?? '-',
            ),
            InfoKeyValueRow(label: '학과', value: _selectedDepartment ?? '-'),
            InfoKeyValueRow(
              label: '학년/학적',
              value: '$_grade학년 · $_academicStatus',
            ),
            InfoKeyValueRow(label: '전문 분야', value: _primaryRole),
            InfoKeyValueRow(label: '선택 증빙', value: _selectedFileName ?? '-'),
            const SizedBox(height: 18),
            FilledButton(
              key: const Key('signup-go-login-button'),
              onPressed: widget.onGoToLogin,
              child: const Text('테스트 계정 이메일 로그인으로 이동'),
            ),
          ],
        );
    }
  }
}

class _RadioOptionBox extends StatelessWidget {
  const _RadioOptionBox({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        decoration: BoxDecoration(
          color: selected ? AppColors.surfaceMuted : AppColors.surface,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: selected ? AppColors.primary : AppColors.border,
            width: selected ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            Icon(
              selected ? Icons.radio_button_checked : Icons.radio_button_off,
              size: 18,
              color: selected ? AppColors.primary : AppColors.textMuted,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
