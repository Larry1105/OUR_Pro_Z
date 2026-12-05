import 'package:material_ui/material_ui.dart';

import '../core/api_exception.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common_widgets.dart';

const authTitleStyle = TextStyle(
  fontSize: 28,
  fontWeight: FontWeight.w800,
  height: 1.43,
  color: AppColors.textPrimary,
);
const authHelperStyle = TextStyle(fontSize: 12, color: AppColors.textSecondary);
const authLabelStyle = TextStyle(
  fontSize: 13,
  fontWeight: FontWeight.w700,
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
    this.backKey,
    this.progress,
    this.previousLabel,
    this.footer,
    this.bodyGap = 64,
  });

  final String label;
  final String title;
  final VoidCallback onBack;
  final List<Widget> children;
  final Widget action;
  final Key? backKey;
  final Widget? progress;
  final String? previousLabel;
  final Widget? footer;
  final double bodyGap;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        minimum: const EdgeInsets.fromLTRB(24, 0, 24, 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.only(top: 14, bottom: 12),
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton(
                      key: backKey,
                      style: TextButton.styleFrom(
                        minimumSize: const Size(40, 32),
                        padding: const EdgeInsets.only(right: 10),
                        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                      onPressed: onBack,
                      child: Text(
                        label.isEmpty ? '←' : '←  $label',
                        style: authHelperStyle,
                      ),
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(title, style: authTitleStyle),
                  SizedBox(height: bodyGap),
                  ...children,
                ],
              ),
            ),
            if (progress != null) ...[progress!, const SizedBox(height: 10)],
            action,
            if (previousLabel != null)
              TextButton(
                onPressed: onBack,
                child: Text(previousLabel!, style: authHelperStyle),
              ),
            ?footer,
          ],
        ),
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
          bodyGap: 64,
          progress: FigmaStepProgressBar(
            currentStep: _passwordStep ? 2 : 1,
            totalSteps: 2,
          ),
          previousLabel: '← 이전 항목으로 돌아가기',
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
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(
                    emailError
                        ? '이메일 수정하기'
                        : _credentialError
                        ? '다시 입력하기'
                        : _passwordStep
                        ? '로그인'
                        : '다음 · 비밀번호',
                  ),
          ),
          footer: const CollapsibleDemoInfo(
            title: '개발용',
            children: [Text('POST /v1/auth/token · GET /v1/me')],
          ),
          children: [
            if (!_passwordStep) ...[
              const Text('이메일', style: authLabelStyle),
              const SizedBox(height: 16),
              TextField(
                key: const Key('login-email-field'),
                controller: _email,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                style: const TextStyle(fontSize: 20),
                decoration: const InputDecoration(
                  hintText: 'student@hanyang.ac.kr',
                  filled: true,
                  fillColor: AppColors.surfaceMuted,
                  hintStyle: TextStyle(
                    fontSize: 20,
                    color: AppColors.placeholder,
                  ),
                ),
                onChanged: (_) {
                  if (_error != null) _clearError();
                },
                onSubmitted: (_) => _next(),
              ),
              const SizedBox(height: 14),
              if (emailError) ...[
                Text(_error!, style: authLabelStyle),
                const SizedBox(height: 6),
                const Text(
                  '입력 예시 student@hanyang.ac.kr',
                  style: authHelperStyle,
                ),
              ] else
                const Text('가입할 때 사용한 이메일을 입력해 주세요.', style: authHelperStyle),
            ] else ...[
              FigmaMutedBox(
                child: Row(
                  children: [
                    Text(
                      _credentialError ? '이메일' : '로그인 계정',
                      style: authLabelStyle,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(_email.text.trim(), textAlign: TextAlign.end),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),
              const Text('비밀번호', style: authLabelStyle),
              const SizedBox(height: 10),
              TextField(
                key: const Key('login-password-field'),
                controller: _password,
                enabled: !loading,
                obscureText: _obscure,
                textInputAction: TextInputAction.done,
                decoration: InputDecoration(
                  hintText: '••••••••••',
                  filled: true,
                  fillColor: AppColors.surfaceMuted,
                  suffixIcon: IconButton(
                    tooltip: _obscure ? '비밀번호 표시' : '비밀번호 숨기기',
                    icon: Icon(
                      _obscure
                          ? Icons.visibility_outlined
                          : Icons.visibility_off_outlined,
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
                const SizedBox(height: 10),
                Text(_error!, style: authLabelStyle),
              ] else
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('로그인 상태 유지'),
                  value: _keepLoggedIn,
                  onChanged: loading
                      ? null
                      : (value) => setState(() => _keepLoggedIn = value!),
                ),
            ],
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton(
                onPressed: loading ? null : _recover,
                style: TextButton.styleFrom(padding: EdgeInsets.zero),
                child: Text(_passwordStep ? '비밀번호를 잊으셨나요?' : '이메일을 잊으셨나요?'),
              ),
            ),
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
          FigmaMutedBox(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  reset ? '이메일을 확인해 주세요' : '본인 확인 완료 예시',
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 8),
                Text(
                  reset
                      ? '${_first.text.trim()} · 비밀번호 재설정 안내 예시'
                      : '가입 계정 st•••••@hanyang.ac.kr',
                ),
              ],
            ),
          )
        else ...[
          Text(
            reset
                ? '가입한 이메일로 비밀번호 재설정 안내를 받는 예시예요.'
                : '학교 인증 정보를 바탕으로 계정을 확인하는 예시예요.',
            style: authHelperStyle,
          ),
          const SizedBox(height: 20),
          Text(reset ? '이메일' : '이름', style: authLabelStyle),
          const SizedBox(height: 8),
          TextField(
            controller: _first,
            keyboardType: reset
                ? TextInputType.emailAddress
                : TextInputType.name,
            decoration: InputDecoration(
              hintText: reset ? 'student@hanyang.ac.kr' : '김학생',
            ),
          ),
          if (!reset) ...[
            const SizedBox(height: 18),
            const Text('소속 학교', style: authLabelStyle),
            const SizedBox(height: 8),
            TextField(
              controller: _school,
              decoration: const InputDecoration(hintText: '한양대학교'),
            ),
          ],
          if (_error != null) ...[
            const SizedBox(height: 8),
            Text(_error!, style: authHelperStyle),
          ],
        ],
      ],
    );
  }
}
