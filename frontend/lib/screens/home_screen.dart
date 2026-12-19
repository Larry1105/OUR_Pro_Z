import 'package:material_ui/material_ui.dart';

import '../models/demo_models.dart';
import '../state/app_state.dart';
import '../state/demo_ui_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common_widgets.dart';
import '../widgets/kinetic.dart';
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

        final req = appState.activeRequest;
        final stage = proposalId != null
            ? 2
            : (req?.isWaiting ?? false)
            ? 1
            : 0;

        int i = 0;
        Widget enter(Widget child) => FadeSlideIn(index: i++, child: child);
        void openNotifications() => Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => NotificationsScreen(
              appState: appState,
              demoState: demo,
              onSelectTab: onSelectTab,
            ),
          ),
        );
        return BrandSheetScaffold(
          displayTitle: 'ProZ',
          subtitle: '${me.name}님, 오늘도 좋은 팀을 만나봐요',
          onRefresh: appState.refreshDashboard,
          action: KeyedSubtree(
            key: const Key('appbar-notifications-button'),
            child: BrandHeaderIconButton(
              icon: Icons.notifications_none_rounded,
              tooltip: unread ? '읽지 않은 알림' : '알림',
              dot: unread,
              onTap: openNotifications,
            ),
          ),
          children: [
            enter(const _SectionLabel('팀 매칭')),
            const SizedBox(height: 10),
            enter(
              _MatchingModule(
                key: const Key('home-go-matching-button'),
                stage: stage,
                onTap: openMatchingOrProposal,
              ),
            ),
            const SizedBox(height: 8),
            enter(
              _DailyRow(
                key: const Key('home-teams-card'),
                icon: Icons.chat_bubble_rounded,
                label: '팀 채팅',
                trailing: teams.isEmpty
                    ? '0개'
                    : '$teamStatusLabel · $primaryTeamTitle',
                onTap: openTeams,
              ),
            ),
            const SizedBox(height: 8),
            enter(
              _DailyRow(
                icon: Icons.forum_rounded,
                label: '커뮤니티',
                trailing: '팀원 모집',
                onTap: () => onSelectTab(2),
              ),
            ),
            if (!hasBio) ...[
              const SizedBox(height: 8),
              enter(
                _DailyRow(
                  icon: Icons.edit_rounded,
                  label: '자기소개 작성',
                  trailing: '작성하기',
                  accent: true,
                  onTap: () => onSelectTab(4),
                ),
              ),
            ],
            const SizedBox(height: 26),
            enter(
              _SectionHeader(
                title: '프로젝트 아이디어',
                action: '전체보기',
                onTap: openIdeas,
              ),
            ),
            const SizedBox(height: 10),
            enter(
              _IdeaModule(
                title: idea?.title ?? '캠퍼스 생활 서비스 만들기',
                body: (idea?.summary.isNotEmpty ?? false)
                    ? idea!.summary
                    : '서비스 기획부터 화면 설계까지 함께해요.',
                tags: const ['기획', '디자인', '대학생활'],
                onTap: idea == null ? openIdeas : () => openIdea(idea),
              ),
            ),
            const SizedBox(height: 26),
            enter(
              _SectionHeader(
                title: '추천 공모전',
                action: '캘린더',
                onTap: () => onSelectTab(3),
              ),
            ),
            const SizedBox(height: 10),
            for (final (number, badge, title, body, _) in _contestPreviews) ...[
              enter(
                _DailyRow(
                  icon: Icons.emoji_events_rounded,
                  label: title,
                  sub: body,
                  trailing: badge.$1,
                  accent: true,
                  onTap: () => openContest(number),
                ),
              ),
              const SizedBox(height: 8),
            ],
            const SizedBox(height: 22),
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
        );
      },
    );
  }
}

const _contestPreviews = [
  (-1, ('D-7', 0), '대학생 서비스 아이디어 공모전', '기획·개발 · 활동 기반 추천', 0),
  (-2, ('D-9', 0), '캠퍼스 디자인 공모전', '디자인 · 스크랩과 비슷해요', 0),
  (-3, ('D-12', 0), '청년 영상 공모전', '사진/영상/UCC', 0),
];

class _SectionLabel extends StatelessWidget {
  const _SectionLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 4),
    child: Text(
      text,
      style: const TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: AppColors.p1Text,
      ),
    ),
  );
}

/// 아이콘 타일: 연보라 바탕 + 보라 아이콘.
class _Tile extends StatelessWidget {
  const _Tile(this.icon);

  final IconData icon;

  @override
  Widget build(BuildContext context) => GlassIcon(icon: icon, size: 42);
}

/// 메인 카드: 나의 매칭 현황.
class _MatchingModule extends StatelessWidget {
  const _MatchingModule({super.key, required this.stage, required this.onTap});

  /// 0 시작 전 · 1 팀 구성 중 · 2 제안 도착
  final int stage;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (chip, kicker, title, cta) = switch (stage) {
      1 => ('진행 중', 'AI 팀 구성', '팀 구성을\n준비하고 있어요', '진행 상황 보기'),
      2 => ('제안 도착', '팀 추천', '팀 추천이\n도착했어요', '제안 확인하기'),
      _ => ('대기', 'AI 팀 매칭', '함께할 팀원을\n찾아볼까요?', '매칭 시작하기'),
    };
    return FigmaCard(
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const _Tile(Icons.auto_awesome_rounded),
              const SizedBox(width: 10),
              Text(
                kicker,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.p1Purple,
                ),
              ),
              const Spacer(),
              Text(
                chip,
                style: const TextStyle(
                  fontSize: 12.5,
                  color: AppColors.p1TextSub,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.only(left: 2),
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      height: 1.4,
                      letterSpacing: -0.4,
                      color: AppColors.p1Text,
                    ),
                  ),
                ),
              ),
              const Hover(child: ProzLogo(size: 88)),
            ],
          ),
          const SizedBox(height: 12),
          IgnorePointer(
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.p1PurpleTint,
                foregroundColor: AppColors.p1Purple,
                minimumSize: const Size(double.infinity, 46),
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadii.button),
                ),
                textStyle: const TextStyle(
                  fontSize: 14.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
              onPressed: () {},
              child: Text(cta),
            ),
          ),
        ],
      ),
    );
  }
}

/// 데일리 리스트 한 줄: 아이콘 타일 · 제목(·보조) · 오른쪽 값.
class _DailyRow extends StatelessWidget {
  const _DailyRow({
    super.key,
    required this.icon,
    required this.label,
    required this.trailing,
    required this.onTap,
    this.sub,
    this.accent = false,
  });

  final IconData icon;
  final String label;
  final String? sub;
  final String trailing;
  final bool accent;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => FigmaCard(
    onTap: onTap,
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    child: Row(
      children: [
        _Tile(icon),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  height: 1.4,
                  color: AppColors.p1Text,
                ),
              ),
              if (sub != null)
                Text(
                  sub!,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 12.5,
                    height: 1.4,
                    color: AppColors.textMuted,
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 140),
          child: Text(
            trailing,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13,
              fontWeight: accent ? FontWeight.w600 : FontWeight.w500,
              color: accent ? AppColors.p1Purple : AppColors.p1TextSub,
            ),
          ),
        ),
      ],
    ),
  );
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({
    required this.title,
    required this.action,
    required this.onTap,
  });

  final String title;
  final String action;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(left: 4),
    child: Row(
      children: [
        Expanded(child: _SectionLabel(title)),
        GestureDetector(
          onTap: onTap,
          behavior: HitTestBehavior.opaque,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 36),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  action,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w500,
                    color: AppColors.p1Purple,
                  ),
                ),
                const Icon(
                  Icons.chevron_right_rounded,
                  size: 18,
                  color: AppColors.p1Purple,
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}

class _IdeaModule extends StatelessWidget {
  const _IdeaModule({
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
        Row(
          children: [
            const _Tile(Icons.lightbulb_rounded),
            const SizedBox(width: 10),
            Expanded(
              child: Wrap(
                spacing: 6,
                children: [for (final t in tags) _Tag(t)],
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          title,
          style: const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            height: 1.4,
            letterSpacing: -0.3,
            color: AppColors.p1Text,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          body,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 13.5,
            height: 1.5,
            color: AppColors.p1TextSub,
          ),
        ),
      ],
    ),
  );
}

class _Tag extends StatelessWidget {
  const _Tag(this.label);

  final String label;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: AppColors.canvas,
      borderRadius: BorderRadius.circular(6),
    ),
    child: Text(
      label,
      style: const TextStyle(
        fontSize: 12,
        height: 1.4,
        color: AppColors.p1TextSub,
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
      color: Colors.transparent,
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
