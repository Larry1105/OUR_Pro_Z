import 'package:material_ui/material_ui.dart';

import '../core/api_exception.dart';
import '../core/formatters.dart';
import '../models/api_models.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common_widgets.dart';
import '../widgets/conversation.dart';

/// 받은 파티 초대 화면 (iOS 글라스 디자인 시스템 통일)
class InvitesScreen extends StatefulWidget {
  const InvitesScreen({super.key, required this.appState});

  final AppState appState;

  @override
  State<InvitesScreen> createState() => _InvitesScreenState();
}

class _InvitesScreenState extends State<InvitesScreen> {
  String? _busyRequestId;
  String? _error;
  List<TeamInviteView> _teamInvites = const [];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _refreshAll();
    });
  }

  Future<void> _refreshAll() async {
    await widget.appState.refreshIncomingInvites();
    try {
      final list = await widget.appState.api.listMyTeamInvites();
      if (mounted) setState(() => _teamInvites = list);
    } on ApiException {
      // Keep demo fallback card when offline or endpoint unavailable.
    }
  }

  Future<void> _respond(String requestId, String status) async {
    if (_busyRequestId != null) return;
    setState(() {
      _busyRequestId = requestId;
      _error = null;
    });
    try {
      final res = await widget.appState.respondIncomingInvite(
        requestId: requestId,
        status: status,
      );
      if (!mounted) return;
      showAppSnackBar(
        context,
        status == 'ACCEPTED'
            ? '파티 초대를 수락했습니다. 파티 멤버에 합류했습니다.'
            : '파티 초대를 ${statusLabel(res.status)} 처리했습니다.',
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
      if (e.isConflict) {
        await widget.appState.refreshIncomingInvites();
      }
    } finally {
      if (mounted) setState(() => _busyRequestId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.appState,
      builder: (context, _) {
        final me = widget.appState.me;
        final invites = widget.appState.incomingInvites;

        return Scaffold(
          backgroundColor: AppColors.background,
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              FigmaSubPageHeader(
                title: '받은 파티 초대',
                // App-only refresh action, restyled as a 12px text link
                // (no Material icon).
                trailing: InkWell(
                  key: const Key('invites-refresh-button'),
                  onTap: _refreshAll,
                  child: const Padding(
                    padding: EdgeInsets.symmetric(vertical: 4),
                    child: Text(
                      '새로고침',
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.5,
                        color: AppColors.p1TextSub,
                      ),
                    ),
                  ),
                ),
              ),
              Expanded(
                child: SafeArea(
                  top: false,
                  child: RefreshIndicator(
                    onRefresh: _refreshAll,
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(24, 12, 24, 12),
                      children: [
                        if (_error != null) ...[
                          ErrorBanner(
                            message: _error!,
                            onDismiss: () => setState(() => _error = null),
                          ),
                          const SizedBox(height: 12),
                        ],
                        if (invites.isEmpty) ...[
                          const FigmaCard(
                            elevated: false,
                            radius: 20,
                            borderColor: AppColors.p1CardBorder,
                            padding: EdgeInsets.all(24),
                            child: Text(
                              '받은 파티 초대가 없습니다.',
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 13,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                        ],
                        for (final inv in invites) ...[
                          FigmaCard(
                            elevated: false,
                            radius: 20,
                            borderColor: AppColors.p1CardBorder,
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        '신청 ${formatShortId(inv.requestId)}',
                                        style: const TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.textPrimary,
                                        ),
                                      ),
                                    ),
                                    StatusPill.fromStatus(inv.status),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                InfoKeyValueRow(
                                  label: '받는 사람',
                                  value: me != null
                                      ? '${me.name} (나)'
                                      : inv.inviteeUserId,
                                ),
                                InfoKeyValueRow(
                                  label: '초대 시각',
                                  value: formatDateTime(inv.invitedAt),
                                ),
                                if (inv.respondedAt != null)
                                  InfoKeyValueRow(
                                    label: '응답 시각',
                                    value: formatDateTime(inv.respondedAt),
                                  ),
                                if (inv.status == 'PENDING') ...[
                                  const SizedBox(height: 12),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: OutlinedButton(
                                          key: Key(
                                            'invite-reject-${inv.requestId}',
                                          ),
                                          onPressed:
                                              _busyRequestId == inv.requestId
                                              ? null
                                              : () => _respond(
                                                  inv.requestId,
                                                  'REJECTED',
                                                ),
                                          child: const Text('거절'),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: FilledButton(
                                          key: Key(
                                            'invite-accept-${inv.requestId}',
                                          ),
                                          onPressed:
                                              _busyRequestId == inv.requestId
                                              ? null
                                              : () => _respond(
                                                  inv.requestId,
                                                  'ACCEPTED',
                                                ),
                                          child: const Text('초대 수락'),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                        ],
                        // Section 15 19-K: real server team invites, or demo card when none exist.
                        if (_teamInvites.isNotEmpty)
                          for (final ti in _teamInvites) ...[
                            P1ListCard(
                              title:
                                  '${ti.teamKeywords.isNotEmpty ? ti.teamKeywords.first : '팀'}에서 초대했어요',
                              detail: ti.status == 'PENDING'
                                  ? '초대한 팀원 · ${ti.inviterName}'
                                  : ti.status == 'ACCEPTED'
                                  ? '초대를 수락했어요'
                                  : '초대를 거절했어요',
                              tag: P1Tag(
                                label: ti.status == 'PENDING'
                                    ? '팀 초대'
                                    : ti.status == 'ACCEPTED'
                                    ? '수락함'
                                    : '거절함',
                                tone: ti.status == 'PENDING'
                                    ? P1TagTone.purple
                                    : ti.status == 'ACCEPTED'
                                    ? P1TagTone.green
                                    : P1TagTone.grey,
                              ),
                              onTap: () async {
                                await Navigator.push<void>(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => _TeamInviteScreen(
                                      appState: widget.appState,
                                      invite: ti,
                                    ),
                                  ),
                                );
                                await _refreshAll();
                              },
                            ),
                            const SizedBox(height: 12),
                          ]
                        else
                          P1ListCard(
                            title: '캠퍼스 서비스 팀에서 초대했어요',
                            detail: _teamInviteAnswer == null
                                ? '초대한 팀원 · 캠퍼스메이커'
                                : _teamInviteAnswer == 'ACCEPTED'
                                ? '초대를 수락했어요'
                                : '초대를 거절했어요',
                            tag: const P1Tag(
                              label: '팀 초대',
                              tone: P1TagTone.purple,
                            ),
                            onTap: () async {
                              await Navigator.push<void>(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => _TeamInviteScreen(
                                    appState: widget.appState,
                                  ),
                                ),
                              );
                              if (mounted) setState(() {});
                            },
                          ),
                        const SizedBox(height: 18),
                        const CollapsibleDemoInfo(
                          title: '시연 정보 · 초대 응답 규칙',
                          children: [
                            Text(
                              '수락 전에는 신청 상세가 404일 수 있으므로 목록의 request_id로 바로 응답합니다. 수락 후 파티 멤버(member_ids)에 합류합니다.',
                              style: TextStyle(
                                fontSize: 12,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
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

/// Demo answer to the seeded team invite (local only, no backend yet).
String? _teamInviteAnswer;

/// Figma 19-K 팀 초대 수락 (650:6890).
class _TeamInviteScreen extends StatefulWidget {
  const _TeamInviteScreen({required this.appState, this.invite});

  final AppState appState;
  final TeamInviteView? invite;

  @override
  State<_TeamInviteScreen> createState() => _TeamInviteScreenState();
}

class _TeamInviteScreenState extends State<_TeamInviteScreen> {
  bool _busy = false;

  Future<void> _respond(String answer) async {
    if (_busy) return;
    final invite = widget.invite;
    if (invite != null) {
      setState(() => _busy = true);
      try {
        await widget.appState.api.respondTeamInvite(
          inviteId: invite.inviteId,
          status: answer,
        );
        await widget.appState.refreshTeams();
        if (!mounted) return;
        showAppSnackBar(
          context,
          answer == 'ACCEPTED' ? '초대를 수락했어요. 결과는 알림으로 알려드려요.' : '초대를 거절했어요.',
        );
        Navigator.pop(context);
      } on ApiException catch (e) {
        if (mounted) showAppSnackBar(context, e.message, isError: true);
      } finally {
        if (mounted) setState(() => _busy = false);
      }
      return;
    }
    _teamInviteAnswer = answer;
    showAppSnackBar(
      context,
      answer == 'ACCEPTED' ? '초대를 수락했어요. 결과는 알림으로 알려드려요.' : '초대를 거절했어요.',
    );
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final invite = widget.invite;
    final answered = invite != null
        ? invite.status != 'PENDING'
        : _teamInviteAnswer != null;
    final teamTitle = invite != null
        ? (invite.teamKeywords.isNotEmpty
              ? invite.teamKeywords.first
              : '프로젝트 팀')
        : '캠퍼스 서비스 팀';
    final inviterName = invite?.inviterName ?? '캠퍼스메이커';
    final countText = invite != null
        ? '현재 ${invite.memberCount} / ${invite.capacity}명${invite.vacantRoles.isNotEmpty ? ' · 필요한 역할 ${invite.vacantRoles.join(', ')}' : ''}'
        : '현재 3 / 4명 · 필요한 역할 디자인';
    return P1FlowPage(
      title: '팀 초대',
      bottom: P1PrimaryButton(
        label: _busy ? '처리 중…' : '초대 수락하기',
        onTap: (answered || _busy) ? null : () => _respond('ACCEPTED'),
      ),
      children: [
        P1InfoCard(
          title: '$teamTitle에서 초대했어요',
          body: '초대한 팀원 · $inviterName\n$countText',
        ),
        const P1InfoCard(
          title: '초대를 수락하면',
          body: '기존 팀원 전원이 수락한 뒤 팀에 합류해요.\n결과는 알림으로 알려드려요.',
        ),
        P1OutlineButton(
          label: '거절',
          onTap: (answered || _busy) ? null : () => _respond('REJECTED'),
        ),
      ],
    );
  }
}
