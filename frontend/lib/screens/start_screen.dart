import 'package:material_ui/material_ui.dart';

import '../state/app_state.dart';
import '../state/demo_ui_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common_widgets.dart';
import 'login_screen.dart';
import 'onboarding_screen.dart';
import 'signup_demo_screen.dart';

class StartScreen extends StatelessWidget {
  const StartScreen({
    super.key,
    required this.appState,
    required this.demoState,
  });

  final AppState appState;
  final DemoUiState demoState;

  void _openLogin(BuildContext context) {
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => LoginScreen(appState: appState)));
  }

  @override
  Widget build(BuildContext context) {
    OnboardingScreen.bindDemoState(appState, demoState);
    final notice = appState.sessionNotice;
    final compact = MediaQuery.sizeOf(context).height < 660;
    return Scaffold(
      body: SafeArea(
        minimum: const EdgeInsets.fromLTRB(24, 0, 24, 38),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: ListView(
                padding: EdgeInsets.only(top: compact ? 32 : 48, bottom: 10),
                children: [
                  const Text('팀 프로젝트,\n함께 시작해요', style: authTitleStyle),
                  SizedBox(height: compact ? 26 : 58),
                  if (notice != null) ...[
                    ErrorBanner(
                      message: notice,
                      onDismiss: appState.clearSessionNotice,
                    ),
                    const SizedBox(height: 12),
                  ],
                  const FigmaMutedBox(
                    bordered: false,
                    padding: EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '함께할 팀원을 찾아보세요',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                        SizedBox(height: 7),
                        Text(
                          '관심 분야와 역할, 원하는 조건을 바탕으로\n프로젝트 팀원을 만날 수 있어요.',
                          style: TextStyle(
                            fontSize: 13,
                            height: 1.5,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text('간편 로그인', style: authHelperStyle),
                  const SizedBox(height: 14),
                  for (final provider in ['카카오', 'Google', 'Apple']) ...[
                    OutlinedButton(
                      style: OutlinedButton.styleFrom(
                        minimumSize: const Size(0, 53),
                      ),
                      onPressed: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => SocialAuthDemoScreen(
                            provider: provider,
                            appState: appState,
                          ),
                        ),
                      ),
                      child: Text('$provider로 계속하기'),
                    ),
                    if (provider != 'Apple') SizedBox(height: compact ? 9 : 16),
                  ],
                  const SizedBox(height: 4),
                  Center(
                    child: TextButton(
                      key: const Key('start-login-button'),
                      onPressed: () => _openLogin(context),
                      child: const Text('또는 이메일로 로그인 →'),
                    ),
                  ),
                ],
              ),
            ),
            FilledButton(
              key: const Key('start-signup-demo-button'),
              style: FilledButton.styleFrom(minimumSize: const Size(0, 53)),
              onPressed: () async {
                final navigator = Navigator.of(context);
                final finished = await navigator.push<bool>(
                  MaterialPageRoute(
                    builder: (context) => SignupDemoScreen(
                      demoState: demoState,
                      appState: appState,
                      onGoToLogin: () => Navigator.pop(context, true),
                    ),
                  ),
                );
                if (finished == true && context.mounted) _openLogin(context);
              },
              child: const Text('회원가입'),
            ),
          ],
        ),
      ),
    );
  }
}

class SocialAuthDemoScreen extends StatelessWidget {
  const SocialAuthDemoScreen({
    super.key,
    required this.provider,
    required this.appState,
  });

  final String provider;
  final AppState appState;

  @override
  Widget build(BuildContext context) {
    void login() => Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => LoginScreen(appState: appState)),
    );

    return AuthStepLayout(
      label: '',
      title: '$provider 인증',
      onBack: () => Navigator.pop(context),
      action: FilledButton(onPressed: login, child: const Text('인증하고 계속하기')),
      children: [
        FigmaMutedBox(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '$provider 계정으로 인증',
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 8),
              const Text('student@example.com'),
            ],
          ),
        ),
        TextButton(onPressed: login, child: const Text('기존 가입 계정으로 로그인')),
      ],
    );
  }
}
