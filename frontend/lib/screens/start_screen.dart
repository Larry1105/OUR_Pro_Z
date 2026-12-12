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

    // `00 시작` (45:2): 헤더 pt8 pb12 px24 gap10, 본문 pt24 px24 gap16,
    // 하단 pt12 pb16 px24.
    return Scaffold(
      backgroundColor: AppColors.surface,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(24, topInset + 8, 24, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SvgPicture.asset(
                      'assets/icons/logo_rocket_header.svg',
                      width: 32.353,
                      height: 30,
                    ),
                    const SizedBox(width: 8),
                    const Text(
                      'ProZ',
                      style: TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w700,
                        color: AppColors.p1Purple,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                const Text('WIREFRAME  /  시작', style: authHelperStyle),
                const SizedBox(height: 10),
                const Text('팀 프로젝트,\n함께 시작해요', style: authTitleStyle),
              ],
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
              children: [
                if (notice != null) ...[
                  ErrorBanner(
                    message: notice,
                    onDismiss: appState.clearSessionNotice,
                  ),
                  const SizedBox(height: 16),
                ],
                // `관심 있는 프로젝트에서 만나요` (45:12).
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.p1HeroBg,
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        height: 21,
                        child: Row(
                          children: [
                            FigmaIconTile(
                              assetPath: 'assets/icons/icon_users.svg',
                              backgroundColor: AppColors.p1HeroBg,
                            ),
                            SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                '함께할 팀원을 찾아보세요',
                                style: TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  height: 21 / 14,
                                  color: AppColors.p1Text,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      SizedBox(height: 8),
                      Text(
                        '관심 분야와 역할, 원하는 조건을 바탕으로\n프로젝트 팀원을 만날 수 있어요.',
                        style: TextStyle(
                          fontSize: 13,
                          height: 20 / 13,
                          color: AppColors.p1TextSub,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                const Text('간편 로그인', style: authHelperStyle),
                const SizedBox(height: 16),
                for (final (provider, bgColor, fgColor, borderColor) in const [
                  ('카카오', AppColors.kakaoBg, AppColors.p1Text, null),
                  (
                    'Google',
                    AppColors.surface,
                    AppColors.p1Text,
                    AppColors.p1CardBorder,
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
                        borderRadius: BorderRadius.circular(14),
                      ),
                      padding: const EdgeInsets.all(14),
                      minimumSize: Size(
                        double.infinity,
                        borderColor == null ? 51 : 53,
                      ),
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
                // `링크 + 꺾쇠` (534:3126).
                GestureDetector(
                  key: const Key('start-login-button'),
                  behavior: HitTestBehavior.opaque,
                  onTap: () => _openLogin(context),
                  child: Row(
                    children: [
                      const Expanded(
                        child: Text(
                          '또는 이메일로 로그인',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            height: 21 / 14,
                            color: AppColors.p1Text,
                          ),
                        ),
                      ),
                      SvgPicture.asset(
                        'assets/icons/chevron_right_dark.svg',
                        width: 6,
                        height: 11,
                      ),
                    ],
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
                style: p1PrimaryButtonStyle,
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
    const buttonText = WidgetStatePropertyAll(
      TextStyle(fontSize: 15, fontWeight: FontWeight.w700, height: 1.5),
    );

    // `00-A Apple 인증` (45:1203) / `00-G` (45:1191) / `00-K` (45:1179).
    return AuthStepLayout(
      label: '',
      title: '$provider 인증',
      onBack: () => Navigator.pop(context),
      bodyGap: 12,
      bodyBottom: 12,
      action: FilledButton(
        style: p1PrimaryButtonStyle.copyWith(textStyle: buttonText),
        onPressed: login,
        child: const Text('인증하고 계속하기'),
      ),
      children: [
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.p1Fill,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '$provider 계정으로 인증',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  height: 1.5,
                  color: AppColors.p1Text,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'student@example.com',
                style: TextStyle(
                  fontSize: 13,
                  height: 1.5,
                  color: AppColors.p1Text,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        OutlinedButton(
          style: p1OutlinedButtonStyle.copyWith(textStyle: buttonText),
          onPressed: login,
          child: Text(secondaryLabel),
        ),
      ],
    );
  }
}
