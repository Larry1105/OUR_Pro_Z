import 'package:material_ui/material_ui.dart';

import '../core/api_exception.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common_widgets.dart';

/// Figma 01 이메일 입력 -> 02 비밀번호 입력 두 단계 로그인.
/// 뒤로 가도 이메일을 유지하고, 로그인 중 중복 전송을 막는다.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, required this.appState});

  final AppState appState;

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  int _step = 0; // 0: email, 1: password
  bool _obscurePassword = true;
  bool _keepLoggedIn = false;
  String? _errorMessage;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _goToPasswordStep() {
    final email = _emailController.text.trim();
    if (email.isEmpty || !email.contains('@')) {
      setState(() {
        _errorMessage = '올바른 이메일 주소를 입력해 주세요.';
      });
      return;
    }
    setState(() {
      _errorMessage = null;
      _step = 1;
    });
  }

  void _goBack() {
    if (_step == 1) {
      setState(() {
        _step = 0;
        _errorMessage = null;
      });
    } else {
      Navigator.of(context).pop();
    }
  }

  Future<void> _submitLogin() async {
    if (widget.appState.isLoggingIn) return;
    final email = _emailController.text.trim();
    final password = _passwordController.text;
    if (password.isEmpty) {
      setState(() {
        _errorMessage = '비밀번호를 입력해 주세요.';
      });
      return;
    }

    setState(() {
      _errorMessage = null;
    });

    try {
      await widget.appState.login(email: email, password: password);
      if (mounted && widget.appState.isAuthenticated) {
        Navigator.of(context).popUntil((route) => route.isFirst);
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage = '로그인 중 예기치 않은 오류가 발생했습니다.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.appState,
      builder: (context, _) {
        final isLoading = widget.appState.isLoggingIn;

        return Scaffold(
          appBar: AppBar(
            leading: IconButton(
              key: const Key('login-back-button'),
              icon: const Icon(Icons.arrow_back, size: 20),
              onPressed: isLoading ? null : _goBack,
            ),
            title: Text(
              _step == 0 ? '로그인 · 1/2' : '로그인 · 2/2',
              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
            ),
          ),
          body: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            _step == 0 ? '이메일을\n입력해 주세요' : '비밀번호를\n입력해 주세요',
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              color: AppColors.textPrimary,
                              height: 1.35,
                            ),
                          ),
                          const SizedBox(height: 22),
                          if (_errorMessage != null) ...[
                            ErrorBanner(
                              message: _errorMessage!,
                              onDismiss: () =>
                                  setState(() => _errorMessage = null),
                            ),
                            const SizedBox(height: 14),
                          ],
                          if (_step == 0) ...[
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
                              key: const Key('login-email-field'),
                              controller: _emailController,
                              keyboardType: TextInputType.emailAddress,
                              textInputAction: TextInputAction.next,
                              autofocus: true,
                              decoration: const InputDecoration(
                                hintText: 'student@hanyang.ac.kr',
                              ),
                              onSubmitted: (_) => _goToPasswordStep(),
                            ),
                            const SizedBox(height: 8),
                            const Text(
                              '가입할 때 사용한 이메일을 입력해 주세요.',
                              style: TextStyle(
                                fontSize: 12,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Align(
                              alignment: Alignment.centerLeft,
                              child: TextButton(
                                style: TextButton.styleFrom(
                                  padding: EdgeInsets.zero,
                                  minimumSize: Size.zero,
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                ),
                                onPressed: () => showAppSnackBar(
                                  context,
                                  '계정 찾기는 시안 UI 전용입니다. 테스트 계정 이메일을 입력해 주세요.',
                                ),
                                child: const Text(
                                  '이메일을 잊으셨나요?',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: AppColors.textMuted,
                                    fontWeight: FontWeight.w400,
                                  ),
                                ),
                              ),
                            ),
                          ] else ...[
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text(
                                  '로그인 계정',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Flexible(
                                  child: Text(
                                    _emailController.text.trim(),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: AppColors.textPrimary,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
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
                              key: const Key('login-password-field'),
                              controller: _passwordController,
                              obscureText: _obscurePassword,
                              textInputAction: TextInputAction.done,
                              autofocus: true,
                              enabled: !isLoading,
                              decoration: InputDecoration(
                                hintText: '••••••••••',
                                suffixIcon: IconButton(
                                  icon: Icon(
                                    _obscurePassword
                                        ? Icons.visibility_outlined
                                        : Icons.visibility_off_outlined,
                                    size: 18,
                                  ),
                                  onPressed: () {
                                    setState(() {
                                      _obscurePassword = !_obscurePassword;
                                    });
                                  },
                                ),
                              ),
                              onSubmitted: (_) => _submitLogin(),
                            ),
                            const SizedBox(height: 10),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                const Text(
                                  '로그인 상태 유지',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                                SizedBox(
                                  width: 22,
                                  height: 22,
                                  child: Checkbox(
                                    value: _keepLoggedIn,
                                    onChanged: (v) => setState(
                                      () => _keepLoggedIn = v ?? false,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Align(
                              alignment: Alignment.centerLeft,
                              child: TextButton(
                                style: TextButton.styleFrom(
                                  padding: EdgeInsets.zero,
                                  minimumSize: Size.zero,
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                ),
                                onPressed: () => showAppSnackBar(
                                  context,
                                  '비밀번호 재설정은 시안 UI 전용입니다.',
                                ),
                                child: const Text(
                                  '비밀번호를 잊으셨나요?',
                                  style: TextStyle(
                                    fontSize: 12,
                                    color: AppColors.textMuted,
                                    fontWeight: FontWeight.w400,
                                  ),
                                ),
                              ),
                            ),
                          ],
                          const SizedBox(height: 20),
                          const CollapsibleDemoInfo(
                            title: '시연 정보 · 실제 로그인 연동',
                            children: [
                              Text(
                                'POST /v1/auth/token으로 JWT를 발급받고 GET /v1/me로 프로필을 복원합니다.',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (_step == 0)
                    FilledButton(
                      key: const Key('login-next-button'),
                      onPressed: isLoading ? null : _goToPasswordStep,
                      child: const Text('다음 · 비밀번호'),
                    )
                  else
                    FilledButton(
                      key: const Key('login-submit-button'),
                      onPressed: isLoading ? null : _submitLogin,
                      child: isLoading
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Text('로그인'),
                    ),
                  const SizedBox(height: 6),
                  TextButton(
                    onPressed: isLoading ? null : _goBack,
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
              ),
            ),
          ),
        );
      },
    );
  }
}
