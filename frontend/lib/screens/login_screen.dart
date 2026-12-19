import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../core/api_exception.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common_widgets.dart';
import '../widgets/kinetic.dart';

const authTitleStyle = TextStyle(
  fontSize: 24,
  fontWeight: FontWeight.w700,
  height: 1.32,
  letterSpacing: -0.7,
  color: AppColors.p1Text,
);
const authHelperStyle = TextStyle(
  fontSize: 14,
  fontWeight: FontWeight.w500,
  height: 1.5,
  color: AppColors.p1TextSub,
);
const authLabelStyle = TextStyle(
  fontSize: 14,
  fontWeight: FontWeight.w600,
  height: 1.45,
  color: AppColors.p1TextSub,
);

/// Page 1 primary button (`다음` 45:47): `bg-[#6c4dc4]` + 1px same border,
/// `p-[14px]`, `rounded-[14px]`, 15px bold `leading-[23px]` → 53px tall.
final ButtonStyle p1PrimaryButtonStyle = FilledButton.styleFrom(
  // 배경은 backgroundBuilder가 그린다: 누르면 3% 작아지고 색이 옅어진다.
  backgroundColor: Colors.transparent,
  disabledBackgroundColor: Colors.transparent,
  foregroundColor: Colors.white,
  disabledForegroundColor: Colors.white,
  minimumSize: const Size(double.infinity, 52),
  padding: const EdgeInsets.all(15),
  shape: RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(AppRadii.button),
  ),
  elevation: 0,
  shadowColor: Colors.transparent,
  textStyle: const TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w600,
    height: 1.45,
    letterSpacing: -0.2,
  ),
  backgroundBuilder: (context, states, child) => AnimatedScale(
    scale: states.contains(WidgetState.pressed) ? 0.97 : 1,
    duration: const Duration(milliseconds: 140),
    curve: Curves.easeOutCubic,
    child: AnimatedContainer(
      duration: const Duration(milliseconds: 180),
      curve: Curves.easeOut,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadii.button),
        color: states.contains(WidgetState.disabled)
            ? const Color(0xFFD5D0E6)
            : states.contains(WidgetState.pressed)
            ? AppColors.primaryDark
            : AppColors.p1Purple,
      ),
      child: child,
    ),
  ),
).copyWith(overlayColor: const WidgetStatePropertyAll(Colors.transparent));

/// Page 1 secondary button (`Google로 계속하기` 45:18 / `기존 가입 계정으로
/// 로그인` 45:1806): white, border `#ececf1`, `p-[14px]`, `rounded-[14px]`,
/// 15px bold `#191a23`.
// iOS 회색 채움 버튼: 테두리 없이 옅은 회색, 글자는 보라.
final ButtonStyle p1OutlinedButtonStyle = OutlinedButton.styleFrom(
  backgroundColor: AppColors.iosFill,
  foregroundColor: AppColors.p1Purple,
  minimumSize: const Size(double.infinity, 54),
  padding: const EdgeInsets.all(15),
  side: BorderSide.none,
  shape: RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(AppRadii.button),
  ),
  textStyle: const TextStyle(
    fontSize: 15,
    fontWeight: FontWeight.w700,
    height: 23 / 15,
  ),
);

/// Page 1 text field box (`이메일 입력` 45:39 / 45:1828): `bg-[#f7f7fa]`,
/// no stroke, `p-[16px]`; radius 20 (step screens) or 12 (correction screens).
/// iOS 입력창: 옅은 회색 채움 + 둥근 모서리, 포커스 시 보라 링.
InputDecoration p1FieldDecoration({
  String? hint,
  double radius = 12,
  double fontSize = 17,
  Widget? suffixIcon,
}) {
  final border = OutlineInputBorder(
    borderRadius: BorderRadius.circular(14),
    borderSide: BorderSide.none,
  );
  return InputDecoration(
    hintText: hint,
    filled: true,
    fillColor: AppColors.iosFill,
    isDense: true,
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
    border: border,
    enabledBorder: border,
    disabledBorder: border,
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: AppColors.p1Purple, width: 1.5),
    ),
    errorBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(14),
      borderSide: const BorderSide(color: AppColors.danger),
    ),
    hintStyle: TextStyle(
      fontSize: fontSize,
      height: 1.5,
      color: AppColors.p1Placeholder,
    ),
    suffixIcon: suffixIcon,
  );
}

bool isAuthEmail(String input) =>
    RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(input.trim());

/// Page 1 auth/sign-up step layout (`01 로그인 · 이메일` 45:29,
/// `01-E 이메일 입력 오류` 45:1227, `03 회원가입 · 이메일` 45:80):
/// - 헤더 `pt-[8px] pb-[12px] px-[24px]`; with a step caption the column gap
///   is 10 (back button + 12px caption top-aligned in a 36px row, title
///   `leading-[41px]`), otherwise 14 (back button, title `leading-[1.5]`).
/// - 본문 `px-[24px]`, top padding [bodyGap] (24 step / 12 correction).
/// - 하단 `pt-[12px] pb-[16px] px-[24px]`, progress `gap-[10px]` button.
class AuthStepLayout extends StatelessWidget {
  const AuthStepLayout({
    super.key,
    required this.label,
    required this.title,
    required this.onBack,
    required this.children,
    required this.action,
    this.headerTop,
    this.backKey,
    this.progress,
    this.previousLabel,
    this.footer,
    this.bodyGap = 24,
    this.bodyBottom,
    this.previousCentered = true,
    this.titleHeight,
    this.labelStyle,
    this.headerGap,
    this.titleFontSize,
    this.bodyCentered = false,
  });

  final String label;
  final String title;
  final VoidCallback onBack;
  final List<Widget> children;
  final Widget action;
  final Widget? headerTop;
  final Key? backKey;
  final Widget? progress;
  final String? previousLabel;
  final Widget? footer;
  final double bodyGap;
  final double? bodyBottom;
  final bool previousCentered;
  final double? titleHeight;
  final TextStyle? labelStyle;
  final double? headerGap;
  final double? titleFontSize;

  /// Vertically centres the body content (`05-R` 350:971 `justify-center`).
  final bool bodyCentered;

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;
    final headerGap = this.headerGap ?? (headerTop != null ? 10.0 : 14.0);
    final bodyPadding = EdgeInsets.fromLTRB(24, bodyGap, 24, bodyBottom ?? 16);

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(24, topInset + 8, 24, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (headerTop != null) ...[
                  headerTop!,
                  const SizedBox(height: 10),
                ],
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [IosBackButton(key: backKey, onPressed: onBack)],
                ),
                SizedBox(height: headerGap + 10),
                FadeSlideIn(
                  key: ValueKey(title),
                  child: Text(
                    title,
                    style: authTitleStyle.copyWith(
                      fontSize: titleFontSize == null
                          ? null
                          : titleFontSize! + 4,
                      height: titleHeight == null ? null : 1.22,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: bodyCentered
                ? LayoutBuilder(
                    builder: (context, constraints) => SingleChildScrollView(
                      padding: bodyPadding,
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          minHeight: math.max(
                            0,
                            constraints.maxHeight - bodyPadding.vertical,
                          ),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: children,
                        ),
                      ),
                    ),
                  )
                : ListView(padding: bodyPadding, children: children),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (progress != null) ...[
                    progress!,
                    const SizedBox(height: 10),
                  ],
                  PressableScale(child: action),
                  if (previousLabel != null) ...[
                    const SizedBox(height: 10),
                    Align(
                      alignment: previousCentered
                          ? Alignment.center
                          : Alignment.centerLeft,
                      child: TextButton(
                        style: TextButton.styleFrom(
                          foregroundColor: AppColors.p1TextSub,
                          minimumSize: Size.zero,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 2,
                          ),
                          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                        ),
                        onPressed: onBack,
                        child: Text(previousLabel!, style: authHelperStyle),
                      ),
                    ),
                  ],
                  if (footer != null) ...[const SizedBox(height: 8), footer!],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, required this.appState});

  final AppState appState;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _passwordStep = false;
  bool _obscure = true;
  bool _keepLoggedIn = false;
  String? _error;
  bool _credentialError = false;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  void _clearError() => setState(() {
    _error = null;
    _credentialError = false;
  });

  void _next() {
    if (!isAuthEmail(_email.text)) {
      setState(() => _error = '올바른 이메일 형식을 입력해 주세요.');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _error = null;
      _passwordStep = true;
    });
  }

  void _back() {
    if (widget.appState.isLoggingIn) return;
    if (_credentialError || (!_passwordStep && _error != null)) {
      _clearError();
    } else if (_passwordStep) {
      setState(() {
        _error = null;
        _passwordStep = false;
      });
    } else {
      Navigator.pop(context);
    }
  }

  Future<void> _submit() async {
    if (widget.appState.isLoggingIn) return;
    if (_password.text.isEmpty) {
      setState(() => _error = '비밀번호를 입력해 주세요.');
      return;
    }

    _clearError();
    try {
      await widget.appState.login(
        email: _email.text.trim(),
        password: _password.text,
      );
      if (mounted && widget.appState.isAuthenticated) {
        Navigator.of(context).popUntil((route) => route.isFirst);
      }
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _credentialError =
            error.code == 'email_login_failed' || error.isUnauthorized;
        _error = _credentialError
            ? '비밀번호가 일치하지 않아요. 다시 입력해 주세요.'
            : error.message;
      });
    } catch (_) {
      if (mounted) setState(() => _error = '로그인할 수 없어요. 다시 시도해 주세요.');
    }
  }

  void _recover() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => _RecoveryScreen(
          resetPassword: _passwordStep,
          email: _email.text.trim(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.appState,
      builder: (context, _) {
        final loading = widget.appState.isLoggingIn;
        final emailError = !_passwordStep && _error != null;
        final correction = emailError || _credentialError;

        return AuthStepLayout(
          // `브랜드 로고` (671:6229): rocket 28.039×26, gap 7, `ProZ` 16 bold.
          headerTop: null,
          label: correction ? '' : '로그인 · ${_passwordStep ? 2 : 1} / 2',
          title: emailError
              ? '이메일 입력 오류'
              : _credentialError
              ? '비밀번호 오류'
              : _passwordStep
              ? '비밀번호를\n입력해 주세요'
              : '이메일을\n입력해 주세요',
          onBack: _back,
          backKey: const Key('login-back-button'),
          bodyGap: correction ? 12 : 24,
          bodyBottom: correction ? 12 : 0,
          progress: correction
              ? null
              : FigmaStepProgressBar(
                  currentStep: _passwordStep ? 2 : 1,
                  totalSteps: 2,
                ),
          action: FilledButton(
            key: Key(
              _passwordStep ? 'login-submit-button' : 'login-next-button',
            ),
            style: p1PrimaryButtonStyle,
            onPressed: loading
                ? null
                : correction
                ? _clearError
                : _passwordStep
                ? _submit
                : _next,
            child: loading
                ? const SizedBox.square(
                    dimension: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : Text(
                    emailError
                        ? '이메일 수정하기'
                        : _credentialError
                        ? '다시 입력하기'
                        : _passwordStep
                        ? '로그인'
                        : '다음',
                  ),
          ),
          children: emailError
              ? _emailErrorBody()
              : _credentialError
              ? _credentialErrorBody(loading)
              : _passwordStep
              ? _passwordBody(loading)
              : _emailBody(loading),
        );
      },
    );
  }

  static const _stepHelperStyle = TextStyle(
    fontSize: 15,
    height: 1.5,
    color: AppColors.p1TextSub,
  );
  static const _linkStyle = TextStyle(
    fontSize: 14,
    height: 20 / 13,
    color: AppColors.p1TextSub,
  );
  static const _infoLabelStyle = TextStyle(
    fontSize: 13,
    height: 20 / 13,
    color: AppColors.p1TextSub,
  );
  static const _infoValueStyle = TextStyle(
    fontSize: 13,
    height: 20 / 13,
    color: AppColors.p1Text,
  );

  /// 보조 행동 링크: 질문(회색) + 행동(흰색, 굵게). 44px 터치 영역.
  Widget _link(String question, String action, VoidCallback? onTap) => Align(
    alignment: Alignment.centerLeft,
    child: GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(question, style: _linkStyle),
            const SizedBox(width: 6),
            Text(
              action,
              style: _linkStyle.copyWith(
                color: AppColors.p1Text,
                fontWeight: FontWeight.w600,
                decoration: TextDecoration.underline,
                decorationColor: AppColors.textMuted,
              ),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _infoRow(String label, Widget value) => Row(
    children: [
      Expanded(child: Text(label, style: _infoLabelStyle)),
      const SizedBox(width: 8),
      Expanded(
        child: Align(alignment: Alignment.centerRight, child: value),
      ),
    ],
  );

  Widget _obscureToggle() => GestureDetector(
    onTap: () => setState(() => _obscure = !_obscure),
    child: Padding(
      padding: const EdgeInsets.only(right: 12),
      child: Icon(
        _obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined,
        size: 20,
        color: AppColors.p1TextSub,
      ),
    ),
  );

  // `01 로그인 · 이메일` 본문 (45:37): pt24, gap 16.
  List<Widget> _emailBody(bool loading) => [
    const Text('가입할 때 사용한 이메일을 입력해 주세요.', style: _stepHelperStyle),
    const SizedBox(height: 16),
    const Text('이메일', style: authLabelStyle),
    const SizedBox(height: 16),
    TextField(
      key: const Key('login-email-field'),
      controller: _email,
      keyboardType: TextInputType.emailAddress,
      textInputAction: TextInputAction.next,
      style: const TextStyle(
        fontSize: 20,
        height: 1.5,
        color: AppColors.p1Text,
      ),
      decoration: p1FieldDecoration(
        hint: 'student@hanyang.ac.kr',
        radius: 20,
        fontSize: 20,
      ),
      onChanged: (_) {
        if (_error != null) _clearError();
      },
      onSubmitted: (_) => _next(),
    ),
    const SizedBox(height: 16),
    _link('이메일이 기억나지 않나요?', '계정 찾기', loading ? null : _recover),
  ];

  // `02 로그인 · 비밀번호` 본문 (45:60): pt24, gap 16.
  List<Widget> _passwordBody(bool loading) => [
    const Text(
      '로그인 후 홈에서 학교·학과와 대표 역할을\n확인하고 수정할 수 있어요.',
      style: _stepHelperStyle,
    ),
    const SizedBox(height: 16),
    _infoRow(
      '로그인 계정',
      Text(
        _email.text.trim(),
        textAlign: TextAlign.right,
        overflow: TextOverflow.ellipsis,
        style: _infoValueStyle,
      ),
    ),
    const SizedBox(height: 16),
    const Text('비밀번호', style: authLabelStyle),
    const SizedBox(height: 16),
    TextField(
      key: const Key('login-password-field'),
      controller: _password,
      enabled: !loading,
      obscureText: _obscure,
      textInputAction: TextInputAction.done,
      style: const TextStyle(
        fontSize: 20,
        height: 1.5,
        color: AppColors.p1Text,
      ),
      decoration: p1FieldDecoration(
        hint: '••••••••••',
        radius: 20,
        fontSize: 20,
        suffixIcon: _obscureToggle(),
      ).copyWith(suffixIconConstraints: const BoxConstraints(minWidth: 32)),
      onChanged: (_) {
        if (_error != null) _clearError();
      },
      onSubmitted: (_) => _submit(),
    ),
    if (_error != null) ...[
      const SizedBox(height: 16),
      Text(_error!, style: _errorStyle),
    ],
    const SizedBox(height: 16),
    GestureDetector(
      onTap: loading
          ? null
          : () => setState(() => _keepLoggedIn = !_keepLoggedIn),
      behavior: HitTestBehavior.opaque,
      child: _infoRow(
        '로그인 상태 유지',
        AppleCheck(checked: _keepLoggedIn, size: 20),
      ),
    ),
    const SizedBox(height: 16),
    _link('비밀번호를 잊으셨나요?', '재설정', loading ? null : _recover),
  ];

  static const _correctionLabelStyle = TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w700,
    height: 1.5,
    color: AppColors.p1Text,
  );
  static const _errorStyle = TextStyle(
    fontSize: 13,
    height: 1.5,
    color: AppColors.p1Text,
  );
  static const _correctionFieldStyle = TextStyle(
    fontSize: 18,
    height: 1.5,
    color: AppColors.p1Text,
  );

  // `01-E 이메일 입력 오류` 본문 (45:1235): py12, gap 14.
  List<Widget> _emailErrorBody() => [
    const Text('이메일', style: _correctionLabelStyle),
    const SizedBox(height: 14),
    TextField(
      key: const Key('login-email-field'),
      controller: _email,
      keyboardType: TextInputType.emailAddress,
      style: _correctionFieldStyle,
      decoration: p1FieldDecoration(hint: 'student@hanyang.ac.kr'),
      onChanged: (_) {
        if (_error != null) _clearError();
      },
      onSubmitted: (_) => _next(),
    ),
    const SizedBox(height: 14),
    Text(_error!, style: _errorStyle),
    const SizedBox(height: 14),
    const Text(
      '입력 예시  student@hanyang.ac.kr',
      style: TextStyle(fontSize: 12, height: 1.5, color: AppColors.p1Text),
    ),
  ];

  // `02-E 비밀번호 오류` 본문 (45:1271): py12, gap 14.
  List<Widget> _credentialErrorBody(bool loading) => [
    const Text('이메일', style: _correctionLabelStyle),
    const SizedBox(height: 14),
    Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.p1Fill,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(_email.text.trim(), style: _correctionFieldStyle),
    ),
    const SizedBox(height: 14),
    const Text('비밀번호', style: _correctionLabelStyle),
    const SizedBox(height: 14),
    TextField(
      key: const Key('login-password-field'),
      controller: _password,
      enabled: !loading,
      obscureText: _obscure,
      textInputAction: TextInputAction.done,
      style: _correctionFieldStyle,
      decoration: p1FieldDecoration(
        hint: '••••••••',
        suffixIcon: _obscureToggle(),
      ).copyWith(suffixIconConstraints: const BoxConstraints(minWidth: 32)),
      onChanged: (_) {
        if (_error != null) _clearError();
      },
      onSubmitted: (_) => _submit(),
    ),
    const SizedBox(height: 14),
    Text(_error!, style: _errorStyle),
    const SizedBox(height: 14),
    OutlinedButton(
      style: p1OutlinedButtonStyle.copyWith(
        textStyle: const WidgetStatePropertyAll(
          TextStyle(fontSize: 15, fontWeight: FontWeight.w700, height: 1.5),
        ),
      ),
      onPressed: loading ? null : _recover,
      child: const Text('비밀번호를 잊으셨나요?'),
    ),
  ];
}

class _RecoveryScreen extends StatefulWidget {
  const _RecoveryScreen({required this.resetPassword, required this.email});

  final bool resetPassword;
  final String email;

  @override
  State<_RecoveryScreen> createState() => _RecoveryScreenState();
}

class _RecoveryScreenState extends State<_RecoveryScreen> {
  late final _first = TextEditingController(
    text: widget.resetPassword ? widget.email : '',
  );
  final _school = TextEditingController();
  bool _done = false;
  String? _error;

  @override
  void dispose() {
    _first.dispose();
    _school.dispose();
    super.dispose();
  }

  void _advance() {
    if (_done) {
      Navigator.pop(context);
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _error = widget.resetPassword
          ? (isAuthEmail(_first.text) ? null : '올바른 이메일 형식을 입력해 주세요.')
          : (_first.text.trim().isEmpty || _school.text.trim().isEmpty)
          ? '이름과 소속 학교를 입력해 주세요.'
          : null;
      _done = _error == null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final reset = widget.resetPassword;
    const labelStyle = TextStyle(
      fontSize: 13,
      fontWeight: FontWeight.w700,
      height: 1.5,
      color: AppColors.p1Text,
    );
    const fieldStyle = TextStyle(
      fontSize: 18,
      height: 1.5,
      color: AppColors.p1Text,
    );
    // `01-A 이메일 찾기` (45:1215) / `02-A 비밀번호 재설정` (45:1239) /
    // `02-B 재설정 안내` (45:1251): 본문 py12 gap14; info card `bg-[#f7f7fa]`
    // `rounded-[20px]` `p-[16px]` gap 8.
    Widget infoCard(String title, String body) => Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.p1Fill,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: labelStyle.copyWith(fontSize: 14)),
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

    return AuthStepLayout(
      label: '',
      title: reset ? (_done ? '이메일 재설정' : '비밀번호 재설정') : '이메일 찾기',
      onBack: () => Navigator.pop(context),
      bodyGap: 12,
      bodyBottom: 12,
      action: FilledButton(
        style: p1PrimaryButtonStyle.copyWith(
          textStyle: const WidgetStatePropertyAll(
            TextStyle(fontSize: 15, fontWeight: FontWeight.w700, height: 1.5),
          ),
        ),
        onPressed: _advance,
        child: Text(
          _done
              ? '로그인으로 돌아가기'
              : reset
              ? '재설정 안내 받기'
              : '이메일 인증',
        ),
      ),
      children: [
        if (_done)
          reset
              ? infoCard(
                  '이메일을 확인해 주세요',
                  '${_first.text.trim()}로\n비밀번호 재설정 안내를 보냈어요.',
                )
              : infoCard('본인 확인 완료 예시', '가입 계정  st•••••@hanyang.ac.kr')
        else ...[
          Text(
            reset
                ? '가입한 이메일로 비밀번호 재설정 안내를 보내드려요.'
                : '학교 인증 정보를 바탕으로 계정을 확인하는 제안 흐름입니다. 실제 본인 확인 방식은 미확정입니다.',
            style: TextStyle(
              fontSize: reset ? 13 : 12,
              height: 1.5,
              color: AppColors.p1Text,
            ),
          ),
          const SizedBox(height: 14),
          Text(reset ? '이메일' : '이름', style: labelStyle),
          const SizedBox(height: 14),
          TextField(
            controller: _first,
            keyboardType: reset
                ? TextInputType.emailAddress
                : TextInputType.name,
            style: fieldStyle,
            decoration: p1FieldDecoration(
              hint: reset ? 'student@hanyang.ac.kr' : '김학생',
            ),
          ),
          if (!reset) ...[
            const SizedBox(height: 14),
            const Text('소속 학교', style: labelStyle),
            const SizedBox(height: 14),
            TextField(
              controller: _school,
              style: fieldStyle,
              decoration: p1FieldDecoration(hint: '한양대학교'),
            ),
            const SizedBox(height: 14),
            infoCard('본인 확인 완료 예시', '가입 계정  st•••••@hanyang.ac.kr'),
          ],
          if (_error != null) ...[
            const SizedBox(height: 14),
            Text(
              _error!,
              style: const TextStyle(
                fontSize: 13,
                height: 1.5,
                color: AppColors.p1Text,
              ),
            ),
          ],
        ],
      ],
    );
  }
}

/// Page 1 bottom sheet used by the section-15 frames (13-X 650:5726,
/// 13-BS 650:5789, 06-N 650:6120, 05-WD 650:5993, 14-I 650:6477, 15-G
/// 650:7489, 15-H 650:7646): white, top r32, pt28 pb48 px20, gap 12,
/// grabber 36×5 `#d9dae1`, 20pt bold title, 13pt `#5f6372` body, dim 28%.
///
/// Returns the label of the tapped button, or `null` when dismissed.
Future<String?> showP1Sheet(
  BuildContext context, {
  required String title,
  String? caption,
  String? subtitle,
  double subtitleSize = 14,
  String? body,
  Color bodyColor = AppColors.p1TextSub,
  required String primary,
  String? secondary,
  bool primaryDestructive = false,
  bool secondaryDestructive = false,
  bool stadiumButtons = false,
  Key? primaryKey,
}) => showModalBottomSheet<String>(
  context: context,
  useRootNavigator: true,
  isScrollControlled: true,
  backgroundColor: AppColors.sheet,
  barrierColor: const Color(0x47000000),
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
  ),
  builder: (context) {
    final shape = WidgetStatePropertyAll<OutlinedBorder>(
      stadiumButtons
          ? const StadiumBorder()
          : RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
    );
    final dangerStyle = p1OutlinedButtonStyle.copyWith(
      shape: shape,
      foregroundColor: const WidgetStatePropertyAll(_p1Danger),
      side: const WidgetStatePropertyAll(BorderSide(color: _p1DangerBorder)),
    );
    final primaryStyle = primaryDestructive
        ? dangerStyle
        : p1PrimaryButtonStyle.copyWith(shape: shape);
    return Stack(
      children: [
        Positioned(
          top: 8,
          left: 0,
          right: 0,
          child: Center(
            child: Container(
              width: 36,
              height: 5,
              decoration: BoxDecoration(
                color: _p1SheetGrabber,
                borderRadius: BorderRadius.circular(3),
              ),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 28, 20, 48),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  height: 1.5,
                  color: AppColors.p1Text,
                ),
              ),
              if (caption != null) ...[
                const SizedBox(height: 12),
                Text(
                  caption,
                  style: const TextStyle(
                    fontSize: 12,
                    height: 1.5,
                    color: AppColors.p1TextSub,
                  ),
                ),
              ],
              if (subtitle != null) ...[
                const SizedBox(height: 12),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: subtitleSize,
                    fontWeight: FontWeight.w700,
                    height: 1.5,
                    color: AppColors.p1Text,
                  ),
                ),
              ],
              if (body != null) ...[
                const SizedBox(height: 12),
                Text(
                  body,
                  style: TextStyle(fontSize: 13, height: 1.5, color: bodyColor),
                ),
              ],
              const SizedBox(height: 28), // gap 12 + 간격 4 + gap 12
              if (primaryDestructive)
                OutlinedButton(
                  key: primaryKey,
                  style: primaryStyle,
                  onPressed: () => Navigator.pop(context, primary),
                  child: Text(primary),
                )
              else
                FilledButton(
                  key: primaryKey,
                  style: primaryStyle,
                  onPressed: () => Navigator.pop(context, primary),
                  child: Text(primary),
                ),
              if (secondary != null) ...[
                const SizedBox(height: 12),
                OutlinedButton(
                  style: secondaryDestructive
                      ? dangerStyle
                      : p1OutlinedButtonStyle.copyWith(shape: shape),
                  onPressed: () => Navigator.pop(context, secondary),
                  child: Text(secondary),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  },
);

/// 그래버 (650:5889 `#d9dae1`); not in AppColors.
const _p1SheetGrabber = Color(0xFFD9DAE1);

/// 삭제/철회 label (650:7644 `#d93a3a`); not in AppColors.
const _p1Danger = Color(0xFFD93A3A);

/// 삭제/철회 border (650:7643 `#f2c4c4`); not in AppColors.
const _p1DangerBorder = Color(0xFFF2C4C4);
