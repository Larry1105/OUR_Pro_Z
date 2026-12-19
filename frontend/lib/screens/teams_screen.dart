import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../core/api_exception.dart';
import '../core/formatters.dart';
import '../models/api_models.dart';
import '../models/demo_models.dart';
import '../state/app_state.dart';
import '../state/demo_ui_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common_widgets.dart';
import '../widgets/kinetic.dart';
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
      final waiting = local.where((room) => room.status == 'WAITING');
      final others = local.where((room) => room.status != 'WAITING');
      void openLocal(LocalPreChatRoom room) => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) =>
              LocalContactScreen(room: room, appState: _app, demoState: _demo),
        ),
      );
      final cards = <Widget>[
        for (final team in teams)
          _ContactCard(
            key: Key('team-card-${team.teamId}'),
            title: '확정된 팀 · ${teamDisplayTitle(team)}',
            body: '팀 채팅\n새 메시지를 확인해 보세요.',
            starred: stars.contains(team.teamId),
            onStar: () => _demo.toggleStarTeam(team.teamId),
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
        for (final room in waiting)
          _ContactCard(
            title: '수락 대기 중 · ${room.title}',
            body: '참여 문의를 보냈어요.\n팀장이 수락하면 팀 채팅이 열려요.',
            highlighted: true,
            onTap: () => openLocal(room),
          ),
        for (final entry in pending.entries)
          _ContactCard(
            title: '확정 전 연락 · ${matchTeamTitle(entry.value.keywords)}',
            body: '${entry.value.keywords.join(' · ')}\n참여 의사를 확인해 주세요.',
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
        for (final room in others)
          _ContactCard(
            title: '확정 전 연락 · ${room.title}',
            body: _localRoomBody(room),
            onTap: () => openLocal(room),
          ),
      ];
      return Scaffold(
        backgroundColor: AppColors.background,
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const FigmaSubPageHeader(title: '팀 연락·채팅 목록'),
            Expanded(
              child: RefreshIndicator(
                onRefresh: _refresh,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 12,
                  ),
                  children: _gap14([
                    const Text('프로젝트 관련 연락', style: _sectionTitle),
                    if (_error != null)
                      ErrorBanner(message: _error!, onRetry: _refresh),
                    ...cards,
                    if (cards.isEmpty) const P1InfoCard(title: '아직 팀 연락이 없어요.'),
                  ]),
                ),
              ),
            ),
            P1BottomButton(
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

/// `캠퍼스메이커 · 캠퍼스 생활 서비스 만들기 참여 의사를…` → two lines as in 18-A.
String _localRoomBody(LocalPreChatRoom room) {
  const suffix = ' 참여 의사를 확인해 주세요.';
  final subtitle = room.subtitle;
  if (subtitle.endsWith(suffix)) {
    return '${subtitle.substring(0, subtitle.length - suffix.length)}\n참여 의사를 확인해 주세요.';
  }
  return subtitle;
}

List<Widget> _gap14(List<Widget> items, {double gap = 14}) => [
  for (final (index, item) in items.indexed) ...[
    if (index > 0) SizedBox(height: gap),
    item,
  ],
];

/// `확정된 팀 · 캠퍼스 서비스 팀` 45:2980: #f7f7fa r20 p14 gap 8; the
/// `수락 대기 중` variant 325:1037 uses #f4f0ff, 1.5px #6c4dc4, title #5a3eae.
class _ContactCard extends StatelessWidget {
  const _ContactCard({
    super.key,
    required this.title,
    required this.body,
    required this.onTap,
    this.starred,
    this.onStar,
    this.highlighted = false,
  });

  static const _waitingTitle = Color(0xFF5B43A6); // 325:1038

  final String title;
  final String body;
  final VoidCallback onTap;
  final bool? starred;
  final VoidCallback? onStar;
  final bool highlighted;

  @override
  Widget build(BuildContext context) => Material(
    color: highlighted ? AppColors.p1ModePillBg : AppColors.p1Fill,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(20),
      side: highlighted
          ? const BorderSide(color: AppColors.p1Purple, width: 1.5)
          : BorderSide.none,
    ),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Stack(
        children: [
          Padding(
            padding: EdgeInsets.all(highlighted ? 15.5 : 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 8,
              children: [
                Padding(
                  padding: EdgeInsets.only(right: starred == null ? 0 : 40),
                  child: Text(
                    title,
                    style: _sectionTitle.copyWith(
                      color: highlighted ? _waitingTitle : AppColors.p1Text,
                    ),
                  ),
                ),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        body,
                        style: const TextStyle(
                          fontSize: 13,
                          height: 1.5,
                          color: AppColors.p1Text,
                        ),
                      ),
                    ),
                    SvgPicture.asset(
                      'assets/icons/chevron_right_dark.svg',
                      width: 6,
                      height: 11,
                    ),
                  ],
                ),
              ],
            ),
          ),
          if (starred case final on?)
            Positioned(
              left: 308,
              top: 8,
              child: Tooltip(
                message: on ? '즐겨찾기 해제' : '즐겨찾기',
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: onStar,
                  child: SizedBox(
                    width: 36,
                    height: 36,
                    child: Center(
                      child: Text(
                        on ? '★' : '☆',
                        style: TextStyle(
                          fontSize: 22,
                          height: 1.5,
                          color: on ? AppColors.p1Ink : _starOff,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    ),
  );
}

const _starOff = Color(0xFFA0A0A0); // 별표=꺼짐 281:540
const _avatarTint = Color(0xFFE0DCEF); // 프로필 사진 272:904
const _hint = Color(0xFF8E92A0); // › / 안내 문구 272:909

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
    return ListenableBuilder(
      listenable: _app,
      builder: (context, _) {
        final team =
            _app.teams.where((t) => t.teamId == widget.teamId).firstOrNull ??
            _team;
        final subtitle = team == null
            ? null
            : switch (team.status) {
                'COMPLETED' => '프로젝트 종료 · 팀원 ${team.members.length}명',
                'DISBANDED' => '팀 해산 · 팀원 ${team.members.length}명',
                _ => '매칭 확정 · 팀원 ${team.members.length}명',
              };
        return Scaffold(
          backgroundColor: AppColors.background,
          body: Column(
            children: [
              P1InlineHeader(
                title: team == null ? '팀 채팅' : teamDisplayTitle(team),
                subtitle: subtitle,
                teamStyle: true,
                showMenu: team != null,
                onMenu: team == null
                    ? null
                    : () => Navigator.push(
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
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 12, 24, 0),
                  child: ErrorBanner(message: _error!, onRetry: _load),
                ),
              if (_loading)
                const Expanded(
                  child: Center(child: CircularProgressIndicator()),
                )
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
                      loadMessages: ({after, limit}) => _app.api
                          .getTeamMessages(
                            team.teamId,
                            after: after,
                            limit: limit,
                          ),
                      sendMessage: (content) =>
                          _app.api.sendTeamMessage(team.teamId, content),
                      afterMessages: [
                        const TeamConfirmedNotice(),
                        CollapsibleDemoInfo(
                          title: '개발용',
                          children: [
                            SelectableText('team_id: ${team.teamId}'),
                            SelectableText('proposal_id: ${team.proposalId}'),
                            TextButton(
                              onPressed: _load,
                              child: const Text('새로고침'),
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

  void _openMembers() {
    final team = _team;
    Navigator.push(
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
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 12,
                  ),
                  children: _gap14([
                    Text(
                      '${teamDisplayTitle(team)} · 참여 ${team.members.length}명',
                      style: _sectionTitle,
                    ),
                    for (final member in team.members)
                      _memberListCard(context, member),
                  ]),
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
  }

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
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 12,
                ),
                children: [
                  const Text('친구·팀원에게 아래 코드를 전달해 주세요.', style: _cardBody),
                  const SizedBox(height: 14),
                  // `초대 코드` 45:3080; the 복사 chip is app-only.
                  P1InfoCard(
                    title: '초대 코드',
                    onTap: _copy,
                    child: Row(
                      children: [
                        Expanded(child: Text(_code, style: _cardBody)),
                        _CopyChipButton(onTap: _copy),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  _SecondaryCardButton(label: '팀원 목록 보기', onTap: _openMembers),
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

  TeamView get _team =>
      widget.appState.teams
          .where((t) => t.teamId == widget.team.teamId)
          .firstOrNull ??
      widget.team;

  void _openRatings(String userId) {
    final team = _team;
    Navigator.push(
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
                        teamDisplayTitle(team),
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
                        team: team,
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
  }

  /// `초대 코드` 272:891: #f7f7fa r20, `px-[14px] py-[12px]`, gap 10.
  Widget _inviteCode({bool showDetails = true}) => Material(
    color: AppColors.p1Fill,
    borderRadius: BorderRadius.circular(20),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: showDetails ? _openInvite : null,
      child: Padding(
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
                      color: AppColors.p1TextSub,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    _code,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                      height: 1.45,
                      color: AppColors.p1Text,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            _CopyChipButton(onTap: _copy),
          ],
        ),
      ),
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

    // `캠퍼스메이커` 45:3092: #f7f7fa r20 p14 gap 8; 14 bold / 13 body.
    return P1InfoCard(
      title: self == null ? name : '$name · 나',
      onTap: isPrivate
          ? null
          : () => _openMemberProfile(context, member, name, profile),
      child: !isPrivate && self == null
          ? Row(
              children: [
                Expanded(child: Text('$infoLine\n공개 프로필 보기', style: _cardBody)),
                SvgPicture.asset(
                  'assets/icons/chevron_right_dark.svg',
                  width: 6,
                  height: 11,
                ),
              ],
            )
          : Text(infoLine, style: _cardBody),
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
                  style: TextStyle(fontSize: 18, height: 1.45, color: _hint),
                ),
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.appState,
      builder: (context, _) {
        final team = _team;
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
                  padding: const EdgeInsets.symmetric(
                    horizontal: 24,
                    vertical: 12,
                  ),
                  children: _gap14(gap: 12, [
                    const Text('초대하기', style: _menuLabel),
                    _inviteCode(),
                    // `QR 코드` 272:897 / 272:930: #f7f7fa r20 p16 gap 10.
                    DecoratedBox(
                      decoration: BoxDecoration(
                        color: AppColors.p1Fill,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          spacing: 10,
                          children: [
                            if (qr == null)
                              // `QR 자리` 272:898: white, dashed #ececf1, r20.
                              CustomPaint(
                                foregroundPainter: const P1DashedRRectPainter(
                                  color: AppColors.p1CardBorder,
                                  radius: 20,
                                ),
                                child: Container(
                                  width: 120,
                                  height: 120,
                                  decoration: BoxDecoration(
                                    color: AppColors.surface,
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  alignment: Alignment.center,
                                  child: const Text(
                                    'QR 코드',
                                    style: TextStyle(
                                      fontSize: 11,
                                      height: 1.45,
                                      color: _hint,
                                    ),
                                  ),
                                ),
                              )
                            else ...[
                              SizedBox.square(
                                dimension: 120,
                                child: CustomPaint(painter: _QrPainter(qr)),
                              ),
                              const Text(
                                '24시간 동안 사용할 수 있어요.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 11,
                                  height: 1.45,
                                  color: AppColors.p1TextSub,
                                ),
                              ),
                            ],
                            Material(
                              color: AppColors.p1Purple,
                              borderRadius: BorderRadius.circular(12),
                              clipBehavior: Clip.antiAlias,
                              child: InkWell(
                                onTap: _generateQr,
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 16,
                                    vertical: 10,
                                  ),
                                  child: Text(
                                    qr == null ? 'QR 생성하기' : 'QR 다시 생성하기',
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      height: 1.45,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    // `팀원 3명` 272:902; `전체 보기` link is app-only.
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '팀원 ${team.members.length}명',
                            style: _menuLabel,
                          ),
                        ),
                        P1ChevronLink(label: '전체 보기', onTap: _openMembers),
                      ],
                    ),
                    ...team.members.map(_memberRow),
                    // Ratings are only available after the team is completed.
                    if (me != null &&
                        team.status == 'COMPLETED' &&
                        team.members.any((member) => member.userId != me))
                      _SecondaryCardButton(
                        label: '팀원 별점 평가',
                        onTap: () => _openRatings(me),
                      ),
                    _SecondaryCardButton(
                      label: '친구 관리 · 파티 초대',
                      onTap: _openFriends,
                    ),
                    // Section 15 entries wired to backend MVP APIs.
                    _SecondaryCardButton(
                      label: '팀 관리',
                      onTap: () => Navigator.push<void>(
                        context,
                        MaterialPageRoute(
                          builder: (_) => _TeamManageScreen(
                            appState: widget.appState,
                            team: team,
                          ),
                        ),
                      ),
                    ),
                    _SecondaryCardButton(
                      label: '빈자리 다시 모집',
                      onTap: () => Navigator.push<void>(
                        context,
                        MaterialPageRoute(
                          builder: (_) => _TeamRecruitScreen(
                            appState: widget.appState,
                            team: team,
                          ),
                        ),
                      ),
                    ),
                    _SecondaryCardButton(
                      label: '합류 요청',
                      onTap: () => Navigator.push<void>(
                        context,
                        MaterialPageRoute(
                          builder: (_) => _TeamJoinRequestScreen(
                            appState: widget.appState,
                            team: team,
                            myUserId: me,
                          ),
                        ),
                      ),
                    ),
                  ]),
                ),
              ),
              _BottomAction(
                label: '채팅으로 돌아가기',
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
        );
      },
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
                // `신고 바로가기` 45:4282 sits at top 4, 4px above the back button.
                ? Transform.translate(
                    offset: const Offset(0, -4),
                    child: Material(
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
                    ),
                  )
                : null,
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              children: _gap14([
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
                const Text(
                  '팀원이 공개한 정보만 보여요. 아래로 내려 더 볼 수 있어요.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, height: 1.5, color: _hint),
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
                if (canReport)
                  _SecondaryCardButton(
                    label: '신고하기',
                    onTap: () => _openReport(context),
                  ),
              ]),
            ),
          ),
          _BottomAction(label: '돌아가기', onPressed: () => Navigator.pop(context)),
        ],
      ),
    );
  }

  /// `자기소개` 45:3118: #f7f7fa r20 p14 gap 8.
  Widget _profileSection(String title, Widget body) =>
      P1InfoCard(title: title, child: body);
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
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              children: _gap14([
                // `신고 대상` 45:3128.
                P1InfoCard(
                  title: '신고 대상',
                  child: targets.length <= 1
                      ? Text(targetName, style: _cardBody)
                      : DropdownButtonHideUnderline(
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
                ),
                const Text('신고 유형 · 1개 선택', style: _sectionTitle),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 10,
                  children: [
                    for (final reason in _reasons)
                      _ReportReasonTile(
                        label: reason,
                        selected: reason == _reason,
                        onTap: _submitting
                            ? null
                            : () => setState(() => _reason = reason),
                      ),
                  ],
                ),
                const Text(
                  '상세 내용',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    height: 1.5,
                    color: AppColors.p1Text,
                  ),
                ),
                // `추가 설명 입력` 45:3139: #f7f7fa r12 p14, 16px.
                TextField(
                  controller: _description,
                  minLines: 1,
                  maxLines: 4,
                  maxLength: 1000,
                  enabled: !_submitting,
                  style: const TextStyle(
                    fontSize: 16,
                    height: 1.5,
                    color: AppColors.p1Text,
                  ),
                  decoration: const InputDecoration(
                    hintText: '신고 상세 내용을 입력해 주세요.',
                    counterText: '',
                    filled: true,
                    fillColor: AppColors.p1Fill,
                    isCollapsed: true,
                    contentPadding: EdgeInsets.all(14),
                    hintStyle: TextStyle(
                      fontSize: 16,
                      height: 1.5,
                      color: AppColors.p1Text,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.all(Radius.circular(12)),
                      borderSide: BorderSide.none,
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.all(Radius.circular(12)),
                      borderSide: BorderSide.none,
                    ),
                    disabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.all(Radius.circular(12)),
                      borderSide: BorderSide.none,
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.all(Radius.circular(12)),
                      borderSide: BorderSide(color: AppColors.p1Purple),
                    ),
                  ),
                ),
                if (_error != null)
                  ErrorBanner(
                    message: _error!,
                    onDismiss: () => setState(() => _error = null),
                  ),
                _SecondaryCardButton(
                  label: '취소',
                  onTap: _submitting ? null : () => Navigator.pop(context),
                ),
                // App-only: previously submitted reports.
                if (_reports.isNotEmpty)
                  P1InfoCard(
                    title: '접수 내역',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 6,
                      children: [
                        for (final report in _reports)
                          Text(
                            '${report.reason} · ${statusLabel(report.status)} · ${formatDateTime(report.createdAt)}',
                            style: _cardBody,
                          ),
                      ],
                    ),
                  ),
              ]),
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
    // `프로토타입 선택 / 신고 사유` 45:4211.
    return Material(
      color: selected ? AppColors.p1OptionSelectedBg : AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: selected
              ? AppColors.p1OptionSelectedBorder
              : AppColors.p1FieldBorder,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
          child: AppleRadioText(
            selected ? '●   $label' : '○   $label',
            style: TextStyle(
              fontSize: 14,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              height: 1.5,
              color: AppColors.p1Ink,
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
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            children: [
              // `신고가 접수되었어요` 45:3149.
              P1InfoCard(title: '신고가 접수되었어요', body: '대상  $name'),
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
      // 18-E 함께하기 수락 대기 (45:4041).
      return Scaffold(
        backgroundColor: AppColors.background,
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const _LargeWhiteHeader(title: '함께하기 수락 대기'),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 12,
                ),
                children: _gap14([
                  const P1InfoCard(
                    title: '참여 의사를 전달했어요',
                    body: '함께하기 수락 대기 중\n아직 프로젝트 매칭은 확정 전입니다.',
                  ),
                  const Text(
                    '팀원 모두가 수락·거절을 마치면 수락한 사람끼리 팀이 확정돼요.\n24시간 안에 응답하지 않으면 매칭에서 빠져요.',
                    style: _cardBody,
                  ),
                  _SecondaryCardButton(
                    label: '연락 계속하기',
                    onTap: () => Navigator.pop(context),
                  ),
                  // App-only: open the project post this room came from.
                  if (post != null && widget.appState != null)
                    _SecondaryCardButton(
                      label: '프로젝트 상세 보기',
                      onTap: () => _openProject(post),
                    ),
                ]),
              ),
            ),
            // No acceptance-status feature for local rooms: visibly disabled.
            const _BottomAction(label: '수락 현황 보기', onPressed: null),
          ],
        ),
      );
    }

    final app = widget.appState;
    final tabSelector = app == null ? null : HomeScreen.tabSelectorFor(app);
    final chat = Conversation(
      embeddedMode: true,
      showAttachmentButton: confirmed,
      myUserId: _sender,
      demoState: widget.demoState,
      roomId: room.id,
      bottomPadding: 88,
      loadMessages: ({after, limit}) async => _messages
          .where(
            (message) => after == null || message.cursor.compareTo(after) > 0,
          )
          .take(limit ?? 200)
          .toList(),
      sendMessage: _send,
      showEmptyHint: false,
      initialDate: DateTime(2026, 11, 22),
      beforeDate: [
        if (!confirmed)
          // `매칭 후 안내` 45:3963.
          const P1DeadlineNotice(
            lines: '대화하며 서로의 참여 의사를 확인해요.\n수락 기한: 11월 23일 오후 2:10까지 (23:12 남음)',
          ),
      ],
      beforeMessages: [
        if (!confirmed)
          P1ProfileSummaryCard(
            name: '캠퍼스메이커',
            lines: const ['한양대학교 · 3학년 · 개발', '웹 서비스 프로젝트 2회 참여'],
            onProfile: app == null
                ? null
                : () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) =>
                          MemberProfileScreen(appState: app, name: '캠퍼스메이커'),
                    ),
                  ),
          ),
        const ChatBubble(
          sender: '캠퍼스메이커',
          own: false,
          time: '오후 2:10',
          content: '안녕하세요! 이번 프로젝트에서\n어떤 역할을 맡고 싶으신가요?',
        ),
        const ChatBubble(
          sender: '나',
          own: true,
          read: true,
          time: '오후 2:12',
          content: '서비스 기획과 사용자 조사를\n함께하고 싶어요!',
        ),
      ],
      afterMessages: [
        if (confirmed) const TeamConfirmedNotice(),
        // App-only: open the project post this room came from.
        if (post != null && app != null)
          _SecondaryCardButton(
            label: '프로젝트 상세 보기',
            onTap: () => _openProject(post),
          ),
      ],
      actions: confirmed
          ? null
          : P1DecisionRow(
              onReject: () => Navigator.pop(context),
              onAccept: () {
                if (widget.demoState case final demo?) {
                  (_accepted[demo] ??= {}).add(room.id);
                }
                setState(() => _waiting = true);
              },
            ),
    );

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Stack(
        children: [
          Column(
            children: [
              P1InlineHeader(
                title: room.title,
                subtitle: confirmed ? room.subtitle : null,
                teamStyle: confirmed,
                // 19-D `≡`: no team menu for a local room, shown disabled.
                showMenu: confirmed,
              ),
              Expanded(
                child: confirmed ? SafeArea(top: false, child: chat) : chat,
              ),
            ],
          ),
          // 18-D shows the tab bar with 마이페이지 selected.
          if (!confirmed)
            P1RouteTabBar(selectedIndex: 4, onSelectTab: tabSelector),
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
    final tags = <String>{
      post.category,
      ...post.keywords,
    }.where((tag) => tag.isNotEmpty).toList();
    // 17-A (45:3900) is the contest variant of 17 (45:853).
    final contest = post.title.contains('공모전');
    const sub12 = TextStyle(
      fontSize: 12,
      height: 18 / 12,
      color: AppColors.p1TextSub,
    );
    final body = <Widget>[
      if (contest)
        Text('프로젝트:   ${tags.map((tag) => '#$tag').join('   ')}', style: sub12)
      else if (tags.isNotEmpty)
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: [for (final tag in tags) FigmaTagPill(label: tag)],
        ),
      Text(
        post.title,
        style: const TextStyle(
          fontSize: 26,
          fontWeight: FontWeight.w700,
          height: 39 / 26,
          color: AppColors.p1Text,
        ),
      ),
      if (post.summary.trim().isNotEmpty)
        contest
            ? Text(
                post.summary,
                style: const TextStyle(
                  fontSize: 14,
                  height: 21 / 14,
                  color: AppColors.p1TextSub,
                ),
              )
            : _ExpandableSummaryCard(summary: post.summary),
      // `팀 구성과 모집 조건` 73:284.
      _OutlinedCard(
        gap: 10,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Expanded(child: Text('팀 구성', style: _cardTitle16)),
              Text(
                '현재 ${post.currentMembers} / ${post.maxMembers}명',
                style: sub12,
              ),
            ],
          ),
          if (post.recruitingRoles.isNotEmpty)
            Text(
              '${post.recruitingRoles.join(' · ')} 모집',
              style: const TextStyle(
                fontSize: 14,
                height: 21 / 14,
                fontWeight: FontWeight.w700,
                color: AppColors.p1Text,
              ),
            ),
          Text(
            post.scope == 'CAMPUS' ? '같은 대학 우선 · 학년 무관' : '지역·대학 무관 · 학년 무관',
            style: sub12,
          ),
        ],
      ),
      // `프로젝트 진행 방식` 45:871.
      _OutlinedCard(
        gap: 6,
        children: [
          const Text(
            '함께 할 일',
            style: TextStyle(
              fontSize: 15,
              height: 23 / 15,
              fontWeight: FontWeight.w700,
              color: AppColors.p1Text,
            ),
          ),
          Text(
            post.description,
            style: const TextStyle(
              fontSize: 13,
              height: 20 / 13,
              color: AppColors.p1TextSub,
            ),
          ),
        ],
      ),
      // `개설자  캠퍼스메이커` 45:874.
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Text(
              '개설자  ${post.authorName}',
              style: const TextStyle(
                fontSize: 13,
                height: 20 / 13,
                fontWeight: FontWeight.w700,
                color: AppColors.p1Text,
              ),
            ),
          ),
          P1ChevronLink(
            label: '프로필 보기',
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
          ),
        ],
      ),
      const Text(
        '참여 요청 후, 확정 전 연락에서 의사를 확인해요.',
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: 11,
          height: 17 / 11,
          color: AppColors.p1TextSub,
        ),
      ),
      // `이 프로젝트로 팀원 매칭하기` 45:877: px13 py16 r14, 14px bold.
      Material(
        color: AppColors.p1Purple,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: AppColors.p1Purple),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _startMatching(context),
          child: const Padding(
            padding: EdgeInsets.symmetric(horizontal: 13, vertical: 16),
            child: Text(
              '이 프로젝트에 참여하기',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                height: 21 / 14,
                fontWeight: FontWeight.w700,
                color: Colors.white,
              ),
            ),
          ),
        ),
      ),
    ];
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Stack(
        children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const P1InlineHeader(title: '프로젝트 상세'),
              Expanded(
                child: ListView(
                  padding: EdgeInsets.fromLTRB(
                    20,
                    12,
                    20,
                    IosChromeMetrics.glassTabBarClearance +
                        MediaQuery.paddingOf(context).bottom,
                  ),
                  children: _gap14(body, gap: contest ? 14 : 16),
                ),
              ),
            ],
          ),
          // 17 / 17-A show the tab bar with 매칭 selected.
          P1RouteTabBar(
            selectedIndex: 1,
            onSelectTab: HomeScreen.tabSelectorFor(appState),
          ),
        ],
      ),
    );
  }
}

/// White card with 1px #ececf1 border, r20, p14 (`팀 구성과 모집 조건` 73:284).
class _OutlinedCard extends StatelessWidget {
  const _OutlinedCard({required this.children, required this.gap, this.onTap});

  final List<Widget> children;
  final double gap;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: AppColors.iosFill,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(20),
      side: BorderSide.none,
    ),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(15),
        child: SizedBox(
          width: double.infinity,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: gap,
            children: children,
          ),
        ),
      ),
    ),
  );
}

const _cardTitle16 = TextStyle(
  fontSize: 16,
  height: 24 / 16,
  fontWeight: FontWeight.w700,
  color: AppColors.p1Text,
);

class _ExpandableSummaryCard extends StatefulWidget {
  const _ExpandableSummaryCard({required this.summary});

  final String summary;

  @override
  State<_ExpandableSummaryCard> createState() => _ExpandableSummaryCardState();
}

class _ExpandableSummaryCardState extends State<_ExpandableSummaryCard> {
  bool _expanded = false;

  /// `상세설명` card 45:865; the expanded `접기` state is app-only.
  @override
  Widget build(BuildContext context) => _OutlinedCard(
    gap: 10,
    onTap: () => setState(() => _expanded = !_expanded),
    children: [
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Expanded(child: Text('상세설명', style: _cardTitle16)),
          P1ChevronLink(label: _expanded ? ' 접기' : ' 더보기'),
        ],
      ),
      Text(
        widget.summary,
        maxLines: _expanded ? null : 4,
        overflow: TextOverflow.clip,
        style: const TextStyle(
          fontSize: 12,
          height: 18 / 12,
          color: AppColors.p1TextSub,
        ),
      ),
    ],
  );
}

const _sectionTitle = TextStyle(
  fontSize: 14,
  fontWeight: FontWeight.w700,
  height: 1.5,
  color: AppColors.textPrimary,
);

const _menuLabel = TextStyle(
  fontSize: 13,
  fontWeight: FontWeight.w700,
  height: 1.45,
  color: AppColors.p1Text,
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

/// Page 1 large header (뒤로가기 36 + 27px title), see FigmaSubPageHeader.
class _LargeWhiteHeader extends StatelessWidget {
  const _LargeWhiteHeader({required this.title, this.trailing});

  final String title;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) =>
      FigmaSubPageHeader(title: title, trailing: trailing);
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
  Widget build(BuildContext context) =>
      P1BottomButton(buttonKey: buttonKey, label: label, onPressed: onPressed);
}

class _SecondaryCardButton extends StatelessWidget {
  const _SecondaryCardButton({required this.label, required this.onTap});

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) =>
      P1OutlineButton(label: label, onTap: onTap);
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
        padding: EdgeInsets.symmetric(horizontal: 11, vertical: 7),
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
      color: _avatarTint,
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
      if (e.code == 'rating_already_submitted') {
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
          const Text(
            '평가는 익명으로 진행되며, 팀원 전원 제출 시 즉시 또는 마감 후 일괄 반영됩니다.',
            style: _cardBody,
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _SquircleAvatar(
                name: selectedMember.name.isEmpty ? '팀' : selectedMember.name,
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
                  // Text stars as in Figma 16-K 별점 (280:609), no
                  // Material icons.
                  Tooltip(
                    message: '$star점',
                    child: GestureDetector(
                      onTap: busy ? null : () => setState(() => _score = star),
                      child: Text(
                        star <= _score ? '★' : '☆',
                        style: const TextStyle(
                          fontSize: 22,
                          height: 1.5,
                          color: AppColors.p1Text,
                        ),
                      ),
                    ),
                  ),
                const SizedBox(width: 4),
                Text(
                  '  $_score.0',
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

// ── Section 15 team flows (local demo state only) ─────────────────────────

/// Demo answers kept for this app session only (no backend yet).
final _teamDemoRequests = <String, String>{};
final _joinAnswers = <String, String>{};

/// Figma 19-T 팀 확정 완료 (650:6780). Entry: proposal `확정된 팀 채팅 열기`.
class TeamConfirmedScreen extends StatelessWidget {
  const TeamConfirmedScreen({
    super.key,
    required this.appState,
    required this.proposal,
    required this.title,
    required this.teamId,
    this.demoState,
  });

  final AppState appState;
  final MatchProposalView proposal;
  final String title;
  final String teamId;
  final DemoUiState? demoState;

  static String _role(ProposalParticipant member) =>
      member.projects
          .map((project) => project.role)
          .where((role) => role.isNotEmpty)
          .firstOrNull ??
      member.department ??
      '';

  @override
  Widget build(BuildContext context) {
    final accepted = [
      for (final party in proposal.parties)
        if (party.responseStatus == 'ACCEPTED') ...party.members,
    ];
    final missing = [
      for (final party in proposal.parties)
        if (party.responseStatus != 'ACCEPTED') ...party.members,
    ];
    final total = proposal.totalMemberCount;
    final roles = missing.map(_role).where((role) => role.isNotEmpty).toSet();
    return P1FlowPage(
      title: '팀이 확정됐어요',
      backdrop: const FloatingIconField(
        count: 20,
        speed: 0.9,
        tint: AppColors.p1MintText,
      ),
      bottom: P1PrimaryButton(
        label: '팀 채팅 시작하기',
        onTap: () => Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => TeamDetailScreen(
              appState: appState,
              teamId: teamId,
              demoState: demoState,
            ),
          ),
        ),
      ),
      children: [
        Center(
          child: PulseBurst(
            size: 230,
            child: Container(
              width: 112,
              height: 112,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: const LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0x995EF2D6), Color(0x669B7DFF)],
                ),
                border: Border.all(color: const Color(0x66FFFFFF)),
                boxShadow: const [
                  BoxShadow(color: Color(0x995EF2D6), blurRadius: 46),
                ],
              ),
              child: const Icon(
                Icons.check_rounded,
                size: 58,
                color: Colors.white,
              ),
            ),
          ),
        ),
        P1InfoCard(
          title: title,
          body: '수락한 팀원 ${accepted.length}명으로 팀이 만들어졌어요.',
          child: P1Tag(
            label: '${accepted.length} / $total명',
            tone: P1TagTone.purple,
          ),
        ),
        for (final member in accepted)
          P1ListCard(
            title: member.name,
            detail: [
              if (_role(member) case final role when role.isNotEmpty) role,
              '수락',
            ].join(' · '),
            tag: member.name == appState.me?.name
                ? const P1Tag(label: '나', tone: P1TagTone.purple)
                : const P1Tag(label: '팀원', tone: P1TagTone.grey),
          ),
        if (total > accepted.length)
          P1InfoCard(
            title: '남은 ${total - accepted.length}자리는 다시 매칭해요',
            body:
                '${roles.isEmpty ? '빈' : roles.join('·')} 역할을 추천 매칭으로 채우고 있어요.\n팀원이 모두 모이기 전까지는 방을 나갈 수 있어요.',
          ),
      ],
    );
  }
}

/// Figma 19-J 새 멤버 합류 승인 (650:6836). Entry: 팀 채팅 메뉴 `합류 요청 →`.
class _TeamJoinRequestScreen extends StatefulWidget {
  const _TeamJoinRequestScreen({
    required this.appState,
    required this.team,
    required this.myUserId,
  });

  final AppState appState;
  final TeamView team;
  final String? myUserId;

  @override
  State<_TeamJoinRequestScreen> createState() => _TeamJoinRequestScreenState();
}

class _TeamJoinRequestScreenState extends State<_TeamJoinRequestScreen> {
  TeamJoinRequestView? _request;
  bool _busy = false;

  String? get _demoAnswer => _joinAnswers[widget.team.teamId];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final list = await widget.appState.api.getTeamJoinRequests(
        widget.team.teamId,
      );
      if (!mounted) return;
      final pending = list.where((r) => r.status == 'PENDING').firstOrNull;
      setState(() => _request = pending ?? list.firstOrNull);
    } on ApiException {
      // Fallback to demo preview when backend has no pending join request.
    }
  }

  Future<void> _respond(String answer) async {
    if (_busy) return;
    final req = _request;
    if (req != null) {
      setState(() => _busy = true);
      try {
        final updated = await widget.appState.api.respondTeamJoinRequest(
          teamId: widget.team.teamId,
          requestId: req.requestId,
          status: answer,
        );
        await widget.appState.refreshTeams();
        if (!mounted) return;
        setState(() => _request = updated);
        showAppSnackBar(
          context,
          updated.status == 'APPROVED'
              ? '전원 수락으로 새 팀원이 합류했어요.'
              : answer == 'ACCEPTED'
              ? '합류 요청을 수락했어요.'
              : '합류 요청을 거절했어요.',
        );
      } on ApiException catch (e) {
        if (mounted) showAppSnackBar(context, e.message, isError: true);
      } finally {
        if (mounted) setState(() => _busy = false);
      }
      return;
    }
    setState(() => _joinAnswers[widget.team.teamId] = answer);
    showAppSnackBar(
      context,
      answer == 'ACCEPTED' ? '합류 요청을 수락했어요.' : '합류 요청을 거절했어요.',
    );
  }

  @override
  Widget build(BuildContext context) {
    final req = _request;
    if (req != null) {
      final applicant = req.applicant;
      final myApproval = req.approvals
          .where((a) => a.userId == widget.myUserId)
          .firstOrNull;
      final canRespond =
          req.status == 'PENDING' &&
          (myApproval == null || myApproval.status == 'PENDING') &&
          !_busy;
      final applicantLine1 = [
        applicant.name,
        if (applicant.primaryRole != null) applicant.primaryRole!,
      ].join(' · ');
      final applicantLine2 = [
        if (applicant.school != null) applicant.school!,
        if (applicant.grade != null) '${applicant.grade}학년',
        if (applicant.department != null) applicant.department!,
        if (applicant.peerRating != null)
          '팀원 평가 ${applicant.peerRating!.toStringAsFixed(1)}',
      ].join(' · ');
      return P1FlowPage(
        title: '합류 요청',
        bottom: P1PrimaryButton(
          label: '수락',
          onTap: canRespond ? () => _respond('ACCEPTED') : null,
        ),
        children: [
          P1InfoCard(
            title: '새 팀원이 합류를 요청했어요',
            body: applicantLine2.isEmpty
                ? applicantLine1
                : '$applicantLine1\n$applicantLine2',
          ),
          const P1Label('기존 팀원 전원이 수락해야 합류돼요'),
          for (final approval in req.approvals)
            P1ListCard(
              title: approval.userId == widget.myUserId
                  ? '${approval.name} · 나'
                  : approval.name,
              detail: switch (approval.status) {
                'ACCEPTED' => '수락했어요',
                'REJECTED' => '거절했어요',
                _ => '아직 응답하지 않았어요',
              },
              tag: switch (approval.status) {
                'ACCEPTED' => const P1Tag(label: '수락', tone: P1TagTone.green),
                'REJECTED' => const P1Tag(label: '거절', tone: P1TagTone.red),
                _ => const P1Tag(label: '대기', tone: P1TagTone.amber),
              },
            ),
          P1OutlineButton(
            label: '거절',
            onTap: canRespond ? () => _respond('REJECTED') : null,
          ),
        ],
      );
    }

    final answer = _demoAnswer;
    return P1FlowPage(
      title: '합류 요청',
      bottom: P1PrimaryButton(
        label: '수락',
        onTap: answer == null ? () => _respond('ACCEPTED') : null,
      ),
      children: [
        const P1InfoCard(
          title: '새 팀원이 합류를 요청했어요',
          body: '기획하는곰 · 디자인\n건국대 · 2학년 · 미디어 · 팀원 평가 4.1',
        ),
        const P1Label('기존 팀원 전원이 수락해야 합류돼요'),
        for (final member in widget.team.members)
          if (member.userId != widget.myUserId)
            P1ListCard(
              title: member.name,
              detail: '수락했어요',
              tag: const P1Tag(label: '수락', tone: P1TagTone.green),
            )
          else
            P1ListCard(
              title: '${member.name} · 나',
              detail: switch (answer) {
                'ACCEPTED' => '수락했어요',
                'REJECTED' => '거절했어요',
                _ => '아직 응답하지 않았어요',
              },
              tag: switch (answer) {
                'ACCEPTED' => const P1Tag(label: '수락', tone: P1TagTone.green),
                'REJECTED' => const P1Tag(label: '거절', tone: P1TagTone.red),
                _ => const P1Tag(label: '대기', tone: P1TagTone.amber),
              },
            ),
        P1OutlineButton(
          label: '거절',
          onTap: answer == null ? () => _respond('REJECTED') : null,
        ),
      ],
    );
  }
}

/// Figma 19-R 빈자리 재모집 (650:6928). Entry: 팀 채팅 메뉴 `빈자리 다시 모집 →`.
class _TeamRecruitScreen extends StatefulWidget {
  const _TeamRecruitScreen({required this.appState, required this.team});

  final AppState appState;
  final TeamView team;

  @override
  State<_TeamRecruitScreen> createState() => _TeamRecruitScreenState();
}

class _TeamRecruitScreenState extends State<_TeamRecruitScreen> {
  static const _methods = [
    ('REMATCH', '추천 매칭으로 채우기', '조건에 맞는 팀원을 추천받아요.'),
    ('POST', '팀원 모집 글 쓰기', '커뮤니티에 구인글을 올려 지원을 받아요.'),
    ('INVITE_CODE', '팀 초대 코드로 초대하기', '아는 사람을 초대 코드로 불러요.'),
  ];
  String? _method;
  bool _busy = false;

  Future<void> _next() async {
    final code = _method;
    if (code == null || _busy) return;
    final label = _methods.firstWhere((m) => m.$1 == code).$2;
    setState(() => _busy = true);
    try {
      await widget.appState.api.startTeamRecruitment(
        teamId: widget.team.teamId,
        method: code,
        roles: widget.team.vacantRoles,
      );
      await widget.appState.refreshTeams();
      if (!mounted) return;
      _teamDemoRequests[widget.team.teamId] = label;
      showAppSnackBar(
        context,
        code == 'INVITE_CODE' ? '팀 초대 코드로 팀원을 불러올 수 있어요.' : '$label 요청을 보냈어요.',
      );
      Navigator.pop(context);
    } on ApiException catch (e) {
      if (mounted) showAppSnackBar(context, e.message, isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => P1FlowPage(
    title: '빈자리 다시 모집',
    bottom: P1PrimaryButton(
      label: _busy ? '요청 중…' : '다음',
      onTap: (_method == null || _busy) ? null : _next,
    ),
    children: [
      P1InfoCard(
        title: teamDisplayTitle(widget.team),
        body: '현재 ${widget.team.members.length} / ${widget.team.capacity}명',
      ),
      const P1Label('모집 방법 선택'),
      for (final (index, method) in _methods.indexed)
        P1ListCard(
          title: method.$2,
          detail: method.$3,
          radius: index == 2 ? 20 : 16,
          selected: _method == method.$1,
          tag: index == 0
              ? const P1Tag(label: '추천', tone: P1TagTone.purple)
              : null,
          onTap: () => setState(() => _method = method.$1),
        ),
      const P1Note('새 팀원은 기존 팀원 전원이 수락해야 합류해요.'),
    ],
  );
}

/// Figma 19-X 팀 나가기·해산·종료 (650:6977). Entry: 팀 채팅 메뉴 `팀 관리 →`.
class _TeamManageScreen extends StatefulWidget {
  const _TeamManageScreen({required this.appState, required this.team});

  final AppState appState;
  final TeamView team;

  @override
  State<_TeamManageScreen> createState() => _TeamManageScreenState();
}

class _TeamManageScreenState extends State<_TeamManageScreen> {
  bool _busy = false;

  TeamView get _team =>
      widget.appState.teams
          .where((t) => t.teamId == widget.team.teamId)
          .firstOrNull ??
      widget.team;

  Future<void> _request(String action, {required String confirmLabel}) async {
    if (_busy) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('$confirmLabel할까요?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('취소'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(confirmLabel),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _busy = true);
    try {
      final api = widget.appState.api;
      TeamView? updated;
      switch (action) {
        case '방 나가기':
          await api.leaveTeam(widget.team.teamId);
        case '팀 종료하기':
          updated = await api.completeTeam(widget.team.teamId);
        case '팀 해산하기':
          updated = await api.disbandTeam(widget.team.teamId);
      }
      await Future.wait([
        widget.appState.refreshTeams(),
        widget.appState.refreshNotifications(),
      ]);
      if (!mounted) return;
      _teamDemoRequests[widget.team.teamId] = action;
      final message = switch (action) {
        '방 나가기' => '팀에서 나갔어요.',
        '팀 종료하기' when updated?.status == 'COMPLETED' =>
          '팀을 종료했어요. 48시간 안에 팀원 평가를 진행해 주세요.',
        '팀 종료하기' when updated?.myVotes.contains('COMPLETE') == true =>
          '팀 종료 요청을 보냈어요. (${updated!.completeVoteCount}/${updated.requiredVoteCount}명 동의)',
        '팀 종료하기' =>
          '팀 종료 요청을 취소했어요. (${updated?.completeVoteCount ?? 0}/${updated?.requiredVoteCount ?? 2}명 동의)',
        '팀 해산하기' when updated?.status == 'DISBANDED' => '팀을 해산했어요.',
        '팀 해산하기' when updated?.myVotes.contains('DISBAND') == true =>
          '팀 해산 요청을 보냈어요. (${updated!.disbandVoteCount}/${updated.requiredVoteCount}명 동의)',
        _ =>
          '팀 해산 요청을 취소했어요. (${updated?.disbandVoteCount ?? 0}/${updated?.requiredVoteCount ?? 2}명 동의)',
      };
      showAppSnackBar(context, message);
      Navigator.pop(context);
    } on ApiException catch (e) {
      if (!mounted) return;
      final msg = e.message.contains('TEAM_FULL')
          ? '정원이 모두 모인 팀은 나갈 수 없어요. 팀 종료·해산을 이용해 주세요.'
          : e.message;
      showAppSnackBar(context, msg, isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.appState,
    builder: (context, _) {
      final team = _team;
      final isActive = team.status == 'ACTIVE';
      final votedComplete = team.myVotes.contains('COMPLETE');
      final votedDisband = team.myVotes.contains('DISBAND');
      final completeTitle = votedComplete ? '팀 종료 요청 취소' : '팀 종료하기';
      final disbandTitle = votedDisband ? '팀 해산 요청 취소' : '팀 해산하기';
      final completeDetail = !isActive
          ? (team.status == 'COMPLETED' ? '이미 종료된 팀이에요.' : '이미 해산된 팀이에요.')
          : votedComplete
          ? '현재 ${team.completeVoteCount}/${team.requiredVoteCount}명 동의 · 다시 누르면 종료 요청을 취소해요.'
          : team.completeVoteCount > 0
          ? '현재 ${team.completeVoteCount}/${team.requiredVoteCount}명 동의 · ${team.requiredVoteCount}명 이상 동의 시 종료돼요.'
          : '팀원 ${team.requiredVoteCount}명 이상 동의 시 종료되고 팀원 평가로 넘어가요.';
      final disbandDetail = !isActive
          ? (team.status == 'DISBANDED' ? '이미 해산된 팀이에요.' : '이미 종료된 팀이에요.')
          : votedDisband
          ? '현재 ${team.disbandVoteCount}/${team.requiredVoteCount}명 동의 · 다시 누르면 해산 요청을 취소해요.'
          : team.disbandVoteCount > 0
          ? '현재 ${team.disbandVoteCount}/${team.requiredVoteCount}명 동의 · ${team.requiredVoteCount}명 이상 동의 시 해산돼요.'
          : '팀원 ${team.requiredVoteCount}명 이상 동의 시 팀이 해산되고 모두에게 알림이 가요.';

      return P1FlowPage(
        title: '팀 관리',
        bottom: P1OutlineButton.danger(
          label: '방 나가기',
          onTap: (_busy || !isActive)
              ? null
              : () => _request('방 나가기', confirmLabel: '방 나가기'),
        ),
        children: [
          P1ListCard(
            title: '방 나가기',
            detail: isActive
                ? '팀원이 모두 모이기 전까지 나갈 수 있어요.'
                : '진행 중인 팀에서만 나갈 수 있어요.',
            onTap: (_busy || !isActive)
                ? null
                : () => _request('방 나가기', confirmLabel: '방 나가기'),
          ),
          P1ListCard(
            title: completeTitle,
            detail: completeDetail,
            onTap: (_busy || !isActive)
                ? null
                : () => _request('팀 종료하기', confirmLabel: completeTitle),
          ),
          P1ListCard(
            title: disbandTitle,
            detail: disbandDetail,
            onTap: (_busy || !isActive)
                ? null
                : () => _request('팀 해산하기', confirmLabel: disbandTitle),
          ),
          const P1Note(
            '종료·해산 요청과 취소 내용은 팀 채팅에 자동으로 안내되며, 기준 인원 이상 동의하면 즉시 반영돼요.',
          ),
        ],
      );
    },
  );
}
