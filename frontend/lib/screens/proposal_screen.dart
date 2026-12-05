import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/api_exception.dart';
import '../core/formatters.dart';
import '../models/api_models.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common_widgets.dart';
import '../widgets/conversation.dart';
import 'teams_screen.dart';

/// Figma 18 확정 전 연락 / 18-B 함께하기 수락 대기 / 18-C 참여 거절 완료 (흑·백 와이어프레임 기준)
class ProposalScreen extends StatefulWidget {
  const ProposalScreen({
    super.key,
    required this.appState,
    required this.proposalId,
  });

  final AppState appState;
  final String proposalId;

  @override
  State<ProposalScreen> createState() => _ProposalScreenState();
}

class _ProposalScreenState extends State<ProposalScreen> {
  MatchProposalView? _proposal;
  bool _loading = true;
  bool _responding = false;
  String? _error;

  Timer? _countdownTimer;
  DateTime _now = DateTime.now();
  bool _expiredReloaded = false;

  @override
  void initState() {
    super.initState();
    _loadProposal();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      final now = DateTime.now();
      setState(() => _now = now);
      final prop = _currentProposal;
      if (prop != null &&
          prop.status == 'PENDING' &&
          !_expiredReloaded &&
          !now.isBefore(prop.expiresAt.toLocal())) {
        _expiredReloaded = true;
        _loadProposal();
      }
    });
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    widget.appState.stopPolling();
    super.dispose();
  }

  Future<void> _loadProposal() async {
    setState(() {
      _loading = _proposal == null;
      _error = null;
    });
    try {
      final prop = await widget.appState.loadProposal(widget.proposalId);
      if (!mounted) return;
      setState(() {
        _proposal = prop;
        _loading = false;
      });
      if (prop.status == 'PENDING' && DateTime.now().isBefore(prop.expiresAt)) {
        widget.appState.startPollingProposal(prop.proposalId);
      } else {
        widget.appState.stopPolling();
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.message;
      });
    }
  }

  MatchProposalView? get _currentProposal {
    final live = widget.appState.currentProposal;
    return live?.proposalId == widget.proposalId ? live : _proposal;
  }

  Future<void> _respond(String status) async {
    if (_responding) return;
    setState(() {
      _responding = true;
      _error = null;
    });
    try {
      final updated = await widget.appState.respondToProposal(
        proposalId: widget.proposalId,
        status: status,
      );
      if (!mounted) return;
      setState(() => _proposal = updated);
      if (updated.status == 'CONFIRMED' && updated.teamId != null) {
        showAppSnackBar(
          context,
          '모두 수락하여 팀(${formatShortId(updated.teamId!)})이 확정되었습니다.',
        );
      } else if (updated.status == 'REJECTED') {
        showAppSnackBar(context, '거절을 선택해 제안이 종료되었습니다.');
      } else {
        showAppSnackBar(
          context,
          '수락을 완료했습니다 (${updated.acceptedPartyCount}/${updated.totalPartyCount} 파티 수락).',
        );
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
      if (e.isConflict) {
        await _loadProposal();
      }
    } finally {
      if (mounted) setState(() => _responding = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.appState,
      builder: (context, _) {
        final proposal = _currentProposal;
        final isActive = proposal != null &&
            proposal.status == 'PENDING' &&
            _now.isBefore(proposal.expiresAt);

        final matchingTeamsCount = widget.appState.teams
            .where((t) => t.proposalId == widget.proposalId)
            .length;

        return Scaffold(
          appBar: AppBar(
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '캠퍼스 서비스 팀',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                ),
                if (proposal != null)
                  Text(
                    '참여 ${proposal.totalMemberCount}명 · 팀원 프로필 확인',
                    style: const TextStyle(
                      fontSize: 11,
                      color: AppColors.textSecondary,
                      fontWeight: FontWeight.w400,
                    ),
                  ),
              ],
            ),
            actions: [
              IconButton(
                key: const Key('proposal-refresh-button'),
                icon: const Icon(Icons.refresh, size: 20),
                onPressed: _loadProposal,
              ),
            ],
          ),
          body: _loading
              ? const Center(child: CircularProgressIndicator())
              : proposal == null
                  ? Padding(
                      padding: const EdgeInsets.all(18),
                      child: Column(
                        children: [
                          if (_error != null)
                            ErrorBanner(message: _error!, onRetry: _loadProposal),
                          const SizedBox(height: 12),
                          OutlinedButton(
                            onPressed: () => Navigator.of(context).pop(),
                            child: const Text('목록으로 돌아가기'),
                          ),
                        ],
                      ),
                    )
                  : Column(
                      children: [
                        Expanded(
                          child: ListView(
                            padding: const EdgeInsets.all(18),
                            children: [
                              if (_error != null) ...[
                                ErrorBanner(
                                  message: _error!,
                                  onDismiss: () => setState(() => _error = null),
                                ),
                                const SizedBox(height: 12),
                              ],

                              // Top wireframe notice box
                              Container(
                                padding: const EdgeInsets.all(14),
                                decoration: BoxDecoration(
                                  color: AppColors.surfaceMuted,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: AppColors.border),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            proposal.status == 'CONFIRMED'
                                                ? '함께할 팀이 확정되었어요'
                                                : proposal.status == 'REJECTED'
                                                    ? '참여 거절이 완료되었어요'
                                                    : proposal.status == 'EXPIRED'
                                                        ? '수락 기한이 지났어요'
                                                        : '서로의 프로필을 확인해 주세요',
                                            style: const TextStyle(
                                              fontSize: 14,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                        ),
                                        StatusPill.fromStatus(proposal.status),
                                      ],
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      proposal.status == 'PENDING'
                                          ? '수락은 24시간 이내에 가능해요. (${proposal.acceptedPartyCount} / ${proposal.totalPartyCount} 파티 수락 · 남은 시간 ${formatCountdown(proposal.expiresAt, _now)})'
                                          : '제안 상태: ${statusLabel(proposal.status)} (${proposal.acceptedPartyCount} / ${proposal.totalPartyCount} 파티 수락)',
                                      style: const TextStyle(
                                        fontSize: 12,
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                    if (proposal.reason.isNotEmpty) ...[
                                      const SizedBox(height: 4),
                                      Text(
                                        '매칭 근거: ${proposal.reason}',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              const SizedBox(height: 14),

                              // Parties & public portfolios
                              for (var i = 0; i < proposal.parties.length; i++) ...[
                                _PartyCard(
                                  index: i,
                                  party: proposal.parties[i],
                                ),
                                const SizedBox(height: 10),
                              ],

                              if (proposal.status == 'CONFIRMED' &&
                                  proposal.teamId != null) ...[
                                const SizedBox(height: 4),
                                FilledButton(
                                  key: const Key('proposal-go-team-button'),
                                  onPressed: () => Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) => TeamDetailScreen(
                                        appState: widget.appState,
                                        teamId: proposal.teamId!,
                                      ),
                                    ),
                                  ),
                                  child: const Text('확정 팀 상세 열기'),
                                ),
                                const SizedBox(height: 10),
                              ],

                              if (!proposal.canRespond &&
                                  proposal.status == 'PENDING') ...[
                                Container(
                                  key: const Key('proposal-no-vote-notice'),
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: AppColors.surfaceMuted,
                                    borderRadius: BorderRadius.circular(8),
                                    border:
                                        Border.all(color: AppColors.borderLight),
                                  ),
                                  child: const Text(
                                    '이미 응답했거나 파티 대표가 아니므로 투표 버튼이 표시되지 않습니다. 다른 파티 대표의 응답을 기다리는 중입니다.',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 10),
                              ],

                              CollapsibleDemoInfo(
                                title: '시연 정보 · 제안 식별자',
                                children: [
                                  InfoKeyValueRow(
                                    label: 'proposal_id',
                                    value: proposal.proposalId,
                                  ),
                                  InfoKeyValueRow(
                                    label: 'my_request_id',
                                    value: proposal.myRequestId,
                                  ),
                                  InfoKeyValueRow(
                                    label: '이번 제안 팀 수',
                                    value: '$matchingTeamsCount개',
                                  ),
                                  InfoKeyValueRow(
                                    label: 'team_id',
                                    value: proposal.teamId ?? '-',
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),

                        // Bottom wireframe action bar: 거절 | 함께하기 (only when canRespond) + message input
                        Container(
                          padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
                          decoration: const BoxDecoration(
                            color: AppColors.surface,
                            border: Border(
                              top: BorderSide(color: AppColors.borderLight),
                            ),
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (isActive && proposal.canRespond) ...[
                                Row(
                                  children: [
                                    Expanded(
                                      child: OutlinedButton(
                                        key: const Key('proposal-reject-button'),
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
                                        onPressed: _responding
                                            ? null
                                            : () => _respond('ACCEPTED'),
                                        child: const Text('함께하기'),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                              ],
                              Conversation(
                                key: ValueKey(proposal.proposalId),
                                enabled: isActive,
                                myUserId: widget.appState.me?.userId,
                                loadMessages: ({after, limit}) => widget.appState.api
                                    .getProposalMessages(proposal.proposalId, after: after, limit: limit),
                                sendMessage: (content) => widget.appState.api
                                    .sendProposalMessage(proposal.proposalId, content),
                                onClosed: _loadProposal,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
        );
      },
    );
  }
}

class _PartyCard extends StatelessWidget {
  const _PartyCard({required this.index, required this.party});

  final int index;
  final ProposalParty party;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  '파티 ${index + 1} (${party.members.length}명)',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const Spacer(),
                StatusPill.fromStatus(party.responseStatus),
              ],
            ),
            const SizedBox(height: 8),
            for (final member in party.members) ...[
              Container(
                width: double.infinity,
                margin: const EdgeInsets.only(bottom: 6),
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: AppColors.surfaceMuted,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${member.name} · ${member.department ?? "전공 미공개"}',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    if (member.projects.isEmpty)
                      const Text(
                        '공개된 정제 경험 없음',
                        style: TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      )
                    else
                      for (final proj in member.projects)
                        Text(
                          '• [${proj.role}] ${proj.contribution}${proj.result.isNotEmpty ? " → ${proj.result}" : ""}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                            height: 1.35,
                          ),
                        ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
