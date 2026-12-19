import 'package:material_ui/material_ui.dart';

import '../state/app_state.dart';
import '../state/demo_ui_state.dart';
import '../theme/app_theme.dart';
import '../preview/preview_backend.dart';
import '../widgets/common_widgets.dart';
import '../widgets/kinetic.dart';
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

  Future<void> _openSignup(BuildContext context) async {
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
  }

  @override
  Widget build(BuildContext context) {
    OnboardingScreen.bindDemoState(appState, demoState);
    final notice = appState.sessionNotice;
    final topInset = MediaQuery.paddingOf(context).top;
    final bottomInset = MediaQuery.paddingOf(context).bottom;

    void openSocial(String provider) => Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) =>
            SocialAuthDemoScreen(provider: provider, appState: appState),
      ),
    );

    Widget social(String provider, Color bg, Widget mark) => Semantics(
      button: true,
      label: '$provider로 계속하기',
      child: PressableScale(
        scale: 0.9,
        child: Material(
          color: bg,
          shape: const CircleBorder(side: BorderSide(color: Color(0xFFE3E3E8))),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => openSocial(provider),
            child: SizedBox.square(dimension: 48, child: Center(child: mark)),
          ),
        ),
      ),
    );

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Stack(
        fit: StackFit.expand,
        children: [
          const SoftMeshBackdrop(),
          LayoutBuilder(
            builder: (context, box) => SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: box.maxHeight),
                child: IntrinsicHeight(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      SizedBox(
                        height: topInset + 48,
                        child: Align(
                          alignment: Alignment.bottomRight,
                          child: Padding(
                            padding: const EdgeInsets.only(right: 12),
                            child: PreviewBackend.enabled
                                ? Opacity(
                                    // 최종 프로토타입 캡처에서는 보이지 않게 한다.
                                    opacity: PreviewBackend.finalPrototype ? 0 : 1,
                                    child: TextButton(
                                    key: const Key('preview-demo-login'),
                                    onPressed: () => appState.login(
                                      email: 'student@hanyang.ac.kr',
                                      password: 'preview',
                                    ),
                                    style: TextButton.styleFrom(
                                      foregroundColor: Colors.white,
                                      backgroundColor: const Color(0x2EFFFFFF),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 14,
                                      ),
                                      shape: const StadiumBorder(),
                                    ),
                                    child: const Text(
                                      '데모로 둘러보기',
                                      style: TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                  )
                                : const SizedBox.shrink(),
                          ),
                        ),
                      ),
                      const Spacer(flex: 2),
                      // 로고: 판 없이 배경 위에 바로. 아래 옅은 그림자로 떠 있는 느낌만.
                      FadeSlideIn(
                        child: Hover(
                          child: Center(
                            child: SizedBox(
                              width: 150,
                              height: 150,
                              child: Stack(
                                alignment: Alignment.center,
                                children: [
                                  Positioned(
                                    bottom: 6,
                                    child: Container(
                                      width: 84,
                                      height: 14,
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(99),
                                        boxShadow: const [
                                          BoxShadow(
                                            color: Color(0x2E3A2580),
                                            blurRadius: 18,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  const ProzLogo(size: 136),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      FadeSlideIn(
                        index: 1,
                        child: Center(
                          child: Text(
                            'ProZ',
                            style: displayTitleStyle.copyWith(
                              fontSize: 30,
                              color: AppColors.p1Text,
                            ),
                          ),
                        ),
                      ),
                      const Spacer(flex: 2),
                      Padding(
                        padding: EdgeInsets.fromLTRB(
                          24,
                          0,
                          24,
                          bottomInset + 8,
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const FadeSlideIn(
                              index: 2,
                              child: Text(
                                '팀 프로젝트,\n함께 시작해요',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 24,
                                  fontWeight: FontWeight.w700,
                                  height: 1.35,
                                  letterSpacing: -0.6,
                                  color: AppColors.p1Text,
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                            const FadeSlideIn(
                              index: 3,
                              child: Text(
                                '관심 분야와 역할을 알려주면\nAI가 꼭 맞는 팀원을 찾아드려요.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 14.5,
                                  height: 1.55,
                                  color: AppColors.p1TextSub,
                                ),
                              ),
                            ),
                            const SizedBox(height: 36),
                            if (notice != null) ...[
                              ErrorBanner(
                                message: notice,
                                onDismiss: appState.clearSessionNotice,
                              ),
                              const SizedBox(height: 12),
                            ],
                            FilledButton(
                              key: const Key('start-signup-demo-button'),
                              style: p1PrimaryButtonStyle,
                              onPressed: () => _openSignup(context),
                              child: const Text('회원가입하고 시작하기'),
                            ),
                            const SizedBox(height: 4),
                            TextButton(
                              key: const Key('start-login-button'),
                              onPressed: () => _openLogin(context),
                              style: TextButton.styleFrom(
                                foregroundColor: AppColors.p1Text,
                                minimumSize: const Size.fromHeight(48),
                              ),
                              child: const Text(
                                '이미 계정이 있어요',
                                style: TextStyle(
                                  fontSize: 14.5,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              spacing: 14,
                              children: [
                                social(
                                  '카카오',
                                  const Color(0xFFFDDC3F),
                                  Image.asset(
                                    'assets/images/login_kakao.png',
                                    width: 48,
                                    height: 48,
                                    filterQuality: FilterQuality.high,
                                  ),
                                ),
                                social(
                                  'Google',
                                  Colors.white,
                                  Image.asset(
                                    'assets/images/login_google.png',
                                    width: 22,
                                    height: 22,
                                    filterQuality: FilterQuality.high,
                                  ),
                                ),
                                social(
                                  'Apple',
                                  AppColors.ink,
                                  const Icon(
                                    Icons.apple,
                                    size: 22,
                                    color: Colors.white,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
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

    final secondaryLabel = provider == '카카오' ? '카카오톡으로 바로가기' : '기존 가입 계정으로 로그인';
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
