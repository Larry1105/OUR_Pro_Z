import 'package:material_ui/material_ui.dart';

import '../state/app_state.dart';
import '../state/demo_ui_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common_widgets.dart';
import 'login_screen.dart';
import 'signup_demo_screen.dart';

/// Figma 00 시작 화면 (흑·백 와이어프레임 기준)
class StartScreen extends StatelessWidget {
  const StartScreen({
    super.key,
    required this.appState,
    required this.demoState,
  });

  final AppState appState;
  final DemoUiState demoState;

  void _openLogin(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => LoginScreen(appState: appState)),
    );
  }

  void _openSignupDemo(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => SignupDemoScreen(
          demoState: demoState,
          onGoToLogin: () {
            Navigator.of(context).pushReplacement(
              MaterialPageRoute(
                builder: (_) => LoginScreen(appState: appState),
              ),
            );
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final notice = appState.sessionNotice;

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(height: 16),
                      const Text(
                        '대학생의 팀 프로젝트,\n함께 시작해요',
                        style: TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                          height: 1.32,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        '학교 인증으로 시작하는 팀원 매칭',
                        style: TextStyle(
                          fontSize: 13,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 20),
                      if (notice != null) ...[
                        ErrorBanner(
                          message: notice,
                          onDismiss: appState.clearSessionNotice,
                        ),
                        const SizedBox(height: 14),
                      ],
                      Container(
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceMuted,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: AppColors.borderLight),
                        ),
                        child: const Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '관심 있는 프로젝트에서 만나요',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary,
                              ),
                            ),
                            SizedBox(height: 6),
                            Text(
                              '프로젝트를 고르고, 서로의 프로필을 확인한 뒤\n팀 채팅으로 함께 시작해요.',
                              style: TextStyle(
                                fontSize: 12,
                                color: AppColors.textSecondary,
                                height: 1.45,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 24),
                      const Row(
                        children: [
                          Expanded(child: Divider()),
                          Padding(
                            padding: EdgeInsets.symmetric(horizontal: 10),
                            child: Text(
                              '간편 로그인',
                              style: TextStyle(
                                fontSize: 11,
                                color: AppColors.textMuted,
                              ),
                            ),
                          ),
                          Expanded(child: Divider()),
                        ],
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton(
                        onPressed: () => showAppSnackBar(
                          context,
                          '카카오 간편 로그인은 시안 UI 전용입니다. 아래 "또는 이메일로 로그인 →"을 이용해 주세요.',
                        ),
                        child: const Text('카카오로 계속하기'),
                      ),
                      const SizedBox(height: 8),
                      OutlinedButton(
                        onPressed: () => showAppSnackBar(
                          context,
                          'Google 간편 로그인은 시안 UI 전용입니다. 아래 "또는 이메일로 로그인 →"을 이용해 주세요.',
                        ),
                        child: const Text('Google로 계속하기'),
                      ),
                      const SizedBox(height: 8),
                      OutlinedButton(
                        onPressed: () => showAppSnackBar(
                          context,
                          'Apple 간편 로그인은 시안 UI 전용입니다. 아래 "또는 이메일로 로그인 →"을 이용해 주세요.',
                        ),
                        child: const Text('Apple로 계속하기'),
                      ),
                      const SizedBox(height: 14),
                      Center(
                        child: TextButton(
                          key: const Key('start-login-button'),
                          onPressed: () => _openLogin(context),
                          child: const Text(
                            '또는 이메일로 로그인 →',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              FilledButton(
                key: const Key('start-signup-demo-button'),
                onPressed: () => _openSignupDemo(context),
                child: const Text('이메일로 회원가입'),
              ),
              const SizedBox(height: 8),
              const Text(
                '가입 정보는 한 화면에 하나씩 입력해요',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 11, color: AppColors.textMuted),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
