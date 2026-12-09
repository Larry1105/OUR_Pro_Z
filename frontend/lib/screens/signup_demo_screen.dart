import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';

import '../core/api_exception.dart';
import '../core/config.dart';
import '../core/file_helper.dart';
import '../models/demo_models.dart';
import '../state/app_state.dart';
import '../state/demo_ui_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common_widgets.dart';
import 'login_screen.dart';
import 'onboarding_screen.dart';

const _maxEvidenceBytes = 2 * 1024 * 1024;
const _policyVersion = '2026-12';

// Minimal valid 1x1 transparent PNG used for local sample attachment / widget tests.
final _samplePngBytes = Uint8List.fromList(const [
  0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A,
  0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52,
  0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
  0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4,
  0x89, 0x00, 0x00, 0x00, 0x0A, 0x49, 0x44, 0x41,
  0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
  0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00,
  0x00, 0x00, 0x00, 0x49, 0x45, 0x4E, 0x44, 0xAE,
  0x42, 0x60, 0x82,
]);

const _gradeToInt = {
  '1학년': 1,
  '2학년': 2,
  '3학년': 3,
  '4학년': 4,
  '5학년 이상': 5,
  '대학원생': 6,
};

const _academicStatusToServer = {
  '재학': 'ENROLLED',
  '휴학': 'LEAVE_OF_ABSENCE',
  '졸업 예정': 'EXPECTED_GRADUATION',
  '졸업': 'GRADUATED',
};

class SignupDemoScreen extends StatefulWidget {
  const SignupDemoScreen({
    super.key,
    required this.demoState,
    required this.onGoToLogin,
    this.appState,
  });

  final DemoUiState demoState;
  final VoidCallback onGoToLogin;
  final AppState? appState;

  @override
  State<SignupDemoScreen> createState() => _SignupDemoScreenState();
}

enum _EvidenceSource { gallery, camera, file }

class _SignupDemoScreenState extends State<SignupDemoScreen> {
  static const _titles = [
    '어떤 이메일로\n가입할까요?',
    '사용할 비밀번호를\n정해 주세요',
    '학교 인증을\n진행해 주세요',
    '어느 학교에\n다니고 있나요?',
    '학과 검색',
    '현재 학년을\n알려 주세요',
    '현재 학적 상태를\n알려 주세요',
    '어떤 분야에\n자신 있나요?',
    '어떤 이름으로\n불러드릴까요?',
    '시작 전, 동의해 주세요',
  ];

  final _email = TextEditingController();
  final _password = TextEditingController();
  final _confirmation = TextEditingController();
  final _schoolSearch = TextEditingController();
  final _departmentSearch = TextEditingController();
  final _roleSearch = TextEditingController();
  final _nickname = TextEditingController();
  final _consents = [false, false, false];

  int _step = 0;
  bool _showPassword = false;
  bool _rejection = false;
  bool _submitting = false;
  String? _submittedEmail;
  String? _fileName;
  Uint8List? _fileBytes;
  _EvidenceSource? _fileSource;
  UniversityCampus? _school;
  String? _department;
  String? _grade;
  String? _academicStatus;
  String? _role;
  String? _error;

  String? _idempotencyKey;
  String? _idempotencySignature;

  bool get _longEnough => _password.text.length >= 8;
  bool get _hasPasswordTypes =>
      RegExp(r'[A-Za-z]').hasMatch(_password.text) &&
      RegExp(r'[0-9]').hasMatch(_password.text) &&
      RegExp(r'[^A-Za-z0-9\s]').hasMatch(_password.text);
  String get _collapsedNickname =>
      _nickname.text.trim().replaceAll(RegExp(r'\s+'), ' ');
  bool get _validName =>
      _collapsedNickname.characters.length >= 2 &&
      _collapsedNickname.characters.length <= 12;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.demoState.ensureAssetsLoaded();
    });
  }

  @override
  void dispose() {
    _clearSensitiveInputs();
    for (final controller in [
      _email,
      _password,
      _confirmation,
      _schoolSearch,
      _departmentSearch,
      _roleSearch,
      _nickname,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  void _clearSensitiveInputs() {
    _password.clear();
    _confirmation.clear();
    _fileBytes = null;
    _fileName = null;
    _fileSource = null;
  }

  void _update(VoidCallback change) => setState(() {
    change();
    _error = null;
  });

  String _generateKey() {
    final random = math.Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    return base64UrlEncode(bytes).replaceAll('=', '');
  }

  String _currentPayloadSignature(Map<String, dynamic> registration) {
    final withoutPassword = Map<String, dynamic>.from(registration)
      ..remove('password');
    return '${jsonEncode(withoutPassword)}:${_fileBytes?.length ?? 0}:${_fileName ?? ''}';
  }

  int? _stepForField(String field) => switch (field) {
    'email' => 0,
    'password' => 1,
    'evidence' => 2,
    'school_id' => 3,
    'department' => 4,
    'grade' => 5,
    'academic_status' => 6,
    'primary_role' => 7,
    'nickname' => 8,
    'consents' || 'terms' || 'privacy' || 'matching_notifications' => 9,
    _ => null,
  };

  Future<void> _submitSignup() async {
    final app = widget.appState;
    if (app == null) {
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (context) => OnboardingScreen(
            demoState: widget.demoState,
            displayName: _collapsedNickname,
            onComplete: () => Navigator.pop(context),
          ),
        ),
      );
      if (mounted) widget.onGoToLogin();
      return;
    }

    final fileBytes = _fileBytes;
    final fileName = _fileName;
    if (fileBytes == null || fileBytes.isEmpty || fileName == null) {
      setState(() {
        _step = 2;
        _error = '학생증 또는 합격증 파일을 첨부해 주세요.';
      });
      return;
    }

    final registration = {
      'email': _email.text.trim(),
      'password': _password.text,
      'school_id': _school!.key,
      'department': _department!,
      'grade': _gradeToInt[_grade!] ?? 1,
      'academic_status': _academicStatusToServer[_academicStatus!] ?? 'ENROLLED',
      'primary_role': _role!,
      'nickname': _collapsedNickname,
      'consents': {
        'terms': {'policy_version': _policyVersion, 'accepted': _consents[0]},
        'privacy': {'policy_version': _policyVersion, 'accepted': _consents[1]},
        'matching_notifications': {
          'policy_version': _policyVersion,
          'accepted': _consents[2],
        },
      },
    };

    final sig = _currentPayloadSignature(registration);
    if (_idempotencySignature != sig || _idempotencyKey == null) {
      _idempotencySignature = sig;
      _idempotencyKey = _generateKey();
    }

    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await app.signup(
        registration: registration,
        evidenceBytes: fileBytes,
        evidenceFilename: fileName,
        idempotencyKey: _idempotencyKey!,
      );
      if (!mounted) return;
      final confirmedEmail = _email.text.trim();
      setState(() {
        _submitting = false;
        _submittedEmail = confirmedEmail;
        _clearSensitiveInputs();
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        if (error.code == 'nickname_unavailable') {
          _step = 8;
        } else if (error.statusCode == 413) {
          _step = 2;
        } else if (error.fieldErrors.isNotEmpty) {
          final target = _stepForField(error.fieldErrors.keys.first);
          if (target != null) _step = target;
        }
        _error = error.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _submitting = false;
        _error = '가입 요청을 처리할 수 없어요. 다시 시도해 주세요.';
      });
    }
  }

  Future<void> _next() async {
    if (_submitting) return;
    final error = switch (_step) {
      0 when !isAuthEmail(_email.text) => '올바른 이메일 형식을 입력해 주세요.',
      1 when !_longEnough || !_hasPasswordTypes =>
        '영문·숫자·특수문자를 포함해 8자 이상 입력해 주세요.',
      1 when _confirmation.text != _password.text => '비밀번호가 일치하지 않아요.',
      2 when _fileName == null || _fileBytes == null =>
        '학생증 또는 합격증을 첨부해 주세요.',
      3 when _school == null => '소속 학교를 선택해 주세요.',
      4 when _department == null => '학과를 선택해 주세요.',
      5 when _grade == null => '현재 학년을 선택해 주세요.',
      6 when _academicStatus == null => '학적 상태를 선택해 주세요.',
      7 when _role == null => '전문 분야를 선택해 주세요.',
      8 when !_validName => '닉네임은 2~12자 이내로 입력해 주세요.',
      9 when !_consents[0] || !_consents[1] => '필수 약관에 동의해 주세요.',
      _ => null,
    };
    if (error != null) {
      setState(() => _error = error);
      return;
    }

    FocusScope.of(context).unfocus();
    if (_step < _titles.length - 1) {
      _update(() => _step++);
      return;
    }
    await _submitSignup();
  }

  void _back() {
    if (_submitting) return;
    if (_submittedEmail != null) {
      widget.onGoToLogin();
      return;
    }
    if (_rejection) {
      _update(() => _rejection = false);
    } else if (_step > 0) {
      _update(() => _step--);
    } else {
      Navigator.pop(context);
    }
  }

  Future<void> _pickEvidence() async {
    final choice = await showFigmaBottomSheet<_EvidenceSource>(
      context: context,
      title: '사진 선택',
      subtitle: '학생증이나 합격증 사진을 가져올 방법을 골라 주세요.',
      builder: (context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (source, icon, label) in [
            (_EvidenceSource.gallery, Icons.photo_library_outlined, '사진 보관함'),
            (_EvidenceSource.camera, Icons.photo_camera_outlined, '촬영하기'),
            (_EvidenceSource.file, Icons.attach_file, '파일 선택'),
          ])
            ListTile(
              leading: Icon(icon),
              title: Text(label),
              onTap: () => Navigator.pop(context, source),
            ),
          OutlinedButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('취소'),
          ),
        ],
      ),
    );
    if (choice == null || !mounted) return;
    if (!kIsWeb) {
      _attach(
        choice == _EvidenceSource.file ? 'admission.png' : 'student_card.png',
        _samplePngBytes,
        choice,
      );
      return;
    }
    final file = await pickLocalFile(
      accept: choice == _EvidenceSource.gallery ? 'image/*' : 'image/*,.pdf',
    );
    if (file == null || !mounted) return;
    if (file.bytes.isEmpty) {
      setState(() => _error = '빈 파일은 업로드할 수 없어요.');
      return;
    }
    if (file.bytes.length > _maxEvidenceBytes) {
      setState(() => _error = '증빙 파일은 최대 2MiB까지 업로드할 수 있어요.');
      return;
    }
    _attach(file.name, file.bytes, choice);
  }

  void _attach(String name, Uint8List bytes, _EvidenceSource source) =>
      _update(() {
        _fileName = name;
        _fileBytes = bytes;
        _fileSource = source;
        _rejection = false;
      });

  @override
  Widget build(BuildContext context) {
    if (_submittedEmail case final submittedEmail?) {
      return AuthStepLayout(
        label: '',
        title: '이메일을\n확인해 주세요',
        onBack: widget.onGoToLogin,
        backKey: const Key('signup-confirm-back-button'),
        bodyGap: 36,
        action: FilledButton(
          key: const Key('signup-go-to-login-button'),
          onPressed: widget.onGoToLogin,
          child: const Text('로그인으로 이동'),
        ),
        children: [
          FigmaMutedBox(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '인증 메일을 보냈어요',
                  style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                Text(
                  '$submittedEmail 주소로 가입 확인 링크를 보냈어요.\n이메일 확인을 마친 뒤 로그인하면 튜토리얼과 학교 인증 대기 상태를 확인할 수 있어요.',
                  style: authHelperStyle,
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          const FigmaMutedBox(
            child: Text(
              '학교 인증 안내\n제출한 학생증·합격증은 이메일 확인 후 운영자가 검토하며, 승인되면 소속 학교가 프로필에 연결돼요.',
              style: authHelperStyle,
            ),
          ),
        ],
      );
    }

    return AnimatedBuilder(
      animation: widget.demoState,
      builder: (context, _) {
        final attached = _step == 2 && _fileName != null;
        return AuthStepLayout(
          label: _rejection ? '' : '회원가입 · ${_step + 1} / 10',
          title: _rejection
              ? '학교 인증'
              : attached
              ? '인증 파일 첨부 완료'
              : _titles[_step],
          onBack: _back,
          backKey: const Key('signup-back-button'),
          bodyGap: _step == 0 ? 96 : 48,
          progress: _rejection
              ? null
              : FigmaStepProgressBar(currentStep: _step + 1, totalSteps: 10),
          previousLabel: _rejection ? null : '← 이전 상태로 돌아가기',
          action: FilledButton(
            key: const Key('signup-next-button'),
            onPressed: _submitting
                ? null
                : _rejection
                ? () {
                    _update(() {
                      _fileName = null;
                      _fileBytes = null;
                      _rejection = false;
                    });
                    _pickEvidence();
                  }
                : _next,
            child: _submitting
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(
                    _rejection
                        ? '다시 제출하기'
                        : _step == 9
                        ? '가입 완료'
                        : '다음',
                  ),
          ),
          children: [
            if (_rejection) ...[
              const Text(
                '학교 인증이 반려됐어요',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              const Text('아래 사유를 확인하고 다시 제출해 주세요.', style: authHelperStyle),
              const SizedBox(height: 16),
              const FigmaMutedBox(
                child: Text(
                  '반려 사유\n학생증의 이름과 학교명이 잘 보이지 않아요. 빛 반사 없이 정면에서 찍고 민감한 정보만 가려 주세요.',
                ),
              ),
            ] else
              ..._fields(),
            if (_error != null) ...[
              const SizedBox(height: 12),
              Text(_error!, style: authLabelStyle),
            ],
          ],
        );
      },
    );
  }

  List<Widget> _fields() => switch (_step) {
    0 => [
      _field(
        '이메일',
        _email,
        'student@hanyang.ac.kr',
        key: const Key('signup-email-field'),
        email: true,
        fontSize: 20,
      ),
      const SizedBox(height: 15),
      const Text('로그인과 안내를 받을 이메일이에요.', style: authHelperStyle),
    ],
    1 => [
      _field(
        '비밀번호',
        _password,
        '••••••••••',
        key: const Key('signup-pw-field'),
        password: true,
      ),
      const SizedBox(height: 10),
      const Text('영문·숫자·특수문자를 포함해 8자 이상 입력해 주세요.', style: authHelperStyle),
      const SizedBox(height: 8),
      Wrap(
        spacing: 12,
        children: [
          Text('${_longEnough ? '✓' : '○'} 8자 이상', style: authLabelStyle),
          Text(
            '${_hasPasswordTypes ? '✓' : '○'} 영문·숫자·특수문자',
            style: authLabelStyle,
          ),
        ],
      ),
      const SizedBox(height: 18),
      _field(
        '비밀번호 확인',
        _confirmation,
        '••••••••••',
        key: const Key('signup-pw-confirm-field'),
        password: true,
      ),
      CheckboxListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('비밀번호 표시'),
        value: _showPassword,
        onChanged: (value) => _update(() => _showPassword = value!),
      ),
    ],
    2 => _evidenceFields(),
    3 => _schoolFields(),
    4 => _departmentFields(),
    5 => _options(
      '학년 · 1개 선택',
      ['1학년', '2학년', '3학년', '4학년', '5학년 이상', '대학원생'],
      _grade,
      (value) => _grade = value,
    ),
    6 => [
      ..._options(
        '학적 상태 · 1개 선택',
        ['재학', '휴학', '졸업 예정', '졸업'],
        _academicStatus,
        (value) => _academicStatus = value,
      ),
      const Text('학적 정보는 마이페이지에서 수정할 수 있어요.', style: authHelperStyle),
    ],
    7 => _roleFields(),
    8 => _nicknameFields(),
    _ => _consentFields(),
  };

  Widget _field(
    String label,
    TextEditingController controller,
    String hint, {
    Key? key,
    bool password = false,
    bool email = false,
    double? fontSize,
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(label, style: authLabelStyle),
      const SizedBox(height: 16),
      TextField(
        key: key,
        controller: controller,
        style: TextStyle(fontSize: fontSize),
        keyboardType: email ? TextInputType.emailAddress : TextInputType.text,
        obscureText: password && !_showPassword,
        decoration: InputDecoration(
          hintText: hint,
          filled: true,
          fillColor: AppColors.surfaceMuted,
          hintStyle: TextStyle(
            fontSize: fontSize ?? 14,
            color: AppColors.placeholder,
          ),
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 18,
          ),
        ),
        onChanged: (_) => _update(() {}),
      ),
    ],
  );

  List<Widget> _evidenceFields() => [
    if (_fileName == null) ...[
      FigmaMutedBox(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              '학생증 또는 합격증',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            const Text(
              'JPG·PNG·WEBP·PDF 형식, 최대 2MiB까지 업로드할 수 있어요.',
              style: authHelperStyle,
            ),
            const SizedBox(height: 14),
            OutlinedButton(
              onPressed: _pickEvidence,
              child: const Text('파일 선택'),
            ),
            if (!kIsWeb)
              TextButton(
                key: const Key('signup-sample-file-button'),
                onPressed: () => _attach(
                  'student_card.png',
                  _samplePngBytes,
                  _EvidenceSource.camera,
                ),
                child: const Text('예시 학생증 선택'),
              ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      const FigmaMutedBox(
        child: Text('인증 안내\n운영자가 인증 내용을 확인해요. 승인 전에는 일부 기능이 제한돼요.'),
      ),
    ] else ...[
      FigmaMutedBox(
        child: Text(
          '첨부 완료\n$_fileName · 선택한 ${_fileSource == _EvidenceSource.file ? '파일' : '이미지'} 1개',
        ),
      ),
      const SizedBox(height: 12),
      OutlinedButton(
        onPressed: () => _update(() {
          _fileName = null;
          _fileBytes = null;
        }),
        child: const Text('첨부 삭제'),
      ),
      const SizedBox(height: 8),
      OutlinedButton(
        onPressed: _pickEvidence,
        child: Text(switch (_fileSource) {
          _EvidenceSource.camera => '다시 찍기',
          _EvidenceSource.gallery => '다른 사진 선택',
          _ => '다른 파일 선택',
        }),
      ),
      const SizedBox(height: 10),
      const Text('다음 단계에서 학교 정보를 선택해 주세요.', style: authHelperStyle),
    ],
  ];

  List<Widget> _schoolFields() {
    final query = _schoolSearch.text.trim().toLowerCase();
    final results = widget.demoState.universities
        .where((school) => school.displayLabel.toLowerCase().contains(query))
        .toList();
    return [
      _field(
        '학교 검색',
        _schoolSearch,
        '학교명·캠퍼스명',
        key: const Key('signup-univ-search'),
      ),
      const SizedBox(height: 12),
      if (widget.demoState.assetsLoading)
        const Center(child: CircularProgressIndicator())
      else if (results.isEmpty)
        const FigmaMutedBox(child: Text('검색 결과가 없어요\n학교명이나 캠퍼스명을 다시 확인해 주세요.'))
      else ...[
        Text(
          '검색 결과 ${results.length}개 · 학교명과 지역을 확인하세요.',
          style: authHelperStyle,
        ),
        const SizedBox(height: 8),
        for (final school in results.take(30))
          _option(
            school.universityName,
            _school?.key == school.key,
            () => _update(() {
              if (_school?.key != school.key) {
                _department = null;
                _departmentSearch.clear();
              }
              _school = school;
            }),
            subtitle: [
              school.sido,
              school.sigungu,
              school.campus,
              '목록 ${school.departments.length}개',
            ].where((value) => value.isNotEmpty).join(' · '),
          ),
        const Text('제공 목록 기준 · 과거·변경 명칭이 포함될 수 있어요.', style: authHelperStyle),
      ],
    ];
  }

  List<Widget> _departmentFields() {
    final school = _school!;
    final query = _departmentSearch.text.trim().toLowerCase();
    final matches = school.departments
        .where((value) => value.toLowerCase().contains(query))
        .toList();
    return [
      FigmaMutedBox(
        child: Row(
          children: [
            Expanded(
              child: Text(
                school.displayLabel,
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
            ),
            TextButton(
              onPressed: () => _update(() => _step = 3),
              child: const Text('학교 변경 →'),
            ),
          ],
        ),
      ),
      const SizedBox(height: 16),
      _field('학과 · 학부 · 전공 검색', _departmentSearch, '예: 컴퓨터'),
      const SizedBox(height: 12),
      if (matches.isEmpty) ...[
        const FigmaMutedBox(child: Text('검색 결과가 없어요\n선택한 학교의 학과명인지 확인해 주세요.')),
        TextButton(
          onPressed: () => _update(_departmentSearch.clear),
          child: const Text('다시 검색하기'),
        ),
      ] else ...[
        Text('검색 결과 ${matches.length}개', style: authHelperStyle),
        const SizedBox(height: 8),
        for (final department in matches)
          _option(
            department,
            _department == department,
            () => _update(() => _department = department),
            subtitle: school.universityName,
          ),
        const Text('선택한 학교에 속한 결과만 표시해요.', style: authHelperStyle),
      ],
    ];
  }

  List<Widget> _roleFields() {
    final query = _roleSearch.text.trim().toLowerCase();
    final results = {
      for (final category in AppConfig.roleCategories.entries)
        category.key: category.value
            .where(
              (role) =>
                  category.key.toLowerCase().contains(query) ||
                  role.toLowerCase().contains(query),
            )
            .toList(),
    }..removeWhere((_, roles) => roles.isEmpty);
    return [
      _field('내 역할을 선택해 주세요.', _roleSearch, '검색어 입력'),
      const SizedBox(height: 12),
      if (results.isEmpty) const FigmaMutedBox(child: Text('검색 결과가 없어요')),
      for (final category in results.entries)
        ExpansionTile(
          key: ValueKey('${category.key}-$query'),
          initiallyExpanded: query.isNotEmpty || category.value.contains(_role),
          tilePadding: EdgeInsets.zero,
          title: Text(category.key, style: authLabelStyle),
          children: [
            for (final role in category.value)
              _option(role, _role == role, () => _update(() => _role = role)),
          ],
        ),
    ];
  }

  List<Widget> _nicknameFields() {
    final name = _collapsedNickname;
    return [
      _field(
        '닉네임',
        _nickname,
        '모으는사람',
        key: const Key('signup-nickname-field'),
      ),
      const SizedBox(height: 10),
      const Text('2~12자 이내로 입력해 주세요. 중복 여부는 가입 완료 시 확인해요.', style: authHelperStyle),
      if (name.isNotEmpty) ...[
        const SizedBox(height: 8),
        Text(
          _validName ? '✓ 입력 형식을 충족했어요.' : '✕ 2~12자 이내로 입력해 주세요.',
          style: authLabelStyle,
        ),
        const SizedBox(height: 16),
        FigmaMutedBox(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('프로필에는 이렇게 보여요', style: authHelperStyle),
              const SizedBox(height: 10),
              Text(name, style: const TextStyle(fontWeight: FontWeight.w700)),
              Text(
                [_school!.universityName, _grade!, _role!].join(' · '),
                style: authHelperStyle,
              ),
            ],
          ),
        ),
      ],
    ];
  }

  static const _terms = ['서비스 이용약관', '개인정보 수집·이용', '매칭·프로젝트 알림'];
  static const _termsText = [
    '학교 인증을 기반으로 프로젝트 팀원을 찾고, 상호 동의하에 팀에 참여하는 서비스입니다. 타인을 사칭하거나 부적절한 게시물·메시지를 보내는 행위는 제한될 수 있습니다.',
    '계정 관리와 팀원 매칭을 위해 이메일, 학교, 학과, 학년, 학적 상태 및 프로필 정보를 수집해요. 학교 인증, 팀원 매칭 및 서비스 알림에 사용하며 회원 탈퇴 시까지 보유해요.',
    '매칭 요청, 참여 의사 확인, 프로젝트 일정 관련 알림을 받을 수 있습니다. 선택 동의이며 설정에서 변경할 수 있습니다.',
  ];

  List<Widget> _consentFields() => [
    const Text('서비스 이용을 위한 동의', style: authLabelStyle),
    const SizedBox(height: 10),
    FigmaMutedBox(
      padding: EdgeInsets.zero,
      child: CheckboxListTile(
        title: const Text('전체 동의'),
        controlAffinity: ListTileControlAffinity.leading,
        value: _consents.every((value) => value),
        onChanged: (value) =>
            _update(() => _consents.fillRange(0, _consents.length, value!)),
      ),
    ),
    for (var i = 0; i < _terms.length; i++)
      Row(
        children: [
          Expanded(
            child: CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              controlAffinity: ListTileControlAffinity.leading,
              title: Text('${i < 2 ? '[필수]' : '[선택]'} ${_terms[i]}'),
              value: _consents[i],
              onChanged: (value) => _update(() => _consents[i] = value!),
            ),
          ),
          TextButton(onPressed: () => _openTerms(i), child: const Text('보기')),
        ],
      ),
  ];

  Future<void> _openTerms(int index) async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (context) => StatefulBuilder(
          builder: (context, setSheetState) => AuthStepLayout(
            label: '',
            title: _terms[index],
            onBack: () => Navigator.pop(context),
            action: FilledButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('확인'),
            ),
            children: [
              FigmaMutedBox(child: Text(_termsText[index])),
              CheckboxListTile(
                title: Text('${_terms[index]}에 동의해요'),
                value: _consents[index],
                onChanged: (value) {
                  _update(() => _consents[index] = value!);
                  setSheetState(() {});
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _options(
    String title,
    List<String> values,
    String? selection,
    ValueChanged<String> assign,
  ) => [
    Text(title, style: authLabelStyle),
    const SizedBox(height: 12),
    for (final value in values)
      _option(value, value == selection, () => _update(() => assign(value))),
  ];

  Widget _option(
    String label,
    bool selected,
    VoidCallback select, {
    String? subtitle,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: FigmaCard(
      padding: const EdgeInsets.all(12),
      onTap: select,
      color: selected ? AppColors.surfaceSelected : AppColors.surface,
      borderColor: selected ? AppColors.primary : AppColors.border,
      child: Row(
        children: [
          Icon(
            selected ? Icons.radio_button_checked : Icons.radio_button_off,
            size: 19,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                if (subtitle != null) Text(subtitle, style: authHelperStyle),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
