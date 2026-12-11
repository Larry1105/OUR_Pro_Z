import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/api_exception.dart';
import '../core/formatters.dart';
import '../models/api_models.dart';
import '../models/demo_models.dart';
import '../state/app_state.dart';
import '../state/demo_ui_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common_widgets.dart';
import '../widgets/conversation.dart';
import 'friends_screen.dart';
import 'home_screen.dart';
import 'invites_screen.dart';
import 'matching_screen.dart';
import 'onboarding_screen.dart';
import 'proposal_screen.dart';

String matchTeamTitle(List<String> keywords) {
  if (keywords.isEmpty) return '프로젝트 팀';
  if (keywords.contains('campus-map')) return '캠퍼스 서비스 팀';
  return '${keywords.first} 팀';
}

String teamDisplayTitle(TeamView team) => matchTeamTitle(team.keywords);

class TeamsScreen extends StatefulWidget {
  const TeamsScreen({super.key, required this.appState, this.demoState});

  final AppState appState;
  final DemoUiState? demoState;

  @override
  State<TeamsScreen> createState() => _TeamsScreenState();
}

class _TeamsScreenState extends State<TeamsScreen> {
  String? _error;
  AppState get _app => widget.appState;
  DemoUiState get _demo =>
      widget.demoState ?? OnboardingScreen.demoStateFor(_app);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _refresh();
    });
  }

  Future<void> _refresh() async {
    try {
      await Future.wait([_app.refreshTeams(), _app.refreshMatchRequests()]);
      if (mounted && _error != null) setState(() => _error = null);
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([_app, _demo]),
    builder: (context, _) {
      final stars = _demo.starredTeamIds;
      final teams = [..._app.teams]
        ..sort((a, b) {
          final priority =
              (stars.contains(b.teamId) ? 1 : 0) -
              (stars.contains(a.teamId) ? 1 : 0);
          return priority == 0
              ? b.confirmedAt.compareTo(a.confirmedAt)
              : priority;
        });
      final pending = <String, MatchRequestView>{
        for (final request in _app.matchRequests)
          if (request.proposalId case final id?
              when request.status == 'PROPOSED')
            id: request,
      };
      final local = _demo.localPreChatRooms;
      return Scaffold(
        backgroundColor: AppColors.background,
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const _LargeWhiteHeader(title: '팀 연락·채팅 목록'),
            Expanded(
              child: RefreshIndicator(
                onRefresh: _refresh,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
                  children: [
                    const Text('프로젝트 관련 연락', style: _sectionTitle),
                    const SizedBox(height: 14),
                    if (_error != null) ...[
                      ErrorBanner(message: _error!, onRetry: _refresh),
                      const SizedBox(height: 14),
                    ],
                    for (final team in teams)
                      _ContactCard(
                        key: Key('team-card-${team.teamId}'),
                        title: '확정된 팀 · ${teamDisplayTitle(team)}',
                        body: '팀 채팅\n새 메시지를 확인해 보세요.  →',
                        trailing: SizedBox(
                          width: 36,
                          height: 36,
                          child: IconButton(
                            padding: EdgeInsets.zero,
                            tooltip: stars.contains(team.teamId)
                                ? '즐겨찾기 해제'
                                : '즐겨찾기',
                            onPressed: () => _demo.toggleStarTeam(team.teamId),
                            icon: Icon(
                              stars.contains(team.teamId)
                                  ? Icons.star
                                  : Icons.star_border,
                              size: 24,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => TeamDetailScreen(
                              appState: _app,
                              teamId: team.teamId,
                              demoState: _demo,
                            ),
                          ),
                        ),
                      ),
                    for (final entry in pending.entries)
                      _ContactCard(
                        title:
                            '확정 전 연락 · ${matchTeamTitle(entry.value.keywords)}',
                        body:
                            '${entry.value.keywords.join(' · ')}\n참여 의사를 확인해 주세요.  →',
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => ProposalScreen(
                              appState: _app,
                              proposalId: entry.key,
                              demoState: _demo,
                              fromContacts: true,
                            ),
                          ),
                        ),
                      ),
                    for (final room in local)
                      _ContactCard(
                        title:
                            '${room.status == 'WAITING' ? '수락 대기 중' : '확정 전 연락'} · ${room.title}',
                        body: room.status == 'WAITING'
                            ? '참여 문의를 보냈어요.\n팀장이 수락하면 팀 채팅이 열려요.  →'
                            : '${room.subtitle}  →',
                        onTap: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => LocalContactScreen(
                              room: room,
                              appState: _app,
                              demoState: _demo,
                            ),
                          ),
                        ),
                      ),
                    if (teams.isEmpty && pending.isEmpty && local.isEmpty)
                      const FigmaCard(
                        padding: EdgeInsets.all(16),
                        child: Text(
                          '아직 팀 연락이 없어요.',
                          style: TextStyle(
                            fontSize: 13,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            _BottomAction(
              label: '홈으로',
              onPressed: () {
                Navigator.popUntil(context, (route) => route.isFirst);
                HomeScreen.tabSelectorFor(_app)?.call(0);
              },
            ),
          ],
        ),
      );
    },
  );
}

class _ContactCard extends StatelessWidget {
  const _ContactCard({
    super.key,
    required this.title,
    required this.body,
    required this.onTap,
    this.trailing,
  });

  final String title;
  final String body;
  final VoidCallback onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 14),
    child: FigmaCard(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: _sectionTitle),
                const SizedBox(height: 8),
                Text(
                  body,
                  style: const TextStyle(
                    fontSize: 13,
                    height: 1.5,
                    color: AppColors.accent,
                  ),
                ),
              ],
            ),
          ),
          if (trailing case final widget?) ...[
            const SizedBox(width: 8),
            widget,
          ],
        ],
      ),
    ),
  );
}

class TeamDetailScreen extends StatefulWidget {
  const TeamDetailScreen({
    super.key,
    required this.appState,
    required this.teamId,
    this.demoState,
  });

  final AppState appState;
  final String teamId;
  final DemoUiState? demoState;

  @override
  State<TeamDetailScreen> createState() => _TeamDetailScreenState();
}

class _TeamDetailScreenState extends State<TeamDetailScreen> {
  TeamView? _team;
  bool _loading = true;
  String? _error;
  AppState get _app => widget.appState;
  DemoUiState get _demo =>
      widget.demoState ?? OnboardingScreen.demoStateFor(_app);

  @override
  void initState() {
    super.initState();
    _team = _app.teams
        .where((team) => team.teamId == widget.teamId)
        .firstOrNull;
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = _team == null;
      _error = null;
    });
    try {
      final team = await _app.loadTeamDetail(widget.teamId);
      if (mounted) {
        setState(() {
          _team = team;
          _loading = false;
        });
      }
    } on ApiException catch (error) {
      if (mounted) {
        setState(() {
          _error = error.message;
          _loading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final team = _team;
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Column(
        children: [
          FigmaSubPageHeader(
            title: team == null ? '팀 채팅' : teamDisplayTitle(team),
            subtitle: team == null
                ? null
                : '매칭 확정 · 팀원 ${team.members.length}명',
            trailing: team == null
                ? null
                : IconButton(
                    tooltip: '팀 채팅 메뉴',
                    icon: const Icon(
                      Icons.menu,
                      size: 22,
                      color: AppColors.textPrimary,
                    ),
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => TeamChatMenuScreen(
                          appState: _app,
                          team: team,
                          demoState: _demo,
                        ),
                      ),
                    ),
                  ),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 0),
              child: ErrorBanner(message: _error!, onRetry: _load),
            ),
          if (_loading)
            const Expanded(child: Center(child: CircularProgressIndicator()))
          else if (team != null)
            Expanded(
              child: SafeArea(
                top: false,
                child: Conversation(
                  key: ValueKey('team-${team.teamId}'),
                  myUserId: _app.me?.userId,
                  embeddedMode: true,
                  showAttachmentButton: true,
                  demoState: _demo,
                  roomId: team.teamId,
                  initialDate: team.confirmedAt,
                  loadMessages: ({after, limit}) => _app.api.getTeamMessages(
                    team.teamId,
                    after: after,
                    limit: limit,
                  ),
                  sendMessage: (content) =>
                      _app.api.sendTeamMessage(team.teamId, content),
                  afterMessages: [
                    const _TeamConfirmedNotice(),
                    const SizedBox(height: 10),
                    CollapsibleDemoInfo(
                      title: '개발용',
                      children: [
                        SelectableText('team_id: ${team.teamId}'),
                        SelectableText('proposal_id: ${team.proposalId}'),
                        TextButton(onPressed: _load, child: const Text('새로고침')),
                      ],
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _TeamConfirmedNotice extends StatelessWidget {
  const _TeamConfirmedNotice();

  @override
  Widget build(BuildContext context) => FigmaCard(
    elevated: false,
    radius: AppRadii.control,
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
    child: const Column(
      children: [
        Text(
          '함께할 팀이 확정되었어요',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            height: 1.45,
            color: AppColors.textPrimary,
          ),
        ),
        SizedBox(height: 2),
        Text(
          '여기에서 대화하고 프로젝트를 시작해 보세요.',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 11,
            height: 1.45,
            color: AppColors.textSecondary,
          ),
        ),
      ],
    ),
  );
}

class TeamChatMenuScreen extends StatefulWidget {
  const TeamChatMenuScreen({
    super.key,
    required this.appState,
    required this.team,
    this.demoState,
  });

  final AppState appState;
  final TeamView team;
  final DemoUiState? demoState;

  @override
  State<TeamChatMenuScreen> createState() => _TeamChatMenuScreenState();
}

class _TeamChatMenuScreenState extends State<TeamChatMenuScreen> {
  List<List<bool>>? _qr;
  DateTime? _expires;
  MatchProposalView? _proposal;

  @override
  void initState() {
    super.initState();
    final cached = widget.appState.currentProposal;
    if (cached?.proposalId == widget.team.proposalId) {
      _proposal = cached;
    } else {
      _loadPublicProfiles();
    }
  }

  Future<void> _loadPublicProfiles() async {
    try {
      final proposal = await widget.appState.api.getProposal(
        widget.team.proposalId,
      );
      if (mounted) setState(() => _proposal = proposal);
    } on ApiException {
      // A team listing can be visible even when its proposal details are unavailable.
    }
  }

  String get _code =>
      (widget.demoState ?? OnboardingScreen.demoStateFor(widget.appState))
          .getInviteCodeForTeam(widget.team.teamId);

  Future<void> _copy() async {
    try {
      await Clipboard.setData(ClipboardData(text: _code));
      if (mounted) showAppSnackBar(context, '초대 코드를 복사했어요.');
    } on PlatformException {
      if (mounted) showAppSnackBar(context, '초대 코드를 복사할 수 없어요.', isError: true);
    }
  }

  void _generateQr() {
    final qr = _inviteQr(_code);
    if (qr == null) {
      showAppSnackBar(context, '초대 코드가 너무 길어서 QR을 만들 수 없어요.', isError: true);
      return;
    }
    setState(() {
      _qr = qr;
      _expires = DateTime.now().add(const Duration(hours: 24));
    });
  }

  ProposalParticipant? _profile(TeamParticipant member) {
    final proposal = _proposal;
    if (proposal == null ||
        widget.team.members.where((item) => item.name == member.name).length !=
            1) {
      return null;
    }
    final matches = proposal.parties
        .expand((party) => party.members)
        .where((person) => person.name == member.name)
        .toList();
    return matches.length == 1 ? matches.single : null;
  }

  void _openMemberProfile(
    BuildContext context,
    TeamParticipant member,
    String name,
    ProposalParticipant? profile,
  ) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => MemberProfileScreen(
          appState: widget.appState,
          team: widget.team,
          member: member,
          name: name,
          participant: profile,
        ),
      ),
    );
  }

  void _openMembers() => Navigator.push(
    context,
    MaterialPageRoute(
      builder: (context) => Scaffold(
        backgroundColor: AppColors.background,
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const _LargeWhiteHeader(title: '팀원 목록'),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
                children: [
                  Text(
                    '${teamDisplayTitle(widget.team)} · 참여 ${widget.team.members.length}명',
                    style: _sectionTitle,
                  ),
                  const SizedBox(height: 14),
                  for (final member in widget.team.members)
                    _memberListCard(context, member),
                ],
              ),
            ),
            _BottomAction(
              label: '팀 채팅으로',
              onPressed: () => Navigator.pop(context),
            ),
          ],
        ),
      ),
    ),
  );

  void _openInvite() => Navigator.push(
    context,
    MaterialPageRoute(
      builder: (context) => Scaffold(
        backgroundColor: AppColors.background,
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const _LargeWhiteHeader(title: '팀 초대 코드'),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
                children: [
                  const Text(
                    '친구·팀원에게 아래 코드를 전달해 주세요.',
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.5,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 14),
                  FigmaCard(
                    onTap: _copy,
                    padding: const EdgeInsets.all(14),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('초대 코드', style: _sectionTitle),
                              const SizedBox(height: 8),
                              Text(
                                _code,
                                style: const TextStyle(
                                  fontSize: 13,
                                  height: 1.5,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        _CopyChipButton(onTap: _copy),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  _SecondaryCardButton(
                    label: '팀원 목록 보기',
                    onTap: _openMembers,
                  ),
                ],
              ),
            ),
            _BottomAction(
              label: '팀 채팅으로',
              onPressed: () => Navigator.pop(context),
            ),
          ],
        ),
      ),
    ),
  );

  void _openFriends() => showFigmaBottomSheet<void>(
    context: context,
    title: '친구 관리 · 파티 초대',
    builder: (context) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SecondaryCardButton(
          label: '친구 관리',
          onTap: () => Navigator.of(context).pushReplacement(
            MaterialPageRoute(
              builder: (_) => FriendsScreen(appState: widget.appState),
            ),
          ),
        ),
        const SizedBox(height: 10),
        _SecondaryCardButton(
          label: '받은 파티 초대',
          onTap: () => Navigator.of(context).pushReplacement(
            MaterialPageRoute(
              builder: (_) => InvitesScreen(appState: widget.appState),
            ),
          ),
        ),
      ],
    ),
  );

  void _openRatings(String userId) => Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => Scaffold(
        backgroundColor: AppColors.background,
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const _LargeWhiteHeader(title: '팀원 별점 평가'),
            Expanded(
              child: SafeArea(
                top: false,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
                  children: [
                    Text(
                      teamDisplayTitle(widget.team),
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        height: 1.5,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Text(
                      '평가는 익명으로 반영되고, 팀원 모두 제출한 뒤 한꺼번에 공개돼요.',
                      style: _muted,
                    ),
                    const SizedBox(height: 14),
                    _TeamRatings(
                      appState: widget.appState,
                      team: widget.team,
                      myUserId: userId,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _inviteCode({bool showDetails = true}) => FigmaCard(
    elevated: false,
    radius: AppRadii.control,
    onTap: showDetails ? _openInvite : null,
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                '초대 코드',
                style: TextStyle(
                  fontSize: 11,
                  height: 1.45,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                _code,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  height: 1.45,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 10),
        _CopyChipButton(onTap: _copy),
      ],
    ),
  );

  Widget _memberListCard(BuildContext context, TeamParticipant member) {
    final self = widget.appState.me?.userId == member.userId
        ? widget.appState.me
        : null;
    final profile = _profile(member);
    final details = [
      if (self?.school case final school? when school.isNotEmpty) school,
      if (self?.grade case final grade?) '$grade학년',
      if (self?.primaryRole case final role? when role.isNotEmpty) role,
      if (profile?.department case final department? when department.isNotEmpty)
        department,
    ];
    final isPrivate = member.name.isEmpty;
    final name = isPrivate ? '비공개 팀원' : member.name;
    final infoLine = isPrivate
        ? '프로필 정보를 공개하지 않았어요.'
        : (details.isEmpty ? '공개된 추가 프로필 정보가 없어요.' : details.join(' · '));

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: FigmaCard(
        elevated: !isPrivate,
        padding: const EdgeInsets.all(14),
        onTap: isPrivate
            ? null
            : () => _openMemberProfile(context, member, name, profile),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(self == null ? name : '$name · 나', style: _sectionTitle),
            const SizedBox(height: 8),
            if (!isPrivate && self == null)
              Text(
                '$infoLine\n공개 프로필 보기 →',
                style: const TextStyle(
                  fontSize: 13,
                  height: 1.5,
                  color: AppColors.accent,
                ),
              )
            else
              Text(
                infoLine,
                style: const TextStyle(
                  fontSize: 13,
                  height: 1.5,
                  color: AppColors.textPrimary,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _memberRow(TeamParticipant member) {
    final self = widget.appState.me?.userId == member.userId
        ? widget.appState.me
        : null;
    final profile = _profile(member);
    final details = [
      if (self?.school case final school? when school.isNotEmpty) school,
      if (self?.grade case final grade?) '$grade학년',
      if (self?.primaryRole case final role? when role.isNotEmpty) role,
      if (profile?.department case final department? when department.isNotEmpty)
        department,
    ];
    final isPrivate = member.name.isEmpty;
    final name = isPrivate ? '비공개 팀원' : member.name;
    final subtitle = isPrivate
        ? '프로필 정보를 공개하지 않았어요.'
        : (details.isEmpty ? '공개된 추가 프로필 정보가 없어요.' : details.join(' · '));

    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: isPrivate
          ? null
          : () => _openMemberProfile(context, member, name, profile),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          children: [
            _SquircleAvatar(name: name, size: 40, radius: 16, fontSize: 14),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(self == null ? name : '$name · 나', style: _sectionTitle),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 12,
                      height: 1.45,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            if (!isPrivate)
              const Padding(
                padding: EdgeInsets.only(left: 8),
                child: Text(
                  '›',
                  style: TextStyle(
                    fontSize: 18,
                    height: 1.45,
                    color: AppColors.textMuted,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final team = widget.team;
    final me = widget.appState.me?.userId;
    final qr = _expires?.isAfter(DateTime.now()) == true ? _qr : null;
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _LargeWhiteHeader(title: '팀 채팅 메뉴'),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
              children: [
                const Text(
                  '초대하기',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    height: 1.45,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 12),
                _inviteCode(),
                const SizedBox(height: 12),
                FigmaCard(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      SizedBox.square(
                        dimension: 120,
                        child: CustomPaint(
                          painter: _QrPainter(qr),
                          child: qr == null
                              ? const Center(
                                  child: Text(
                                    'QR 코드',
                                    style: TextStyle(
                                      fontSize: 11,
                                      height: 1.45,
                                      color: AppColors.textMuted,
                                    ),
                                  ),
                                )
                              : null,
                        ),
                      ),
                      if (qr != null) ...[
                        const SizedBox(height: 10),
                        const Text(
                          '24시간 동안 사용할 수 있어요.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 11,
                            height: 1.45,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                      const SizedBox(height: 10),
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                          minimumSize: const Size(0, 39),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 10,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(
                              AppRadii.button,
                            ),
                          ),
                          textStyle: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            height: 1.45,
                          ),
                        ),
                        onPressed: _generateQr,
                        child: Text(qr == null ? 'QR 생성하기' : 'QR 다시 생성하기'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: _openMembers,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            '팀원 ${team.members.length}명',
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              height: 1.45,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                        const Text(
                          '전체 보기 →',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.accent,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                ...team.members.map(_memberRow),
                const SizedBox(height: 12),
                if (me != null &&
                    team.members.any((member) => member.userId != me)) ...[
                  _SecondaryCardButton(
                    label: '팀원 별점 평가 →',
                    textColor: AppColors.accent,
                    onTap: () => _openRatings(me),
                  ),
                  const SizedBox(height: 8),
                ],
                _SecondaryCardButton(
                  label: '친구 관리 · 파티 초대 →',
                  textColor: AppColors.accent,
                  onTap: _openFriends,
                ),
              ],
            ),
          ),
          _BottomAction(
            label: '채팅으로 돌아가기',
            onPressed: () => Navigator.pop(context),
          ),
        ],
      ),
    );
  }
}

class MemberProfileScreen extends StatelessWidget {
  const MemberProfileScreen({
    super.key,
    required this.appState,
    required this.name,
    this.participant,
    this.team,
    this.member,
  });

  final AppState appState;
  final String name;
  final ProposalParticipant? participant;
  final TeamView? team;
  final TeamParticipant? member;

  void _openReport(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ReportMemberScreen(
          appState: appState,
          team: team!,
          initialMemberId: member!.userId,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isMe = member != null && member!.userId == appState.me?.userId;
    final self = isMe ? appState.me : null;
    final projects = participant?.projects ?? const <NormalizedProject>[];
    final department = self?.department ?? participant?.department;
    final summary = [
      if (self?.school case final school? when school.isNotEmpty) school,
      if (department != null && department.isNotEmpty) department,
      if (self?.grade case final grade?) '$grade학년',
    ];
    final canReport =
        !isMe && team != null && member != null && appState.me != null;

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _LargeWhiteHeader(
            title: '프로필',
            trailing: canReport
                ? Material(
                    color: AppColors.surface,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadii.control),
                      side: const BorderSide(color: AppColors.border),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      key: const Key('team-report-button'),
                      onTap: () => _openReport(context),
                      child: const SizedBox(
                        height: 36,
                        width: 74,
                        child: Center(
                          child: Text(
                            '신고하기',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              height: 1.5,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                      ),
                    ),
                  )
                : null,
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 4, bottom: 8),
                  child: Column(
                    children: [
                      _SquircleAvatar(
                        name: name,
                        size: 72,
                        radius: 29,
                        fontSize: 26,
                      ),
                      const SizedBox(height: 6),
                      Text(
                        name,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          height: 1.45,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      if (summary.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          summary.join(' · '),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 12,
                            height: 1.45,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 6),
                const Text(
                  '팀원이 공개한 정보만 보여요. 아래로 내려 더 볼 수 있어요.',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.5,
                    color: AppColors.textMuted,
                  ),
                ),
                if (self?.bio case final bio? when bio.trim().isNotEmpty)
                  _profileSection('소개', Text(bio, style: _cardBody)),
                if (projects.isNotEmpty)
                  _profileSection(
                    '이력',
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        for (final (idx, project) in projects.indexed)
                          Padding(
                            padding: EdgeInsets.only(
                              bottom: idx == projects.length - 1 ? 0 : 4,
                            ),
                            child: Text(
                              [
                                project.role,
                                project.contribution,
                                project.result,
                              ].where((item) => item.isNotEmpty).join(' · '),
                              style: _cardBody,
                            ),
                          ),
                      ],
                    ),
                  ),
                if (summary.isNotEmpty)
                  _profileSection(
                    '학교 · 전공',
                    Text(
                      [
                        if (self?.school case final school?
                            when school.isNotEmpty)
                          school,
                        if (department != null && department.isNotEmpty)
                          department,
                      ].join('\n'),
                      style: _cardBody,
                    ),
                  ),
                if (self?.grade != null || self?.academicStatus != null)
                  _profileSection(
                    '학년 · 학적 상태',
                    Text(
                      [
                        if (self?.grade case final grade?) '$grade학년',
                        if (self?.academicStatus case final status?)
                          statusLabel(status),
                      ].join(' · '),
                      style: _cardBody,
                    ),
                  ),
                if (self?.primaryRole case final role? when role.isNotEmpty)
                  _profileSection('전문 분야', Text(role, style: _cardBody)),
                if (self?.email case final email? when email.isNotEmpty)
                  _profileSection('이메일', Text(email, style: _cardBody)),
                if (summary.isEmpty && projects.isEmpty)
                  _profileSection(
                    '공개 프로필',
                    const Text('공개된 추가 프로필 정보가 없어요.', style: _cardBody),
                  ),
                if (canReport) ...[
                  const SizedBox(height: 14),
                  _SecondaryCardButton(
                    label: '신고하기',
                    onTap: () => _openReport(context),
                  ),
                ],
              ],
            ),
          ),
          _BottomAction(
            label: '돌아가기',
            onPressed: () => Navigator.pop(context),
          ),
        ],
      ),
    );
  }

  Widget _profileSection(String title, Widget body) => Padding(
    padding: const EdgeInsets.only(top: 14),
    child: FigmaCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: _sectionTitle),
          const SizedBox(height: 8),
          body,
        ],
      ),
    ),
  );
}

class ReportMemberScreen extends StatefulWidget {
  const ReportMemberScreen({
    super.key,
    required this.appState,
    required this.team,
    this.initialMemberId,
  });

  final AppState appState;
  final TeamView team;
  final String? initialMemberId;

  @override
  State<ReportMemberScreen> createState() => _ReportMemberScreenState();
}

class _ReportMemberScreenState extends State<ReportMemberScreen> {
  static const _reasons = ['욕설·괴롭힘', '부적절한 프로필', '기타'];
  final _description = TextEditingController();
  String _reason = _reasons.first;
  String? _target;
  String? _error;
  List<TeamReport> _reports = const [];
  bool _submitting = false;

  List<TeamParticipant> get _targets {
    final me = widget.appState.me?.userId;
    return me == null
        ? []
        : widget.team.members.where((member) => member.userId != me).toList();
  }

  @override
  void initState() {
    super.initState();
    _target = _targets.any((member) => member.userId == widget.initialMemberId)
        ? widget.initialMemberId
        : _targets.firstOrNull?.userId;
    _loadReports();
  }

  @override
  void dispose() {
    _description.dispose();
    super.dispose();
  }

  Future<void> _loadReports() async {
    try {
      final reports = await widget.appState.api.getTeamReports(
        widget.team.teamId,
      );
      if (mounted) setState(() => _reports = reports);
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    }
  }

  Future<void> _submit() async {
    final target = _target;
    if (_submitting || target == null) return;
    final description = _description.text.trim();
    if (description.isEmpty) {
      setState(() => _error = '신고 내용을 입력해 주세요.');
      return;
    }
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await widget.appState.api.createTeamReport(
        widget.team.teamId,
        target,
        _reason,
        const <String>[],
        description,
      );
      if (!mounted) return;
      final name =
          _targets
              .where((member) => member.userId == target)
              .firstOrNull
              ?.name ??
          '팀원';
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(builder: (_) => ReportCompleteScreen(name: name)),
      );
    } on ApiException catch (error) {
      if (mounted) {
        setState(() {
          _submitting = false;
          _error = error.message;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final targets = _targets;
    final targetName =
        targets.where((m) => m.userId == _target).firstOrNull?.name ?? '팀원';

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const _LargeWhiteHeader(title: '신고하기'),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
              children: [
                FigmaCard(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('신고 대상', style: _sectionTitle),
                      const SizedBox(height: 8),
                      if (targets.length <= 1)
                        Text(targetName, style: _cardBody)
                      else
                        DropdownButtonHideUnderline(
                          child: DropdownButton<String>(
                            value: _target,
                            isExpanded: true,
                            isDense: true,
                            style: _cardBody,
                            onChanged: _submitting
                                ? null
                                : (value) => setState(() => _target = value),
                            items: [
                              for (final member in targets)
                                DropdownMenuItem(
                                  value: member.userId,
                                  child: Text(member.name),
                                ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                const Text('신고 유형 · 1개 선택', style: _sectionTitle),
                const SizedBox(height: 14),
                for (final (idx, reason) in _reasons.indexed) ...[
                  _ReportReasonTile(
                    label: reason,
                    selected: reason == _reason,
                    onTap: _submitting
                        ? null
                        : () => setState(() => _reason = reason),
                  ),
                  if (idx < _reasons.length - 1) const SizedBox(height: 10),
                ],
                const SizedBox(height: 14),
                const Text(
                  '상세 내용',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    height: 1.5,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _description,
                  maxLines: 4,
                  maxLength: 1000,
                  enabled: !_submitting,
                  style: const TextStyle(
                    fontSize: 15,
                    height: 1.5,
                    color: AppColors.textPrimary,
                  ),
                  decoration: const InputDecoration(
                    labelText: '신고 내용을 입력해 주세요.',
                    floatingLabelBehavior: FloatingLabelBehavior.never,
                    hintText: '신고 상세 내용을 입력해 주세요.',
                    alignLabelWithHint: true,
                    counterText: '',
                    filled: true,
                    fillColor: AppColors.surface,
                    contentPadding: EdgeInsets.all(14),
                    labelStyle: TextStyle(
                      fontSize: 15,
                      color: AppColors.textPrimary,
                    ),
                    hintStyle: TextStyle(
                      fontSize: 15,
                      color: AppColors.placeholder,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.all(
                        Radius.circular(AppRadii.control),
                      ),
                      borderSide: BorderSide(color: AppColors.border),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.all(
                        Radius.circular(AppRadii.control),
                      ),
                      borderSide: BorderSide(color: AppColors.border),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.all(
                        Radius.circular(AppRadii.control),
                      ),
                      borderSide: BorderSide(
                        color: AppColors.primary,
                        width: 1.4,
                      ),
                    ),
                  ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 12),
                  ErrorBanner(
                    message: _error!,
                    onDismiss: () => setState(() => _error = null),
                  ),
                ],
                const SizedBox(height: 14),
                _SecondaryCardButton(
                  label: '취소',
                  onTap: _submitting ? null : () => Navigator.pop(context),
                ),
                if (_reports.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  FigmaCard(
                    padding: EdgeInsets.zero,
                    child: Theme(
                      data: Theme.of(
                        context,
                      ).copyWith(dividerColor: Colors.transparent),
                      child: ExpansionTile(
                        title: const Text('접수 내역', style: _sectionTitle),
                        children: [
                          for (final report in _reports)
                            ListTile(
                              title: Text(report.reason, style: _cardBody),
                              subtitle: Text(
                                '${statusLabel(report.status)} · ${formatDateTime(report.createdAt)}',
                                style: _muted,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
          _BottomAction(
            buttonKey: const Key('report-submit-button'),
            label: '신고 제출',
            onPressed: _submitting || _target == null ? null : _submit,
          ),
        ],
      ),
    );
  }
}

class _ReportReasonTile extends StatelessWidget {
  const _ReportReasonTile({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(selected ? 6 : AppRadii.control);
    return Material(
      color: selected ? const Color(0xFFEDEDED) : AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(
          color: selected ? const Color(0xFF696969) : AppColors.border,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Text(
            selected ? '●   $label' : '○   $label',
            style: TextStyle(
              fontSize: 14,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
              height: 1.5,
              color: AppColors.textPrimary,
            ),
          ),
        ),
      ),
    );
  }
}

class ReportCompleteScreen extends StatelessWidget {
  const ReportCompleteScreen({super.key, required this.name});

  final String name;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.background,
    body: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const _LargeWhiteHeader(title: '신고 접수 완료'),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
            children: [
              FigmaCard(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('신고가 접수되었어요', style: _sectionTitle),
                    const SizedBox(height: 8),
                    Text('대상  $name', style: _cardBody),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                '운영진이 확인한 뒤 처리 결과를 알림으로 알려드려요.',
                style: TextStyle(
                  fontSize: 12,
                  height: 1.5,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
        ),
        _BottomAction(
          label: '프로필로 돌아가기',
          onPressed: () => Navigator.pop(context),
        ),
      ],
    ),
  );
}

class LocalContactScreen extends StatefulWidget {
  const LocalContactScreen({
    super.key,
    required this.room,
    this.appState,
    this.demoState,
  });

  final LocalPreChatRoom room;
  final AppState? appState;
  final DemoUiState? demoState;

  @override
  State<LocalContactScreen> createState() => _LocalContactScreenState();
}

class _LocalContactScreenState extends State<LocalContactScreen> {
  static final _histories = Expando<Map<String, List<ChatMessage>>>();
  static final _accepted = Expando<Set<String>>();
  static const _sender = 'local-user';
  late final List<ChatMessage> _messages;
  late bool _waiting;

  @override
  void initState() {
    super.initState();
    final demo = widget.demoState;
    _messages = demo == null
        ? []
        : (_histories[demo] ??= {}).putIfAbsent(widget.room.id, () => []);
    _waiting =
        widget.room.status == 'WAITING' ||
        (demo != null && (_accepted[demo]?.contains(widget.room.id) ?? false));
  }

  void _openProject(CommunityPost post) {
    final app = widget.appState!;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => ProjectMatchingDetailScreen(
          post: post,
          appState: app,
          demoState: widget.demoState!,
        ),
      ),
    );
  }

  Future<ChatMessage> _send(String text) async {
    final now = DateTime.now();
    final message = ChatMessage.fromJson({
      'message_id': 'local-${now.microsecondsSinceEpoch}',
      'sender_user_id': _sender,
      'sender_name': '나',
      'content': text,
      'created_at': now.toIso8601String(),
    });
    _messages.add(message);
    return message;
  }

  @override
  Widget build(BuildContext context) {
    final room = widget.room;
    final confirmed = room.status == 'CONFIRMED';
    final demo = widget.demoState;
    final postId = room.postId;
    final post = demo != null && postId != null
        ? demo.getPostById(postId)
        : null;
    if (_waiting) {
      return Scaffold(
        backgroundColor: AppColors.background,
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const _LargeWhiteHeader(title: '함께하기 수락 대기'),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
                children: [
                  FigmaCard(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(room.title, style: _sectionTitle),
                        const SizedBox(height: 8),
                        const Text(
                          '참여 문의를 보냈어요. 팀장이 수락하면 팀 채팅이 열려요.',
                          style: _cardBody,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    '팀원 모두가 수락·거절을 마치면 수락한 사람끼리 팀이 확정돼요.\n24시간 안에 응답하지 않으면 매칭에서 빠져요.',
                    style: _cardBody,
                  ),
                  if (post != null && widget.appState != null) ...[
                    const SizedBox(height: 14),
                    _SecondaryCardButton(
                      label: '프로젝트 상세 보기 →',
                      textColor: AppColors.accent,
                      onTap: () => _openProject(post),
                    ),
                  ],
                ],
              ),
            ),
            _BottomAction(
              label: '연락 목록으로',
              onPressed: () => Navigator.pop(context),
            ),
          ],
        ),
      );
    }

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Column(
        children: [
          FigmaSubPageHeader(
            title: room.title,
            subtitle: confirmed ? room.subtitle : '참여 의사 확인',
          ),
          Expanded(
            child: SafeArea(
              top: false,
              child: Conversation(
                embeddedMode: true,
                showAttachmentButton: confirmed,
                myUserId: _sender,
                demoState: widget.demoState,
                roomId: room.id,
                loadMessages: ({after, limit}) async => _messages
                    .where(
                      (message) =>
                          after == null || message.cursor.compareTo(after) > 0,
                    )
                    .take(limit ?? 200)
                    .toList(),
                sendMessage: _send,
                initialDate: DateTime(2026, 11, 22),
                beforeMessages: [
                  if (confirmed)
                    const _TeamConfirmedNotice()
                  else
                    FigmaCard(
                      elevated: false,
                      radius: AppRadii.control,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      child: Text(room.subtitle, style: _cardBody),
                    ),
                  if (post != null && widget.appState != null)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton(
                        onPressed: () => _openProject(post),
                        child: const Text('프로젝트 상세 보기 →'),
                      ),
                    ),
                  const SizedBox(height: 12),
                  const ChatBubble(
                    sender: '캠퍼스메이커',
                    own: false,
                    time: '오후 2:10',
                    content: '안녕하세요! 이번 프로젝트에서 어떤 역할을 맡고 싶으신가요?',
                  ),
                ],
                actions: confirmed
                    ? null
                    : Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () => Navigator.pop(context),
                              child: const Text('거절'),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: FilledButton(
                              onPressed: () {
                                if (widget.demoState case final demo?) {
                                  (_accepted[demo] ??= {}).add(room.id);
                                }
                                setState(() => _waiting = true);
                              },
                              child: const Text('함께하기'),
                            ),
                          ),
                        ],
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class ProjectMatchingDetailScreen extends StatelessWidget {
  const ProjectMatchingDetailScreen({
    super.key,
    required this.post,
    required this.appState,
    required this.demoState,
  });

  final CommunityPost post;
  final AppState appState;
  final DemoUiState demoState;

  void _startMatching(BuildContext context) {
    demoState.setPendingMatchingIdea(
      ProjectIdea(
        id: post.id,
        title: post.title,
        summary: post.summary,
        description: post.description,
        matchReason: '',
        tags: post.keywords.isEmpty ? [post.category] : post.keywords,
        recommendedRoles: post.recruitingRoles,
        teamSizeLabel: '총 ${post.maxMembers}명',
        durationLabel: '',
      ),
    );
    if (HomeScreen.tabSelectorFor(appState) case final select?) {
      Navigator.popUntil(context, (route) => route.isFirst);
      select(1);
    } else {
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => Scaffold(
            body: SafeArea(
              child: MatchingScreen(appState: appState, demoState: demoState),
            ),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final tags = <String>{post.category, ...post.keywords}
        .where((tag) => tag.isNotEmpty)
        .toList();
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const FigmaSubPageHeader(title: '프로젝트 상세'),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 16),
              children: [
                if (tags.isNotEmpty) ...[
                  Wrap(
                    spacing: 8,
                    runSpacing: 6,
                    children: [
                      for (final tag in tags) FigmaTagPill(label: tag),
                    ],
                  ),
                  const SizedBox(height: 16),
                ],
                Text(
                  post.title,
                  style: const TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w700,
                    height: 1.5,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 16),
                if (post.summary.trim().isNotEmpty) ...[
                  _ExpandableSummaryCard(summary: post.summary),
                  const SizedBox(height: 16),
                ],
                FigmaCard(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Expanded(
                            child: Text(
                              '팀 구성',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                                height: 1.5,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ),
                          Text(
                            '현재 ${post.currentMembers} / ${post.maxMembers}명',
                            style: const TextStyle(
                              fontSize: 12,
                              height: 1.5,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                      if (post.recruitingRoles.isNotEmpty) ...[
                        const SizedBox(height: 10),
                        Text(
                          '${post.recruitingRoles.join(' · ')} 모집',
                          style: _sectionTitle,
                        ),
                      ],
                      const SizedBox(height: 10),
                      Text(
                        post.scope == 'CAMPUS'
                            ? '같은 대학 우선 · 학년 무관'
                            : '지역·대학 무관 · 학년 무관',
                        style: const TextStyle(
                          fontSize: 12,
                          height: 1.5,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                FigmaCard(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        '함께 할 일',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          height: 1.53,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        post.description,
                        style: const TextStyle(
                          fontSize: 13,
                          height: 1.54,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => MemberProfileScreen(
                        appState: appState,
                        name: post.authorName,
                        participant: ProposalParticipant(
                          name: post.authorName,
                          department: post.authorDepartment,
                          projects: const [],
                        ),
                      ),
                    ),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            '개설자  ${post.authorName}',
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              height: 1.54,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                        const Text(
                          '프로필 보기 →',
                          style: TextStyle(
                            fontSize: 12,
                            height: 1.5,
                            color: AppColors.accent,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      minimumSize: const Size(0, 48),
                      padding: const EdgeInsets.all(13),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppRadii.button),
                      ),
                      textStyle: const TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    onPressed: () => _startMatching(context),
                    child: const Text('이 프로젝트에 참여하기'),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    '참여 요청 후, 확정 전 연락에서 의사를 확인해요.',
                    style: TextStyle(
                      fontSize: 11,
                      height: 1.55,
                      color: AppColors.textSecondary,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ExpandableSummaryCard extends StatefulWidget {
  const _ExpandableSummaryCard({required this.summary});

  final String summary;

  @override
  State<_ExpandableSummaryCard> createState() => _ExpandableSummaryCardState();
}

class _ExpandableSummaryCardState extends State<_ExpandableSummaryCard> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    return FigmaCard(
      padding: const EdgeInsets.all(14),
      onTap: () => setState(() => _expanded = !_expanded),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  '상세설명',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    height: 1.5,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              Text(
                _expanded ? '접기' : '더보기 →',
                style: const TextStyle(
                  fontSize: 12,
                  height: 1.5,
                  color: AppColors.accent,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            widget.summary,
            maxLines: _expanded ? null : 3,
            overflow: _expanded ? TextOverflow.visible : TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 12,
              height: 1.5,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ),
    );
  }
}

const _sectionTitle = TextStyle(
  fontSize: 14,
  fontWeight: FontWeight.w700,
  height: 1.5,
  color: AppColors.textPrimary,
);

const _cardBody = TextStyle(
  fontSize: 13,
  height: 1.5,
  color: AppColors.textPrimary,
);

const _muted = TextStyle(
  fontSize: 12,
  color: AppColors.textSecondary,
  height: 1.5,
);

/// Full-bleed white iOS Glass large subpage header seamlessly covering the 62px
/// status bar (`‹` in `#494454` + 27px bold `#252833` title + optional trailing).
class _LargeWhiteHeader extends StatelessWidget {
  const _LargeWhiteHeader({required this.title, this.trailing});

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;
    return ColoredBox(
      color: AppColors.surface,
      child: Padding(
        padding: EdgeInsets.fromLTRB(24, topInset + 10, 24, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                InkWell(
                  borderRadius: BorderRadius.circular(10),
                  onTap: () => Navigator.maybePop(context),
                  child: const Padding(
                    padding: EdgeInsets.only(right: 14, top: 2, bottom: 2),
                    child: Text(
                      '‹',
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w400,
                        height: 32 / 28,
                        color: Color(0xFF494454),
                      ),
                    ),
                  ),
                ),
                const Spacer(),
                ?trailing,
              ],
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

class _BottomAction extends StatelessWidget {
  const _BottomAction({
    this.buttonKey,
    required this.label,
    required this.onPressed,
  });

  final Key? buttonKey;
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
      child: FilledButton(
        key: buttonKey,
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
          minimumSize: const Size(double.infinity, 51),
          padding: const EdgeInsets.all(14),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadii.button),
          ),
          textStyle: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            height: 1.5,
          ),
        ),
        onPressed: onPressed,
        child: Text(label),
      ),
    ),
  );
}

class _SecondaryCardButton extends StatelessWidget {
  const _SecondaryCardButton({
    required this.label,
    required this.onTap,
    this.textColor = AppColors.textPrimary,
  });

  final String label;
  final VoidCallback? onTap;
  final Color textColor;

  @override
  Widget build(BuildContext context) => FigmaCard(
    elevated: false,
    radius: AppRadii.control,
    onTap: onTap,
    padding: const EdgeInsets.all(14),
    child: Text(
      label,
      textAlign: TextAlign.center,
      style: TextStyle(
        fontSize: 15,
        fontWeight: FontWeight.w700,
        height: 1.5,
        color: textColor,
      ),
    ),
  );
}

class _CopyChipButton extends StatelessWidget {
  const _CopyChipButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: AppColors.surface,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadii.control),
      side: const BorderSide(color: AppColors.border),
    ),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: const Padding(
        padding: EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        child: Text(
          '복사',
          style: TextStyle(
            fontSize: 12,
            height: 1.45,
            color: AppColors.textPrimary,
          ),
        ),
      ),
    ),
  );
}

class _SquircleAvatar extends StatelessWidget {
  const _SquircleAvatar({
    required this.name,
    this.size = 40,
    this.radius = 16,
    this.fontSize = 14,
  });

  final String name;
  final double size;
  final double radius;
  final double fontSize;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: BoxDecoration(
      color: AppColors.avatarBg,
      borderRadius: BorderRadius.circular(radius),
    ),
    alignment: Alignment.center,
    child: Text(
      name.characters.firstOrNull ?? '?',
      style: TextStyle(
        color: Colors.white,
        fontSize: fontSize,
        fontWeight: FontWeight.w700,
        height: 1.45,
      ),
    ),
  );
}

class _TeamRatings extends StatefulWidget {
  const _TeamRatings({
    required this.appState,
    required this.team,
    required this.myUserId,
  });

  final AppState appState;
  final TeamView team;
  final String myUserId;

  @override
  State<_TeamRatings> createState() => _TeamRatingsState();
}

class _TeamRatingsState extends State<_TeamRatings> {
  final _comment = TextEditingController();
  final _ratings = <String, TeamRating>{};
  final _alreadyRated = <String>{};
  String? _selectedRatee;
  int _score = 5;
  bool _loading = false;
  bool _saving = false;
  String? _error;

  List<TeamParticipant> get _teammates => widget.team.members
      .where((member) => member.userId != widget.myUserId)
      .toList();

  @override
  void initState() {
    super.initState();
    _selectedRatee = _teammates.first.userId;
    _loadRatings();
  }

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  Future<void> _loadRatings() async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final ratings = await widget.appState.api.getTeamRatings(
        widget.team.teamId,
      );
      if (!mounted) return;
      setState(() {
        for (final rating in ratings) {
          _ratings[rating.rateeUserId] = rating;
        }
      });
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _submitRating(String ratee) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      final rating = await widget.appState.api.createTeamRating(
        widget.team.teamId,
        ratee,
        _score,
        _comment.text,
      );
      if (!mounted) return;
      setState(() => _ratings[ratee] = rating);
      _comment.clear();
      showAppSnackBar(context, '팀원 별점을 등록했습니다.');
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.isConflict) {
        setState(() => _alreadyRated.add(ratee));
        _comment.clear();
        await _loadRatings();
      } else {
        showAppSnackBar(context, e.message, isError: true);
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final teammates = _teammates;
    final ratee = teammates.any((member) => member.userId == _selectedRatee)
        ? _selectedRatee!
        : teammates.first.userId;
    final selectedMember = teammates.firstWhere((m) => m.userId == ratee);
    final rating = _ratings[ratee];
    final busy = _loading || _saving;
    return FigmaCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_error case final error?) ...[
            ErrorBanner(message: error, onRetry: _loadRatings),
            const SizedBox(height: 12),
          ],
          Row(
            children: [
              _SquircleAvatar(
                name: selectedMember.name.isEmpty
                    ? '팀'
                    : selectedMember.name,
                size: 36,
                radius: 14,
                fontSize: 13,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: DropdownButtonFormField<String>(
                  initialValue: ratee,
                  decoration: const InputDecoration(
                    labelText: '평가 대상 팀원',
                    isDense: true,
                  ),
                  items: [
                    for (final member in teammates)
                      DropdownMenuItem(
                        value: member.userId,
                        child: Text(member.name),
                      ),
                  ],
                  onChanged: busy
                      ? null
                      : (value) {
                          _comment.clear();
                          setState(() {
                            _selectedRatee = value;
                            _score = 5;
                          });
                        },
                ),
              ),
            ],
          ),
          if (_loading) ...[
            const SizedBox(height: 10),
            const LinearProgressIndicator(),
          ],
          if (rating != null || _alreadyRated.contains(ratee)) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.lavenderTag,
                borderRadius: BorderRadius.circular(AppRadii.control),
                border: Border.all(color: AppColors.borderLavender),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    rating == null
                        ? '이미 평가한 팀원입니다.'
                        : '제출한 별점 · ${rating.score} / 5',
                    style: _sectionTitle,
                  ),
                  if (rating?.comment case final comment?
                      when comment.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(comment, style: _cardBody),
                  ],
                ],
              ),
            ),
          ] else ...[
            const SizedBox(height: 10),
            Row(
              children: [
                for (var star = 1; star <= 5; star++)
                  IconButton(
                    tooltip: '$star점',
                    padding: const EdgeInsets.all(4),
                    constraints: const BoxConstraints(),
                    onPressed: busy
                        ? null
                        : () => setState(() => _score = star),
                    icon: Icon(
                      star <= _score ? Icons.star : Icons.star_border,
                      size: 24,
                      color: AppColors.textPrimary,
                    ),
                  ),
                const SizedBox(width: 8),
                Text(
                  '$_score.0',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            const Text(
              '코멘트 (선택)',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: _comment,
              enabled: !busy,
              maxLength: 500,
              maxLines: 3,
              decoration: const InputDecoration(
                hintText: '팀원에게 남기고 싶은 말을 적어 주세요.',
                labelText: '평가 의견 (선택)',
                floatingLabelBehavior: FloatingLabelBehavior.never,
              ),
            ),
            const SizedBox(height: 10),
            FilledButton(
              onPressed: busy ? null : () => _submitRating(ratee),
              child: Text('별점 $_score점 등록'),
            ),
          ],
        ],
      ),
    );
  }
}

// Version 1-L, byte mode, mask 0. The short invitation code fits a single block.
List<List<bool>>? _inviteQr(String code) {
  final data = utf8.encode(code);
  if (data.length > 17) return null;
  const size = 21;
  final bits = <int>[];

  void append(int value, int length) {
    for (var i = length - 1; i >= 0; i--) {
      bits.add((value >> i) & 1);
    }
  }

  append(4, 4);
  append(data.length, 8);
  for (final byte in data) {
    append(byte, 8);
  }
  append(0, (152 - bits.length).clamp(0, 4));
  while (bits.length % 8 != 0) {
    bits.add(0);
  }
  for (var pad = 0; bits.length < 152; pad++) {
    append(pad.isEven ? 0xec : 0x11, 8);
  }

  const generator = [127, 122, 154, 164, 11, 68, 117];
  final remainder = List.filled(7, 0);
  for (var offset = 0; offset < 152; offset += 8) {
    var byte = 0;
    for (var bit = 0; bit < 8; bit++) {
      byte = (byte << 1) | bits[offset + bit];
    }
    final factor = byte ^ remainder.first;
    for (var term = 0; term < remainder.length; term++) {
      final next = term == remainder.length - 1 ? 0 : remainder[term + 1];
      remainder[term] = next ^ _multiplyQr(factor, generator[term]);
    }
  }
  for (final value in remainder) {
    append(value, 8);
  }

  final grid = List.generate(size, (_) => List.filled(size, false));
  final reserved = List.generate(size, (_) => List.filled(size, false));
  void write(int x, int y, bool dark) {
    if (x < 0 || y < 0 || x >= size || y >= size) return;
    grid[y][x] = dark;
    reserved[y][x] = true;
  }

  for (final (cx, cy) in [(3, 3), (17, 3), (3, 17)]) {
    for (var dy = -4; dy <= 4; dy++) {
      for (var dx = -4; dx <= 4; dx++) {
        final distance = dx.abs() > dy.abs() ? dx.abs() : dy.abs();
        write(cx + dx, cy + dy, distance != 2 && distance != 4);
      }
    }
  }
  for (var i = 8; i < size - 8; i++) {
    write(i, 6, i.isEven);
    write(6, i, i.isEven);
  }

  bool formatBit(int i) => ((0x77c4 >> i) & 1) != 0;
  for (var i = 0; i <= 5; i++) {
    write(8, i, formatBit(i));
  }
  write(8, 7, formatBit(6));
  write(8, 8, formatBit(7));
  write(7, 8, formatBit(8));
  for (var i = 9; i < 15; i++) {
    write(14 - i, 8, formatBit(i));
  }
  for (var i = 0; i < 8; i++) {
    write(size - 1 - i, 8, formatBit(i));
  }
  for (var i = 8; i < 15; i++) {
    write(8, size - 15 + i, formatBit(i));
  }
  write(8, size - 8, true);

  var index = 0;
  var upward = true;
  for (var right = size - 1; right >= 1; right -= 2) {
    if (right == 6) right--;
    for (var row = 0; row < size; row++) {
      final y = upward ? size - 1 - row : row;
      for (var x = right; x >= right - 1; x--) {
        if (reserved[y][x]) continue;
        grid[y][x] = (bits[index++] == 1) != (x + y).isEven;
      }
    }
    upward = !upward;
  }
  return grid;
}

int _multiplyQr(int a, int b) {
  var result = 0;
  while (b != 0) {
    if (b.isOdd) result ^= a;
    a = (a << 1) ^ (a >= 128 ? 0x11d : 0);
    b >>= 1;
  }
  return result;
}

class _QrPainter extends CustomPainter {
  const _QrPainter(this.grid);

  final List<List<bool>>? grid;

  @override
  void paint(Canvas canvas, Size size) {
    final code = grid;
    final bgPaint = Paint()..color = Colors.white;
    final rect = Offset.zero & size;
    if (code == null) {
      final rrect = RRect.fromRectAndRadius(
        rect.deflate(0.75),
        const Radius.circular(21),
      );
      canvas.drawRRect(rrect, bgPaint);
      final dashPaint = Paint()
        ..color = AppColors.borderLavender
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2;
      final path = Path()..addRRect(rrect);
      const dashLen = 5.0;
      const gapLen = 4.0;
      for (final metric in path.computeMetrics()) {
        var distance = 0.0;
        while (distance < metric.length) {
          final end = (distance + dashLen).clamp(0.0, metric.length);
          canvas.drawPath(metric.extractPath(distance, end), dashPaint);
          distance += dashLen + gapLen;
        }
      }
      return;
    }
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(8)),
      bgPaint,
    );
    final module = (size.shortestSide / (code.length + 4)).floorToDouble();
    final inset = (size.shortestSide - code.length * module) / 2;
    final darkPaint = Paint()
      ..color = AppColors.textPrimary
      ..isAntiAlias = false;
    for (final (row, line) in code.indexed) {
      for (final (column, dark) in line.indexed) {
        if (dark) {
          canvas.drawRect(
            Rect.fromLTWH(
              inset + column * module,
              inset + row * module,
              module,
              module,
            ),
            darkPaint,
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _QrPainter oldDelegate) =>
      oldDelegate.grid != grid;
}
