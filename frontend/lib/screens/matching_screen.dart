import 'package:material_ui/material_ui.dart';

import '../core/api_exception.dart';
import '../core/config.dart';
import '../core/formatters.dart';
import '../models/api_models.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common_widgets.dart';
import 'friends_screen.dart';
import 'invites_screen.dart';
import 'proposal_screen.dart';
import 'teams_screen.dart';

/// Figma 13 매칭 & 13-A 매칭 진행 중 (흑·백 와이어프레임 기준)
class MatchingScreen extends StatefulWidget {
  const MatchingScreen({super.key, required this.appState});

  final AppState appState;

  @override
  State<MatchingScreen> createState() => _MatchingScreenState();
}

class _MatchingScreenState extends State<MatchingScreen> {
  String _regionFilter = 'SAME_REGION';
  final Set<int> _grades = {2, 3};
  final List<String> _keywords = ['campus-map'];
  final _keywordController = TextEditingController();
  int _minTeamSize = 4;
  int _maxTeamSize = 4;

  final _extDeptController = TextEditingController();
  String _extRole = '선택 안 함';
  RangeValues _extScoreRange = const RangeValues(0, 100);
  bool _showExtensionFields = false;

  bool _submitting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _syncActivePolling());
  }

  @override
  void dispose() {
    widget.appState.stopPolling();
    _keywordController.dispose();
    _extDeptController.dispose();
    super.dispose();
  }

  Future<void> _syncActivePolling() async {
    await widget.appState.refreshMatchRequests();
    await widget.appState.refreshFriendships();
    await widget.appState.refreshIncomingInvites();
    final active = widget.appState.activeRequest;
    if (active != null && active.isWaiting) {
      widget.appState.startPollingRequest(active.requestId);
    }
  }

  void _addKeyword([String? preset]) {
    final raw = (preset ?? _keywordController.text).trim().toLowerCase();
    if (raw.isEmpty) return;
    if (_keywords.length >= 10) {
      showAppSnackBar(context, '키워드는 최대 10개까지 입력할 수 있습니다.', isError: true);
      return;
    }
    if (!_keywords.contains(raw)) {
      setState(() => _keywords.add(raw));
    }
    if (preset == null) {
      _keywordController.clear();
    }
  }

  Future<void> _createDraft() async {
    if (_submitting) return;
    if (_grades.isEmpty) {
      setState(() => _error = '희망 학년을 1개 이상 선택해 주세요.');
      return;
    }
    if (_keywords.isEmpty) {
      setState(() => _error = '프로젝트 키워드를 1개 이상 입력해 주세요.');
      return;
    }
    if (_minTeamSize > _maxTeamSize) {
      setState(() => _error = '최소 인원은 최대 인원보다 작거나 같아야 합니다.');
      return;
    }

    final departments = _extDeptController.text
        .split(',')
        .map((department) => department.trim())
        .where((department) => department.isNotEmpty)
        .toSet()
        .toList();
    if (departments.length > 20 ||
        departments.any((department) => department.runes.length > 100)) {
      setState(() => _error = '전공은 각 100자 이내로 최대 20개까지 입력해 주세요.');
      return;
    }
    final hasScoreFilter = _extScoreRange != const RangeValues(0, 100);
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await widget.appState.createMatchRequest(
        regionFilter: _regionFilter,
        gradeFilter: _grades.toList()..sort(),
        keywords: List<String>.from(_keywords),
        minTeamSize: _minTeamSize,
        maxTeamSize: _maxTeamSize,
        departmentFilter: departments,
        roleFilter: _extRole == '선택 안 함' ? null : [_extRole],
        minPersonalScore: hasScoreFilter ? _extScoreRange.start.round() : null,
        maxPersonalScore: hasScoreFilter ? _extScoreRange.end.round() : null,
      );
      if (!mounted) return;
      showAppSnackBar(context, '매칭 신청 초안을 만들었습니다. 친구를 초대하거나 바로 제출하세요.');
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _inviteFriend(String requestId, String friendUserId) async {
    if (_submitting) return;
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final inv = await widget.appState.inviteFriend(
        requestId: requestId,
        friendUserId: friendUserId,
      );
      if (!mounted) return;
      showAppSnackBar(
        context,
        '파티 초대를 보냈습니다 (${statusLabel(inv.status)}). 상대가 수락하면 파티 인원이 늘어납니다.',
      );
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _submitRequest(String requestId) async {
    if (_submitting) return;
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      final res = await widget.appState.submitMatchRequest(requestId);
      if (!mounted) return;
      showAppSnackBar(
        context,
        '매칭 대기열에 제출했습니다 (${statusLabel(res.status)}).',
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
      if (e.isConflict) {
        await widget.appState.refreshMatchRequests();
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  Future<void> _cancelRequest(String requestId) async {
    if (_submitting) return;
    setState(() {
      _submitting = true;
      _error = null;
    });
    try {
      await widget.appState.cancelMatchRequest(requestId);
      if (!mounted) return;
      showAppSnackBar(context, '매칭 신청을 취소했습니다.');
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
      if (e.isConflict) {
        await widget.appState.refreshMatchRequests();
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.appState,
      builder: (context, _) {
        final me = widget.appState.me;
        if (me == null) return const Center(child: CircularProgressIndicator());

        final active = widget.appState.activeRequest;
        final history = widget.appState.matchRequests;
        final pendingFriends = widget.appState.pendingIncomingFriendsCount;
        final pendingInvites = widget.appState.pendingIncomingInvitesCount;

        return Column(
          children: [
            WireframeTabHeader(
              title: '매칭',
              subtitle: '프로젝트와 서로의 역할을 연결해요',
              trailing: IconButton(
                key: const Key('matching-refresh-button'),
                icon: const Icon(Icons.refresh, size: 20),
                onPressed: _syncActivePolling,
              ),
            ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: _syncActivePolling,
                child: ListView(
                  padding: const EdgeInsets.all(18),
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            key: const Key('matching-friends-button'),
                            onPressed: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) =>
                                    FriendsScreen(appState: widget.appState),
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
                            key: const Key('matching-invites-button'),
                            onPressed: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) =>
                                    InvitesScreen(appState: widget.appState),
                              ),
                            ),
                            child: Text(
                              pendingInvites > 0
                                  ? '받은 초대 ($pendingInvites)'
                                  : '받은 초대',
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    if (_error != null) ...[
                      ErrorBanner(
                        message: _error!,
                        onDismiss: () => setState(() => _error = null),
                      ),
                      const SizedBox(height: 12),
                    ],

                    if (active != null) ...[
                      _buildActiveRequestCard(context, me, active),
                      const SizedBox(height: 18),
                    ] else ...[
                      _buildCreateRequestForm(context),
                      const SizedBox(height: 18),
                    ],

                    SectionHeader(title: '내 매칭 신청 기록 (${history.length})'),
                    const SizedBox(height: 8),
                    if (history.isEmpty)
                      const Card(
                        child: Padding(
                          padding: EdgeInsets.all(18),
                          child: Text(
                            '아직 매칭 신청 이력이 없습니다.',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: AppColors.textSecondary),
                          ),
                        ),
                      ),
                    for (final req in history.take(10)) ...[
                      Card(
                        child: ListTile(
                          title: Row(
                            children: [
                              Expanded(
                                child: Text(
                                  '#${req.keywords.join(" #")}',
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              StatusPill.fromStatus(req.status),
                            ],
                          ),
                          subtitle: Text(
                            '파티 ${req.memberIds.length}명 · 목표 ${req.minTeamSize}~${req.maxTeamSize}명 · ${regionFilterLabel(req.regionFilter)}',
                            style: const TextStyle(fontSize: 12),
                          ),
                          trailing: req.proposalId != null
                              ? TextButton(
                                  onPressed: () => Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) => ProposalScreen(
                                        appState: widget.appState,
                                        proposalId: req.proposalId!,
                                      ),
                                    ),
                                  ),
                                  child: const Text('제안 보기'),
                                )
                              : null,
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],
                  ],
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildActiveRequestCard(
    BuildContext context,
    UserProfile me,
    MatchRequestView req,
  ) {
    final isLeader = req.isLeader(me.userId);
    final invites = widget.appState.requestInvites;
    final acceptedFriends = widget.appState.acceptedFriendships;

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    req.status == 'DRAFT'
                        ? '팀 구성 범위 · 파티 초안'
                        : req.status == 'PROPOSED'
                            ? '매칭 제안이 도착했어요'
                            : '매칭 진행 중입니다',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                StatusPill.fromStatus(req.status),
              ],
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.surfaceMuted,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: AppColors.borderLight),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${regionFilterLabel(req.regionFilter)} · ${req.gradeFilter.map((g) => "$g학년").join(", ")} · ${req.minTeamSize}~${req.maxTeamSize}명',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '키워드: #${req.keywords.join(" #")}',
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  if (req.departmentFilter?.isNotEmpty ?? false)
                    Text('희망 전공 · ${req.departmentFilter!.join(", ")}'),
                  if (req.roleFilter?.isNotEmpty ?? false)
                    Text('희망 역할 · ${req.roleFilter!.join(", ")}'),
                  if (req.minPersonalScore != null || req.maxPersonalScore != null)
                    Text(
                      '개인 점수 · ${req.minPersonalScore ?? 0}~${req.maxPersonalScore ?? 100}점',
                    ),
                  const SizedBox(height: 8),
                  const Divider(),
                  const SizedBox(height: 6),
                  Text(
                    '파티 멤버 (${req.memberIds.length}명)',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  for (final memberId in req.memberIds)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 2),
                      child: Text(
                        '• ${widget.appState.displayNameForUser(memberId)}${memberId == req.requesterUserId ? " (대표)" : ""}',
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                ],
              ),
            ),

            // DRAFT: leader friend invite + submit + cancel
            if (req.status == 'DRAFT' && isLeader) ...[
              const SizedBox(height: 14),
              const SectionHeader(
                title: '수락된 친구를 파티에 초대',
                subtitle: '친구가 초대를 수락하면 파티 인원이 늘어납니다.',
              ),
              const SizedBox(height: 8),
              if (acceptedFriends.isEmpty)
                const Text(
                  '초대할 수락된 친구가 없습니다. 솔로(1인 파티)로 바로 제출할 수 있습니다.',
                  style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
                )
              else
                for (final f in acceptedFriends) ...[
                  Builder(
                    builder: (context) {
                      final friendId = f.otherUserId(me.userId);
                      final alreadyMember = req.memberIds.contains(friendId);
                      final existingInvite = invites
                          .where((i) => i.inviteeUserId == friendId)
                          .toList();
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                widget.appState.displayNameForUser(friendId),
                                style: const TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            if (alreadyMember)
                              const StatusPill(label: '파티 합류됨', filled: true)
                            else if (existingInvite.isNotEmpty)
                              StatusPill.fromStatus(existingInvite.first.status)
                            else
                              OutlinedButton(
                                key: Key('party-invite-$friendId'),
                                onPressed: _submitting
                                    ? null
                                    : () => _inviteFriend(req.requestId, friendId),
                                child: const Text('파티 초대'),
                              ),
                          ],
                        ),
                      );
                    },
                  ),
                ],
              const SizedBox(height: 12),
              FilledButton(
                key: const Key('matching-submit-button'),
                onPressed:
                    _submitting ? null : () => _submitRequest(req.requestId),
                child: Text('매칭 제출 (${req.memberIds.length}인 파티)'),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      key: const Key('matching-refresh-detail-button'),
                      onPressed: () =>
                          widget.appState.refreshRequestDetail(req.requestId),
                      child: const Text('파티 상태 새로고침'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton(
                      key: const Key('matching-cancel-button'),
                      onPressed: _submitting
                          ? null
                          : () => _cancelRequest(req.requestId),
                      child: const Text('초안 취소'),
                    ),
                  ),
                ],
              ),
            ],

            // QUEUED / PROCESSING (Figma 13-A)
            if (req.isWaiting) ...[
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.surfaceMuted,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: AppColors.border),
                ),
                child: Row(
                  children: [
                    const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppColors.primary,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            req.failureReason == 'no_candidates'
                                ? '조건에 맞는 팀원을 기다리는 중'
                                : (req.status == 'PROCESSING'
                                    ? '매칭 후보를 확인하고 있습니다'
                                    : '매칭 진행 중입니다'),
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          const Text(
                            '매칭이 완료되면 알림을 보내드려요.',
                            style: TextStyle(
                              fontSize: 11,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () =>
                          widget.appState.refreshRequestDetail(req.requestId),
                      child: const Text('지금 상태 확인'),
                    ),
                  ),
                  if (isLeader && req.status == 'QUEUED') ...[
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton(
                        key: const Key('matching-cancel-queued-button'),
                        onPressed: _submitting
                            ? null
                            : () => _cancelRequest(req.requestId),
                        child: const Text('대기 취소'),
                      ),
                    ),
                  ],
                ],
              ),
            ],

            // PROPOSED
            if (req.status == 'PROPOSED' && req.proposalId != null) ...[
              const SizedBox(height: 14),
              FilledButton(
                key: const Key('matching-open-proposal-button'),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => ProposalScreen(
                      appState: widget.appState,
                      proposalId: req.proposalId!,
                    ),
                  ),
                ),
                child: const Text('매칭 제안 확인 및 응답'),
              ),
            ],

            if (req.status == 'CONFIRMED' &&
                widget.appState.currentProposal?.teamId != null) ...[
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => TeamDetailScreen(
                      appState: widget.appState,
                      teamId: widget.appState.currentProposal!.teamId!,
                    ),
                  ),
                ),
                child: const Text('확정 팀 열기'),
              ),
            ],

            const SizedBox(height: 12),
            CollapsibleDemoInfo(
              title: '시연 정보 · 신청 식별자',
              children: [
                InfoKeyValueRow(label: 'request_id', value: req.requestId),
                InfoKeyValueRow(
                  label: 'proposal_id',
                  value: req.proposalId ?? '-',
                ),
                InfoKeyValueRow(label: '상태 코드', value: req.status),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCreateRequestForm(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SectionHeader(
              title: '팀 구성 범위',
              subtitle: '조건을 고른 뒤 매칭 신청 초안을 만들어요.',
            ),
            const SizedBox(height: 14),
            const Text(
              '지역 / 학교 범위',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'SAME_REGION', label: Text('같은 지역')),
                ButtonSegment(value: 'SAME_SCHOOL', label: Text('같은 대학')),
              ],
              selected: {_regionFilter},
              onSelectionChanged: (s) =>
                  setState(() => _regionFilter = s.first),
            ),
            const SizedBox(height: 14),
            const Text(
              '희망 학년 (1개 이상)',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [1, 2, 3, 4, 5, 6].map((g) {
                final selected = _grades.contains(g);
                return FilterChip(
                  label: Text('$g학년'),
                  selected: selected,
                  onSelected: (v) {
                    setState(() {
                      if (v) {
                        _grades.add(g);
                      } else if (_grades.length > 1) {
                        _grades.remove(g);
                      }
                    });
                  },
                );
              }).toList(),
            ),
            const SizedBox(height: 14),
            const Text(
              '프로젝트 키워드 (공통 키워드 필수)',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: _keywords
                  .map(
                    (k) => InputChip(
                      label: Text('#$k'),
                      onDeleted: () => setState(() => _keywords.remove(k)),
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    key: const Key('matching-keyword-input'),
                    controller: _keywordController,
                    decoration: const InputDecoration(
                      hintText: '키워드 입력 (예: campus-map)',
                      isDense: true,
                    ),
                    onSubmitted: (_) => _addKeyword(),
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton(
                  onPressed: () => _addKeyword(),
                  child: const Text('추가'),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              children: AppConfig.demoKeywords
                  .where((k) => !_keywords.contains(k))
                  .map(
                    (k) => ActionChip(
                      label: Text('+ $k', style: const TextStyle(fontSize: 11)),
                      visualDensity: VisualDensity.compact,
                      onPressed: () => _addKeyword(k),
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 14),
            const Text(
              '전체 팀 인원 범위 (2~8명)',
              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: DropdownButtonFormField<int>(
                    initialValue: _minTeamSize,
                    decoration: const InputDecoration(labelText: '최소 인원'),
                    items: [2, 3, 4, 5, 6, 7, 8]
                        .map((n) => DropdownMenuItem(value: n, child: Text('$n명')))
                        .toList(),
                    onChanged: (v) {
                      if (v == null) return;
                      setState(() {
                        _minTeamSize = v;
                        if (_maxTeamSize < v) _maxTeamSize = v;
                      });
                    },
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: DropdownButtonFormField<int>(
                    initialValue: _maxTeamSize,
                    decoration: const InputDecoration(labelText: '최대 인원'),
                    items: [2, 3, 4, 5, 6, 7, 8]
                        .map((n) => DropdownMenuItem(value: n, child: Text('$n명')))
                        .toList(),
                    onChanged: (v) {
                      if (v == null) return;
                      setState(() {
                        _maxTeamSize = v;
                        if (_minTeamSize > v) _minTeamSize = v;
                      });
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            InkWell(
              onTap: () => setState(
                () => _showExtensionFields = !_showExtensionFields,
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    const Expanded(
                      child: Text(
                        '추가 조건 (전공·역할·점수)',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Icon(
                      _showExtensionFields
                          ? Icons.expand_less
                          : Icons.expand_more,
                      color: AppColors.textSecondary,
                    ),
                  ],
                ),
              ),
            ),
            if (_showExtensionFields) ...[
              const SizedBox(height: 8),
              TextField(
                controller: _extDeptController,
                decoration: const InputDecoration(
                  labelText: '희망 전공',
                  hintText: '예: 컴퓨터공학, 디자인',
                ),
              ),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                initialValue: _extRole,
                decoration: const InputDecoration(labelText: '희망 대표 역할'),
                items: ['선택 안 함', ...AppConfig.primaryRoles]
                    .map((r) => DropdownMenuItem(value: r, child: Text(r)))
                    .toList(),
                onChanged: (v) {
                  if (v != null) setState(() => _extRole = v);
                },
              ),
              const SizedBox(height: 8),
              Text(
                '희망 개인 점수 범위 · ${_extScoreRange.start.round()} ~ ${_extScoreRange.end.round()}점',
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                ),
              ),
              RangeSlider(
                values: _extScoreRange,
                min: 0,
                max: 100,
                divisions: 20,
                onChanged: (v) => setState(() => _extScoreRange = v),
              ),
            ],
            const SizedBox(height: 14),
            FilledButton(
              key: const Key('matching-create-draft-button'),
              onPressed: _submitting ? null : _createDraft,
              child: _submitting
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text('매칭 신청 초안 만들기'),
            ),
          ],
        ),
      ),
    );
  }
}
