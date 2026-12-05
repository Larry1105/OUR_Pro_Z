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
import 'login_screen.dart';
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
        body: SafeArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const _PageTitle(title: '팀 연락·채팅 목록'),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: _refresh,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(24, 74, 24, 16),
                    children: [
                      const Text('프로젝트 관련 연락', style: _label),
                      const SizedBox(height: 13),
                      if (_error != null) ...[
                        ErrorBanner(message: _error!, onRetry: _refresh),
                        const SizedBox(height: 12),
                      ],
                      for (final team in teams)
                        _ContactCard(
                          key: Key('team-card-${team.teamId}'),
                          title: '확정된 팀 · ${teamDisplayTitle(team)}',
                          body: '팀 채팅\n새 메시지를 확인해 보세요. →',
                          trailing: IconButton(
                            tooltip: stars.contains(team.teamId)
                                ? '즐겨찾기 해제'
                                : '즐겨찾기',
                            onPressed: () => _demo.toggleStarTeam(team.teamId),
                            icon: Icon(
                              stars.contains(team.teamId)
                                  ? Icons.star
                                  : Icons.star_border,
                              size: 24,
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
                              '${entry.value.keywords.join(' · ')}\n참여 의사를 확인해 주세요. →',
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
                          body: '${room.subtitle} →',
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
                        const FigmaMutedBox(child: Text('아직 팀 연락이 없어요.')),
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
    child: FigmaMutedBox(
      onTap: onTap,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: _label),
                const SizedBox(height: 8),
                Text(body, style: const TextStyle(fontSize: 13, height: 1.5)),
              ],
            ),
          ),
          ?trailing,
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
      body: SafeArea(
        child: Column(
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
                      icon: const Icon(Icons.menu, size: 22),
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
            const SizedBox(height: 13),
            if (_error != null)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: ErrorBanner(message: _error!, onRetry: _load),
              ),
            if (_loading)
              const Expanded(child: Center(child: CircularProgressIndicator()))
            else if (team != null)
              Expanded(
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
                    const SizedBox(height: 8),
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
          ],
        ),
      ),
    );
  }
}

class _TeamConfirmedNotice extends StatelessWidget {
  const _TeamConfirmedNotice();

  @override
  Widget build(BuildContext context) => FigmaMutedBox(
    radius: 10,
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    child: const Column(
      children: [
        Text(
          '함께할 팀이 확정되었어요',
          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
        ),
        Text('여기에서 대화하고 프로젝트를 시작해 보세요.', style: _muted),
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

  void _openMembers() => Navigator.push(
    context,
    MaterialPageRoute(
      builder: (context) => AuthStepLayout(
        label: '',
        title: '팀원 목록',
        onBack: () => Navigator.pop(context),
        action: FilledButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('팀 채팅 메뉴로'),
        ),
        children: [
          Text(
            '${teamDisplayTitle(widget.team)} · 참여 ${widget.team.members.length}명',
            style: _muted,
          ),
          const SizedBox(height: 10),
          ...widget.team.members.map(_memberRow),
        ],
      ),
    ),
  );

  void _openInvite() => Navigator.push(
    context,
    MaterialPageRoute(
      builder: (context) => AuthStepLayout(
        label: '',
        title: '팀 초대 코드',
        onBack: () => Navigator.pop(context),
        action: FilledButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('팀 채팅 메뉴로'),
        ),
        children: [
          const Text('친구·팀원에게 아래 코드를 전달해 주세요.', style: _muted),
          const SizedBox(height: 12),
          _inviteCode(showDetails: false),
          TextButton(onPressed: _openMembers, child: const Text('팀원 목록 보기')),
        ],
      ),
    ),
  );

  void _openFriends() => showFigmaBottomSheet<void>(
    context: context,
    title: '친구 관리 · 파티 초대',
    builder: (context) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        OutlinedButton(
          onPressed: () => Navigator.of(context).pushReplacement(
            MaterialPageRoute(
              builder: (_) => FriendsScreen(appState: widget.appState),
            ),
          ),
          child: const Text('친구 관리'),
        ),
        const SizedBox(height: 8),
        OutlinedButton(
          onPressed: () => Navigator.of(context).pushReplacement(
            MaterialPageRoute(
              builder: (_) => InvitesScreen(appState: widget.appState),
            ),
          ),
          child: const Text('받은 파티 초대'),
        ),
      ],
    ),
  );

  void _openRatings(String userId) => Navigator.push(
    context,
    MaterialPageRoute(
      builder: (_) => Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              const FigmaSubPageHeader(title: '팀원 별점 평가'),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(24),
                  children: [
                    _TeamRatings(
                      appState: widget.appState,
                      team: widget.team,
                      myUserId: userId,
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

  Widget _inviteCode({bool showDetails = true}) => FigmaMutedBox(
    onTap: showDetails ? _openInvite : null,
    padding: const EdgeInsets.fromLTRB(14, 9, 14, 9),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('초대 코드', style: _muted),
              Text(
                _code,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
        OutlinedButton(
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(42, 32),
            padding: const EdgeInsets.symmetric(horizontal: 8),
          ),
          onPressed: _copy,
          child: const Text('복사', style: TextStyle(fontSize: 12)),
        ),
      ],
    ),
  );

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
    final name = member.name.isEmpty ? '비공개 팀원' : member.name;
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: _Avatar(name: name),
      title: Text(self == null ? name : '$name · 나', style: _label),
      subtitle: Text(
        details.isEmpty ? '공개된 추가 프로필 정보가 없어요.' : details.join(' · '),
        style: _muted,
      ),
      onTap: member.name.isEmpty
          ? null
          : () => Navigator.push(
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
            ),
      trailing: member.name.isEmpty
          ? null
          : const Icon(Icons.chevron_right, size: 17),
    );
  }

  @override
  Widget build(BuildContext context) {
    final team = widget.team;
    final me = widget.appState.me?.userId;
    final qr = _expires?.isAfter(DateTime.now()) == true ? _qr : null;
    return Scaffold(
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const _PageTitle(title: '팀 채팅 메뉴'),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(24, 72, 24, 14),
                children: [
                  const Text('초대하기', style: _label),
                  const SizedBox(height: 10),
                  _inviteCode(),
                  const SizedBox(height: 12),
                  FigmaMutedBox(
                    child: Column(
                      children: [
                        SizedBox.square(
                          dimension: 120,
                          child: CustomPaint(
                            painter: _QrPainter(qr),
                            child: qr == null
                                ? const Center(
                                    child: Text('QR 코드', style: _muted),
                                  )
                                : null,
                          ),
                        ),
                        if (qr != null)
                          const Padding(
                            padding: EdgeInsets.only(top: 6),
                            child: Text('24시간 동안 사용할 수 있어요.', style: _muted),
                          ),
                        const SizedBox(height: 9),
                        FilledButton(
                          style: FilledButton.styleFrom(
                            minimumSize: const Size(0, 38),
                            textStyle: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          onPressed: _generateQr,
                          child: Text(qr == null ? 'QR 생성하기' : 'QR 다시 생성하기'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  InkWell(
                    onTap: _openMembers,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 3),
                      child: Text('팀원 ${team.members.length}명', style: _label),
                    ),
                  ),
                  const SizedBox(height: 4),
                  ...team.members.map(_memberRow),
                  if (me != null &&
                      team.members.any((member) => member.userId != me))
                    TextButton(
                      onPressed: () => _openRatings(me),
                      child: const Text('팀원 별점 평가 →'),
                    ),
                  TextButton(
                    onPressed: _openFriends,
                    child: const Text('친구 관리 · 파티 초대 →'),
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
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FigmaSubPageHeader(
              title: '프로필',
              trailing: canReport
                  ? TextButton(
                      key: const Key('team-report-button'),
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => ReportMemberScreen(
                            appState: appState,
                            team: team!,
                            initialMemberId: member!.userId,
                          ),
                        ),
                      ),
                      child: const Text('신고하기'),
                    )
                  : null,
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(24, 30, 24, 16),
                children: [
                  FigmaMutedBox(
                    child: Row(
                      children: [
                        _Avatar(name: name, radius: 25),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                name,
                                style: const TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              if (summary.isNotEmpty)
                                Text(summary.join(' · '), style: _muted),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  const Text('팀원이 공개한 정보만 보여요.', style: _muted),
                  if (self?.bio case final bio? when bio.trim().isNotEmpty)
                    _profileSection('소개', Text(bio)),
                  if (projects.isNotEmpty)
                    _profileSection(
                      '이력',
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (final project in projects)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: Text(
                                [
                                  project.role,
                                  project.contribution,
                                  project.result,
                                ].where((item) => item.isNotEmpty).join(' · '),
                              ),
                            ),
                        ],
                      ),
                    ),
                  if (summary.isNotEmpty)
                    _profileSection('학교 · 전공', Text(summary.join(' · '))),
                  if (self?.primaryRole case final role? when role.isNotEmpty)
                    _profileSection('전문 분야', Text(role)),
                  if (summary.isEmpty && projects.isEmpty)
                    _profileSection(
                      '공개 프로필',
                      const Text('공개된 추가 프로필 정보가 없어요.'),
                    ),
                ],
              ),
            ),
            _BottomAction(
              label: '돌아가기',
              onPressed: () => Navigator.pop(context),
            ),
          ],
        ),
      ),
    );
  }

  Widget _profileSection(String title, Widget body) => Padding(
    padding: const EdgeInsets.only(top: 14),
    child: FigmaCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: _label),
          const SizedBox(height: 6),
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
  static const _reasons = ['욕설·비방', '무단 불참·잠수', '부적절한 프로필·홍보', '기타'];
  static const _keywords = ['연락 두절', '일정 미준수', '과제 미제출', '비매너 언행'];
  final _selectedKeywords = <String>{'연락 두절'};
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
        _selectedKeywords.toList(),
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
  Widget build(BuildContext context) => AuthStepLayout(
    label: '',
    title: '신고하기',
    onBack: () => Navigator.maybePop(context),
    bodyGap: 44,
    action: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FilledButton(
          key: const Key('report-submit-button'),
          onPressed: _submitting || _target == null ? null : _submit,
          child: const Text('신고 제출'),
        ),
        TextButton(
          onPressed: _submitting ? null : () => Navigator.pop(context),
          child: const Text('취소'),
        ),
      ],
    ),
    children: [
      const Text('신고 대상', style: _label),
      const SizedBox(height: 8),
      DropdownButtonFormField<String>(
        initialValue: _target,
        isExpanded: true,
        onChanged: _submitting
            ? null
            : (value) => setState(() => _target = value),
        items: [
          for (final member in _targets)
            DropdownMenuItem(value: member.userId, child: Text(member.name)),
        ],
      ),
      const SizedBox(height: 20),
      const Text('신고 사유 · 1개 선택', style: _label),
      const SizedBox(height: 8),
      Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final reason in _reasons)
            FigmaTagPill(
              label: reason,
              selected: reason == _reason,
              onTap: _submitting
                  ? null
                  : () => setState(() => _reason = reason),
            ),
        ],
      ),
      const SizedBox(height: 12),
      Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final keyword in _keywords)
            FigmaTagPill(
              label: keyword,
              selected: _selectedKeywords.contains(keyword),
              onTap: _submitting
                  ? null
                  : () => setState(() {
                      if (!_selectedKeywords.add(keyword)) {
                        _selectedKeywords.remove(keyword);
                      }
                    }),
            ),
        ],
      ),
      const SizedBox(height: 18),
      const Text('추가 설명', style: _label),
      const SizedBox(height: 8),
      TextField(
        controller: _description,
        maxLines: 4,
        maxLength: 1000,
        enabled: !_submitting,
        decoration: const InputDecoration(labelText: '신고 내용을 입력해 주세요.'),
      ),
      if (_error != null)
        ErrorBanner(
          message: _error!,
          onDismiss: () => setState(() => _error = null),
        ),
      if (_reports.isNotEmpty)
        ExpansionTile(
          title: const Text('접수 내역'),
          children: [
            for (final report in _reports)
              ListTile(
                title: Text(report.reason),
                subtitle: Text(
                  '${statusLabel(report.status)} · ${formatDateTime(report.createdAt)}',
                ),
              ),
          ],
        ),
    ],
  );
}

class ReportCompleteScreen extends StatelessWidget {
  const ReportCompleteScreen({super.key, required this.name});

  final String name;

  @override
  Widget build(BuildContext context) => AuthStepLayout(
    label: '',
    title: '신고 접수 완료',
    onBack: () => Navigator.pop(context),
    action: FilledButton(
      onPressed: () => Navigator.pop(context),
      child: const Text('프로필로 돌아가기'),
    ),
    children: [
      FigmaMutedBox(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '신고가 접수되었어요',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 8),
            Text('대상 $name'),
          ],
        ),
      ),
    ],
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
      return AuthStepLayout(
        label: '',
        title: '수락 대기 중',
        onBack: () => Navigator.pop(context),
        action: FilledButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('연락 목록으로'),
        ),
        children: [
          FigmaMutedBox(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(room.title, style: _label),
                const SizedBox(height: 8),
                const Text('참여 문의를 보냈어요. 팀장이 수락하면 팀 채팅이 열려요.'),
              ],
            ),
          ),
          if (post != null && widget.appState != null)
            TextButton(
              onPressed: () => _openProject(post),
              child: const Text('프로젝트 상세 보기 →'),
            ),
        ],
      );
    }

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            FigmaSubPageHeader(
              title: room.title,
              subtitle: confirmed ? room.subtitle : '참여 의사 확인',
            ),
            Expanded(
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
                    FigmaMutedBox(child: Text(room.subtitle)),
                  if (post != null && widget.appState != null)
                    TextButton(
                      onPressed: () => _openProject(post),
                      child: const Text('프로젝트 상세 보기 →'),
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
          ],
        ),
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
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const FigmaSubPageHeader(title: '프로젝트 상세'),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(21, 26, 21, 16),
              children: [
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final tag in {post.category, ...post.keywords})
                      if (tag.isNotEmpty) FigmaTagPill(label: tag),
                  ],
                ),
                const SizedBox(height: 10),
                Text(
                  post.title,
                  style: const TextStyle(
                    fontSize: 25,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 8),
                Text(post.summary, style: _muted),
                const SizedBox(height: 18),
                FigmaCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('팀 구성', style: _label),
                      const SizedBox(height: 6),
                      Text('현재 ${post.currentMembers} / ${post.maxMembers}명'),
                      if (post.recruitingRoles.isNotEmpty)
                        Text(
                          '${post.recruitingRoles.join(' · ')} 모집',
                          style: _muted,
                        ),
                      Text(
                        post.scope == 'CAMPUS' ? '같은 대학 · 학년 무관' : '학년 무관',
                        style: _muted,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                FigmaCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('함께 할 일', style: _label),
                      const SizedBox(height: 6),
                      Text(post.description),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                FigmaMutedBox(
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
                  child: Row(
                    children: [
                      Expanded(
                        child: Text('개설자 · ${post.authorName}', style: _label),
                      ),
                      const Text('프로필 보기 →', style: _muted),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(21, 8, 21, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FilledButton(
                  onPressed: () => _startMatching(context),
                  child: const Text('이 프로젝트로 팀원 매칭하기'),
                ),
                const SizedBox(height: 7),
                const Text(
                  '매칭 후 프로필 확인과 수락을 진행해요.',
                  style: _muted,
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

const _label = TextStyle(fontSize: 14, fontWeight: FontWeight.w700);
const _muted = TextStyle(
  fontSize: 12,
  color: AppColors.textSecondary,
  height: 1.45,
);

class _PageTitle extends StatelessWidget {
  const _PageTitle({required this.title});

  final String title;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(24, 14, 24, 0),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextButton(
          onPressed: () => Navigator.maybePop(context),
          style: TextButton.styleFrom(
            minimumSize: const Size(40, 32),
            padding: EdgeInsets.zero,
          ),
          child: const Align(
            alignment: Alignment.centerLeft,
            widthFactor: 1,
            child: Text('←'),
          ),
        ),
        Text(title, style: authTitleStyle),
      ],
    ),
  );
}

class _BottomAction extends StatelessWidget {
  const _BottomAction({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(24, 8, 24, 30),
    child: FilledButton(onPressed: onPressed, child: Text(label)),
  );
}

class _Avatar extends StatelessWidget {
  const _Avatar({required this.name, this.radius = 20});

  final String name;
  final double radius;

  @override
  Widget build(BuildContext context) => CircleAvatar(
    radius: radius,
    backgroundColor: AppColors.avatarBg,
    child: Text(
      name.characters.firstOrNull ?? '?',
      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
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
    final rating = _ratings[ratee];
    final busy = _loading || _saving;
    return Card(
      child: ExpansionTile(
        title: const Text('팀원 별점 평가'),
        initiallyExpanded: true,
        childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        children: [
          if (_error case final error?)
            ErrorBanner(message: error, onRetry: _loadRatings),
          DropdownButtonFormField<String>(
            initialValue: ratee,
            decoration: const InputDecoration(labelText: '평가 대상 팀원'),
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
          if (_loading) const LinearProgressIndicator(),
          if (rating != null || _alreadyRated.contains(ratee)) ...[
            const SizedBox(height: 8),
            Text(
              rating == null ? '이미 평가한 팀원입니다.' : '제출한 별점 · ${rating.score} / 5',
            ),
            if (rating?.comment case final comment? when comment.isNotEmpty)
              Text(comment),
          ] else ...[
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var star = 1; star <= 5; star++)
                  IconButton(
                    tooltip: '$star점',
                    onPressed: busy
                        ? null
                        : () => setState(() => _score = star),
                    icon: Icon(
                      star <= _score ? Icons.star : Icons.star_border,
                      size: 22,
                    ),
                  ),
              ],
            ),
            TextField(
              controller: _comment,
              enabled: !busy,
              maxLength: 500,
              decoration: const InputDecoration(labelText: '평가 의견 (선택)'),
            ),
            OutlinedButton(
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
    final paint = Paint()..color = Colors.white;
    canvas.drawRRect(
      RRect.fromRectAndRadius(Offset.zero & size, const Radius.circular(5)),
      paint,
    );
    final code = grid;
    if (code == null) {
      paint
        ..color = AppColors.avatarBg
        ..strokeWidth = 1;
      for (var i = 4.0; i < size.width - 3; i += 7) {
        canvas.drawLine(Offset(i, .5), Offset(i + 3, .5), paint);
        canvas.drawLine(
          Offset(i, size.height - .5),
          Offset(i + 3, size.height - .5),
          paint,
        );
        canvas.drawLine(Offset(.5, i), Offset(.5, i + 3), paint);
        canvas.drawLine(
          Offset(size.width - .5, i),
          Offset(size.width - .5, i + 3),
          paint,
        );
      }
      return;
    }
    final module = (size.shortestSide / (code.length + 8)).floorToDouble();
    final inset = (size.shortestSide - code.length * module) / 2;
    paint
      ..color = Colors.black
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
            paint,
          );
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _QrPainter oldDelegate) =>
      oldDelegate.grid != grid;
}
