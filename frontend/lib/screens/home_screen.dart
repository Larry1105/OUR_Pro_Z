import 'package:material_ui/material_ui.dart';

import '../core/formatters.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common_widgets.dart';
import 'friends_screen.dart';
import 'invites_screen.dart';
import 'notifications_screen.dart';
import 'proposal_screen.dart';
import 'teams_screen.dart';

/// Figma 12 홈 화면 (흑·백 와이어프레임 기준)
class HomeScreen extends StatelessWidget {
  const HomeScreen({
    super.key,
    required this.appState,
    required this.onSelectTab,
  });

  final AppState appState;
  final void Function(int tabIndex) onSelectTab;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: appState,
      builder: (context, _) {
        final me = appState.me;
        if (me == null) {
          return const Center(child: CircularProgressIndicator());
        }
        final activeReq = appState.activeRequest;
        final pendingFriends = appState.pendingIncomingFriendsCount;
        final pendingInvites = appState.pendingIncomingInvitesCount;
        final teams = appState.teams;
        final notifications = appState.notifications;

        return Column(
          children: [
            WireframeTabHeader(
              title: '홈',
              subtitle: '함께할 팀원을 찾아보세요',
              trailing: TextButton(
                key: const Key('appbar-notifications-button'),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => NotificationsScreen(appState: appState),
                  ),
                ),
                child: Text(
                  notifications.isEmpty ? '알림' : '알림 ${notifications.length}',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
            ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: () => appState.refreshDashboard(),
                child: ListView(
                  padding: const EdgeInsets.all(18),
                  children: [
                    // Hero intro card matching Figma 12
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceMuted,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${me.name}님, 반가워요',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 6),
                          const Text(
                            '첫 프로젝트를 함께할\n팀원을 만나보세요',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                              color: AppColors.textPrimary,
                              height: 1.35,
                            ),
                          ),
                          const SizedBox(height: 10),
                          InkWell(
                            key: const Key('home-go-matching-button'),
                            onTap: () {
                              if (activeReq?.proposalId != null) {
                                Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => ProposalScreen(
                                      appState: appState,
                                      proposalId: activeReq!.proposalId!,
                                    ),
                                  ),
                                );
                              } else {
                                onSelectTab(1);
                              }
                            },
                            child: Text(
                              activeReq == null
                                  ? '내 조건으로 매칭 시작하기 →'
                                  : (activeReq.proposalId != null
                                      ? '도착한 매칭 제안 확인하기 →'
                                      : '진행 중인 매칭(${statusLabel(activeReq.status)}) 열기 →'),
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),

                    // Friends & Invites quick row (required by AGENT.md §2)
                    SectionHeader(
                      title: '친구 · 파티 초대',
                      trailing: TextButton(
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => FriendsScreen(appState: appState),
                          ),
                        ),
                        child: const Text('친구 관리 →'),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            key: const Key('home-friends-card'),
                            onPressed: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => FriendsScreen(appState: appState),
                              ),
                            ),
                            child: Text(
                              pendingFriends > 0
                                  ? '친구 관리 ($pendingFriends)'
                                  : '친구 관리',
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton(
                            key: const Key('home-invites-card'),
                            onPressed: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => InvitesScreen(appState: appState),
                              ),
                            ),
                            child: Text(
                              pendingInvites > 0
                                  ? '받은 파티 초대 ($pendingInvites)'
                                  : '받은 파티 초대',
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 18),

                    // Recommended / Active matching status
                    SectionHeader(
                      title: '추천 프로젝트 · 매칭',
                      trailing: TextButton(
                        onPressed: () => onSelectTab(1),
                        child: const Text('전체 보기 →'),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Card(
                      child: ListTile(
                        title: const Text(
                          '캠퍼스 생활 서비스 만들기',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        subtitle: Text(
                          activeReq != null
                              ? '현재 매칭 상태: ${statusLabel(activeReq.status)} · 파티 ${activeReq.memberIds.length}명'
                              : '관심 키워드 campus-map · 목표 4명',
                          style: const TextStyle(fontSize: 12),
                        ),
                        trailing: const Text(
                          '자세히 →',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        onTap: () => onSelectTab(1),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Card(
                      child: ListTile(
                        title: const Text(
                          '대학생 공모전 팀원 모집',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        subtitle: const Text(
                          '공모전 일정·커뮤니티 시연 게시판에서 팀원 탐색',
                          style: TextStyle(fontSize: 12),
                        ),
                        trailing: const Text(
                          '자세히 →',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        onTap: () => onSelectTab(2),
                      ),
                    ),
                    const SizedBox(height: 18),

                    // My Team Chat / Confirmed Teams
                    SectionHeader(
                      title: '나의 팀 채팅',
                      trailing: TextButton(
                        key: const Key('home-teams-card'),
                        onPressed: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => TeamsScreen(appState: appState),
                          ),
                        ),
                        child: Text('${teams.length}개'),
                      ),
                    ),
                    const SizedBox(height: 6),
                    if (teams.isEmpty)
                      Card(
                        child: ListTile(
                          title: const Text(
                            '아직 확정된 팀이 없습니다',
                            style: TextStyle(fontSize: 13),
                          ),
                          subtitle: const Text(
                            '매칭 제안에 모든 대표가 수락하면 팀이 생성됩니다.',
                            style: TextStyle(fontSize: 12),
                          ),
                          onTap: () => onSelectTab(1),
                        ),
                      )
                    else
                      for (final team in teams.take(2)) ...[
                        Card(
                          child: ListTile(
                            title: Text(
                              team.keywords.isEmpty
                                  ? '확정 팀 ${formatShortId(team.teamId)}'
                                  : '#${team.keywords.join(" #")}',
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            subtitle: Text(
                              '팀원 ${team.members.length}명 (${team.members.map((m) => m.name).join(", ")})',
                              style: const TextStyle(fontSize: 12),
                            ),
                            trailing: const Text(
                              '열기 →',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => TeamDetailScreen(
                                  appState: appState,
                                  teamId: team.teamId,
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                      ],
                    const SizedBox(height: 16),

                    // Collapsible demo info (IDs, score, quick logout)
                    CollapsibleDemoInfo(
                      title: '시연 정보 · 내 계정 (${me.name})',
                      children: [
                        InfoKeyValueRow(
                          label: '학교/전공',
                          value:
                              '${me.school ?? "-"} · ${me.department ?? "-"} · ${me.grade ?? "-"}학년',
                        ),
                        InfoKeyValueRow(
                          label: '친구 코드',
                          value: me.friendCode,
                        ),
                        InfoKeyValueRow(
                          label: '개인 점수',
                          value:
                              '${me.personalScore.toStringAsFixed(0)}점 · 별점 ${me.peerRating == null ? "평가 없음" : me.peerRating!.toStringAsFixed(1)}',
                        ),
                        const SizedBox(height: 8),
                        Align(
                          alignment: Alignment.centerRight,
                          child: OutlinedButton(
                            key: const Key('appbar-logout-button'),
                            onPressed: () => appState.logout(),
                            child: const Text('로그아웃 / 계정 전환'),
                          ),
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
