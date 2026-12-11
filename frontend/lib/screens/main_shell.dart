import 'package:material_ui/material_ui.dart';

import '../models/demo_models.dart';
import '../state/app_state.dart';
import '../state/demo_ui_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common_widgets.dart';
import 'calendar_screen.dart';
import 'community_screen.dart';
import 'home_screen.dart';
import 'matching_screen.dart';
import 'mypage_screen.dart';
import 'onboarding_screen.dart';

class MainShell extends StatefulWidget {
  const MainShell({super.key, required this.appState, required this.demoState});

  final AppState appState;
  final DemoUiState demoState;

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _tabIndex = 0;
  String? _onboardingPromptedUserId;
  bool _onboardingCheckScheduled = false;

  @override
  void initState() {
    super.initState();
    OnboardingScreen.bindDemoState(widget.appState, widget.demoState);
    widget.appState.addListener(_scheduleOnboardingCheck);
    _scheduleOnboardingCheck();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Subscribe to route status so when LoginScreen pops and MainShell becomes current,
    // first-login onboarding opens after popUntil completes instead of being popped by it.
    if (ModalRoute.of(context)?.isCurrent == true) {
      _scheduleOnboardingCheck();
    }
  }

  @override
  void dispose() {
    widget.appState.removeListener(_scheduleOnboardingCheck);
    super.dispose();
  }

  void _scheduleOnboardingCheck() {
    if (_onboardingCheckScheduled) return;
    _onboardingCheckScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _onboardingCheckScheduled = false;
      _maybePromptOnboarding();
    });
  }

  void _maybePromptOnboarding() {
    if (!mounted) return;
    final me = widget.appState.me;
    if (me == null) {
      _onboardingPromptedUserId = null;
      return;
    }
    if (widget.appState.isLoggingIn) {
      return;
    }
    final route = ModalRoute.of(context);
    if (route != null && !route.isCurrent) {
      return;
    }
    if (me.needsFirstLoginOnboarding && _onboardingPromptedUserId != me.userId) {
      _onboardingPromptedUserId = me.userId;
      _openOnboarding(isReplay: false);
    } else if (!me.needsFirstLoginOnboarding && widget.demoState.needsOnboarding) {
      widget.demoState.completeOnboarding();
      _openOnboarding(isReplay: true);
    }
  }

  void _selectTab(int idx) {
    if (_tabIndex == 1 && idx != 1) {
      widget.appState.stopPolling();
    }
    setState(() => _tabIndex = idx);
  }

  void _openOnboarding({bool isReplay = true}) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (routeContext) => OnboardingScreen(
          demoState: widget.demoState,
          appState: widget.appState,
          displayName: widget.appState.me?.name,
          isReplay: isReplay,
          onComplete: () {
            widget.demoState.completeOnboarding();
            Navigator.of(routeContext).pop();
          },
          onWriteIntroduction: () {
            widget.demoState.completeOnboarding();
            Navigator.of(routeContext).pop();
            _selectTab(4);
          },
        ),
      ),
    );
  }

  void _joinProjectWithContest(ContestItem contest) {
    prepareContestMatching(widget.demoState, contest);
    _selectTab(1);
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: Listenable.merge([widget.appState, widget.demoState]),
      builder: (context, _) {
        final me = widget.appState.me;
        final demoTeamNames = widget.appState.teams
            .map((t) => '#${t.keywords.join(" ")} (${t.members.length}명)')
            .toList();

        Widget body;
        switch (_tabIndex) {
          case 0:
            body = HomeScreen(
              appState: widget.appState,
              demoState: widget.demoState,
              onSelectTab: _selectTab,
              onOpenOnboarding: _openOnboarding,
            );
          case 1:
            body = MatchingScreen(
              appState: widget.appState,
              demoState: widget.demoState,
              onSelectTab: _selectTab,
            );
          case 2:
            body = CommunityScreen(
              demoState: widget.demoState,
              currentUserName: me?.name ?? '학생',
              currentUserSchool: me?.school ?? 'hanbit',
              currentUserDepartment: me?.department ?? '전공',
            );
          case 3:
            body = CalendarScreen(
              demoState: widget.demoState,
              demoTeamNames: demoTeamNames,
              onJoinProjectWithContest: _joinProjectWithContest,
            );
          default:
            body = MyPageScreen(
              appState: widget.appState,
              demoState: widget.demoState,
              onReplayOnboarding: _openOnboarding,
            );
        }

        return Scaffold(
          backgroundColor: AppColors.background,
          body: Stack(
            children: [
              Positioned.fill(child: body),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: IosGlassTabBar(
                  selectedIndex: _tabIndex,
                  onSelectTab: _selectTab,
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
