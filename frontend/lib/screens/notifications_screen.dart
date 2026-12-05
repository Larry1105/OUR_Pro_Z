import 'package:material_ui/material_ui.dart';

import '../core/formatters.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import 'friends_screen.dart';
import 'invites_screen.dart';
import 'proposal_screen.dart';
import 'teams_screen.dart';

/// Figma 12-A 알림 화면 (흑·백 와이어프레임 기준)
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key, required this.appState});

  final AppState appState;

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      widget.appState.refreshNotifications();
      widget.appState.refreshFriendships();
      widget.appState.refreshIncomingInvites();
    });
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.appState,
      builder: (context, _) {
        final items = widget.appState.notifications;
        final pendingFriends = widget.appState.pendingIncomingFriendsCount;
        final pendingInvites = widget.appState.pendingIncomingInvitesCount;

        return Scaffold(
          appBar: AppBar(
            title: const Text('알림'),
            actions: [
              IconButton(
                key: const Key('notifications-refresh-button'),
                icon: const Icon(Icons.refresh, size: 20),
                onPressed: () => widget.appState.refreshNotifications(),
              ),
            ],
          ),
          body: RefreshIndicator(
            onRefresh: () async {
              await Future.wait([
                widget.appState.refreshNotifications(),
                widget.appState.refreshFriendships(),
                widget.appState.refreshIncomingInvites(),
              ]);
            },
            child: ListView(
              padding: const EdgeInsets.all(18),
              children: [
                if (pendingFriends > 0 || pendingInvites > 0) ...[
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceMuted,
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          '응답이 필요한 요청',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 8),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            if (pendingFriends > 0)
                              OutlinedButton(
                                onPressed: () => Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) =>
                                        FriendsScreen(appState: widget.appState),
                                  ),
                                ),
                                child: Text('받은 친구 요청 $pendingFriends건'),
                              ),
                            if (pendingInvites > 0)
                              OutlinedButton(
                                onPressed: () => Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) =>
                                        InvitesScreen(appState: widget.appState),
                                  ),
                                ),
                                child: Text('받은 파티 초대 $pendingInvites건'),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                ],
                if (items.isEmpty)
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Text(
                        '도착한 알림이 없습니다.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppColors.textSecondary),
                      ),
                    ),
                  ),
                for (final item in items) ...[
                  Card(
                    child: ListTile(
                      key: Key('notification-${item.notificationId}'),
                      title: Text(
                        notificationTitle(item.kind),
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      subtitle: Text(
                        '${item.kind} · ${formatDateTime(item.createdAt)}${item.teamId != null ? "\nteam_id: ${item.teamId}" : "\nproposal_id: ${item.proposalId}"}',
                        style: const TextStyle(
                          fontSize: 11,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      isThreeLine: true,
                      trailing: const Icon(Icons.chevron_right, size: 18),
                      onTap: () {
                        if (item.kind == 'TEAM_CONFIRMED' &&
                            item.teamId != null) {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => TeamDetailScreen(
                                appState: widget.appState,
                                teamId: item.teamId!,
                              ),
                            ),
                          );
                        } else {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => ProposalScreen(
                                appState: widget.appState,
                                proposalId: item.proposalId,
                              ),
                            ),
                          );
                        }
                      },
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
