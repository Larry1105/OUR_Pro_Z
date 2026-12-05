import 'package:material_ui/material_ui.dart';

import '../core/api_exception.dart';
import '../core/formatters.dart';
import '../models/api_models.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common_widgets.dart';
import '../widgets/conversation.dart';

/// 내 확정 팀 목록 (`GET /v1/teams`)
class TeamsScreen extends StatefulWidget {
  const TeamsScreen({super.key, required this.appState});

  final AppState appState;

  @override
  State<TeamsScreen> createState() => _TeamsScreenState();
}

class _TeamsScreenState extends State<TeamsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      widget.appState.refreshTeams();
    });
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.appState,
      builder: (context, _) {
        final teams = widget.appState.teams;
        return Scaffold(
          appBar: AppBar(
            title: Text('나의 팀 채팅 (${teams.length})'),
            actions: [
              IconButton(
                key: const Key('teams-refresh-button'),
                icon: const Icon(Icons.refresh, size: 20),
                onPressed: () => widget.appState.refreshTeams(),
              ),
            ],
          ),
          body: RefreshIndicator(
            onRefresh: () => widget.appState.refreshTeams(),
            child: ListView(
              padding: const EdgeInsets.all(18),
              children: [
                if (teams.isEmpty)
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Text(
                        '아직 확정된 팀이 없습니다.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppColors.textSecondary),
                      ),
                    ),
                  ),
                for (final team in teams) ...[
                  Card(
                    child: ListTile(
                      key: Key('team-card-${team.teamId}'),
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
                        '팀원 ${team.members.length}명: ${team.members.map((m) => m.name).join(", ")}\n확정: ${formatDateTime(team.confirmedAt)}',
                        style: const TextStyle(fontSize: 12),
                      ),
                      isThreeLine: true,
                      trailing: const Icon(Icons.chevron_right, size: 18),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => TeamDetailScreen(
                            appState: widget.appState,
                            teamId: team.teamId,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Figma 19 확정 후 팀 상세 화면 (흑·백 와이어프레임 기준)
class TeamDetailScreen extends StatefulWidget {
  const TeamDetailScreen({
    super.key,
    required this.appState,
    required this.teamId,
  });

  final AppState appState;
  final String teamId;

  @override
  State<TeamDetailScreen> createState() => _TeamDetailScreenState();
}

class _TeamDetailScreenState extends State<TeamDetailScreen> {
  TeamView? _team;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadTeam();
  }

  Future<void> _loadTeam() async {
    setState(() {
      _loading = _team == null;
      _error = null;
    });
    try {
      final team = await widget.appState.loadTeamDetail(widget.teamId);
      if (!mounted) return;
      setState(() {
        _team = team;
        _loading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final myId = widget.appState.me?.userId;
    final team = _team;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '확정 팀 채팅',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
            ),
            if (team != null)
              Text(
                '매칭 확정 · 팀원 ${team.members.length}명',
                style: const TextStyle(
                  fontSize: 11,
                  color: AppColors.textSecondary,
                  fontWeight: FontWeight.w400,
                ),
              ),
          ],
        ),
        actions: [
          if (team != null)
            TextButton(
              key: const Key('team-report-button'),
              onPressed: myId == null || !team.members.any((member) => member.userId != myId)
                  ? null : () => Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => ReportMemberScreen(
                    appState: widget.appState,
                    team: team,
                  ),
                ),
              ),
              child: const Text('신고하기'),
            ),
          IconButton(
            icon: const Icon(Icons.refresh, size: 20),
            onPressed: _loadTeam,
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : team == null
              ? Padding(
                  padding: const EdgeInsets.all(18),
                  child: ErrorBanner(
                    message: _error ?? '팀 정보를 불러올 수 없습니다.',
                    onRetry: _loadTeam,
                  ),
                )
              : Column(
                  children: [
                    Expanded(
                      child: ListView(
                        padding: const EdgeInsets.all(18),
                        children: [
                          Container(
                            padding: const EdgeInsets.all(14),
                            decoration: BoxDecoration(
                              color: AppColors.surfaceMuted,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: AppColors.border),
                            ),
                            child: Column(
                              children: [
                                const Text(
                                  '함께할 팀이 확정되었어요',
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '키워드: #${team.keywords.join(" #")} · 확정 ${formatDateTime(team.confirmedAt)}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 14),

                          SectionHeader(
                            title: '확정 팀원 (${team.members.length}명)',
                          ),
                          const SizedBox(height: 8),
                          Card(
                            child: Column(
                              children: [
                                for (var i = 0; i < team.members.length; i++) ...[
                                  if (i > 0) const Divider(height: 1),
                                  ListTile(
                                    dense: true,
                                    leading: CircleAvatar(
                                      radius: 16,
                                      backgroundColor: AppColors.surfaceMuted,
                                      child: Text(
                                        team.members[i].name.isNotEmpty
                                            ? team.members[i].name[0]
                                            : '?',
                                        style: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.textPrimary,
                                        ),
                                      ),
                                    ),
                                    title: Text(
                                      '${team.members[i].name}${team.members[i].userId == myId ? " (나)" : ""}',
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    subtitle: Text(
                                      '합류: ${formatDateTime(team.members[i].joinedAt)}',
                                      style: const TextStyle(fontSize: 11),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(height: 14),

                          if (myId != null && team.members.any((member) => member.userId != myId))
                            _TeamRatings(
                              appState: widget.appState,
                              team: team,
                              myUserId: myId,
                            ),
                          CollapsibleDemoInfo(
                            title: '시연 정보 · 팀 식별자',
                            children: [
                              InfoKeyValueRow(
                                label: 'team_id',
                                value: team.teamId,
                              ),
                              InfoKeyValueRow(
                                label: 'proposal_id',
                                value: team.proposalId,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),

                    // Bottom message input matching Figma 19
                    Container(
                      padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
                      decoration: const BoxDecoration(
                        color: AppColors.surface,
                        border: Border(
                          top: BorderSide(color: AppColors.borderLight),
                        ),
                      ),
                      child: Conversation(
                        key: ValueKey(team.teamId),
                        myUserId: myId,
                        loadMessages: ({after, limit}) => widget.appState.api
                            .getTeamMessages(team.teamId, after: after, limit: limit),
                        sendMessage: (content) => widget.appState.api
                            .sendTeamMessage(team.teamId, content),
                      ),
                    ),
                  ],
                ),
    );
  }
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

  List<TeamParticipant> get _teammates =>
      widget.team.members.where((member) => member.userId != widget.myUserId).toList();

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
      final ratings = await widget.appState.api.getTeamRatings(widget.team.teamId);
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
        widget.team.teamId, ratee, _score, _comment.text,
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
        ? _selectedRatee! : teammates.first.userId;
    final rating = _ratings[ratee];
    final busy = _loading || _saving;
    return Card(
      child: ExpansionTile(
        title: const Text('팀원 별점 평가'),
        childrenPadding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        children: [
          if (_error case final error?)
            ErrorBanner(message: error, onRetry: _loadRatings),
          DropdownButtonFormField<String>(
            initialValue: ratee,
            decoration: const InputDecoration(labelText: '평가 대상 팀원'),
            items: [
              for (final member in teammates)
                DropdownMenuItem(value: member.userId, child: Text(member.name)),
            ],
            onChanged: busy ? null : (value) {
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
            Text(rating == null ? '이미 평가한 팀원입니다.' : '제출한 별점 · ${rating.score} / 5'),
            if (rating?.comment case final comment? when comment.isNotEmpty)
              Text(comment),
          ] else ...[
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (var star = 1; star <= 5; star++)
                  IconButton(
                    tooltip: '$star점',
                    onPressed: busy ? null : () => setState(() => _score = star),
                    icon: Icon(star <= _score ? Icons.star : Icons.star_border, size: 22),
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

/// Figma 팀원 신고하기 화면 (흑·백 와이어프레임 기준)
class ReportMemberScreen extends StatefulWidget {
  const ReportMemberScreen({
    super.key,
    required this.appState,
    required this.team,
  });

  final AppState appState;
  final TeamView team;

  @override
  State<ReportMemberScreen> createState() => _ReportMemberScreenState();
}

class _ReportMemberScreenState extends State<ReportMemberScreen> {
  String? _targetUserId;
  String _reason = '욕설·비방';
  final Set<String> _selectedKeywords = {'연락 두절'};
  final _descController = TextEditingController();
  List<TeamReport> _reports = [];
  bool _loadingReports = false;
  bool _submitting = false;
  String? _reportsError;

  List<TeamParticipant> get _targets {
    final myId = widget.appState.me?.userId;
    if (myId == null) return [];
    return widget.team.members.where((member) => member.userId != myId).toList();
  }

  static const _reasons = [
    '욕설·비방',
    '무단 불참·잠수',
    '부적절한 프로필·홍보',
    '기타',
  ];

  static const _keywords = [
    '연락 두절',
    '일정 미준수',
    '과제 미제출',
    '비매너 언행',
  ];

  @override
  void initState() {
    super.initState();
    _targetUserId = _targets.firstOrNull?.userId;
    _loadReports();
  }

  @override
  void dispose() {
    _descController.dispose();
    super.dispose();
  }

  Future<void> _loadReports() async {
    setState(() {
      _loadingReports = true;
      _reportsError = null;
    });
    try {
      final reports = await widget.appState.api.getTeamReports(widget.team.teamId);
      if (mounted) setState(() => _reports = reports);
    } on ApiException catch (e) {
      if (mounted) setState(() => _reportsError = e.message);
    } finally {
      if (mounted) setState(() => _loadingReports = false);
    }
  }

  Future<void> _submitReport() async {
    final target = _targetUserId;
    if (_submitting || _loadingReports || target == null) return;
    final description = _descController.text.trim();
    if (description.isEmpty) {
      showAppSnackBar(context, '신고 사유를 입력해 주세요.', isError: true);
      return;
    }
    setState(() => _submitting = true);
    try {
      final report = await widget.appState.api.createTeamReport(
        widget.team.teamId, target, _reason, _selectedKeywords.toList(), description,
      );
      if (!mounted) return;
      setState(() => _reports.insert(0, report));
      _descController.clear();
      showAppSnackBar(context, '팀원 신고가 접수되었습니다.');
    } on ApiException catch (e) {
      if (mounted) showAppSnackBar(context, e.message, isError: true);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final memberNames = {for (final member in widget.team.members) member.userId: member.name};

    return Scaffold(
      appBar: AppBar(title: const Text('신고하기')),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          DropdownButtonFormField<String>(
            initialValue: _targetUserId,
            decoration: const InputDecoration(labelText: '신고 대상'),
            items: _targets
                .map(
                  (m) => DropdownMenuItem(
                    value: m.userId,
                    child: Text(m.name),
                  ),
                )
                .toList(),
            onChanged: _submitting ? null : (v) => setState(() => _targetUserId = v),
          ),
          const SizedBox(height: 14),
          const Text(
            '신고 사유 · 1개 선택',
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          for (final r in _reasons) ...[
            InkWell(
              onTap: _submitting ? null : () => setState(() => _reason = r),
              child: Container(
                margin: const EdgeInsets.only(bottom: 6),
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                decoration: BoxDecoration(
                  color: _reason == r ? AppColors.surfaceMuted : Colors.white,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(
                    color: _reason == r ? AppColors.primary : AppColors.border,
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      _reason == r
                          ? Icons.radio_button_checked
                          : Icons.radio_button_off,
                      size: 18,
                    ),
                    const SizedBox(width: 8),
                    Text(r, style: const TextStyle(fontSize: 13)),
                  ],
                ),
              ),
            ),
          ],
          const SizedBox(height: 10),
          const Text(
            '신고 키워드',
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: _keywords.map((kw) {
              return FilterChip(
                label: Text(kw),
                selected: _selectedKeywords.contains(kw),
                onSelected: _submitting ? null : (v) {
                  setState(() {
                    if (v) {
                      _selectedKeywords.add(kw);
                    } else {
                      _selectedKeywords.remove(kw);
                    }
                  });
                },
              );
            }).toList(),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _descController,
            enabled: !_submitting,
            maxLines: 4,
            maxLength: 2000,
            decoration: const InputDecoration(
              labelText: '추가 설명',
              hintText: '신고 사유를 입력해 주세요.',
            ),
          ),
          const SizedBox(height: 14),
          FilledButton(
            key: const Key('report-submit-button'),
            onPressed: _submitting || _loadingReports || _targetUserId == null
                ? null : _submitReport,
            child: const Text('신고 제출'),
          ),
          const SizedBox(height: 12),
          const SectionHeader(title: '제출한 신고'),
          if (_reportsError case final error?)
            ErrorBanner(message: error, onRetry: _submitting ? null : _loadReports),
          if (_loadingReports) const LinearProgressIndicator(),
          if (!_loadingReports && _reportsError == null && _reports.isEmpty)
            const Text('제출한 신고가 없습니다.'),
          for (final report in _reports)
            Card(
              child: ListTile(
                title: Text('${memberNames[report.reportedUserId] ?? "팀원"} · ${report.reason}'),
                subtitle: Text([
                  report.status == 'RECEIVED' ? '접수됨' : statusLabel(report.status),
                  formatDateTime(report.createdAt),
                  if (report.keywords.isNotEmpty) report.keywords.join(' · '),
                  report.description,
                ].join('\n')),
              ),
            ),
        ],
      ),
    );
  }
}
