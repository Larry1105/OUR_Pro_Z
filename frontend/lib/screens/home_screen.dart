import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../models/demo_models.dart';
import '../state/app_state.dart';
import '../state/demo_ui_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common_widgets.dart';
import 'calendar_screen.dart';
import 'login_screen.dart';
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
        final teamStatusLabel = teams.isEmpty ? '0개' : '${teams.length}개';
        final hasBio = me.bio?.trim().isNotEmpty == true;

        final teamLink = teams.isEmpty ? '팀 채팅 열기' : primaryTeamTitle;
        void openTeams() => Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => TeamsScreen(appState: appState, demoState: demo),
          ),
        );
        Future<void> openIdeas() async {
          final picked = await Navigator.of(context).push<ProjectIdea>(
            MaterialPageRoute(
              builder: (_) => ProjectIdeasScreen(ideas: demo.projectIdeas),
            ),
          );
          if (context.mounted && picked != null) {
            demo.setPendingMatchingIdea(picked);
            onSelectTab(1);
          }
        }

        final teamCard = _HomeTeamCard(
          key: const Key('home-teams-card'),
          count: teamStatusLabel,
          link: teamLink,
          onTap: openTeams,
        );

        return ColoredBox(
          color: AppColors.background,
          child: Column(
            children: [
              // 헤더 (45:437 / 12-S 45:3201)
              Padding(
                padding: EdgeInsets.fromLTRB(
                  24,
                  MediaQuery.paddingOf(context).top + (hasBio ? 6 : 8),
                  24,
                  hasBio ? 10 : 12,
                ),
                child: SizedBox(
                  height: 44,
                  child: Row(
                    children: [
                      if (hasBio) ...[
                        SvgPicture.asset(
                          'assets/icons/logo_home_header.svg',
                          width: 32.353,
                          height: 30,
                        ),
                        const SizedBox(width: 8),
                      ],
                      const Expanded(
                        child: Text(
                          '홈',
                          style: TextStyle(
                            fontSize: 23,
                            fontWeight: FontWeight.w700,
                            height: 35 / 23,
                            color: AppColors.p1Text,
                          ),
                        ),
                      ),
                      // 알림 · 종 버튼 (161:468)
                      Tooltip(
                        message: unread ? '읽지 않은 알림' : '알림',
                        child: InkResponse(
                          key: const Key('appbar-notifications-button'),
                          radius: 22,
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => NotificationsScreen(
                                appState: appState,
                                demoState: demo,
                                onSelectTab: onSelectTab,
                              ),
                            ),
                          ),
                          child: SizedBox.square(
                            dimension: 44,
                            child: Stack(
                              children: [
                                Positioned(
                                  left: 13.2,
                                  top: 12.2,
                                  child: SvgPicture.asset(
                                    'assets/icons/bell_home.svg',
                                    width: 17.6,
                                    height: 19.575,
                                  ),
                                ),
                                if (unread)
                                  Positioned(
                                    left: 31,
                                    top: 7,
                                    child: SvgPicture.asset(
                                      'assets/icons/bell_unread_dot.svg',
                                      width: 5,
                                      height: 5,
                                    ),
                                  ),
                              ],
                            ),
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
                    padding: EdgeInsets.fromLTRB(
                      20,
                      hasBio ? 6 : 12,
                      20,
                      MediaQuery.paddingOf(context).bottom +
                          IosChromeMetrics.glassTabBarClearance +
                          16,
                    ),
                    children: [
                      _HomeHeroBanner(
                        key: const Key('home-go-matching-button'),
                        name: me.name,
                        showRocket: hasBio,
                        onTap: openMatchingOrProposal,
                      ),
                      if (!hasBio) ...[
                        // App-only: prompt to write the bio (not in 12-S).
                        const SizedBox(height: 14),
                        _HomeOutlinedCard(
                          padding: const EdgeInsets.all(14),
                          onTap: () => onSelectTab(4),
                          child: const _LinkRow(
                            label: '팀원에게 보여줄 자기소개 작성하기',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              height: 20 / 13,
                              color: AppColors.p1Text,
                            ),
                            dark: true,
                          ),
                        ),
                        const SizedBox(height: 14),
                        // 12-S 추천 프로젝트 (45:3211)
                        _HomeHeading(
                          title: '관심 공모전 · 프로젝트 아이디어',
                          action: '아이디어 보기',
                          onTap: openIdeas,
                        ),
                        const SizedBox(height: 14),
                        _HomeOutlinedCard(
                          onTap: idea == null
                              ? openIdeas
                              : () => openIdea(idea),
                          child: const _CardTexts(
                            title: '캠퍼스 생활 서비스 만들기',
                            body: '서비스 기획부터 화면 설계까지 함께해요.',
                            footer: '필요한 역할  기획 · 디자인   #대학생활',
                          ),
                        ),
                        const SizedBox(height: 14),
                        _HomeOutlinedCard(
                          onTap: () => openContest(-1),
                          child: const _CardTexts(
                            title: '대학생 서비스 아이디어 공모전',
                            body: '대학생활의 문제를 해결할 아이디어를 제안해요.',
                            footer: '필요한 역할  기획 · 개발   #공모전',
                          ),
                        ),
                        const SizedBox(height: 14),
                        teamCard,
                      ] else ...[
                        const SizedBox(height: 14),
                        teamCard,
                        if (idea != null) ...[
                          const SizedBox(height: 14),
                          _HomeHeading(
                            leading: const FigmaIconTile(
                              assetPath: 'assets/icons/tile_bulb.svg',
                              backgroundColor: AppColors.tileAmberBg,
                              size: 26,
                            ),
                            title: '프로젝트 아이디어',
                            action: '추천 받기',
                            onTap: openIdeas,
                          ),
                          const SizedBox(height: 14),
                          _HomeOutlinedCard(
                            onTap: () => openIdea(idea),
                            child: _CardTexts(
                              title: idea.title,
                              body: idea.summary.isNotEmpty
                                  ? idea.summary
                                  : '관심 분야 · 서비스 기획과 잘 맞는 아이디어예요.',
                              tags: const ['기획', '디자인', '대학생활'],
                            ),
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
                          action: '캘린더에서 보기',
                          onTap: () => onSelectTab(3),
                        ),
                        for (final (number, badge, title, body, tags)
                            in _contestPreviews) ...[
                          const SizedBox(height: 14),
                          _HomeOutlinedCard(
                            onTap: () => openContest(number),
                            child: _CardTexts(
                              badge: badge,
                              title: title,
                              body: body,
                              tags: tags,
                            ),
                          ),
                        ],
                      ],
                      const SizedBox(height: 14),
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

const _sub12 = TextStyle(
  fontSize: 12,
  height: 18 / 12,
  color: AppColors.p1TextSub,
);

// 구분 badges (289:752 / 289:755): fill and text colors of the frame.
const _badgeMint = (Color(0xFFE3F7F2), Color(0xFF12876F));
const _badgeAmber = (Color(0xFFFFF5DF), Color(0xFFB7791F));

const _contestPreviews = [
  (
    -1,
    ('활동 기반 추천', _badgeMint),
    '대학생 서비스 아이디어 공모전',
    '대학생활의 문제를 해결할 아이디어를 제안해요.',
    ['기획', '개발', '공모전'],
  ),
  (
    -2,
    ('스크랩한 공모전과 비슷해요', _badgeAmber),
    '캠퍼스 디자인 공모전',
    '디자인/순수미술/공연 · 상금 1천만원 미만',
    ['디자인', '대학생', '공모전'],
  ),
  (
    -3,
    ('활동 기반 추천', _badgeMint),
    '청년 영상 공모전',
    '사진/영상/UCC · 마감 D-12',
    ['영상', '대학생', '공모전'],
  ),
];

/// 나에게 맞는 팀 찾기 (45:443): #F2EEFF, r20, p18, gap 6.
class _HomeHeroBanner extends StatelessWidget {
  const _HomeHeroBanner({
    super.key,
    required this.name,
    required this.showRocket,
    required this.onTap,
  });

  final String name;
  final bool showRocket;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: _heroBg,
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Stack(
          children: [
            if (showRocket)
              Positioned(
                left: 266.51,
                top: 30,
                child: SvgPicture.asset(
                  'assets/icons/logo_home_hero.svg',
                  width: 75.49,
                  height: 70,
                ),
              ),
            Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('$name님, 반가워요', style: _sub12),
                  const SizedBox(height: 6),
                  const Text(
                    '첫 프로젝트를 함께할\n팀원을 만나보세요',
                    style: TextStyle(
                      fontSize: 23,
                      fontWeight: FontWeight.w700,
                      height: 35 / 23,
                      color: AppColors.p1Text,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const _LinkRow(
                    label: '나에게 맞는 팀원 추천받기',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      height: 20 / 13,
                      color: AppColors.p1Text,
                    ),
                    dark: true,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  static const _heroBg = Color(0xFFF2EEFF); // 45:443
}

/// 링크 + 꺾쇠 (534:3203): text with a 6×11 chevron.right at the end.
class _LinkRow extends StatelessWidget {
  const _LinkRow({required this.label, required this.style, this.dark = false});

  final String label;
  final TextStyle style;
  final bool dark;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(child: Text(label, style: style)),
      SvgPicture.asset(
        dark
            ? 'assets/icons/chevron_right_dark.svg'
            : 'assets/icons/chevron_right_muted.svg',
        width: 6,
        height: 11,
      ),
    ],
  );
}

/// White card with a 1pt #ECECF1 border and r20 (45:450 / 45:464).
class _HomeOutlinedCard extends StatelessWidget {
  const _HomeOutlinedCard({
    required this.child,
    required this.onTap,
    this.padding = const EdgeInsets.all(16),
  });

  final Widget child;
  final VoidCallback onTap;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => Material(
    color: AppColors.surface,
    shape: RoundedRectangleBorder(
      side: const BorderSide(color: AppColors.p1CardBorder),
      borderRadius: BorderRadius.circular(20),
    ),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(padding: padding, child: child),
    ),
  );
}

/// 나의 팀 채팅 (45:464).
class _HomeTeamCard extends StatelessWidget {
  const _HomeTeamCard({
    super.key,
    required this.count,
    required this.link,
    required this.onTap,
  });

  final String count;
  final String link;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => _HomeOutlinedCard(
    padding: const EdgeInsets.all(14),
    onTap: onTap,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const FigmaIconTile(
              assetPath: 'assets/icons/tile_chat.svg',
              backgroundColor: AppColors.tileMintBg,
              size: 24,
              radius: 7,
              iconSize: 13,
            ),
            const SizedBox(width: 8),
            const Expanded(
              child: Text(
                '나의 팀 채팅',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  height: 21 / 14,
                  color: AppColors.p1Text,
                ),
              ),
            ),
            Text(count, style: _sub12),
          ],
        ),
        const SizedBox(height: 6),
        _LinkRow(label: link, style: _sub12),
      ],
    ),
  );
}

/// 추천 프로젝트 / 공모전 heading row (45:447, 289:748, 45:3211).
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
            color: AppColors.p1Text,
          ),
        ),
      ),
      InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: onTap,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(action, style: _sub12),
            const SizedBox(width: 4),
            SvgPicture.asset(
              'assets/icons/chevron_right_muted.svg',
              width: 6,
              height: 11,
            ),
          ],
        ),
      ),
    ],
  );
}

/// Card body: optional 구분 badge, 18pt title, 12pt body, then tags or an
/// 11pt footer line (45:450, 45:457, 45:3214).
class _CardTexts extends StatelessWidget {
  const _CardTexts({
    required this.title,
    required this.body,
    this.badge,
    this.tags,
    this.footer,
  });

  final String title;
  final String body;
  final (String, (Color, Color))? badge;
  final List<String>? tags;
  final String? footer;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      if (badge case (final label, (final bg, final fg))) ...[
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              height: 1.5,
              color: fg,
            ),
          ),
        ),
        const SizedBox(height: 8),
      ],
      Text(
        title,
        style: const TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.w700,
          height: 27 / 18,
          color: AppColors.p1Text,
        ),
      ),
      const SizedBox(height: 8),
      Text(body, style: _sub12),
      if (tags case final tags?) ...[
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [for (final tag in tags) FigmaTagPill(label: tag)],
        ),
      ],
      if (footer case final footer?) ...[
        const SizedBox(height: 8),
        Text(
          footer,
          style: const TextStyle(
            fontSize: 11,
            height: 17 / 11,
            color: AppColors.p1TextSub,
          ),
        ),
      ],
    ],
  );
}

/// 헤더 (289:546): iOS back button, 14pt gap, 27pt bold title.
class _LargeTitleHeader extends StatelessWidget {
  const _LargeTitleHeader({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;
    return ColoredBox(
      color: AppColors.surface,
      child: Padding(
        padding: EdgeInsets.fromLTRB(24, topInset + 8, 24, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            IosBackButton(onPressed: () => Navigator.maybePop(context)),
            const SizedBox(height: 14),
            Text(
              title,
              style: const TextStyle(
                fontSize: 27,
                fontWeight: FontWeight.w700,
                height: 1.5,
                color: AppColors.p1Text,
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
                  color: AppColors.p1TextSub,
                ),
              ),
              const SizedBox(height: 12),
              for (final (index, idea) in ideas.indexed) ...[
                // 아이디어 카드 (289:567): white, #ECECF1 border, r8, p16.
                _IdeaListCard(
                  onTap: () async {
                    final picked = await Navigator.of(context)
                        .push<ProjectIdea>(
                          MaterialPageRoute(
                            builder: (_) => ProjectIdeaDetailScreen(idea: idea),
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
                          color: AppColors.p1Text,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        idea.summary,
                        style: const TextStyle(
                          fontSize: 13,
                          height: 1.5,
                          color: AppColors.p1TextSub,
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
                  color: AppColors.p1Text,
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
                // 추천 이유 (289:632): #F7F7FA, r8, p14, gap 6.
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.p1Fill,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        label,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          height: 1.5,
                          color: AppColors.p1Text,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        text,
                        style: const TextStyle(
                          fontSize: 13,
                          height: 1.5,
                          color: AppColors.p1TextBody,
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
              style: p1PrimaryButtonStyle,
              onPressed: () => Navigator.pop(context, idea),
              child: const Text('이 프로젝트로 매칭 시작하기'),
            ),
          ),
        ),
      ],
    ),
  );
}

class _IdeaListCard extends StatelessWidget {
  const _IdeaListCard({required this.onTap, required this.child});

  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) => Material(
    color: AppColors.surface,
    shape: RoundedRectangleBorder(
      side: const BorderSide(color: AppColors.p1CardBorder),
      borderRadius: BorderRadius.circular(8),
    ),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(padding: const EdgeInsets.all(16), child: child),
    ),
  );
}
