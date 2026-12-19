import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../core/api_exception.dart';
import '../core/config.dart';
import '../core/file_helper.dart';
import '../models/demo_models.dart';
import '../state/app_state.dart';
import '../state/demo_ui_state.dart';
import '../theme/app_theme.dart';
import '../widgets/kinetic.dart';
import '../widgets/common_widgets.dart';
import '../widgets/university_logo.dart';
import 'login_screen.dart';
import 'onboarding_screen.dart';

const _maxEvidenceBytes = 2 * 1024 * 1024;
const _policyVersion = '2026-12';

// Minimal valid 1x1 transparent PNG used for local sample attachment / widget tests.
final _samplePngBytes = Uint8List.fromList(const [
  0x89,
  0x50,
  0x4E,
  0x47,
  0x0D,
  0x0A,
  0x1A,
  0x0A,
  0x00,
  0x00,
  0x00,
  0x0D,
  0x49,
  0x48,
  0x44,
  0x52,
  0x00,
  0x00,
  0x00,
  0x01,
  0x00,
  0x00,
  0x00,
  0x01,
  0x08,
  0x06,
  0x00,
  0x00,
  0x00,
  0x1F,
  0x15,
  0xC4,
  0x89,
  0x00,
  0x00,
  0x00,
  0x0A,
  0x49,
  0x44,
  0x41,
  0x54,
  0x78,
  0x9C,
  0x63,
  0x00,
  0x01,
  0x00,
  0x00,
  0x05,
  0x00,
  0x01,
  0x0D,
  0x0A,
  0x2D,
  0xB4,
  0x00,
  0x00,
  0x00,
  0x00,
  0x49,
  0x45,
  0x4E,
  0x44,
  0xAE,
  0x42,
  0x60,
  0x82,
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
    '사용할 비밀번호를\n설정해 주세요',
    '학교 인증을\n진행해 주세요',
    '어느 학교에\n다니고 있나요?',
    '학과 검색',
    '현재 학년을\n알려 주세요',
    '현재 학적 상태를\n알려 주세요',
    '어떤 분야에\n자신 있나요?',
    '닉네임을\n입력해 주세요',
    '시작 전,\n동의해 주세요',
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
  bool _nicknameUnavailable = false;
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
    _schoolSearch.addListener(_onSearchEdited);
    _departmentSearch.addListener(_onSearchEdited);
  }

  // 검색어를 입력하는 도중(한글 조합 중 포함)에는 '검색 결과 없음' 화면으로
  // 바꾸지 않는다. 입력이 잠시 멈춘 뒤 확정된 검색어로만 판단해 화면이
  // 결과 목록과 '결과 없음' 사이를 오가며 깜빡이지 않게 한다.
  Timer? _searchSettle;
  bool _schoolShowEmpty = false;
  bool _departmentShowEmpty = false;

  void _onSearchEdited() {
    _searchSettle?.cancel();
    _searchSettle = Timer(const Duration(milliseconds: 600), _settleSearch);
  }

  void _settleSearch() {
    if (!mounted) return;
    final composing = [_schoolSearch, _departmentSearch].any(
      (c) => c.value.composing.isValid && !c.value.composing.isCollapsed,
    );
    if (composing) {
      _onSearchEdited();
      return;
    }
    final schoolEmpty =
        _schoolSearch.text.trim().isNotEmpty && _schoolResults().isEmpty;
    final departmentEmpty =
        _departmentSearch.text.trim().isNotEmpty &&
        _departmentMatches().isEmpty;
    if (schoolEmpty != _schoolShowEmpty ||
        departmentEmpty != _departmentShowEmpty) {
      setState(() {
        _schoolShowEmpty = schoolEmpty;
        _departmentShowEmpty = departmentEmpty;
      });
    }
  }

  @override
  void dispose() {
    _searchSettle?.cancel();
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
      'academic_status':
          _academicStatusToServer[_academicStatus!] ?? 'ENROLLED',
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
          _nicknameUnavailable = true;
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
      2 when _fileName == null || _fileBytes == null => '학생증 또는 합격증을 첨부해 주세요.',
      3 when _school == null => '소속 학교를 선택해 주세요.',
      4 when _department == null => '학과를 선택해 주세요.',
      5 when _grade == null => '현재 학년을 선택해 주세요.',
      6 when _academicStatus == null => '학적 상태를 선택해 주세요.',
      7 when _role == null => '전문 분야를 선택해 주세요.',
      8 when !_validName => '닉네임은 2~12자 이내로 입력해 주세요.',
      9 when !_consents[0] || !_consents[1] => '필수 약관에 동의해 주세요.',
      _ => null,
    };
    if (_step == 3 && _school == null) {
      // 06-N 학교 미선택 (650:6120, section 15).
      await showP1Sheet(
        context,
        title: '학교를 선택하지 않았습니다',
        body: '검색 결과에서 다니는 학교를 선택해야\n다음 단계로 넘어갈 수 있어요.',
        bodyColor: AppColors.p1Text,
        primary: '학교 선택하기',
      );
      return;
    }
    if (error != null) {
      setState(() => _error = error);
      return;
    }

    FocusScope.of(context).unfocus();
    if (_step < _titles.length - 1) {
      _update(() {
        _nicknameUnavailable = false;
        _step++;
      });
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
    if (_nicknameUnavailable) {
      _update(() => _nicknameUnavailable = false);
    } else if (_rejection) {
      _update(() => _rejection = false);
    } else if (_step > 0) {
      _update(() => _step--);
    } else {
      Navigator.pop(context);
    }
  }

  /// `05-D 사진 선택 방법` (239:253): 363px white sheet, radius 32, grabber,
  /// three outlined options and a filled `취소`.
  Future<void> _pickEvidence() async {
    const optionStyle = TextStyle(
      fontSize: 15,
      fontWeight: FontWeight.w500,
      height: 1.5,
      color: AppColors.p1Text,
    );
    final choice = await showModalBottomSheet<_EvidenceSource>(
      context: context,
      barrierColor: const Color(0x9912141A),
      backgroundColor: AppColors.sheet,
      elevation: 0,
      constraints: const BoxConstraints(
        maxWidth: MobileViewportFrame.canvasWidth,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(32)),
      clipBehavior: Clip.antiAlias,
      builder: (sheetContext) => SizedBox(
        height: 363,
        child: Stack(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 20, 24, 34),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    '사진 선택',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      height: 1.5,
                      color: AppColors.p1Text,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    '학생증이나 합격증 사진을 가져올 방법을 골라 주세요.',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                      height: 1.5,
                      color: AppColors.p1TextSub,
                    ),
                  ),
                  for (final (source, label) in [
                    (_EvidenceSource.gallery, '사진 보관함'),
                    (_EvidenceSource.camera, '사진 촬영'),
                    (_EvidenceSource.file, '파일 선택'),
                  ]) ...[
                    const SizedBox(height: 4),
                    Material(
                      color: AppColors.iosFill,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: BorderSide.none,
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () => Navigator.pop(sheetContext, source),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 15,
                          ),
                          child: Text(
                            label,
                            textAlign: TextAlign.center,
                            style: optionStyle,
                          ),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 4),
                  Material(
                    color: AppColors.p1Fill,
                    borderRadius: BorderRadius.circular(14),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () => Navigator.pop(sheetContext),
                      child: const Padding(
                        padding: EdgeInsets.symmetric(vertical: 14),
                        child: Text(
                          '취소',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            height: 1.5,
                            color: AppColors.p1Text,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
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
                    color: AppColors.p1ProgressTrack,
                    borderRadius: BorderRadius.circular(3),
                  ),
                ),
              ),
            ),
          ],
        ),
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

  // ---------------------------------------------------------------------------
  // Page 1 styles shared by the signup frames (section 02).

  static const _sectionLabel = TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w700,
    height: 1.5,
    color: AppColors.p1Text,
  );
  static const _body13 = TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w500,
    height: 1.5,
    color: AppColors.p1Text,
  );
  static const _cardTitle14 = TextStyle(
    fontSize: 14,
    fontWeight: FontWeight.w700,
    height: 1.5,
    color: AppColors.p1Text,
  );

  /// Figma "leading-[normal]" for Noto Sans KR renders ≈1.2× (e.g. 13px → 16,
  /// 16px → 19 in 45:2102 / 45:2212); the bundled variable font's own metrics
  /// are taller, so the line height is pinned explicitly.
  static TextStyle _normal(
    double size, {
    FontWeight weight = FontWeight.w500,
    Color color = AppColors.p1Text,
  }) => TextStyle(
    fontSize: size,
    fontWeight: weight,
    height: (size * 1.2).roundToDouble() / size,
    color: color,
  );

  /// Selected search-result text (`288:556` / `288:557`), not in AppColors.
  static const _selectedResultText = Color(0xFF5B43A6);

  /// Disabled next button (`학교를 선택해 주세요` 45:200), not in AppColors.
  static const _disabledButtonBg = Color(0xFFEBEBF0);
  static const _disabledButtonText = Color(0xFF8E92A0);

  /// Role search box stroke and pill (`56:244` / `56:246`), not in AppColors.
  static const _roleSearchBorder = Color(0xFFA1A1A1);
  static const _roleSearchPill = Color(0xFFF1F1F5);

  /// Role summary box (`167:575`), not in AppColors.
  static const _roleBoxBg = Color(0xFFF5F5F5);
  static const _roleBoxBorder = Color(0xFFCCCCCC);

  /// Nickname status dot (`45:368`), not in AppColors.

  /// Figma per-screen step numbers (section 02). The app keeps its own flow
  /// order (email, password, evidence, school, …) while each screen shows the
  /// number printed on its Page 1 frame.
  static const _displayStep = [1, 2, 5, 3, 4, 6, 7, 8, 9, 10];

  ButtonStyle get _primaryLh15 => p1PrimaryButtonStyle.copyWith(
    padding: const WidgetStatePropertyAll(EdgeInsets.all(15)),
    textStyle: const WidgetStatePropertyAll(
      TextStyle(fontSize: 15, fontWeight: FontWeight.w700, height: 1.5),
    ),
  );

  ButtonStyle get _outlinedLh15 => p1OutlinedButtonStyle.copyWith(
    textStyle: const WidgetStatePropertyAll(
      TextStyle(fontSize: 15, fontWeight: FontWeight.w700, height: 1.5),
    ),
  );

  Widget _infoCard(
    String title,
    String body, {
    double titleHeight = 1.5,
    double bodyHeight = 1.5,
    Color bodyColor = AppColors.p1Text,
  }) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
      color: AppColors.p1Fill,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: _cardTitle14.copyWith(height: titleHeight)),
        const SizedBox(height: 8),
        Text(
          body,
          style: _body13.copyWith(height: bodyHeight, color: bodyColor),
        ),
      ],
    ),
  );

  final _schoolFieldKey = GlobalKey();
  final _departmentFieldKey = GlobalKey();
  final _nicknameFieldKey = GlobalKey();

  @override
  Widget build(BuildContext context) {
    if (_submittedEmail case final submittedEmail?) {
      // App-only confirmation screen (no Page 1 frame): correction-screen
      // layout with Page 1 tokens.
      return AuthStepLayout(
        label: '',
        title: '이메일 인증',
        onBack: widget.onGoToLogin,
        backKey: const Key('signup-confirm-back-button'),
        bodyGap: 12,
        bodyBottom: 12,
        action: FilledButton(
          key: const Key('signup-go-to-login-button'),
          style: _primaryLh15,
          onPressed: widget.onGoToLogin,
          child: const Text('이메일 인증하기'),
        ),
        children: [
          _infoCard(
            '이메일 인증 안내',
            '$submittedEmail 계정이 생성되었어요.\n테스트 모드에서는 인증 메일을 발송하지 않으며, 아래 버튼을 누르면 별도 이메일 인증 없이 바로 로그인으로 넘어가요.',
          ),
          const SizedBox(height: 14),
          _infoCard(
            '학교 인증 안내',
            '제출한 학생증·합격증은 운영자가 검토하며, 승인되면 소속 학교가 프로필에 연결돼요.',
          ),
        ],
      );
    }

    return AnimatedBuilder(
      animation: widget.demoState,
      builder: (context, _) {
        final attached = _step == 2 && _fileName != null;
        final schoolEmpty =
            _step == 3 &&
            !widget.demoState.assetsLoading &&
            _schoolShowEmpty &&
            _schoolSearch.text.trim().isNotEmpty;
        final departmentEmpty =
            _step == 4 &&
            _departmentShowEmpty &&
            _departmentSearch.text.trim().isNotEmpty;
        final nicknameTaken = _step == 8 && _nicknameUnavailable;
        final isCorrection =
            _rejection ||
            attached ||
            schoolEmpty ||
            departmentEmpty ||
            nicknameTaken;
        final needsSchool = _step == 3 && _school == null;
        final needsDepartment = _step == 4 && _department == null;
        final bodyGap = isCorrection
            ? 12.0
            : switch (_step) {
                0 => 62.0,
                4 => 12.0,
                8 => 10.0,
                _ => 24.0,
              };

        final Widget action;
        if (departmentEmpty) {
          action = Text(
            '학과를 찾은 뒤 선택해 주세요.',
            style: _normal(12, color: AppColors.p1TextSub),
          );
        } else if (schoolEmpty) {
          action = FilledButton(
            key: const Key('signup-next-button'),
            style: _primaryLh15,
            onPressed: () => _update(_schoolSearch.clear),
            child: const Text('건너뛰기'),
          );
        } else if (needsSchool || needsDepartment) {
          action = FilledButton(
            key: const Key('signup-next-button'),
            style: p1PrimaryButtonStyle.copyWith(
              backgroundBuilder: (context, states, child) =>
                  child ?? const SizedBox.shrink(),
              backgroundColor: const WidgetStatePropertyAll(_disabledButtonBg),
              foregroundColor: const WidgetStatePropertyAll(
                _disabledButtonText,
              ),
              overlayColor: const WidgetStatePropertyAll(Colors.transparent),
            ),
            onPressed: _submitting ? null : _next,
            child: Text(needsSchool ? '학교를 선택해 주세요' : '학과를 선택해 주세요'),
          );
        } else {
          action = FilledButton(
            key: const Key('signup-next-button'),
            style: isCorrection || _step == 4
                ? _primaryLh15
                : p1PrimaryButtonStyle,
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
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : Text(
                    _rejection
                        ? '다시 제출하기'
                        : _step == 9
                        ? '가입 완료'
                        : '다음',
                  ),
          );
        }

        final List<Widget> body;
        if (_rejection) {
          body = _rejectionFields();
        } else if (attached) {
          body = _attachedFields();
        } else if (schoolEmpty) {
          body = _schoolEmptyFields();
        } else if (departmentEmpty) {
          body = _departmentEmptyFields();
        } else if (nicknameTaken) {
          body = _nicknameTakenFields();
        } else {
          body = _fields();
        }

        return AuthStepLayout(
          label: isCorrection ? '' : '회원가입 · ${_displayStep[_step]} / 10',
          labelStyle: _step == 4 && !isCorrection
              ? const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  height: 1.5,
                  color: AppColors.p1Text,
                )
              : null,
          headerGap: _step == 4 && !isCorrection ? 14 : null,
          titleHeight: _step == 4 && !isCorrection ? 1.5 : null,
          title: _rejection
              ? '학교 인증'
              : attached
              ? '인증 파일 첨부 완료'
              : schoolEmpty
              ? '학교 검색 결과 없음'
              : departmentEmpty
              ? '학과 검색 결과 없음'
              : nicknameTaken
              ? '사용할 수 없는 닉네임'
              : _titles[_step],
          onBack: _back,
          backKey: const Key('signup-back-button'),
          bodyGap: bodyGap,
          bodyBottom: isCorrection || _step == 4 ? 12 : 0,
          bodyCentered: _rejection,
          progress: isCorrection || _step == 4
              ? null
              : FigmaStepProgressBar(
                  currentStep: _displayStep[_step],
                  totalSteps: 10,
                ),
          action: action,
          children: [
            ...body,
            if (_error != null && !nicknameTaken) ...[
              const SizedBox(height: 12),
              Text(_error!, style: _body13),
            ],
          ],
        );
      },
    );
  }

  /// `05-R 학교 인증 반려` (350:971).
  List<Widget> _rejectionFields() => [
    Center(
      child: Container(
        width: 104,
        height: 104,
        decoration: BoxDecoration(
          color: AppColors.p1Fill,
          borderRadius: BorderRadius.circular(52),
        ),
        alignment: Alignment.center,
        child: SvgPicture.asset(
          'assets/icons/alert_circle_rejected.svg',
          width: 46,
          height: 46,
        ),
      ),
    ),
    const SizedBox(height: 14),
    const Text(
      '학교 인증이 반려됐어요',
      textAlign: TextAlign.center,
      style: TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.w700,
        height: 1.5,
        color: AppColors.p1Text,
      ),
    ),
    const SizedBox(height: 14),
    const Text(
      '아래 사유를 확인하고 다시 제출해 주세요.',
      textAlign: TextAlign.center,
      style: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w500,
        height: 1.5,
        color: AppColors.p1TextSub,
      ),
    ),
    const SizedBox(height: 14),
    Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.p1Fill,
        borderRadius: BorderRadius.circular(8),
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('반려 사유', style: _sectionLabel),
          SizedBox(height: 6),
          Text(
            '학생증의 이름과 학교명이 잘 보이지 않아요.\n· 빛 반사 없이 정면에서 찍어 주세요.\n· 주민번호 등 민감한 정보만 가려 주세요.',
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              height: 1.5,
              color: AppColors.p1TextBody,
            ),
          ),
        ],
      ),
    ),
  ];

  /// `05-B` / `05-C` / `05-E 첨부 완료` (45:1287 / 45:3317 / 254:540).
  List<Widget> _attachedFields() {
    final isFile = _fileSource == _EvidenceSource.file;
    return [
      _infoCard('첨부 완료', '$_fileName\n선택한 ${isFile ? '파일' : '이미지'} 1개'),
      const SizedBox(height: 14),
      if (isFile) ...[
        const Text(
          '다음 단계에서 학교 정보를 선택해 주세요.\n인증 승인을 의미하지 않습니다.',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w500,
            height: 1.5,
            color: AppColors.p1Text,
          ),
        ),
        const SizedBox(height: 14),
      ],
      OutlinedButton(
        style: _outlinedLh15,
        onPressed: () => _update(() {
          _fileName = null;
          _fileBytes = null;
        }),
        child: const Text('첨부 삭제'),
      ),
      const SizedBox(height: 14),
      OutlinedButton(
        style: _outlinedLh15,
        onPressed: _pickEvidence,
        child: Text(switch (_fileSource) {
          _EvidenceSource.camera => '다시 찍기',
          _EvidenceSource.gallery => '다른 사진 선택',
          _ => '다른 파일 선택',
        }),
      ),
    ];
  }

  List<Widget> _fields() => switch (_step) {
    0 => [
      const Text('이메일', style: authLabelStyle),
      const SizedBox(height: 16),
      _stepTextField(
        _email,
        'student@hanyang.ac.kr',
        key: const Key('signup-email-field'),
        email: true,
      ),
      const SizedBox(height: 16),
      const Text('로그인과 안내를 받을 이메일이에요.', style: authHelperStyle),
    ],
    1 => [
      const Text('비밀번호', style: authLabelStyle),
      const SizedBox(height: 12),
      _stepTextField(
        _password,
        '••••••••••',
        key: const Key('signup-pw-field'),
        password: true,
      ),
      const SizedBox(height: 12),
      const Text('영문·숫자·특수문자를 포함해 8자 이상 입력해 주세요.', style: authHelperStyle),
      const SizedBox(height: 12),
      // 조건을 만족하면 초록 원형 체크, 아니면 회색 원.
      Row(
        children: [
          AppleCheck(checked: _longEnough, size: 16),
          const SizedBox(width: 6),
          const Text('8자 이상', style: authHelperStyle),
          const SizedBox(width: 16),
          AppleCheck(checked: _hasPasswordTypes, size: 16),
          const SizedBox(width: 6),
          const Text('영문·숫자·특수문자', style: authHelperStyle),
        ],
      ),
      const SizedBox(height: 12),
      const Text('비밀번호 확인', style: _sectionLabel),
      const SizedBox(height: 12),
      _stepTextField(
        _confirmation,
        '••••••••••',
        key: const Key('signup-pw-confirm-field'),
        password: true,
      ),
      const SizedBox(height: 12),
      _infoCard(
        '비밀번호 입력',
        '다른 서비스와 다른 비밀번호를 사용하면\n계정을 더 안전하게 보호할 수 있어요.',
        titleHeight: 21 / 14,
        bodyHeight: 20 / 13,
        bodyColor: AppColors.p1TextSub,
      ),
      const SizedBox(height: 12),
      Align(
        alignment: Alignment.centerLeft,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => _update(() => _showPassword = !_showPassword),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              AppleCheck(checked: _showPassword, size: 18),
              const SizedBox(width: 8),
              const Text(
                '비밀번호 표시',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w500,
                  height: 20 / 13,
                  color: AppColors.p1TextSub,
                ),
              ),
            ],
          ),
        ),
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
      const SizedBox(height: 12),
      Text('학적 정보는 마이페이지에서 수정할 수 있어요.', style: _normal(12)),
    ],
    7 => _roleFields(),
    8 => _nicknameFields(),
    _ => _consentFields(),
  };

  /// Step text field (`이메일 입력` 45:94): `#f7f7fa`, `p-16`, `rounded-20`,
  /// 20px `leading-30`.
  Widget _stepTextField(
    TextEditingController controller,
    String hint, {
    Key? key,
    bool password = false,
    bool email = false,
  }) => TextField(
    key: key,
    controller: controller,
    style: const TextStyle(fontSize: 20, height: 1.5, color: AppColors.p1Text),
    keyboardType: email ? TextInputType.emailAddress : TextInputType.text,
    obscureText: password && !_showPassword,
    decoration: p1FieldDecoration(hint: hint, radius: 20, fontSize: 20),
    onChanged: (_) => _update(() {}),
  );

  /// `05 학교 인증` (45:146) / `05-D` background (239:253).
  List<Widget> _evidenceFields() => [
    Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: AppColors.p1Fill,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Text(
            '학생증 또는 합격증',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
              height: 27 / 18,
              color: AppColors.p1Text,
            ),
          ),
          const SizedBox(height: 12),
          const Text('민감한 개인정보는 가린 뒤 업로드해 주세요.', style: authHelperStyle),
          const SizedBox(height: 12),
          OutlinedButton(
            style: p1OutlinedButtonStyle,
            onPressed: _pickEvidence,
            child: const Text('사진 선택'),
          ),
          if (!kIsWeb) ...[
            const SizedBox(height: 6),
            TextButton(
              key: const Key('signup-sample-file-button'),
              style: TextButton.styleFrom(
                foregroundColor: AppColors.p1Purple,
                minimumSize: Size.zero,
                padding: const EdgeInsets.symmetric(vertical: 4),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
              ),
              onPressed: () => _attach(
                'student_card.png',
                _samplePngBytes,
                _EvidenceSource.camera,
              ),
              child: const Text('예시 학생증 선택'),
            ),
          ],
        ],
      ),
    ),
    const SizedBox(height: 16),
    _infoCard(
      '인증 안내',
      '인증은 운영자가 확인해요.\n승인 전에는 일부 기능이 제한될 수 있어요.',
      titleHeight: 21 / 14,
      bodyHeight: 20 / 13,
      bodyColor: AppColors.p1TextSub,
    ),
    const SizedBox(height: 16),
    const Text('선택한 파일 없음', style: authHelperStyle),
  ];

  /// Search box (`학교 검색어` 167:660 / `학과 검색어` 167:698): `#f7f7fa`,
  /// h52, `rounded-5`, 16px `leading-24` text at (14, 14), optional bold
  /// `검색` label.
  Widget _searchBox({
    required GlobalKey fieldKey,
    required TextEditingController controller,
    required String hint,
    required double fieldWidth,
    Key? key,
    double? searchLeft,
    double searchTop = 17,
    double searchWidth = 32,
  }) => Container(
    height: 50,
    padding: const EdgeInsets.only(left: 12, right: 6),
    decoration: BoxDecoration(
      color: AppColors.iosFill,
      borderRadius: BorderRadius.circular(14),
    ),
    child: Row(
      children: [
        const Icon(Icons.search_rounded, size: 21, color: Color(0xFF8E8E93)),
        const SizedBox(width: 6),
        Expanded(
          child: KeyedSubtree(
            key: fieldKey,
            child: TextField(
              key: key,
              controller: controller,
              textInputAction: TextInputAction.search,
              style: const TextStyle(
                fontSize: 16,
                height: 24 / 16,
                color: AppColors.p1Text,
              ),
              decoration: InputDecoration(
                hintText: hint,
                hintStyle: const TextStyle(
                  fontSize: 16,
                  height: 24 / 16,
                  color: AppColors.p1Placeholder,
                ),
                filled: false,
                isDense: true,
                contentPadding: const EdgeInsets.symmetric(vertical: 13),
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
              ),
              onChanged: (_) => _update(() {}),
            ),
          ),
        ),
        if (searchLeft != null)
          // 애플식 검색 버튼: 로고색 캡슐(입력 즉시 검색되며, 누르면 키보드를 닫는다).
          PressableScale(
            scale: 0.94,
            child: GestureDetector(
              onTap: () => FocusScope.of(context).unfocus(),
              child: Container(
                height: 36,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppColors.p1Purple,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: const Text(
                  '검색',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    height: 18 / 13,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );

  List<UniversityCampus> _schoolResults() {
    final query = _schoolSearch.text.trim().toLowerCase();
    return widget.demoState.universities
        .where((school) => school.displayLabel.toLowerCase().contains(query))
        .toList();
  }

  List<String> _departmentMatches() {
    final query = _departmentSearch.text.trim().toLowerCase();
    return _school!.departments
        .where((value) => value.toLowerCase().contains(query))
        .toList();
  }

  /// `06 소속 학교` (45:180 / 288:541 / 288:582 / 45:3156).
  List<Widget> _schoolFields() {
    final results = _schoolResults();
    return [
      const Text(
        '학교 검색',
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w700,
          height: 19.5 / 13,
          color: AppColors.p1Text,
        ),
      ),
      const SizedBox(height: 12),
      _searchBox(
        fieldKey: _schoolFieldKey,
        controller: _schoolSearch,
        hint: '학교명·캠퍼스명',
        key: const Key('signup-univ-search'),
        fieldWidth: 291,
        searchLeft: 305,
      ),
      const SizedBox(height: 12),
      if (widget.demoState.assetsLoading)
        const Center(child: CircularProgressIndicator())
      else ...[
        Text(
          _schoolSearch.text.trim().isEmpty
              ? '학교명과 지역을 확인하세요.'
              : '검색 결과 ${results.length}개 · 학교명과 지역을 확인하세요.',
          style: const TextStyle(
            fontSize: 12,
            height: 18 / 12,
            color: AppColors.p1Text,
          ),
        ),
        const SizedBox(height: 12),
        for (final school in results.take(30)) ...[
          _searchResultCard(
            label: school.universityName,
            selected: _school?.key == school.key,
            height: 78,
            markTop: 12,
            labelTop: 10,
            subtitleTop: 40,
            subtitleStyle: authHelperStyle,
            onTap: () => _update(() {
              if (_school?.key != school.key) {
                _department = null;
                _departmentSearch.clear();
              }
              _school = school;
            }),
            subtitle: [
              [
                school.sido,
                school.sigungu,
              ].where((value) => value.isNotEmpty).join(' '),
              school.campus,
              '목록 ${school.departments.length}개',
            ].where((value) => value.isNotEmpty).join(' · '),
          ),
          const SizedBox(height: 12),
        ],
      ],
    ];
  }

  /// `06-E 학교 검색 결과 없음` (45:1299).
  List<Widget> _schoolEmptyFields() => [
    const Text('학교 검색', style: _sectionLabel),
    const SizedBox(height: 14),
    KeyedSubtree(
      key: _schoolFieldKey,
      child: TextField(
        key: const Key('signup-univ-search'),
        controller: _schoolSearch,
        style: const TextStyle(
          fontSize: 18,
          height: 1.5,
          color: AppColors.p1Text,
        ),
        decoration:
            p1FieldDecoration(
              suffixIcon: GestureDetector(
                onTap: () => _update(_schoolSearch.clear),
                child: Padding(
                  padding: const EdgeInsets.only(right: 16),
                  child: SvgPicture.asset(
                    'assets/icons/search_clear_x.svg',
                    width: 20,
                    height: 20,
                  ),
                ),
              ),
            ).copyWith(
              suffixIconConstraints: const BoxConstraints(
                minWidth: 36,
                minHeight: 20,
              ),
            ),
        onChanged: (_) => _update(() {}),
      ),
    ),
    const SizedBox(height: 14),
    _infoCard('검색 결과가 없어요', '학교명이나 캠퍼스명을 다시 확인해 주세요.'),
  ];

  /// `06-A 학과 검색` (45:1311 / 288:631 / 45:3339 / 288:663).
  List<Widget> _departmentFields() {
    final school = _school!;
    final rawQuery = _departmentSearch.text.trim();
    final matches = _departmentMatches();
    final campusLine = school.campus.isNotEmpty
        ? '${school.campus} 캠퍼스'
        : [
            school.sido,
            school.sigungu,
          ].where((value) => value.isNotEmpty).join(' ');
    const text12 = TextStyle(
      fontSize: 12,
      height: 18 / 12,
      color: AppColors.p1Text,
    );
    // 로고색으로 살짝 물든 유리 카드. 로고가 없으면 앱 기본 보라.
    final tint =
        universityLogoFor(school.universityName)?.tint ??
        const Color(0xFF6C53BD);

    return [
      // 선택한 학교: 로고색 유리 카드. 왼쪽 로고 자리, 가운데 학교 정보,
      // 오른쪽 가운데 '학교 변경' 유리 버튼.
      Container(
        padding: const EdgeInsets.fromLTRB(14, 14, 12, 14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              Color.lerp(Colors.white, tint, 0.07)!,
              Color.lerp(Colors.white, tint, 0.15)!,
            ],
          ),
          border: Border.all(color: const Color(0xCCFFFFFF), width: 1.2),
          boxShadow: [
            BoxShadow(
              color: tint.withValues(alpha: 0.12),
              blurRadius: 18,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        child: Row(
          children: [
            // 학교 로고(캠퍼스가 달라도 같은 로고). 없는 학교는 기본 아이콘.
            UniversityLogo(
              universityName: school.universityName,
              fallback: const GlassIcon(
                icon: Icons.account_balance_rounded,
                size: 44,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    school.universityName,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      height: 24 / 16,
                      color: AppColors.p1Text,
                    ),
                  ),
                  if (campusLine.isNotEmpty)
                    Text(
                      campusLine,
                      style: text12.copyWith(color: AppColors.p1TextSub),
                    ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            PressableScale(
              scale: 0.94,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => _update(() => _step = 3),
                child: Container(
                  height: 34,
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: const Color(0xB3FFFFFF),
                    borderRadius: BorderRadius.circular(17),
                    border: Border.all(color: Colors.white, width: 1),
                  ),
                  child: const Text(
                    '학교 변경',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      height: 18 / 12,
                      color: AppColors.p1Purple,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      const Text(
        '학과 · 학부 · 전공 검색',
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w700,
          height: 19.5 / 13,
          color: AppColors.p1Text,
        ),
      ),
      const SizedBox(height: 12),
      _searchBox(
        fieldKey: _departmentFieldKey,
        controller: _departmentSearch,
        hint: '예: 컴퓨터',
        fieldWidth: 282,
        searchLeft: 304,
        searchTop: 18,
        searchWidth: 36,
      ),
      const SizedBox(height: 12),
      Text(
        rawQuery.isEmpty
            ? '검색 결과 ${matches.length}개'
            : '“$rawQuery” 검색 결과 ${matches.length}개',
        style: text12.copyWith(fontWeight: FontWeight.w700),
      ),
      const SizedBox(height: 12),
      for (final department in matches) ...[
        _searchResultCard(
          label: department,
          selected: _department == department,
          height: 76,
          markTop: 14,
          labelTop: 12,
          subtitleTop: 42,
          subtitleStyle: const TextStyle(
            fontSize: 11,
            height: 16.5 / 11,
            color: AppColors.p1TextSub,
          ),
          onTap: () => _update(() => _department = department),
          subtitle: school.universityName,
        ),
        const SizedBox(height: 12),
      ],
    ];
  }

  /// `06-AE 학과 검색 결과 없음` (45:1323).
  List<Widget> _departmentEmptyFields() => [
    const Text(
      '선택한 학교',
      style: TextStyle(fontSize: 12, height: 18 / 12, color: AppColors.p1Text),
    ),
    const SizedBox(height: 16),
    Text(
      _school!.universityName,
      style: const TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w700,
        height: 24 / 16,
        color: AppColors.p1Text,
      ),
    ),
    const SizedBox(height: 16),
    _searchBox(
      fieldKey: _departmentFieldKey,
      controller: _departmentSearch,
      hint: '예: 컴퓨터',
      fieldWidth: 324,
    ),
    const SizedBox(height: 16),
    const Text(
      '검색 결과가 없어요',
      style: TextStyle(
        fontSize: 19,
        fontWeight: FontWeight.w700,
        height: 28.5 / 19,
        color: AppColors.p1Text,
      ),
    ),
    const SizedBox(height: 16),
    const Text(
      '선택한 학교의 학과명인지 확인해 주세요.\n학과 · 학부 · 전공 이름의 일부로 다시 검색해 보세요.',
      style: TextStyle(
        fontSize: 13,
        height: 19.5 / 13,
        color: AppColors.p1Text,
      ),
    ),
    const SizedBox(height: 16),
    const Text(
      '목록에 없다면 학교 또는 캠퍼스를 다시 확인해 주세요.',
      textAlign: TextAlign.center,
      style: TextStyle(fontSize: 12, height: 18 / 12, color: AppColors.p1Text),
    ),
    const SizedBox(height: 16),
    FilledButton(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.p1Purple,
        foregroundColor: Colors.white,
        minimumSize: const Size(double.infinity, 48),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w700,
          height: 21 / 14,
        ),
      ),
      onPressed: () => _update(_departmentSearch.clear),
      child: const Text('다시 검색하기'),
    ),
  ];

  /// `09 전문 분야` (45:309).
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
      Text('내 역할을 선택해 주세요.', style: _normal(13)),
      const SizedBox(height: 12),
      Container(
        height: 48,
        padding: const EdgeInsets.only(left: 16, right: 8),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: _roleSearchBorder),
        ),
        child: Row(
          children: [
            Expanded(
              child: TextField(
                controller: _roleSearch,
                style: const TextStyle(
                  fontSize: 14,
                  height: 22 / 14,
                  color: AppColors.p1Text,
                ),
                decoration: const InputDecoration(
                  hintText: '전체 역할 보기',
                  hintStyle: TextStyle(
                    fontSize: 14,
                    height: 22 / 14,
                    color: AppColors.p1TextSub,
                  ),
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                  filled: false,
                  isDense: true,
                  contentPadding: EdgeInsets.zero,
                ),
                onChanged: (_) => _update(() {}),
              ),
            ),
            const SizedBox(width: 8),
            Container(
              width: 48,
              height: 32,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: _roleSearchPill,
                borderRadius: BorderRadius.circular(16),
              ),
              child: const Text(
                '보기',
                style: TextStyle(
                  fontSize: 13,
                  height: 20 / 13,
                  color: AppColors.p1Text,
                ),
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 12),
      const Text(
        '맡을 역할 · 여러 개 선택 가능',
        style: TextStyle(
          fontSize: 13,
          height: 20 / 13,
          color: AppColors.p1Text,
        ),
      ),
      const SizedBox(height: 12),
      Container(
        width: double.infinity,
        height: 64,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: _roleBoxBg,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: _roleBoxBorder),
        ),
        child: Text(
          _role ?? '서비스 / 비즈니스 기획자',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            height: 1.4,
            color: _role != null ? AppColors.p1Ink : AppColors.p1Placeholder,
          ),
        ),
      ),
      const SizedBox(height: 8),
      const Text(
        '역할별 상세 업무를 확인하고 선택하세요.',
        style: TextStyle(
          fontSize: 11,
          height: 16.5 / 11,
          color: AppColors.p1Ink,
        ),
      ),
      // App-only: role categories (Page 1 shows only the summary box).
      const SizedBox(height: 12),
      if (results.isEmpty) _infoCard('검색 결과가 없어요', '역할 이름의 일부로 다시 검색해 보세요.'),
      for (final category in results.entries)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Material(
            color: AppColors.surface,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: const BorderSide(color: AppColors.p1FieldBorder),
            ),
            clipBehavior: Clip.antiAlias,
            child: Theme(
              data: Theme.of(context)
                  .copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                key: ValueKey('${category.key}-$query'),
                initiallyExpanded:
                    query.isNotEmpty || category.value.contains(_role),
                tilePadding: const EdgeInsets.symmetric(horizontal: 14),
                childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 0),
                iconColor: AppColors.p1Text,
                collapsedIconColor: AppColors.p1TextSub,
                title: Text(
                  category.key,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    height: 19.5 / 13,
                    color: AppColors.p1Text,
                  ),
                ),
                children: [
                  for (final role in category.value) ...[
                    _radioRow(
                      role,
                      _role == role,
                      () => _update(() => _role = role),
                    ),
                    const SizedBox(height: 12),
                  ],
                ],
              ),
            ),
          ),
        ),
    ];
  }

  String get _profileLine =>
      [_school?.universityName, _grade, _role].whereType<String>().join(' · ');

  /// `10 닉네임` (45:355).
  List<Widget> _nicknameFields() {
    final name = _collapsedNickname;
    return [
      const Text('닉네임', style: authLabelStyle),
      const SizedBox(height: 12),
      KeyedSubtree(
        key: _nicknameFieldKey,
        child: _stepTextField(
          _nickname,
          '모으는사람',
          key: const Key('signup-nickname-field'),
        ),
      ),
      const SizedBox(height: 12),
      const Text('2~12자 이내로 입력해 주세요.', style: authHelperStyle),
      if (name.isNotEmpty) ...[
        const SizedBox(height: 12),
        if (_validName)
          const AppleCheckLine(
            '사용할 수 있는 닉네임이에요.',
            style: TextStyle(
              fontSize: 13,
              height: 20 / 13,
              color: AppColors.p1Gray,
            ),
          )
        else
          const Text(
            '✕ 2~12자 이내로 입력해 주세요.',
            style: TextStyle(
              fontSize: 13,
              height: 20 / 13,
              color: AppColors.p1Text,
            ),
          ),
        const SizedBox(height: 12),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: AppColors.p1Fill,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('프로필에는 이렇게 보여요', style: authHelperStyle),
              const SizedBox(height: 8),
              Text(
                name,
                style: const TextStyle(
                  fontSize: 21,
                  fontWeight: FontWeight.w700,
                  height: 32 / 21,
                  color: AppColors.p1Text,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                _profileLine,
                style: const TextStyle(
                  fontSize: 13,
                  height: 20 / 13,
                  color: AppColors.p1TextSub,
                ),
              ),
            ],
          ),
        ),
      ],
    ];
  }

  /// `10-E 사용할 수 없는 닉네임` (45:1335), shown after the server answers
  /// `nickname_unavailable`.
  List<Widget> _nicknameTakenFields() => [
    const Text('닉네임', style: _sectionLabel),
    const SizedBox(height: 14),
    KeyedSubtree(
      key: _nicknameFieldKey,
      child: TextField(
        key: const Key('signup-nickname-field'),
        controller: _nickname,
        style: const TextStyle(
          fontSize: 18,
          height: 1.5,
          color: AppColors.p1Text,
        ),
        decoration: p1FieldDecoration(hint: '모으는사람'),
        onChanged: (_) => _update(() {}),
      ),
    ),
    const SizedBox(height: 14),
    const Text('사용할 수 없는 닉네임이에요', style: _body13),
    const SizedBox(height: 14),
    _infoCard('프로필 미리보기', '$_collapsedNickname\n$_profileLine'),
  ];

  /// `[필수] AI 분석을 위한 정보 활용` (404:2640) exists only in Page 1; the
  /// server has no consent field for it, so it is kept locally and not sent.
  bool _aiConsent = false;

  bool get _allConsented => _consents.every((value) => value) && _aiConsent;

  /// `11 동의 및 시작` (45:389).
  List<Widget> _consentFields() {
    Widget row(
      String label,
      bool checked,
      VoidCallback toggle,
      VoidCallback? open,
    ) => GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: toggle,
      child: SizedBox(
        height: 44,
        child: Stack(
          children: [
            Positioned(
              left: 10,
              top: 12,
              child: AppleCheck(checked: checked, size: 20),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(left: 30),
                      child: Text(
                        label,
                        style: const TextStyle(
                          fontSize: 13,
                          height: 20 / 13,
                          color: AppColors.p1Text,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    width: 30,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: open,
                      child: const Text('보기', style: authHelperStyle),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );

    return [
      const Text(
        '서비스 이용을 위한 동의',
        style: TextStyle(
          fontSize: 14,
          height: 21 / 14,
          color: AppColors.p1TextSub,
        ),
      ),
      const SizedBox(height: 12),
      GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _update(() {
          final value = !_allConsented;
          _consents.fillRange(0, _consents.length, value);
          _aiConsent = value;
        }),
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: _allConsented ? AppColors.p1ModePillBg : AppColors.surface,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(
              color: _allConsented
                  ? AppColors.p1Purple
                  : AppColors.p1FieldBorder,
            ),
          ),
          child: Row(
            children: [
              AppleCheck(checked: _allConsented, size: 24),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  '전체 동의',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    height: 24 / 16,
                    color: AppColors.p1Text,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 12),
      row(
        '[필수] 서비스 이용약관',
        _consents[0],
        () => _update(() => _consents[0] = !_consents[0]),
        () => _openTerms(0),
      ),
      const SizedBox(height: 12),
      row(
        '[필수] 개인정보 수집·이용',
        _consents[1],
        () => _update(() => _consents[1] = !_consents[1]),
        () => _openTerms(1),
      ),
      const SizedBox(height: 12),
      row(
        '[필수] AI 분석을 위한 정보 활용',
        _aiConsent,
        () => _update(() => _aiConsent = !_aiConsent),
        () => _openTerms(3),
      ),
      const SizedBox(height: 12),
      row(
        '[선택] 매칭·프로젝트 알림',
        _consents[2],
        () => _update(() => _consents[2] = !_consents[2]),
        () => _openTerms(2),
      ),
    ];
  }

  /// `11-A` (45:1347) / `11-B` (239:219) / `11-C` (45:1371) terms pages.
  Future<void> _openTerms(int index) async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (context) => StatefulBuilder(
          builder: (context, setPageState) {
            Widget card(
              String title,
              String body, {
              int? consent,
              String? consentLabel,
            }) => Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.p1Fill,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: _cardTitle14),
                  const SizedBox(height: 8),
                  Text(body, style: _body13),
                  if (consent != null) ...[
                    const SizedBox(height: 8),
                    GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: () {
                        // consent -1: AI 분석 동의(별도 상태).
                        _update(() {
                          if (consent < 0) {
                            _aiConsent = !_aiConsent;
                          } else {
                            _consents[consent] = !_consents[consent];
                          }
                        });
                        setPageState(() {});
                      },
                      child: Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Row(
                          children: [
                            AppleCheck(
                              checked: consent < 0
                                  ? _aiConsent
                                  : _consents[consent],
                              size: 22,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(consentLabel!, style: _sectionLabel),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            );

            final (title, titleSize, bodyTop, cards) = switch (index) {
              0 => (
                '서비스·개인정보 수집이용약관',
                24.0,
                12.0,
                <Widget>[
                  card(
                    '서비스 이용약관',
                    '학교 인증을 기반으로 프로젝트 팀원을 찾고,\n상호 동의하에 팀에 참여하는 서비스입니다.\n\n타인을 사칭하거나 부적절한 게시물·메시지를\n보내는 행위는 제한될 수 있습니다.',
                    consent: 0,
                    consentLabel: '[필수] 서비스 이용약관에 동의해요',
                  ),
                  const SizedBox(height: 14),
                  card(
                    '개인정보 수집·이용',
                    '계정 관리와 팀원 매칭을 위해 이메일, 학교,\n학과, 학년, 학적 상태 및 프로필 정보를\n이용하는 내용을 확인합니다.',
                    consent: 1,
                    consentLabel: '[필수] 개인정보 수집·이용에 동의해요',
                  ),
                ],
              ),
              1 => (
                '개인정보 수집·이용',
                24.0,
                12.0,
                <Widget>[
                  card(
                    '개인정보 수집·이용',
                    '계정 관리와 팀원 매칭을 위해 아래 정보를 수집해요.\n\n· 수집 항목: 이메일, 학교, 학과, 학년, 학적 상태, 프로필 정보\n· 이용 목적: 학교 인증, 팀원 매칭, 서비스 알림\n· 보유 기간: 회원 탈퇴 시까지\n\n동의하지 않을 수 있지만, 동의하지 않으면 가입할 수 없어요.',
                    consent: 1,
                    consentLabel: '[필수] 개인정보 수집·이용에 동의해요',
                  ),
                ],
              ),
              3 => (
                'AI 분석을 위한 정보 활용',
                24.0,
                12.0,
                <Widget>[
                  card(
                    'AI 분석을 위한 정보 활용',
                    '자기소개서·활동 이력·자격증·팀원 평가를 AI가 분석해 팀원 추천에 사용해요.',
                    consent: -1,
                    consentLabel: '[필수] AI 분석을 위한 정보 활용에 동의해요',
                  ),
                ],
              ),
              _ => (
                '매칭·프로젝트 알림',
                27.0,
                0.0,
                <Widget>[
                  card(
                    '매칭·프로젝트 알림',
                    '매칭 요청, 참여 의사 확인, 프로젝트 일정\n관련 알림을 받을 수 있습니다.\n\n선택 동의이며 설정에서 변경할 수 있습니다.',
                  ),
                ],
              ),
            };

            return AuthStepLayout(
              label: '',
              title: title,
              titleFontSize: titleSize,
              onBack: () => Navigator.pop(context),
              bodyGap: bodyTop,
              bodyBottom: 12,
              action: FilledButton(
                style: _primaryLh15,
                onPressed: () => Navigator.pop(context),
                child: const Text('확인'),
              ),
              children: cards,
            );
          },
        ),
      ),
    );
  }

  /// `07 학년` / `08 학적 상태` (45:220 / 45:266).
  List<Widget> _options(
    String title,
    List<String> values,
    String? selection,
    ValueChanged<String> assign,
  ) => [
    Text(title, style: _normal(13)),
    const SizedBox(height: 12),
    for (final (index, value) in values.indexed) ...[
      if (index > 0) const SizedBox(height: 12),
      _radioRow(value, value == selection, () => _update(() => assign(value))),
    ],
  ];

  /// Option row (`45:2227` / `45:2229`): white, `#e5e5ea` stroke, `rounded-12`,
  /// `p-14` + 1px stroke counted in layout (49px rows), `○   label` 16px; selected `#ededed` / `#696969`, bold `●`.
  Widget _radioRow(String label, bool selected, VoidCallback select) =>
      Material(
        color: selected ? AppColors.p1OptionSelectedBg : AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(
            color: selected
                ? AppColors.p1OptionSelectedBorder
                : AppColors.p1FieldBorder,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: select,
          overlayColor: const WidgetStatePropertyAll(Colors.transparent),
          child: Padding(
            padding: const EdgeInsets.all(15),
            child: SizedBox(
              width: double.infinity,
              child: AppleRadioText(
                '${selected ? '●' : '○'}   $label',
                style: _normal(
                  16,
                  weight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: AppColors.p1Ink,
                ),
              ),
            ),
          ),
        ),
      );

  /// Search result card (`167:664` school h78 / `167:702` department h76):
  /// white, 1px `#ececf1`, `rounded-5`; selected `#f4f0ff` + 1.5px purple.
  Widget _searchResultCard({
    required String label,
    required bool selected,
    required VoidCallback onTap,
    required String subtitle,
    required double height,
    required double markTop,
    required double labelTop,
    required double subtitleTop,
    required TextStyle subtitleStyle,
  }) {
    final accent = selected ? _selectedResultText : AppColors.p1Text;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        height: height,
        decoration: BoxDecoration(
          color: selected ? AppColors.p1ModePillBg : AppColors.surface,
          borderRadius: BorderRadius.circular(5),
          border: Border.all(
            color: selected ? AppColors.p1Purple : AppColors.p1CardBorder,
            width: selected ? 1.5 : 1,
            strokeAlign: BorderSide.strokeAlignInside,
          ),
        ),
        child: Stack(
          children: [
            Positioned(
              left: 12,
              top: markTop,
              width: 20,
              child: AppleCheck(checked: selected, size: 20),
            ),
            Positioned(
              left: 40,
              right: 14,
              top: labelTop,
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  height: 22.5 / 15,
                  color: accent,
                ),
              ),
            ),
            Positioned(
              left: 40,
              right: 14,
              top: subtitleTop,
              child: Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: subtitleStyle,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// `05-W 학교 인증 심사 중` (650:5953, section 15). Opened from the 05-WD
/// sheet (인증 상태 보기) while `school_verification_status` is `PENDING`.
/// Values were read from the frame screenshot only; see the A checklist.
class SchoolReviewPendingScreen extends StatelessWidget {
  const SchoolReviewPendingScreen({super.key, required this.onBrowseHome});

  final VoidCallback onBrowseHome;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.background,
    body: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const FigmaSubPageHeader(title: '학교 인증 심사 중'),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 12),
            children: const [
              _ReviewCard(
                title: '학교 인증을 확인하고 있어요',
                body: '제출한 학생증을 운영진이 확인하고 있어요.\n결과는 알림으로 알려드려요.',
              ),
              SizedBox(height: 14),
              _ReviewCard(
                title: '승인 전에는 이용할 수 없어요',
                body: '팀원 모집 글쓰기 · 커뮤니티 글·댓글 작성\n추천 매칭 · 모집글 지원 · 공모전 매칭',
                background: _reviewBlockedBg,
                titleColor: _reviewBlockedText,
              ),
              SizedBox(height: 14),
              _ReviewCard(
                title: '지금 이용할 수 있어요',
                body: '홈 둘러보기 · 공모전 일정 보기 · 마이페이지',
              ),
              SizedBox(height: 14),
              Text(
                '반려되면 사유를 확인하고 다시 제출할 수 있어요.',
                style: TextStyle(
                  fontSize: 12,
                  height: 1.5,
                  color: AppColors.p1TextSub,
                ),
              ),
            ],
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
            child: FilledButton(
              style: p1PrimaryButtonStyle,
              onPressed: onBrowseHome,
              child: const Text('홈 둘러보기'),
            ),
          ),
        ),
      ],
    ),
  );
}

class _ReviewCard extends StatelessWidget {
  const _ReviewCard({
    required this.title,
    required this.body,
    this.background = AppColors.p1Fill,
    this.titleColor = AppColors.p1Text,
  });

  final String title;
  final String body;
  final Color background;
  final Color titleColor;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: background,
      borderRadius: BorderRadius.circular(20),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            height: 1.5,
            color: titleColor,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          body,
          style: const TextStyle(
            fontSize: 13,
            height: 1.5,
            color: AppColors.p1Text,
          ),
        ),
      ],
    ),
  );
}

/// 05-W blocked card fill (650:5984): `#fdecec`.
const _reviewBlockedBg = Color(0xFFFDECEC);

/// 05-W blocked card title — matches the page-1 warning red `#d93a3a`.
const _reviewBlockedText = Color(0xFFD93A3A);
