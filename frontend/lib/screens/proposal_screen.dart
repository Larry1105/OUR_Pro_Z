import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/api_exception.dart';
import '../models/api_models.dart';
import '../models/demo_models.dart';
import '../state/app_state.dart';
import '../state/demo_ui_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common_widgets.dart';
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

  String _remaining(DateTime end) {
    final remaining = end.difference(_now);
    final hours = remaining.inHours.clamp(0, 999).toString().padLeft(2, '0');
    final minutes = (remaining.inMinutes.clamp(0, 59999) % 60)
        .toString()
        .padLeft(2, '0');
    return '$hours:$minutes';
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
        return _stateScreen(
          '참여 결과',
          Icons.close,
          _rejectedByMe ? '참여를 거절했어요' : '참여가 마감됐어요',
          '팀 연락 목록에서 다른 제안을 확인할 수 있어요.',
          '연락 목록으로',
          _openContacts,
        );
      }
      if (proposal.status == 'EXPIRED' ||
          (proposal.status == 'PENDING' && !pending)) {
        return _stateScreen(
          '수락 기한 만료',
          Icons.schedule,
          '수락 기한이 지났어요',
          '다시 매칭하면 새로운 팀원을 추천받을 수 있어요.',
          '다시 매칭하기',
          () => _goToTab(1),
          secondary: OutlinedButton(
            onPressed: () => _goToTab(0),
            child: const Text('홈으로'),
          ),
        );
      }
      if (pending && _showWaiting) {
        return _stateScreen(
          '함께하기 수락 대기',
          Icons.check,
          '참여 의사를 전달했어요',
          '다른 팀원이 참여 의사를 전하면 팀이 확정돼요.',
          '연락 계속하기',
          () => setState(() => _showWaiting = false),
          notice:
              '${proposal.acceptedPartyCount} / ${proposal.totalPartyCount} 파티 수락',
        );
      }

      final confirmed = proposal.status == 'CONFIRMED';
      final others = [
        for (final party in proposal.parties)
          for (final member in party.members)
            if (member.name != _app.me?.name) member,
      ];
      return Scaffold(
        backgroundColor: AppColors.background,
        body: Column(
          children: [
            FigmaSubPageHeader(
              title: title,
              subtitle: pending
                  ? '⏱ 수락까지 ${_remaining(proposal.expiresAt)} 남음 · 참여 의사 확인'
                  : confirmed
                  ? '매칭 확정 · 팀원 ${proposal.totalMemberCount}명'
                  : '참여 결과',
            ),
            Expanded(
              child: SafeArea(
                top: false,
                child: Conversation(
                  key: ValueKey('proposal-${proposal.proposalId}'),
                  myUserId: _app.me?.userId,
                  embeddedMode: true,
                  enabled: pending,
                  onClosed: _load,
                  initialDate: proposal.proposedAt,
                  beforeDate: [
                    const SizedBox(height: 4),
                    FigmaCard(
                      elevated: false,
                      radius: AppRadii.control,
                      padding: const EdgeInsets.all(14),
                      child: Text(
                        confirmed
                            ? '함께할 팀이 확정되었어요'
                            : pending
                            ? '24시간 안에 함께할지 정해 주세요'
                            : '참여 의사 확인이 끝났어요',
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          height: 21 / 14,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                  beforeMessages: [
                    for (final member in others) ...[
                      FigmaCard(
                        padding: const EdgeInsets.all(14),
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => MemberProfileScreen(
                              appState: _app,
                              name: member.name,
                              participant: member,
                            ),
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    member.name,
                                    style: const TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                      height: 23 / 15,
                                      color: AppColors.textPrimary,
                                    ),
                                  ),
                                ),
                                const Text(
                                  '프로필 →',
                                  style: TextStyle(
                                    fontSize: 12,
                                    height: 18 / 12,
                                    color: AppColors.accent,
                                  ),
                                ),
                              ],
                            ),
                            if (member.department?.isNotEmpty == true ||
                                member.projects.any(
                                  (project) => project.role.isNotEmpty,
                                )) ...[
                              const SizedBox(height: 6),
                              Text(
                                [
                                  if (member.department case final department?
                                      when department.isNotEmpty)
                                    department,
                                  ...member.projects
                                      .map((project) => project.role)
                                      .where((role) => role.isNotEmpty)
                                      .toSet(),
                                ].join(' · '),
                                style: _muted,
                              ),
                            ],
                            if (proposal.reason.trim().isNotEmpty) ...[
                              const SizedBox(height: 6),
                              Text('추천 이유 · ${proposal.reason}', style: _muted),
                            ],
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                    ],
                  ],
                  afterMessages: [
                    if (_error != null) ...[
                      ErrorBanner(
                        message: _error!,
                        onDismiss: () => setState(() => _error = null),
                      ),
                      const SizedBox(height: 10),
                    ],
                    if (pending && !proposal.canRespond)
                      const Padding(
                        padding: EdgeInsets.only(bottom: 12),
                        child: Text(
                          '이미 응답했거나 파티 대표가 아니므로 수락/거절 버튼이 표시되지 않아요.',
                          key: Key('proposal-no-vote-notice'),
                          style: _muted,
                        ),
                      ),
                    if (proposal.teamId case final teamId? when confirmed) ...[
                      FilledButton(
                        key: const Key('proposal-go-team-button'),
                        onPressed: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => TeamDetailScreen(
                              appState: _app,
                              teamId: teamId,
                              demoState: _demo,
                            ),
                          ),
                        ),
                        child: const Text('확정된 팀 채팅 열기'),
                      ),
                      const SizedBox(height: 12),
                    ],
                    _demoInfo(proposal),
                  ],
                  actions: pending && proposal.canRespond
                      ? Row(
                          children: [
                            Expanded(
                              child: OutlinedButton(
                                key: const Key('proposal-reject-button'),
                                style: OutlinedButton.styleFrom(
                                  backgroundColor: AppColors.surface,
                                  foregroundColor: AppColors.textPrimary,
                                  minimumSize: const Size(0, 47),
                                  padding: const EdgeInsets.all(13),
                                  side: const BorderSide(
                                    color: AppColors.border,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(
                                      AppRadii.control,
                                    ),
                                  ),
                                  textStyle: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    height: 21 / 14,
                                  ),
                                ),
                                onPressed: _responding
                                    ? null
                                    : () => _respond('REJECTED'),
                                child: const Text('거절'),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: FilledButton(
                                key: const Key('proposal-accept-button'),
                                style: FilledButton.styleFrom(
                                  backgroundColor: AppColors.primary,
                                  foregroundColor: Colors.white,
                                  minimumSize: const Size(0, 47),
                                  padding: const EdgeInsets.all(13),
                                  side: const BorderSide(
                                    color: AppColors.borderDark,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(
                                      AppRadii.button,
                                    ),
                                  ),
                                  textStyle: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    height: 21 / 14,
                                  ),
                                ),
                                onPressed: _responding
                                    ? null
                                    : () => _respond('ACCEPTED'),
                                child: const Text('함께하기'),
                              ),
                            ),
                          ],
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
            ),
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

  Widget _stateScreen(
    String title,
    IconData icon,
    String message,
    String description,
    String action,
    VoidCallback onAction, {
    Widget? secondary,
    String? notice,
  }) => Scaffold(
    backgroundColor: AppColors.background,
    body: Column(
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
            padding: const EdgeInsets.fromLTRB(24, 52, 24, 20),
            children: [
              Center(
                child: Container(
                  width: 104,
                  height: 104,
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(AppRadii.card),
                    border: Border.all(color: AppColors.border),
                    boxShadow: AppShadows.card,
                  ),
                  alignment: Alignment.center,
                  child: Icon(icon, size: 42, color: AppColors.primary),
                ),
              ),
              const SizedBox(height: 18),
              Text(
                message,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  height: 1.5,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                description,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 14,
                  height: 1.5,
                  color: AppColors.textSecondary,
                ),
              ),
              if (notice != null) ...[
                const SizedBox(height: 16),
                FigmaCard(
                  elevated: false,
                  padding: const EdgeInsets.all(14),
                  child: Text(
                    notice,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 20),
              _demoInfo(_currentProposal!),
            ],
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FilledButton(
                  style: FilledButton.styleFrom(minimumSize: const Size(0, 53)),
                  onPressed: onAction,
                  child: Text(action),
                ),
                if (secondary != null) ...[
                  const SizedBox(height: 8),
                  secondary,
                ],
              ],
            ),
          ),
        ),
      ],
    ),
  );
}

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

  @override
  Widget build(BuildContext context) {
    final (title, heading, description) = switch (_step) {
      1 => ('프로젝트 시작', '3명으로 프로젝트를 시작해요', '빈 역할은 언제든 팀 채팅 메뉴에서 다시 모집할 수 있어요.'),
      2 => (
        '추가 인원 받기',
        '✓ 팀원 3명이 확정되었어요',
        '모으는사람 · 캠퍼스메이커 · 기획하는토끼 팀 채팅은 지금부터 사용할 수 있어요.',
      ),
      3 => ('빈 자리 매칭', '빈 자리 매칭 중이에요', '새 팀원이 매칭되면 기존 팀원에게 수락 알림을 보내드려요.'),
      _ => (
        '진행 방식 선택',
        '캠퍼스 서비스 팀에 결원이 생겼어요',
        '함께하기를 누른 팀원 3명과 디자인 1자리가 남아 있어요.',
      ),
    };
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FigmaSubPageHeader(
            title: title,
            onBack: () {
              if (_step == 0) {
                Navigator.pop(context);
              } else {
                setState(() => _step = _step == 3 ? 2 : 0);
              }
            },
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
              children: [
                FigmaMutedBox(
                  bordered: false,
                  radius: AppRadii.card,
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        heading,
                        style: const TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w700,
                          height: 1.45,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(description, style: _muted),
                    ],
                  ),
                ),
                if (_step == 0) ...[
                  const SizedBox(height: 14),
                  const FigmaCard(
                    padding: EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '팀 구성 · 3명 확정',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        SizedBox(height: 8),
                        Text(
                          '모으는사람 · 기획\n캠퍼스메이커 · 개발\n기획하는토끼 · 개발\n빈 자리 · 디자인',
                          style: TextStyle(
                            fontSize: 13,
                            height: 1.6,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  const Text(
                    '어떻게 진행할까요?',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  _choice(
                    '지금 인원으로 시작하기',
                    '확정된 3명으로 프로젝트를 시작해요.',
                    () => _choose('START_3', 1),
                  ),
                  _choice(
                    '추가 인원 받기',
                    '3명은 팀으로 확정하고 디자인 1자리만 다시 채워요.',
                    () => _choose('RECRUIT_MORE', 2),
                  ),
                ],
                if (_step == 2) ...[
                  const SizedBox(height: 14),
                  const FigmaCard(
                    padding: EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '빈 자리 · 디자인 1명',
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        SizedBox(height: 4),
                        Text('UX/UI 디자이너 우선', style: _muted),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  const Text(
                    '빈 자리를 어떻게 채울까요?',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  _choice(
                    '다시 매칭하기',
                    '기존 매칭 조건으로 빈 자리만 찾아요.',
                    () => setState(() => _step = 3),
                  ),
                  _choice(
                    _posted ? '모집글을 올렸어요' : '구인글 올리기',
                    '지금 팀 정보가 채워진 모집글을 커뮤니티에 올려요.',
                    _posted ? null : _recruit,
                  ),
                  const Text('두 가지를 함께 진행해도 돼요.', style: _muted),
                ],
              ],
            ),
          ),
          if (_step > 0)
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 10, 24, 16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    FilledButton(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size(0, 53),
                      ),
                      onPressed: _openTeam,
                      child: const Text('팀 채팅 열기'),
                    ),
                    if (_step == 3) ...[
                      const SizedBox(height: 8),
                      OutlinedButton(
                        onPressed: _goHome,
                        child: const Text('홈으로'),
                      ),
                    ],
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _choice(String title, String body, VoidCallback? onTap) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: FigmaCard(
      padding: const EdgeInsets.all(16),
      onTap: onTap,
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(body, style: _muted),
              ],
            ),
          ),
          const Icon(Icons.chevron_right, size: 18, color: AppColors.accent),
        ],
      ),
    ),
  );
}
