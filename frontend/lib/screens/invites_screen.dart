import 'package:material_ui/material_ui.dart';

import '../core/api_exception.dart';
import '../core/formatters.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common_widgets.dart';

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

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      widget.appState.refreshIncomingInvites();
    });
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
                trailing: IconButton(
                  key: const Key('invites-refresh-button'),
                  icon: const Icon(
                    Icons.refresh,
                    size: 20,
                    color: AppColors.textPrimary,
                  ),
                  onPressed: () => widget.appState.refreshIncomingInvites(),
                ),
              ),
              Expanded(
                child: SafeArea(
                  top: false,
                  child: RefreshIndicator(
                    onRefresh: () => widget.appState.refreshIncomingInvites(),
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
                      children: [
                        if (_error != null) ...[
                          ErrorBanner(
                            message: _error!,
                            onDismiss: () => setState(() => _error = null),
                          ),
                          const SizedBox(height: 12),
                        ],
                        if (invites.isEmpty)
                          const FigmaCard(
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
                        for (final inv in invites) ...[
                          FigmaCard(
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
                        const SizedBox(height: 6),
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
