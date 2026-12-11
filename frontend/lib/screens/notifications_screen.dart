import 'package:material_ui/material_ui.dart';

import '../models/api_models.dart';
import '../models/demo_models.dart';
import '../state/app_state.dart';
import '../state/demo_ui_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common_widgets.dart';
import 'community_screen.dart';
import 'onboarding_screen.dart';
import 'proposal_screen.dart';
import 'teams_screen.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({
    super.key,
    required this.appState,
    this.demoState,
    this.onOpenApplications,
    this.onSelectTab,
  });

  static final _read = Expando<_ReadNotifications>();

  static _ReadNotifications _stateFor(AppState appState) =>
      _read[appState] ??= _ReadNotifications();

  static Listenable readStateFor(AppState appState) => _stateFor(appState);

  static bool hasUnread(AppState appState) => appState.notifications.any(
    (item) => !_stateFor(appState).ids.contains(item.notificationId),
  );

  final AppState appState;
  final DemoUiState? demoState;
  final VoidCallback? onOpenApplications;
  final ValueChanged<int>? onSelectTab;

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _ReadNotifications extends ChangeNotifier {
  final ids = <String>{};

  void mark(Iterable<String> notificationIds) {
    final count = ids.length;
    ids.addAll(notificationIds);
    if (ids.length != count) notifyListeners();
  }
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  static const _filters = ['전체', '매칭', '커뮤니티'];
  int _filter = 0;
  String? _error;

  DemoUiState get _demo =>
      widget.demoState ?? OnboardingScreen.demoStateFor(widget.appState);
  _ReadNotifications get _read =>
      NotificationsScreen._stateFor(widget.appState);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _refresh();
    });
  }

  Future<void> _refresh() async {
    try {
      await widget.appState.refreshNotifications();
      if (mounted && _error != null) setState(() => _error = null);
    } catch (_) {
      if (mounted) setState(() => _error = '알림을 새로 고칠 수 없어요.');
    }
  }

  void _selectTab(int index) {
    if (widget.onSelectTab == null) return;
    Navigator.popUntil(context, (route) => route.isFirst);
    widget.onSelectTab!(index);
  }

  void _openServer(AppNotificationItem item) {
    _read.mark([item.notificationId]);
    final Widget screen = switch (item) {
      AppNotificationItem(teamId: final teamId?) => TeamDetailScreen(
        appState: widget.appState,
        teamId: teamId,
        demoState: _demo,
      ),
      _ => ProposalScreen(
        appState: widget.appState,
        proposalId: item.proposalId,
        demoState: _demo,
        onSelectTab: widget.onSelectTab,
      ),
    };
    Navigator.push(context, MaterialPageRoute(builder: (_) => screen));
  }

  void _openLocal(LocalNotificationItem item) {
    final demo = _demo;
    demo.markLocalNotificationRead(item.id);
    switch (item.actionType) {
      case 'VACANCY':
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => VacancyDecisionScreen(
              appState: widget.appState,
              demoState: demo,
              onSelectTab: widget.onSelectTab,
            ),
          ),
        );
      case 'APPLICATIONS':
        if (widget.onOpenApplications case final open?) {
          open();
        } else {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => ReceivedApplicationsScreen(demoState: demo),
            ),
          );
        }
      case 'COMMUNITY':
        _selectTab(2);
      case 'PROPOSAL':
        final proposalId = widget.appState.activeRequest?.proposalId;
        if (proposalId != null && item.id != 'notification-expired') {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => ProposalScreen(
                appState: widget.appState,
                proposalId: proposalId,
                demoState: demo,
                onSelectTab: widget.onSelectTab,
              ),
            ),
          );
        } else {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) =>
                  TeamsScreen(appState: widget.appState, demoState: demo),
            ),
          );
        }
      case 'MATCHING':
        _selectTab(1);
    }
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: Listenable.merge([widget.appState, _demo, _read]),
    builder: (context, _) {
      final server = widget.appState.notifications;
      final local = _demo.localNotifications;
      final now = DateTime.now();
      bool today(DateTime time) => DateUtils.isSameDay(time.toLocal(), now);

      final demoItems = [...local];
      final recommendation = demoItems.indexWhere(
        (item) => item.id == 'notification-proposal',
      );
      if (recommendation >= 2) {
        demoItems.insert(1, demoItems.removeAt(recommendation));
      }
      final cards = <(bool, Widget)>[
        if (_filter != 2)
          for (final item in server)
            (today(item.createdAt), _serverCard(item, now)),
        for (final item in demoItems)
          if (_filter == 0 ||
              (_filter == 1 && item.category == 'MATCHING') ||
              (_filter == 2 && item.category == 'COMMUNITY'))
            (
              item.timeLabel != '어제' && !item.timeLabel.endsWith('일 전'),
              _NoticeCard(
                title: item.title,
                body: item.body,
                metadata:
                    '${item.category == 'COMMUNITY' ? '커뮤니티' : '매칭'}  ·  ${item.timeLabel}',
                unread: !item.isRead,
                onTap: () => _openLocal(item),
              ),
            ),
      ];

      final hasTabBar = widget.onSelectTab != null;
      final bottomPadding = hasTabBar
          ? MediaQuery.paddingOf(context).bottom +
                IosChromeMetrics.glassTabBarClearance
          : MediaQuery.paddingOf(context).bottom + 20;

      return Scaffold(
        backgroundColor: AppColors.background,
        body: Stack(
          children: [
            Column(
              children: [
                FigmaSubPageHeader(
                  title: '알림',
                  trailing: TextButton(
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.textSecondary,
                      padding: const EdgeInsets.symmetric(horizontal: 6),
                      textStyle: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                    onPressed: () {
                      _read.mark(server.map((item) => item.notificationId));
                      _demo.markAllLocalNotificationsRead();
                    },
                    child: const Text('모두 읽음'),
                  ),
                ),
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: _refresh,
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: EdgeInsets.fromLTRB(20, 12, 20, bottomPadding),
                      children: [
                        Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            for (final (index, label) in _filters.indexed)
                              _Filter(
                                label: label,
                                active: index == _filter,
                                onTap: () => setState(() => _filter = index),
                              ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        if (_error != null) ...[
                          ErrorBanner(
                            message: _error!,
                            onDismiss: () => setState(() => _error = null),
                          ),
                          const SizedBox(height: 14),
                        ],
                        for (final isToday in [true, false])
                          if (cards.any((card) => card.$1 == isToday)) ...[
                            Text(
                              isToday ? '오늘' : '어제',
                              style: const TextStyle(
                                fontSize: 13,
                                height: 18 / 13,
                                color: AppColors.textSecondary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 14),
                            for (final card in cards.where(
                              (card) => card.$1 == isToday,
                            )) ...[card.$2, const SizedBox(height: 14)],
                          ],
                        if (cards.isEmpty)
                          const FigmaCard(
                            padding: EdgeInsets.all(16),
                            child: Text(
                              '도착한 알림이 없어요.',
                              style: _muted,
                            ),
                          )
                        else
                          const Text(
                            '알림 받을 분야와 관심사는 마이페이지 › 설정에서 바꿀 수 있어요.',
                            style: _muted,
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            if (hasTabBar)
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: IosGlassTabBar(
                  selectedIndex: 0,
                  onSelectTab: _selectTab,
                ),
              ),
          ],
        ),
      );
    },
  );

  Widget _serverCard(AppNotificationItem item, DateTime now) {
    final (title, body) = switch (item.kind) {
      'PROPOSAL_CREATED' => ('팀 추천이 도착했어요', '팀원 프로필을 확인하고 24시간 안에 참여를 정해 주세요.'),
      'TEAM_CONFIRMED' => ('함께할 팀이 확정됐어요', '팀 채팅에서 대화를 시작해 보세요.'),
      'PROPOSAL_REJECTED' => ('팀 참여가 마감됐어요', '참여 결과를 확인해 주세요.'),
      'PROPOSAL_EXPIRED' => (
        '수락 기한이 지났어요',
        '24시간 안에 확정하지 않아 매칭이 취소됐어요. ⚠ 불이익이 있어요.',
      ),
      _ => ('팀 매칭에 새 소식이 있어요', '참여 상태를 확인해 보세요.'),
    };
    final elapsed = now.difference(item.createdAt);
    final time = elapsed.inMinutes < 1
        ? '방금'
        : elapsed.inHours < 1
        ? '${elapsed.inMinutes}분 전'
        : elapsed.inDays < 1
        ? '${elapsed.inHours}시간 전'
        : elapsed.inDays == 1
        ? '어제'
        : '${elapsed.inDays}일 전';
    return _NoticeCard(
      key: Key('notification-${item.notificationId}'),
      title: title,
      body: body,
      metadata: '매칭  ·  $time',
      unread: !_read.ids.contains(item.notificationId),
      onTap: () => _openServer(item),
    );
  }
}

const _muted = TextStyle(
  fontSize: 12,
  color: AppColors.textSecondary,
  height: 18 / 12,
);

class _Filter extends StatelessWidget {
  const _Filter({
    required this.label,
    required this.active,
    required this.onTap,
  });

  final String label;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => FigmaCard(
    onTap: onTap,
    elevated: false,
    radius: active ? 15.5 : 4,
    color: active ? AppColors.lavenderTag : AppColors.surfaceMuted,
    borderColor: active ? AppColors.borderLavender : Colors.transparent,
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
    child: Text(
      label,
      style: TextStyle(
        fontSize: 11,
        height: 17 / 11,
        fontWeight: active ? FontWeight.w700 : FontWeight.w400,
        color: active ? AppColors.textPrimary : AppColors.textSecondary,
      ),
    ),
  );
}

(String, Color) _noticeTileStyle(String title, String body) {
  final text = '$title $body';
  if (title.contains('부족') || title.contains('접수')) {
    return ('assets/icons/tile_sparkle.svg', AppColors.tileLavenderBg);
  }
  if (text.contains('결원') ||
      text.contains('불이익') ||
      text.contains('반려') ||
      text.contains('만료') ||
      title.contains('기한이 지났') ||
      title.contains('마감됐')) {
    return ('assets/icons/tile_flame.svg', AppColors.tileCoralBg);
  }
  if (title.contains('추천') ||
      title.contains('확정') ||
      title.contains('수락')) {
    return ('assets/icons/tile_check.svg', AppColors.tileMintBg);
  }
  if (text.contains('지원서')) {
    return ('assets/icons/tile_doc_blue.svg', AppColors.tileBlueBg);
  }
  if (text.contains('구인글') || text.contains('모집') || text.contains('댓글')) {
    return ('assets/icons/tile_mega_amber.svg', AppColors.tileAmberBg);
  }
  return ('assets/icons/tile_sparkle.svg', AppColors.tileLavenderBg);
}

class _NoticeCard extends StatelessWidget {
  const _NoticeCard({
    super.key,
    required this.title,
    required this.body,
    required this.metadata,
    required this.unread,
    required this.onTap,
  });

  final String title;
  final String body;
  final String metadata;
  final bool unread;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    const warningToken = '⚠ 불이익이 있어요.';
    final warningIndex = body.indexOf(warningToken);
    final (tileAsset, tileBg) = _noticeTileStyle(title, body);
    return FigmaCard(
      onTap: onTap,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              FigmaIconTile(
                assetPath: tileAsset,
                backgroundColor: tileBg,
                size: 24,
                radius: 8,
                iconSize: 14,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  metadata,
                  style: const TextStyle(
                    fontSize: 11,
                    height: 17 / 11,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
              if (unread)
                Container(
                  width: 6,
                  height: 6,
                  decoration: const BoxDecoration(
                    color: AppColors.coralAccent,
                    shape: BoxShape.circle,
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            title,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              height: 23 / 15,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          if (warningIndex >= 0)
            Text.rich(
              TextSpan(
                style: _muted,
                children: [
                  TextSpan(text: body.substring(0, warningIndex)),
                  TextSpan(
                    text: body.substring(warningIndex),
                    style: const TextStyle(color: Color(0xFFD93A3A)),
                  ),
                ],
              ),
            )
          else
            Text(body, style: _muted),
        ],
      ),
    );
  }
}
