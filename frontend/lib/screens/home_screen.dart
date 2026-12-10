import 'package:material_ui/material_ui.dart';

import '../models/demo_models.dart';
import '../state/app_state.dart';
import '../state/demo_ui_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common_widgets.dart';
import 'calendar_screen.dart';
import 'notifications_screen.dart';
import 'onboarding_screen.dart';
import 'proposal_screen.dart';
import 'teams_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({
    super.key,
    required this.appState,
    required this.onSelectTab,
    this.demoState,
    this.onOpenOnboarding,
  });

  static final _tabSelectors = Expando<ValueChanged<int>>();

  static ValueChanged<int>? tabSelectorFor(AppState appState) =>
      _tabSelectors[appState];

  final AppState appState;
  final ValueChanged<int> onSelectTab;
  final DemoUiState? demoState;
  final VoidCallback? onOpenOnboarding;

  @override
  Widget build(BuildContext context) {
    _tabSelectors[appState] = onSelectTab;
    if (demoState case final demo?) {
      OnboardingScreen.bindDemoState(appState, demo);
    }
    final demo = OnboardingScreen.demoStateFor(appState);
    return AnimatedBuilder(
      animation: Listenable.merge([
        appState,
        demo,
        NotificationsScreen.readStateFor(appState),
      ]),
      builder: (context, _) {
        final me = appState.me;
        if (me == null) return const Center(child: CircularProgressIndicator());
        final teams = [...appState.teams]
          ..sort((a, b) => b.confirmedAt.compareTo(a.confirmedAt));
        final idea = demo.projectIdeas.firstOrNull;
        final proposalId = appState.activeRequest?.proposalId;
        final unread =
            NotificationsScreen.hasUnread(appState) ||
            demo.unreadLocalNotificationsCount > 0;

        Future<void> openIdea(ProjectIdea idea) async {
          final selected = await Navigator.of(context).push<ProjectIdea>(
            MaterialPageRoute(
              builder: (_) => ProjectIdeaDetailScreen(idea: idea),
            ),
          );
          if (context.mounted && selected != null) {
            demo.setPendingMatchingIdea(selected);
            onSelectTab(1);
          }
        }

        Future<void> openContest(int number) async {
          final contest = calendarContests(demo)
              .where((item) => item.number == number)
              .firstOrNull;
          if (contest == null) {
            onSelectTab(3);
            return;
          }
          final focusedDay = await Navigator.of(context).push<DateTime>(
            MaterialPageRoute(
              builder: (_) => ContestDetailScreen(
                demoState: demo,
                contest: contest,
                onJoinProjectWithContest: (selected) {
                  prepareContestMatching(demo, selected);
                  onSelectTab(1);
                },
              ),
            ),
          );
          if (context.mounted && focusedDay != null) {
            focusCalendarDate(demo, focusedDay);
            onSelectTab(3);
          }
        }

        return Column(
          children: [
            FigmaTabHeader(
              title: '홈',
              trailing: IconButton(
                key: const Key('appbar-notifications-button'),
                tooltip: unread ? '읽지 않은 알림' : '알림',
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => NotificationsScreen(
                      appState: appState,
                      demoState: demo,
                      onSelectTab: onSelectTab,
                    ),
                  ),
                ),
                icon: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    const Icon(Icons.notifications_none_outlined, size: 24),
                    if (unread)
                      Positioned(
                        top: -3,
                        right: -3,
                        child: Container(
                          width: 5,
                          height: 5,
                          decoration: const BoxDecoration(
                            color: AppColors.primary,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: appState.refreshDashboard,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(20, 36, 20, 20),
                  children: [
                    FigmaMutedBox(
                      bordered: true,
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('${me.name}님, 반가워요', style: _muted),
                          const SizedBox(height: 8),
                          const Text(
                            '첫 프로젝트를 함께할\n팀원을 만나보세요',
                            style: TextStyle(
                              fontSize: 23,
                              fontWeight: FontWeight.w800,
                              height: 1.5,
                            ),
                          ),
                          const SizedBox(height: 4),
                          InkWell(
                            key: const Key('home-go-matching-button'),
                            onTap: () {
                              if (proposalId == null) {
                                onSelectTab(1);
                              } else {
                                Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => ProposalScreen(
                                      appState: appState,
                                      proposalId: proposalId,
                                      demoState: demo,
                                      onSelectTab: onSelectTab,
                                    ),
                                  ),
                                );
                              }
                            },
                            child: const Padding(
                              padding: EdgeInsets.symmetric(vertical: 4),
                              child: Text(
                                '나에게 맞는 팀원 추천받기 →',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (me.bio?.trim().isNotEmpty != true) ...[
                      const SizedBox(height: 12),
                      FigmaMutedBox(
                        onTap: () => onSelectTab(4),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        child: const Text(
                          '팀원에게 보여줄 자기소개 작성하기 →',
                          style: _muted,
                        ),
                      ),
                    ],
                    const SizedBox(height: 14),
                    FigmaCard(
                      key: const Key('home-teams-card'),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) =>
                              TeamsScreen(appState: appState, demoState: demo),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Expanded(
                                child: Text(
                                  '나의 팀 채팅',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              Text('${teams.length}개', style: _muted),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            teams.isEmpty
                                ? '확정된 팀과 참여 제안을 확인해 보세요. →'
                                : '${teamDisplayTitle(teams.first)} · 새 메시지 확인 →',
                            style: _muted,
                          ),
                        ],
                      ),
                    ),
                    if (idea != null) ...[
                      _HomeHeading(
                        title: '프로젝트 아이디어',
                        action: '추천 받기 →',
                        onTap: () async {
                          final picked = await Navigator.of(context)
                              .push<ProjectIdea>(
                                MaterialPageRoute(
                                  builder: (_) => ProjectIdeasScreen(
                                    ideas: demo.projectIdeas,
                                  ),
                                ),
                              );
                          if (context.mounted && picked != null) {
                            demo.setPendingMatchingIdea(picked);
                            onSelectTab(1);
                          }
                        },
                      ),
                      _FeatureCard(
                        title: idea.title,
                        body: '관심 분야 · 서비스 기획과 잘 맞는 아이디어예요.',
                        tags: const ['기획', '디자인', '대학생활'],
                        onTap: () => openIdea(idea),
                      ),
                    ],
                    _HomeHeading(
                      title: '추천 공모전',
                      action: '캘린더에서 보기 →',
                      onTap: () => onSelectTab(3),
                    ),
                    for (final (number, badge, title, body, tags)
                        in _contestPreviews) ...[
                      _FeatureCard(
                        badge: badge,
                        title: title,
                        body: body,
                        tags: tags,
                        onTap: () => openContest(number),
                      ),
                      const SizedBox(height: 12),
                    ],
                    CollapsibleDemoInfo(
                      title: '개발용',
                      children: [
                        SelectableText('user_id: ${me.userId}'),
                        if (appState.activeRequest case final request?)
                          SelectableText('request_id: ${request.requestId}'),
                        if (proposalId != null)
                          SelectableText('proposal_id: $proposalId'),
                        for (final team in teams)
                          SelectableText('team_id: ${team.teamId}'),
                        TextButton(
                          onPressed:
                              onOpenOnboarding ??
                              () {
                                Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => OnboardingScreen(
                                      demoState: demo,
                                      appState: appState,
                                    ),
                                  ),
                                );
                              },
                          child: const Text('온보딩 다시 보기'),
                        ),
                        TextButton(
                          onPressed: appState.logout,
                          child: const Text('로그아웃'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

const _muted = TextStyle(
  fontSize: 12,
  color: AppColors.textSecondary,
  height: 1.45,
);
const _contestPreviews = [
  (
    -1,
    '활동 기반 추천',
    '대학생 서비스 아이디어 공모전',
    '대학생활의 문제를 해결할 아이디어를 제안해요.',
    ['기획', '개발', '공모전'],
  ),
  (
    -2,
    '스크랩한 공모전과 비슷해요',
    '캠퍼스 디자인 공모전',
    '대학생활을 더 편리하게 만드는 디자인을 제안해요.',
    ['디자인', '대학생활', '공모전'],
  ),
  (
    -3,
    '활동 기반 추천',
    '청년 영상 공모전',
    '우리 주변의 이야기를 영상으로 전해 보세요.',
    ['영상', '기획', '공모전'],
  ),
];

class _HomeHeading extends StatelessWidget {
  const _HomeHeading({
    required this.title,
    required this.action,
    required this.onTap,
  });

  final String title;
  final String action;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Text(
          title,
          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
        ),
      ),
      TextButton(
        style: TextButton.styleFrom(padding: EdgeInsets.zero),
        onPressed: onTap,
        child: Text(action, style: _muted),
      ),
    ],
  );
}

class _FeatureCard extends StatelessWidget {
  const _FeatureCard({
    required this.title,
    required this.body,
    required this.tags,
    required this.onTap,
    this.badge,
  });

  final String title;
  final String body;
  final List<String> tags;
  final VoidCallback onTap;
  final String? badge;

  @override
  Widget build(BuildContext context) => FigmaCard(
    onTap: onTap,
    padding: const EdgeInsets.all(16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (badge case final value?) ...[
          FigmaDarkBadge(label: value),
          const SizedBox(height: 8),
        ],
        Text(
          title,
          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 7),
        Text(body, style: _muted),
        const SizedBox(height: 7),
        Wrap(
          spacing: 7,
          runSpacing: 4,
          children: [for (final tag in tags) FigmaTagPill(label: tag)],
        ),
      ],
    ),
  );
}

class ProjectIdeasScreen extends StatelessWidget {
  const ProjectIdeasScreen({super.key, required this.ideas});

  final List<ProjectIdea> ideas;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Column(
        children: [
          const FigmaSubPageHeader(title: '프로젝트 아이디어 추천'),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 24),
              children: [
                const Text(
                  '관심 분야(서비스 기획, UI/UX)와 프로젝트 경험 2회를 참고해 골랐어요.',
                  style: _muted,
                ),
                const SizedBox(height: 16),
                for (final (index, idea) in ideas.indexed) ...[
                  _FeatureCard(
                    title: idea.title,
                    body: idea.summary,
                    tags: [
                      switch (index) {
                        0 => '관심 분야 일치',
                        1 => '경험 활용',
                        _ => 'UI/UX 강점',
                      },
                      index == 1 ? '난이도 하' : '난이도 중',
                      idea.durationLabel,
                    ],
                    onTap: () async {
                      final picked = await Navigator.of(context)
                          .push<ProjectIdea>(
                            MaterialPageRoute(
                              builder: (_) =>
                                  ProjectIdeaDetailScreen(idea: idea),
                            ),
                          );
                      if (context.mounted && picked != null) {
                        Navigator.pop(context, picked);
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                ],
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class ProjectIdeaDetailScreen extends StatelessWidget {
  const ProjectIdeaDetailScreen({super.key, required this.idea});

  final ProjectIdea idea;

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const FigmaSubPageHeader(title: '추천 프로젝트'),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 14),
              children: [
                Text(
                  idea.title,
                  style: const TextStyle(
                    fontSize: 25,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final tag in [...idea.tags, idea.durationLabel])
                      FigmaTagPill(label: tag),
                  ],
                ),
                for (final (label, text) in [
                  ('추천 이유', idea.matchReason),
                  ('프로젝트 설명', idea.description),
                  (
                    '추천 팀 구성',
                    '${idea.recommendedRoles.join(' · ')} (${idea.teamSizeLabel})',
                  ),
                  (
                    '함께 할 일',
                    '사용자 조사와 문제 정의\n화면 설계와 프로토타입\n서비스 개발과 데이터 연동\n테스트 후 결과물과 포트폴리오 정리',
                  ),
                ]) ...[
                  const SizedBox(height: 16),
                  FigmaMutedBox(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          label,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 6),
                        Text(text, style: _muted),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 20),
            child: FilledButton(
              onPressed: () => Navigator.pop(context, idea),
              child: const Text('이 아이디어로 매칭하기'),
            ),
          ),
        ],
      ),
    ),
  );
}
