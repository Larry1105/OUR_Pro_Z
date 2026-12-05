import 'package:material_ui/material_ui.dart';

import '../state/app_state.dart';
import '../state/demo_ui_state.dart';
import '../theme/app_theme.dart';
import 'calendar_screen.dart';
import 'community_screen.dart';
import 'home_screen.dart';
import 'matching_screen.dart';
import 'mypage_screen.dart';

class MainShell extends StatefulWidget {
  const MainShell({
    super.key,
    required this.appState,
    required this.demoState,
  });

  final AppState appState;
  final DemoUiState demoState;

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _tabIndex = 0;

  void _selectTab(int idx) {
    if (_tabIndex == 1 && idx != 1) {
      widget.appState.stopPolling();
    }
    setState(() => _tabIndex = idx);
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
              onSelectTab: _selectTab,
            );
          case 1:
            body = MatchingScreen(appState: widget.appState);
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
            );
          default:
            body = MyPageScreen(
              appState: widget.appState,
              demoState: widget.demoState,
            );
        }

        return Scaffold(
          body: SafeArea(child: body),
          bottomNavigationBar: Container(
            decoration: const BoxDecoration(
              border: Border(top: BorderSide(color: AppColors.borderLight)),
            ),
            child: NavigationBar(
              selectedIndex: _tabIndex,
              onDestinationSelected: _selectTab,
              height: 62,
              labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
              destinations: const [
                NavigationDestination(
                  key: Key('nav-home'),
                  icon: Icon(Icons.home_outlined),
                  selectedIcon: Icon(Icons.home),
                  label: '홈',
                ),
                NavigationDestination(
                  key: Key('nav-matching'),
                  icon: Icon(Icons.groups_outlined),
                  selectedIcon: Icon(Icons.groups),
                  label: '매칭',
                ),
                NavigationDestination(
                  key: Key('nav-community'),
                  icon: Icon(Icons.forum_outlined),
                  selectedIcon: Icon(Icons.forum),
                  label: '커뮤니티',
                ),
                NavigationDestination(
                  key: Key('nav-calendar'),
                  icon: Icon(Icons.calendar_month_outlined),
                  selectedIcon: Icon(Icons.calendar_month),
                  label: '캘린더',
                ),
                NavigationDestination(
                  key: Key('nav-mypage'),
                  icon: Icon(Icons.person_outline),
                  selectedIcon: Icon(Icons.person),
                  label: '마이페이지',
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
