import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../core/api_exception.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common_widgets.dart';

const authTitleStyle = TextStyle(
  fontSize: 27,
  fontWeight: FontWeight.w700,
  height: 41 / 27,
  color: AppColors.textPrimary,
);
const authHelperStyle = TextStyle(
  fontSize: 12,
  fontWeight: FontWeight.w400,
  height: 18 / 12,
  color: AppColors.textSecondary,
);
const authLabelStyle = TextStyle(
  fontSize: 13,
  fontWeight: FontWeight.w700,
  height: 20 / 13,
  color: AppColors.textSecondary,
);

bool isAuthEmail(String input) =>
    RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(input.trim());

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
    this.previousCentered = true,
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
  final bool previousCentered;

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;
    final compact = MediaQuery.sizeOf(context).height < 660;
    final hasStepLabel = label.isNotEmpty;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            color: AppColors.surface,
            constraints: BoxConstraints(
              minHeight: topInset + (compact ? 104 : 148),
            ),
            padding: EdgeInsets.fromLTRB(
              24,
              topInset + (hasStepLabel ? 6 : 12),
              24,
              12,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                if (headerTop != null) ...[
                  headerTop!,
                  const SizedBox(height: 10),
                ],
                TextButton(
                  key: backKey,
                  style: TextButton.styleFrom(
                    foregroundColor: hasStepLabel
                        ? AppColors.textSecondary
                        : const Color(0xFF494454),
                    minimumSize: const Size(32, 24),
                    padding: const EdgeInsets.only(right: 12),
                    alignment: Alignment.centerLeft,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  ),
                  onPressed: onBack,
                  child: hasStepLabel
                      ? Text('←   $label', style: authHelperStyle)
                      : const Text(
                          '‹',
                          style: TextStyle(
                            fontSize: 28,
                            fontWeight: FontWeight.w400,
                            height: 32 / 28,
                            color: Color(0xFF494454),
                          ),
                        ),
                ),
                SizedBox(height: hasStepLabel ? 10 : 14),
                Text(title, style: authTitleStyle),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: EdgeInsets.fromLTRB(24, bodyGap, 24, 16),
              children: children,
            ),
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
                  action,
                  if (previousLabel != null) ...[
                    const SizedBox(height: 10),
                    Align(
                      alignment: previousCentered
                          ? Alignment.center
                          : Alignment.centerLeft,
                      child: TextButton(
                        style: TextButton.styleFrom(
                          foregroundColor: AppColors.textSecondary,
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
                  if (footer != null) ...[
                    const SizedBox(height: 8),
                    footer!,
                  ],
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
      setState(() => _error = '✕ 올바른 이메일 형식을 입력해 주세요.');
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
            ? '✕ 비밀번호가 일치하지 않아요. 다시 입력해 주세요.'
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
          headerTop: !_passwordStep && !correction
              ? Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SvgPicture.asset(
                      'assets/icons/logo_rocket_header.svg',
                      width: 28,
                      height: 26,
                    ),
                    const SizedBox(width: 7),
                    const Text(
                      'ProZ',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: AppColors.brandPurpleBright,
                      ),
                    ),
                  ],
                )
              : null,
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
          progress: correction
              ? null
              : FigmaStepProgressBar(
                  currentStep: _passwordStep ? 2 : 1,
                  totalSteps: 2,
                ),
          previousLabel: correction
              ? null
              : _passwordStep
              ? '← 이전 상태로 돌아가기'
              : '← 이전 화면으로 돌아가기',
          previousCentered: _passwordStep,
          action: FilledButton(
            key: Key(
              _passwordStep ? 'login-submit-button' : 'login-next-button',
            ),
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
          children: [
            if (!_passwordStep) ...[
              if (!emailError) ...[
                const Text(
                  '가입할 때 사용한 이메일을 입력해 주세요.',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w400,
                    height: 18 / 12,
                    color: Color(0xFF595959),
                  ),
                ),
                const SizedBox(height: 16),
              ],
              Text(
                '이메일',
                style: emailError
                    ? const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        height: 1.5,
                        color: AppColors.textPrimary,
                      )
                    : authLabelStyle,
              ),
              SizedBox(height: emailError ? 14 : 16),
              TextField(
                key: const Key('login-email-field'),
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                style: TextStyle(
                  fontSize: emailError ? 18 : 20,
                  height: 1.5,
                  color: AppColors.textPrimary,
                ),
                decoration: InputDecoration(
                  hintText: 'student@hanyang.ac.kr',
                  filled: true,
                  fillColor: AppColors.surface,
                  contentPadding: const EdgeInsets.all(16),
                  hintStyle: TextStyle(
                    fontSize: emailError ? 18 : 20,
                    color: AppColors.placeholder,
                  ),
                ),
                onChanged: (_) {
                  if (_error != null) _clearError();
                },
                onSubmitted: (_) => _next(),
              ),
              if (emailError) ...[
                const SizedBox(height: 14),
                Text(
                  _error!,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w400,
                    height: 1.5,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 14),
                const Text(
                  '입력 예시  student@hanyang.ac.kr',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w400,
                    height: 1.5,
                    color: AppColors.textPrimary,
                  ),
                ),
              ] else ...[
                const SizedBox(height: 16),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(
                    onPressed: loading ? null : _recover,
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.accent,
                      minimumSize: Size.zero,
                      padding: EdgeInsets.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      textStyle: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w400,
                        height: 20 / 13,
                      ),
                    ),
                    child: const Text(' → 이메일을 잊으셨나요?'),
                  ),
                ),
              ],
            ] else if (_credentialError) ...[
              const Text(
                '이메일',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  height: 1.5,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 14),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(AppRadii.control),
                  border: Border.all(color: AppColors.border),
                ),
                child: Text(
                  _email.text.trim(),
                  style: const TextStyle(
                    fontSize: 18,
                    height: 1.5,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                '비밀번호',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  height: 1.5,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 14),
              TextField(
                key: const Key('login-password-field'),
                controller: _password,
                enabled: !loading,
                obscureText: _obscure,
                textInputAction: TextInputAction.done,
                style: const TextStyle(
                  fontSize: 18,
                  height: 1.5,
                  color: AppColors.textPrimary,
                ),
                decoration: InputDecoration(
                  hintText: '••••••••',
                  filled: true,
                  fillColor: AppColors.surface,
                  contentPadding: const EdgeInsets.all(16),
                  hintStyle: const TextStyle(
                    fontSize: 18,
                    color: AppColors.placeholder,
                  ),
                  suffixIcon: IconButton(
                    tooltip: _obscure ? '비밀번호 표시' : '비밀번호 숨기기',
                    icon: Icon(
                      _obscure
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                      size: 20,
                      color: AppColors.textSecondary,
                    ),
                    onPressed: () => setState(() => _obscure = !_obscure),
                  ),
                ),
                onChanged: (_) {
                  if (_error != null) _clearError();
                },
                onSubmitted: (_) => _submit(),
              ),
              const SizedBox(height: 14),
              Text(
                _error!,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w400,
                  height: 1.5,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 14),
              OutlinedButton(
                onPressed: loading ? null : _recover,
                child: const Text('비밀번호를 잊으셨나요?'),
              ),
            ] else ...[
              const Text(
                '로그인 후 홈에서 학교·학과와 대표 역할을\n확인하고 수정할 수 있어요.',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w400,
                  height: 18 / 12,
                  color: Color(0xFF595959),
                ),
              ),
              const SizedBox(height: 16),
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      '로그인 계정',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w400,
                        height: 20 / 13,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _email.text.trim(),
                      textAlign: TextAlign.right,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w400,
                        height: 20 / 13,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                ],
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
                  color: AppColors.textPrimary,
                ),
                decoration: InputDecoration(
                  hintText: '••••••••••',
                  filled: true,
                  fillColor: AppColors.surface,
                  contentPadding: const EdgeInsets.all(16),
                  hintStyle: const TextStyle(
                    fontSize: 20,
                    color: AppColors.placeholder,
                  ),
                  suffixIcon: IconButton(
                    tooltip: _obscure ? '비밀번호 표시' : '비밀번호 숨기기',
                    icon: Icon(
                      _obscure
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
                      size: 20,
                      color: AppColors.textSecondary,
                    ),
                    onPressed: () => setState(() => _obscure = !_obscure),
                  ),
                ),
                onChanged: (_) {
                  if (_error != null) _clearError();
                },
                onSubmitted: (_) => _submit(),
              ),
              if (_error != null) ...[
                const SizedBox(height: 12),
                Text(
                  _error!,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: AppColors.danger,
                  ),
                ),
              ],
              const SizedBox(height: 16),
              InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: loading
                    ? null
                    : () => setState(() => _keepLoggedIn = !_keepLoggedIn),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(
                    children: [
                      const Expanded(
                        child: Text(
                          '로그인 상태 유지',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w400,
                            height: 20 / 13,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                      Container(
                        width: 18,
                        height: 18,
                        decoration: BoxDecoration(
                          color: _keepLoggedIn
                              ? AppColors.primary
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(3),
                          border: Border.all(
                            color: _keepLoggedIn
                                ? AppColors.primary
                                : AppColors.textSecondary,
                            width: 1.2,
                          ),
                        ),
                        child: _keepLoggedIn
                            ? const Icon(
                                Icons.check,
                                size: 13,
                                color: Colors.white,
                              )
                            : null,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton(
                  onPressed: loading ? null : _recover,
                  style: TextButton.styleFrom(
                    foregroundColor: AppColors.accent,
                    minimumSize: Size.zero,
                    padding: EdgeInsets.zero,
                    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    textStyle: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w400,
                      height: 20 / 13,
                    ),
                  ),
                  child: const Text(' → 비밀번호를 잊으셨나요?'),
                ),
              ),
            ],
          ],
        );
      },
    );
  }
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
    return AuthStepLayout(
      label: '',
      title: reset ? (_done ? '이메일 재설정' : '비밀번호 재설정') : '이메일 찾기',
      onBack: () => Navigator.pop(context),
      bodyGap: 12,
      action: FilledButton(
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
          FigmaCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  reset ? '이메일을 확인해 주세요' : '본인 확인 완료 예시',
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    height: 1.5,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  reset
                      ? '${_first.text.trim()}로\n비밀번호 재설정 안내를 보냈어요.'
                      : '가입 계정  st•••••@hanyang.ac.kr',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w400,
                    height: 1.5,
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
            ),
          )
        else ...[
          Text(
            reset
                ? '가입한 이메일로 비밀번호 재설정 안내를 보내드려요.'
                : '학교 인증 정보를 바탕으로 계정을 확인하는 제안 흐름입니다. 실제 본인 확인 방식은 미확정입니다.',
            style: TextStyle(
              fontSize: reset ? 13 : 12,
              fontWeight: FontWeight.w400,
              height: 1.5,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            reset ? '이메일' : '이름',
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              height: 1.5,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 14),
          TextField(
            controller: _first,
            keyboardType: reset
                ? TextInputType.emailAddress
                : TextInputType.name,
            style: const TextStyle(
              fontSize: 18,
              height: 1.5,
              color: AppColors.textPrimary,
            ),
            decoration: InputDecoration(
              hintText: reset ? 'student@hanyang.ac.kr' : '김학생',
              filled: true,
              fillColor: AppColors.surface,
              contentPadding: const EdgeInsets.all(16),
              hintStyle: const TextStyle(
                fontSize: 18,
                color: AppColors.placeholder,
              ),
            ),
          ),
          if (!reset) ...[
            const SizedBox(height: 14),
            const Text(
              '소속 학교',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                height: 1.5,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 14),
            TextField(
              controller: _school,
              style: const TextStyle(
                fontSize: 18,
                height: 1.5,
                color: AppColors.textPrimary,
              ),
              decoration: const InputDecoration(
                hintText: '한양대학교',
                filled: true,
                fillColor: AppColors.surface,
                contentPadding: EdgeInsets.all(16),
                hintStyle: TextStyle(
                  fontSize: 18,
                  color: AppColors.placeholder,
                ),
              ),
            ),
            const SizedBox(height: 14),
            const FigmaCard(
              padding: EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '본인 확인 완료 예시',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      height: 1.5,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  SizedBox(height: 8),
                  Text(
                    '가입 계정  st•••••@hanyang.ac.kr',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w400,
                      height: 1.5,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
          ],
          if (_error != null) ...[
            const SizedBox(height: 12),
            Text(
              _error!,
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.danger,
              ),
            ),
          ],
        ],
      ],
    );
  }
}
