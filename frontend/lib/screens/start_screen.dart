import 'package:flutter_svg/flutter_svg.dart';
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
    final topInset = MediaQuery.paddingOf(context).top;
    final compact = MediaQuery.sizeOf(context).height < 660;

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
            padding: EdgeInsets.fromLTRB(24, topInset + 6, 24, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                SvgPicture.asset(
                  'assets/icons/logo_rocket_header.svg',
                  width: 32.35,
                  height: 30,
                ),
                const SizedBox(height: 10),
                const Text(
                  'ProZ',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w700,
                    height: 18 / 22,
                    color: AppColors.accent,
                  ),
                ),
                const SizedBox(height: 10),
                const Text(
                  '함께할 팀원 찾기',
                  style: TextStyle(
                    fontSize: 27,
                    fontWeight: FontWeight.w700,
                    height: 41 / 27,
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 16),
              children: [
                if (notice != null) ...[
                  ErrorBanner(
                    message: notice,
                    onDismiss: appState.clearSessionNotice,
                  ),
                  const SizedBox(height: 16),
                ],
                const Text(
                  '계정으로 시작하기',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w400,
                    height: 18 / 12,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 16),
                for (final (provider, bgColor, fgColor, borderColor) in const [
                  ('카카오', AppColors.kakaoBg, AppColors.textPrimary, null),
                  (
                    'Google',
                    AppColors.surface,
                    AppColors.textPrimary,
                    AppColors.border,
                  ),
                  ('Apple', AppColors.appleBg, Colors.white, null),
                ]) ...[
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      backgroundColor: bgColor,
                      foregroundColor: fgColor,
                      side: borderColor == null
                          ? BorderSide.none
                          : BorderSide(color: borderColor),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppRadii.control),
                      ),
                      padding: const EdgeInsets.all(14),
                      minimumSize: const Size(double.infinity, 51),
                      textStyle: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        height: 23 / 15,
                      ),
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
                  const SizedBox(height: 16),
                ],
                Center(
                  child: TextButton(
                    key: const Key('start-login-button'),
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.accent,
                      minimumSize: Size.zero,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      textStyle: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        height: 21 / 14,
                      ),
                    ),
                    onPressed: () => _openLogin(context),
                    child: const Text('이메일로 로그인'),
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
                key: const Key('start-signup-demo-button'),
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadii.button),
                  ),
                  padding: const EdgeInsets.all(14),
                  minimumSize: const Size(double.infinity, 51),
                  textStyle: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    height: 23 / 15,
                  ),
                ),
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
            ),
          ),
        ],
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

    final secondaryLabel =
        provider == '카카오' ? '카카오톡으로 바로가기' : '기존 가입 계정으로 로그인';

    return AuthStepLayout(
      label: '',
      title: '$provider 인증',
      onBack: () => Navigator.pop(context),
      bodyGap: 12,
      action: FilledButton(
        onPressed: login,
        child: const Text('인증하고 계속하기'),
      ),
      children: [
        FigmaCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '$provider 계정으로 인증',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  height: 1.5,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'student@example.com',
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
        const SizedBox(height: 14),
        OutlinedButton(
          onPressed: login,
          child: Text(secondaryLabel),
        ),
      ],
    );
  }
}
