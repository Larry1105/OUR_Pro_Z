import 'package:flutter_svg/flutter_svg.dart';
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

        void openMatchingOrProposal() {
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
        }

        final primaryTeamTitle = teams.isEmpty
            ? '나의 팀 채팅'
            : teamDisplayTitle(teams.first);
        final teamStatusLabel = teams.isEmpty
            ? '0개'
            : '${teams.length}개';
        final hasBio = me.bio?.trim().isNotEmpty == true;

        return ColoredBox(
          color: AppColors.background,
          child: Column(
            children: [
              FigmaTabHeader(
                title: 'ProZ',
                titleStyle: const TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.w700,
                  height: 35 / 30,
                  letterSpacing: -1.6,
                  color: AppColors.primaryDark,
                ),
                trailing: SizedBox(
                  width: 44,
                  height: 44,
                  child: IconButton(
                    key: const Key('appbar-notifications-button'),
                    padding: EdgeInsets.zero,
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
                        SvgPicture.asset(
                          'assets/icons/notification_bell.svg',
                          width: 24,
                          height: 24,
                        ),
                        if (unread)
                          Positioned(
                            top: -3,
                            right: -3,
                            child: Container(
                              width: 5,
                              height: 5,
                              decoration: const BoxDecoration(
                                color: AppColors.coralAccent,
                                shape: BoxShape.circle,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: appState.refreshDashboard,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: EdgeInsets.fromLTRB(
                      20,
                      12,
                      20,
                      MediaQuery.paddingOf(context).bottom +
                          IosChromeMetrics.glassTabBarClearance +
                          16,
                    ),
                    children: [
                      _HomeHeroBanner(
                        key: const Key('home-go-matching-button'),
                        onTap: openMatchingOrProposal,
                      ),
                      if (!hasBio) ...[
                        const SizedBox(height: 12),
                        FigmaMutedBox(
                          bordered: false,
                          radius: AppRadii.banner,
                          color: AppColors.lavenderBanner,
                          onTap: () => onSelectTab(4),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 11,
                          ),
                          child: const Row(
                            children: [
                              Expanded(
                                child: Text(
                                  '팀원에게 보여줄 자기소개 작성하기',
                                  style: TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                              ),
                              Text(
                                '작성하기  ›',
                                style: TextStyle(
                                  fontSize: 12,
                                  color: AppColors.accent,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      const SizedBox(height: 14),
                      FigmaMutedBox(
                        key: const Key('home-teams-card'),
                        bordered: false,
                        radius: AppRadii.banner,
                        color: AppColors.lavenderBanner,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 11,
                        ),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => TeamsScreen(
                              appState: appState,
                              demoState: demo,
                            ),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                if (!hasBio) ...[
                                  const FigmaIconTile(
                                    assetPath: 'assets/icons/tile_chat.svg',
                                    backgroundColor: AppColors.tileMintBg,
                                    size: 24,
                                    radius: 7,
                                    iconSize: 13,
                                  ),
                                  const SizedBox(width: 8),
                                ],
                                Expanded(
                                  child: Text(
                                    primaryTeamTitle,
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                      height: 21 / 14,
                                      color: AppColors.textPrimary,
                                    ),
                                  ),
                                ),
                                Text(
                                  teamStatusLabel,
                                  style: const TextStyle(
                                    fontSize: 12,
                                    height: 18 / 12,
                                    color: AppColors.accent,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 2),
                            const Text(
                              '팀 채팅 열기  ›',
                              style: TextStyle(
                                fontSize: 12,
                                height: 18 / 12,
                                color: AppColors.accent,
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (idea != null) ...[
                        const SizedBox(height: 14),
                        _HomeHeading(
                          leading: const FigmaIconTile(
                            assetPath: 'assets/icons/tile_bulb.svg',
                            backgroundColor: AppColors.tileAmberBg,
                            size: 26,
                          ),
                          title: '프로젝트 아이디어',
                          action: '추천받기  ›',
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
                        const SizedBox(height: 14),
                        _IdeaPreviewCard(
                          title: idea.title,
                          body: idea.summary.isNotEmpty
                              ? idea.summary
                              : '비어 있는 강의실을 한눈에 찾는 캠퍼스 지도',
                          tags: const ['기획', '디자인', '대학생활'],
                          onTap: () => openIdea(idea),
                        ),
                      ],
                      const SizedBox(height: 14),
                      _HomeHeading(
                        leading: const FigmaIconTile(
                          assetPath: 'assets/icons/tile_trophy.svg',
                          backgroundColor: AppColors.tileCoralBg,
                          size: 26,
                        ),
                        title: '추천 공모전',
                        action: '캘린더  ›',
                        onTap: () => onSelectTab(3),
                      ),
                      const SizedBox(height: 14),
                      for (final (number, title, body, tags)
                          in _contestPreviews) ...[
                        _ContestPreviewItem(
                          title: title,
                          body: body,
                          tags: tags,
                          onTap: () => openContest(number),
                        ),
                        const SizedBox(height: 14),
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
          ),
        );
      },
    );
  }
}

const _muted = TextStyle(
  fontSize: 12,
  color: AppColors.textSecondary,
  height: 18 / 12,
);

const _contestPreviews = [
  (
    -1,
    '대학생 서비스 아이디어 공모전',
    '대학 생활을 바꿀 서비스 아이디어 모집',
    ['기획', '개발', '공모전'],
  ),
  (
    -2,
    '캠퍼스 디자인 공모전',
    '디자인/순수미술/공연 · 상금 1천만원 미만',
    ['디자인', '대학생', '공모전'],
  ),
  (
    -3,
    '청년 영상 공모전',
    '사진/영상/UCC · 마감 D-12',
    ['영상', '대학생', '공모전'],
  ),
];

class _HomeHeroBanner extends StatelessWidget {
  const _HomeHeroBanner({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(AppRadii.hero),
        boxShadow: AppShadows.hero,
      ),
      child: Material(
        color: AppColors.heroBanner,
        borderRadius: BorderRadius.circular(AppRadii.hero),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '팀원 매칭',
                        style: TextStyle(
                          fontSize: 12,
                          height: 18 / 12,
                          color: AppColors.heroSubtext,
                        ),
                      ),
                      SizedBox(height: 6),
                      Text(
                        '내 프로젝트에 맞는\n팀원 찾기',
                        style: TextStyle(
                          fontSize: 25,
                          fontWeight: FontWeight.w700,
                          height: 33 / 25,
                          color: Colors.white,
                        ),
                      ),
                      SizedBox(height: 6),
                      Text(
                        '매칭 조건 설정  ›',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          height: 20 / 13,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                SizedBox(
                  width: 95,
                  height: 82,
                  child: Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Container(
                        width: 94,
                        height: 82,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        clipBehavior: Clip.antiAlias,
                        child: Image.asset(
                          'assets/images/proz_rocket_logo.png',
                          width: 94,
                          height: 82,
                          fit: BoxFit.contain,
                        ),
                      ),
                      Positioned(
                        left: 19.5,
                        top: -4,
                        child: SvgPicture.asset(
                          'assets/icons/logo_rocket_hero.svg',
                          width: 75.5,
                          height: 70,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _HomeHeading extends StatelessWidget {
  const _HomeHeading({
    this.leading,
    required this.title,
    required this.action,
    required this.onTap,
  });

  final Widget? leading;
  final String title;
  final String action;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      if (leading case final icon?) ...[icon, const SizedBox(width: 8)],
      Expanded(
        child: Text(
          title,
          style: const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            height: 26 / 17,
            color: AppColors.textPrimary,
          ),
        ),
      ),
      InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
          child: Text(
            action,
            style: const TextStyle(
              fontSize: 12,
              height: 18 / 12,
              color: AppColors.accent,
            ),
          ),
        ),
      ),
    ],
  );
}

class _IdeaPreviewCard extends StatelessWidget {
  const _IdeaPreviewCard({
    required this.title,
    required this.body,
    required this.tags,
    required this.onTap,
  });

  final String title;
  final String body;
  final List<String> tags;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => FigmaCard(
    onTap: onTap,
    padding: const EdgeInsets.all(16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w700,
            height: 27 / 18,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 8),
        Text(body, style: _muted),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [for (final tag in tags) FigmaTagPill(label: tag)],
        ),
      ],
    ),
  );
}

class _ContestPreviewItem extends StatelessWidget {
  const _ContestPreviewItem({
    required this.title,
    required this.body,
    required this.tags,
    required this.onTap,
  });

  final String title;
  final String body;
  final List<String> tags;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: Colors.transparent,
    shape: const RoundedRectangleBorder(
      side: BorderSide(color: AppColors.borderSubtle),
    ),
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(8, 8, 8, 15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                height: 27 / 18,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 5),
            Text(body, style: _muted),
            const SizedBox(height: 5),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [for (final tag in tags) FigmaTagPill(label: tag)],
            ),
          ],
        ),
      ),
    ),
  );
}

class _LargeTitleHeader extends StatelessWidget {
  const _LargeTitleHeader({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;
    return ColoredBox(
      color: AppColors.surface,
      child: Padding(
        padding: EdgeInsets.fromLTRB(24, topInset + 12, 24, 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: () => Navigator.maybePop(context),
                child: const Padding(
                  padding: EdgeInsets.only(right: 12, top: 2, bottom: 2),
                  child: Text(
                    '‹',
                    style: TextStyle(
                      fontSize: 28,
                      height: 32 / 28,
                      color: Color(0xFF494454),
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              title,
              style: const TextStyle(
                fontSize: 27,
                fontWeight: FontWeight.w700,
                height: 1.5,
                color: AppColors.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class ProjectIdeasScreen extends StatelessWidget {
  const ProjectIdeasScreen({super.key, required this.ideas});

  final List<ProjectIdea> ideas;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.background,
    body: Column(
      children: [
        const _LargeTitleHeader(title: '프로젝트 아이디어 추천'),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
            children: [
              const Text(
                '관심 분야(서비스 기획, UI/UX)와 프로젝트 경험 2회를 참고해 골랐어요.',
                style: TextStyle(
                  fontSize: 13,
                  height: 1.5,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 12),
              for (final (index, idea) in ideas.indexed) ...[
                FigmaCard(
                  padding: const EdgeInsets.all(16),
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
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        idea.title,
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          height: 1.5,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        idea.summary,
                        style: const TextStyle(
                          fontSize: 13,
                          height: 1.5,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          for (final tag in [
                            switch (index) {
                              0 => '관심 분야 일치',
                              1 => '경험 활용',
                              _ => 'UI/UX 강점',
                            },
                            index == 1 ? '난이도 하' : '난이도 중',
                            idea.durationLabel,
                          ])
                            FigmaTagPill(label: tag),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ],
            ],
          ),
        ),
      ],
    ),
  );
}

class ProjectIdeaDetailScreen extends StatelessWidget {
  const ProjectIdeaDetailScreen({super.key, required this.idea});

  final ProjectIdea idea;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.background,
    body: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _LargeTitleHeader(title: '추천 프로젝트'),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
            children: [
              Text(
                idea.title,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  height: 1.5,
                  color: AppColors.textPrimary,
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
                  '01  사용자 조사와 문제 정의\n02  화면 설계와 프로토타입\n03  앱 개발과 데이터 연동\n04  테스트 후 결과물·포트폴리오 정리',
                ),
              ]) ...[
                const SizedBox(height: 12),
                FigmaCard(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          height: 1.5,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        text,
                        style: const TextStyle(
                          fontSize: 13,
                          height: 1.5,
                          color: Color(0xFF595959),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
            child: FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size(0, 53)),
              onPressed: () => Navigator.pop(context, idea),
              child: const Text('이 프로젝트로 매칭 시작하기'),
            ),
          ),
        ),
      ],
    ),
  );
}
