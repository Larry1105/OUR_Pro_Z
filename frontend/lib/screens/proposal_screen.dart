import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/api_exception.dart';
import '../models/api_models.dart';
import '../models/demo_models.dart';
import '../state/app_state.dart';
import '../state/demo_ui_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common_widgets.dart';
import '../widgets/kinetic.dart';
import '../widgets/conversation.dart';
import 'home_screen.dart';
import 'onboarding_screen.dart';
import 'teams_screen.dart';

class ProposalScreen extends StatefulWidget {
  const ProposalScreen({
    super.key,
    required this.appState,
    required this.proposalId,
    this.demoState,
    this.onSelectTab,
    this.fromContacts = false,
  });

  final AppState appState;
  final String proposalId;
  final DemoUiState? demoState;
  final ValueChanged<int>? onSelectTab;
  final bool fromContacts;

  @override
  State<ProposalScreen> createState() => _ProposalScreenState();
}

class _ProposalScreenState extends State<ProposalScreen> {
  MatchProposalView? _proposal;
  Timer? _countdown;
  DateTime _now = DateTime.now();
  bool _loading = true;
  bool _responding = false;
  bool _expiredReloaded = false;
  bool _showWaiting = false;
  bool _rejectedByMe = false;
  String? _error;

  AppState get _app => widget.appState;
  DemoUiState get _demo =>
      widget.demoState ?? OnboardingScreen.demoStateFor(_app);
  MatchProposalView? get _currentProposal {
    final live = _app.currentProposal;
    return live?.proposalId == widget.proposalId ? live : _proposal;
  }

  @override
  void initState() {
    super.initState();
    _load();
    _countdown = Timer.periodic(const Duration(seconds: 1), (_) {
      final proposal = _currentProposal;
      if (proposal?.status != 'PENDING') return;
      setState(() => _now = DateTime.now());
      if (!_expiredReloaded && !_now.isBefore(proposal!.expiresAt)) {
        _expiredReloaded = true;
        _load();
      }
    });
  }

  @override
  void dispose() {
    _countdown?.cancel();
    _app.stopPolling();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = _currentProposal == null;
      _error = null;
    });
    try {
      final proposal = await _app.loadProposal(widget.proposalId);
      if (!mounted) return;
      setState(() {
        _proposal = proposal;
        _now = DateTime.now();
        _loading = false;
      });
      if (proposal.status == 'PENDING' && _now.isBefore(proposal.expiresAt)) {
        _app.startPollingProposal(proposal.proposalId);
      } else {
        _app.stopPolling();
      }
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error.message;
      });
    }
  }

  Future<void> _respond(String response) async {
    if (_responding) return;
    setState(() {
      _responding = true;
      _error = null;
    });
    try {
      final updated = await _app.respondToProposal(
        proposalId: widget.proposalId,
        status: response,
      );
      if (mounted) {
        setState(() {
          _proposal = updated;
          _rejectedByMe = response == 'REJECTED';
          _showWaiting = response == 'ACCEPTED' && updated.status == 'PENDING';
        });
      }
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _error = error.message);
      if (error.isConflict) await _load();
    } finally {
      if (mounted) setState(() => _responding = false);
    }
  }

  String _title(MatchProposalView proposal) {
    final team = _app.teams
        .where((team) => team.teamId == proposal.teamId)
        .firstOrNull;
    if (team != null) return teamDisplayTitle(team);
    final request = _app.matchRequests
        .where((item) => item.requestId == proposal.myRequestId)
        .firstOrNull;
    return matchTeamTitle(request?.keywords ?? const []);
  }

  void _goToTab(int tab) {
    final select = widget.onSelectTab ?? HomeScreen.tabSelectorFor(_app);
    Navigator.popUntil(context, (route) => route.isFirst);
    select?.call(tab);
  }

  void _openContacts() {
    if (widget.fromContacts) {
      Navigator.pop(context);
    } else {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => TeamsScreen(appState: _app, demoState: _demo),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _app,
    builder: (context, _) {
      final proposal = _currentProposal;
      if (proposal == null) {
        return Scaffold(
          backgroundColor: AppColors.background,
          body: Column(
            children: [
              const FigmaSubPageHeader(title: '확정 전 연락'),
              if (_loading)
                const Expanded(
                  child: Center(child: CircularProgressIndicator()),
                )
              else
                Padding(
                  padding: const EdgeInsets.all(20),
                  child: ErrorBanner(
                    message: _error ?? '제안을 불러올 수 없어요.',
                    onRetry: _load,
                  ),
                ),
            ],
          ),
        );
      }

      final pending =
          proposal.status == 'PENDING' && _now.isBefore(proposal.expiresAt);
      final title = _title(proposal);
      if (proposal.status == 'REJECTED') {
        // 18-C 참여 거절 완료 (45:1659); `참여가 마감됐어요` is app-only.
        return _infoScreen(
          title: _rejectedByMe ? '참여 거절 완료' : '참여 결과',
          cardTitle: _rejectedByMe ? '참여를 거절했어요' : '참여가 마감됐어요',
          cardBody: _rejectedByMe
              ? '이 프로젝트의 매칭은 확정되지 않았어요.\n다른 프로젝트나 팀원을 찾아볼 수 있어요.'
              : '팀 연락 목록에서 다른 제안을 확인할 수 있어요.',
          action: '연락 목록으로',
          onAction: _openContacts,
        );
      }
      if (proposal.status == 'EXPIRED' ||
          (proposal.status == 'PENDING' && !pending)) {
        return _expiredScreen();
      }
      if (pending && _showWaiting) {
        // 18-B 함께하기 수락 대기 (45:1647).
        void backToChat() => setState(() => _showWaiting = false);
        return _infoScreen(
          title: '함께하기 수락 대기',
          cardTitle: '참여 의사를 전달했어요',
          cardBody: '함께하기 수락 대기 중\n아직 프로젝트 매칭은 확정 전입니다.',
          text:
              '팀원 모두가 수락·거절을 마치면 수락한 사람끼리 팀이 확정돼요.\n24시간 안에 응답하지 않으면 매칭에서 빠져요.',
          secondary: ('연락 계속하기', backToChat),
          // App-only: live acceptance count.
          notice:
              '${proposal.acceptedPartyCount} / ${proposal.totalPartyCount} 파티 수락',
          action: '채팅방 열기',
          onAction: backToChat,
        );
      }

      final confirmed = proposal.status == 'CONFIRMED';
      final others = [
        for (final party in proposal.parties)
          for (final member in party.members)
            if (member.name != _app.me?.name) member,
      ];
      final tabSelector = widget.onSelectTab ?? HomeScreen.tabSelectorFor(_app);
      return Scaffold(
        backgroundColor: AppColors.background,
        body: Stack(
          children: [
            Column(
              children: [
                P1InlineHeader(
                  title: title,
                  // 수락 마감은 본문 공지에 이미 있으므로 헤더에는 표시하지 않는다.
                  subtitle: pending
                      ? null
                      : confirmed
                      ? '매칭 확정 · 팀원 ${proposal.totalMemberCount}명'
                      : '참여 결과',
                ),
                Expanded(
                  child: Conversation(
                    key: ValueKey('proposal-${proposal.proposalId}'),
                    myUserId: _app.me?.userId,
                    embeddedMode: true,
                    enabled: pending,
                    onClosed: _load,
                    bottomPadding: 88,
                    initialDate: proposal.proposedAt,
                    beforeDate: [
                      P1DeadlineNotice(
                        title: confirmed
                            ? '함께할 팀이 확정되었어요'
                            : pending
                            ? '24시간 안에 함께할지 정해 주세요'
                            : '참여 의사 확인이 끝났어요',
                      ),
                    ],
                    beforeMessages: [
                      for (final member in others)
                        P1ProfileSummaryCard(
                          name: member.name,
                          lines: [
                            if (member.department?.isNotEmpty == true ||
                                member.projects.any(
                                  (project) => project.role.isNotEmpty,
                                ))
                              [
                                if (member.department case final department?
                                    when department.isNotEmpty)
                                  department,
                                ...member.projects
                                    .map((project) => project.role)
                                    .where((role) => role.isNotEmpty)
                                    .toSet(),
                              ].join(' · '),
                            if (proposal.reason.trim().isNotEmpty)
                              '추천 이유 · ${proposal.reason}',
                          ],
                          onProfile: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => MemberProfileScreen(
                                appState: _app,
                                name: member.name,
                                participant: member,
                              ),
                            ),
                          ),
                        ),
                    ],
                    afterMessages: [
                      if (_error != null)
                        ErrorBanner(
                          message: _error!,
                          onDismiss: () => setState(() => _error = null),
                        ),
                      // App-only notices / actions below.
                      if (pending && !proposal.canRespond)
                        const Text(
                          '이미 응답했거나 파티 대표가 아니므로 수락/거절 버튼이 표시되지 않아요.',
                          key: Key('proposal-no-vote-notice'),
                          style: _muted,
                        ),
                      if (proposal.teamId case final teamId? when confirmed)
                        P1PrimaryButton(
                          key: const Key('proposal-go-team-button'),
                          label: '확정된 팀 채팅 열기',
                          onTap: () => Navigator.push(
                            context,
                            // Section 15: 19-T 팀 확정 완료 before the chat.
                            MaterialPageRoute(
                              builder: (_) => TeamConfirmedScreen(
                                appState: _app,
                                proposal: proposal,
                                title: title,
                                teamId: teamId,
                                demoState: _demo,
                              ),
                            ),
                          ),
                        ),
                      _demoInfo(proposal),
                    ],
                    actions: pending && proposal.canRespond
                        ? P1DecisionRow(
                            rejectKey: const Key('proposal-reject-button'),
                            acceptKey: const Key('proposal-accept-button'),
                            onReject: _responding
                                ? null
                                : () => _respond('REJECTED'),
                            onAccept: _responding
                                ? null
                                : () => _respond('ACCEPTED'),
                          )
                        : null,
                    loadMessages: ({after, limit}) =>
                        _app.api.getProposalMessages(
                          proposal.proposalId,
                          after: after,
                          limit: limit,
                        ),
                    sendMessage: (content) => _app.api.sendProposalMessage(
                      proposal.proposalId,
                      content,
                    ),
                  ),
                ),
              ],
            ),
            // 18 shows the tab bar with 매칭 selected.
            P1RouteTabBar(selectedIndex: 1, onSelectTab: tabSelector),
          ],
        ),
      );
    },
  );

  Widget _demoInfo(MatchProposalView proposal) => CollapsibleDemoInfo(
    title: '개발용',
    children: [
      SelectableText('proposal_id: ${proposal.proposalId}'),
      SelectableText('request_id: ${proposal.myRequestId}'),
      Text('status: ${proposal.status} · can_respond: ${proposal.canRespond}'),
      if (proposal.teamId != null)
        SelectableText('team_id: ${proposal.teamId}'),
      TextButton(onPressed: _load, child: const Text('새로고침')),
    ],
  );

  /// Large-header info state (18-B / 18-C): grey card, optional text,
  /// secondary button and the bottom primary action.
  Widget _infoScreen({
    required String title,
    required String cardTitle,
    required String cardBody,
    required String action,
    required VoidCallback onAction,
    String? text,
    (String, VoidCallback)? secondary,
    String? notice,
  }) => Scaffold(
    backgroundColor: AppColors.background,
    body: Stack(
      children: [
        if (_showWaiting)
          const Positioned.fill(
            child: FloatingIconField(count: 16, speed: 1.1),
          ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FigmaSubPageHeader(
              title: title,
              onBack: _showWaiting && _currentProposal?.status == 'PENDING'
                  ? () => setState(() => _showWaiting = false)
                  : () => Navigator.maybePop(context),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 12,
                ),
                children: [
                  for (final (index, item) in [
                    if (_showWaiting)
                      const SizedBox(
                        height: 230,
                        child: RocketFlightLoader(size: 96),
                      ),
                    P1InfoCard(title: cardTitle, body: cardBody),
                    if (text != null)
                      Text(
                        text,
                        style: const TextStyle(
                          fontSize: 13,
                          height: 1.5,
                          color: AppColors.p1Text,
                        ),
                      ),
                    if (secondary case (final label, final onTap))
                      P1OutlineButton(label: label, onTap: onTap),
                    if (notice != null) P1InfoCard(title: notice),
                    _demoInfo(_currentProposal!),
                  ].indexed) ...[
                    if (index > 0) const SizedBox(height: 14),
                    item,
                  ],
                ],
              ),
            ),
            P1BottomButton(label: action, onPressed: onAction),
          ],
        ),
      ],
    ),
  );

  /// 18-T 수락 기한 만료 (350:934).
  Widget _expiredScreen() => Scaffold(
    backgroundColor: AppColors.background,
    body: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const FigmaSubPageHeader(title: '매칭 결과'),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              spacing: 14,
              children: [
                const P1ResultIcon(
                  asset: 'assets/icons/clock_expired.svg',
                  size: 46,
                ),
                const Text(
                  '수락 기한이 지났어요',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 20,
                    height: 1.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.p1Text,
                  ),
                ),
                // 문장마다 한 줄로 보여 준다 (넘치면 글자만 살짝 줄인다).
                Column(
                  children: [
                    for (final (line, color) in const [
                      ('24시간 안에 확정하지 않아 이번 매칭이 취소됐어요.', AppColors.p1Gray),
                      ('⚠ 미응답으로 취소되면 다음 매칭에 불이익이 있어요.', _warningRed),
                    ])
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          line,
                          maxLines: 1,
                          softWrap: false,
                          style: TextStyle(
                            fontSize: 14,
                            height: 1.5,
                            color: color,
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
        P1BottomButton(
          label: '다시 매칭하기',
          onPressed: () => _goToTab(1),
          secondary: (label: '홈으로', onPressed: () => _goToTab(0)),
        ),
      ],
    ),
  );
}

const _warningRed = Color(0xFFD93A3A); // 18-T 경고 문구 350:964

const _muted = TextStyle(
  fontSize: 12,
  color: AppColors.textSecondary,
  height: 18 / 12,
);

class VacancyDecisionScreen extends StatefulWidget {
  const VacancyDecisionScreen({
    super.key,
    required this.appState,
    required this.demoState,
    this.onSelectTab,
  });

  final AppState appState;
  final DemoUiState demoState;
  final ValueChanged<int>? onSelectTab;

  @override
  State<VacancyDecisionScreen> createState() => _VacancyDecisionScreenState();
}

class _VacancyDecisionScreenState extends State<VacancyDecisionScreen> {
  static const _teamName = '캠퍼스 서비스 팀';
  int _step = 0;
  bool _posted = false;

  @override
  void initState() {
    super.initState();
    _step = switch (widget.demoState.vacancyChoice) {
      'START_3' => 1,
      'RECRUIT_MORE' => 2,
      _ => 0,
    };
  }

  void _choose(String choice, int step) {
    widget.demoState.setVacancyChoice(choice);
    setState(() => _step = step);
  }

  void _openTeam() => Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => LocalContactScreen(
        appState: widget.appState,
        demoState: widget.demoState,
        room: const LocalPreChatRoom(
          id: 'vacancy-team',
          title: _teamName,
          status: 'CONFIRMED',
          subtitle: '매칭 확정 · 팀원 3명',
        ),
      ),
    ),
  );

  void _goHome() {
    final select =
        widget.onSelectTab ?? HomeScreen.tabSelectorFor(widget.appState);
    Navigator.popUntil(context, (route) => route.isFirst);
    select?.call(0);
  }

  Future<void> _recruit() async {
    final publish = await showFigmaBottomSheet<bool>(
      context: context,
      title: '구인글 올리기',
      builder: (context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const FigmaMutedBox(
            bordered: false,
            child: Text(
              '캠퍼스 서비스 팀 · 디자인 1명 모집\n캠퍼스 생활 서비스의 UX/UI 디자인을 함께할 팀원을 찾아요.',
              style: TextStyle(
                fontSize: 13,
                height: 1.5,
                color: AppColors.textPrimary,
              ),
            ),
          ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('모집글 올리기'),
          ),
        ],
      ),
    );
    if (!mounted || publish != true || _posted) return;
    final me = widget.appState.me;
    widget.demoState.createPost(
      scope: 'ALL',
      title: '캠퍼스 서비스 팀 · 디자인 1명 모집',
      summary: 'UX/UI 디자인을 함께할 팀원을 찾아요.',
      description: '캠퍼스 생활 서비스의 화면 설계와 디자인을 함께해 주세요.',
      category: 'UI·UX 디자인',
      authorName: me?.name ?? '캠퍼스메이커',
      authorSchool: me?.school ?? '한양대학교',
      authorDepartment: me?.department ?? '',
      recruitingRoles: ['UI/UX 디자이너'],
      keywords: ['대학생활', 'UX/UI'],
      maxMembers: 4,
      deadline: DateTime.now().add(const Duration(days: 7)),
    );
    setState(() => _posted = true);
    showAppSnackBar(context, '모집글을 올렸어요.');
  }

  void _back() {
    if (_step == 0) {
      Navigator.pop(context);
    } else {
      setState(() => _step = _step == 3 ? 2 : 0);
    }
  }

  @override
  Widget build(BuildContext context) => switch (_step) {
    // 18-V1 프로젝트 시작 (350:778).
    1 => _resultScreen(
      title: '프로젝트 시작',
      asset: 'assets/icons/vacancy_start_team.svg',
      heading: '3명으로 프로젝트를 시작해요',
      body: '빈 역할은 언제든 팀 채팅 메뉴에서 다시 모집할 수 있어요.',
    ),
    // 18-V3 빈 자리 매칭 (350:857).
    3 => _resultScreen(
      title: '빈 자리 매칭',
      asset: 'assets/icons/vacancy_searching.svg',
      heading: '빈 자리 매칭 중이에요',
      body: '새 팀원이 매칭되면 기존 팀원 전원에게 수락 알림을 보내드려요. 모두 수락하면 합류해요.',
      home: true,
    ),
    // 18-V2 추가 인원 받기 (350:811).
    2 => _listScreen(
      title: '추가 인원 받기',
      // App-only: 팀 채팅 열기 (the Figma 하단 is empty).
      bottom: P1BottomButton(label: '팀 채팅 열기', onPressed: _openTeam),
      children: [
        const _VacancyNotice(
          title: '✓ 팀원 3명이 확정되었어요',
          body: '모으는사람 · 캠퍼스메이커 · 기획하는토끼\n팀 채팅은 지금부터 사용할 수 있어요.',
        ),
        DecoratedBox(
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: AppColors.p1CardBorder),
          ),
          child: const Padding(
            padding: EdgeInsets.symmetric(horizontal: 15, vertical: 13),
            child: Row(
              spacing: 10,
              children: [
                _EmptySeat(size: 36, radius: 14, fontSize: 13),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 2,
                    children: [
                      Text('빈 자리 · 디자인 1명', style: _bold14),
                      Text('UX/UI 디자이너 우선', style: _sub12),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        const Text('빈 자리를 어떻게 채울까요?', style: _bold15),
        _choice(
          '다시 매칭하기',
          '기존 매칭 조건 그대로 빈 자리만 찾아요. 새 팀원은 기존 팀원 전원이 수락해야 합류해요.',
          () => setState(() => _step = 3),
        ),
        _choice(
          _posted ? '모집글을 올렸어요' : '구인글 올리기',
          '커뮤니티에 빈 자리 모집글을 올려요. 모집 조건은 지금 팀 정보로 미리 채워져요.',
          _posted ? null : _recruit,
        ),
        const Text(
          '두 가지를 함께 진행해도 돼요.',
          style: TextStyle(fontSize: 12, height: 1.5, color: _hint),
        ),
      ],
    ),
    // 18-V 결원 발생 · 진행 방식 선택 (350:717).
    _ => _listScreen(
      title: '결원이 생겼어요',
      bottom: const SizedBox(height: 106),
      children: [
        const _VacancyNotice(
          title: '디자인 담당 1명이 참여를 거절했어요',
          body: '$_teamName · 11월 23일 오후 2:10',
        ),
        const Text(
          '현재 팀 구성',
          style: TextStyle(
            fontSize: 13,
            height: 1.5,
            fontWeight: FontWeight.w700,
            color: AppColors.p1Text,
          ),
        ),
        Row(
          spacing: 12,
          children: [
            for (final (initial, role) in const [
              ('모', '기획'),
              ('캠', '개발'),
              ('기', '개발'),
            ])
              _seat(
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: _avatarTint,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    initial,
                    style: const TextStyle(
                      fontSize: 16,
                      height: 1.5,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ),
                '확정',
                AppColors.p1Text,
                role,
              ),
            _seat(
              const _EmptySeat(size: 44, radius: 18, fontSize: 16),
              '빈 자리',
              _hint,
              '디자인',
            ),
          ],
        ),
        const Text('어떻게 진행할까요?', style: _bold15),
        _choice(
          '지금 인원으로 시작하기',
          '확정된 3명으로 바로 프로젝트를 시작해요. 빈 역할은 나중에 팀 채팅 메뉴에서 다시 모집할 수 있어요.',
          () => _choose('START_3', 1),
        ),
        _choice(
          '추가 인원 받기',
          '함께하기를 누른 3명은 팀으로 확정되고, 빈 자리(디자인 1명)만 다시 채워요.',
          () => _choose('RECRUIT_MORE', 2),
        ),
      ],
    ),
  };

  Widget _seat(Widget avatar, String state, Color stateColor, String role) =>
      Column(
        spacing: 4,
        children: [
          avatar,
          Text(
            state,
            style: TextStyle(
              fontSize: 11,
              height: 1.5,
              fontWeight: FontWeight.w700,
              color: stateColor,
            ),
          ),
          Text(
            role,
            style: const TextStyle(
              fontSize: 11,
              height: 1.5,
              color: AppColors.p1TextSub,
            ),
          ),
        ],
      );

  /// Body `px-[24px] py-[12px] gap-[12px]` under a large header.
  Widget _listScreen({
    required String title,
    required List<Widget> children,
    required Widget bottom,
  }) => Scaffold(
    backgroundColor: AppColors.background,
    body: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FigmaSubPageHeader(title: title, onBack: _back),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            children: [
              for (final (index, child) in children.indexed) ...[
                if (index > 0) const SizedBox(height: 12),
                child,
              ],
            ],
          ),
        ),
        bottom,
      ],
    ),
  );

  /// 18-V1 / 18-V3: centered icon, 20px title and 14px body (w300).
  Widget _resultScreen({
    required String title,
    required String asset,
    required String heading,
    required String body,
    bool home = false,
  }) => Scaffold(
    backgroundColor: AppColors.background,
    body: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FigmaSubPageHeader(title: title, onBack: _back),
        Expanded(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              spacing: 14,
              children: [
                P1ResultIcon(asset: asset, size: 48),
                Text(
                  heading,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 20,
                    height: 1.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.p1Text,
                  ),
                ),
                SizedBox(
                  width: 300,
                  child: Text(
                    body,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 14,
                      height: 1.5,
                      color: AppColors.p1TextSub,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        P1BottomButton(
          label: '팀 채팅 열기',
          onPressed: _openTeam,
          secondary: home ? (label: '홈으로', onPressed: _goHome) : null,
        ),
      ],
    ),
  );

  /// `지금 인원으로 시작하기` 350:768: white, #ececf1, r10, p16, gap 4.
  Widget _choice(String title, String body, VoidCallback? onTap) => Material(
    color: AppColors.iosFill,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(10),
      side: BorderSide.none,
    ),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(17),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 4,
          children: [
            Row(
              spacing: 8,
              children: [
                Expanded(child: Text(title, style: _bold15)),
                const Text(
                  '›',
                  style: TextStyle(fontSize: 18, height: 1.5, color: _hint),
                ),
              ],
            ),
            Text(body, style: _sub12),
          ],
        ),
      ),
    ),
  );
}

const _hint = Color(0xFF8E92A0); // › / 안내 문구 350:771
const _avatarTint = Color(0xFFE0DCEF); // 프로필 사진 350:748
const _seatBorder = Color(0xFFA0A0A0); // 빈 자리 점선 350:763
const _bold14 = TextStyle(
  fontSize: 14,
  height: 1.5,
  fontWeight: FontWeight.w700,
  color: AppColors.p1Text,
);
const _bold15 = TextStyle(
  fontSize: 15,
  height: 1.5,
  fontWeight: FontWeight.w700,
  color: AppColors.p1Text,
);
const _sub12 = TextStyle(fontSize: 12, height: 1.5, color: AppColors.p1TextSub);

/// `결원 안내` 350:742: #f7f7fa r8 p14 gap 4.
class _VacancyNotice extends StatelessWidget {
  const _VacancyNotice({required this.title, required this.body});

  final String title;
  final String body;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: appleGlass(14, selected: true),
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: SizedBox(
        width: double.infinity,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 4,
          children: [
            title.startsWith('✓')
                ? AppleCheckLine(title, style: _bold14, markSize: 18)
                : Text(title, style: _bold14),
            Text(body, style: _sub12),
          ],
        ),
      ),
    ),
  );
}

/// Dashed `?` empty seat (350:763 / 350:840).
class _EmptySeat extends StatelessWidget {
  const _EmptySeat({
    required this.size,
    required this.radius,
    required this.fontSize,
  });

  final double size;
  final double radius;
  final double fontSize;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: P1DashedRRectPainter(
      color: _seatBorder,
      radius: radius,
      strokeWidth: 1.5,
    ),
    child: SizedBox(
      width: size,
      height: size,
      child: Center(
        child: Text(
          '?',
          style: TextStyle(
            fontSize: fontSize,
            height: 1.5,
            fontWeight: FontWeight.w700,
            color: _hint,
          ),
        ),
      ),
    ),
  );
}
