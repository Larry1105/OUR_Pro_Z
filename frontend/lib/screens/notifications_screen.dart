import 'package:material_ui/material_ui.dart';

import '../models/api_models.dart';
import '../models/demo_models.dart';
import 'community_screen.dart';
import '../state/app_state.dart';
import '../state/demo_ui_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common_widgets.dart';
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
  static const _icons = [
    Icons.home_outlined,
    Icons.people_outline,
    Icons.chat_outlined,
    Icons.event_available_outlined,
    Icons.person_outline,
  ];
  static const _tabs = ['홈', '매칭', '커뮤니티', '캘린더', '마이페이지'];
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
                    '${item.category == 'COMMUNITY' ? '커뮤니티' : '매칭'} · ${item.timeLabel}',
                unread: !item.isRead,
                onTap: () => _openLocal(item),
              ),
            ),
      ];

      return Scaffold(
        body: SafeArea(
          child: Column(
            children: [
              FigmaSubPageHeader(
                title: '알림',
                trailing: TextButton(
                  onPressed: () {
                    _read.mark(server.map((item) => item.notificationId));
                    _demo.markAllLocalNotificationsRead();
                  },
                  child: const Text('모두 읽음', style: _muted),
                ),
              ),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: _refresh,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(20, 36, 20, 16),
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
                      if (_error != null)
                        ErrorBanner(
                          message: _error!,
                          onDismiss: () => setState(() => _error = null),
                        ),
                      for (final isToday in [true, false])
                        if (cards.any((card) => card.$1 == isToday)) ...[
                          Text(
                            isToday ? '오늘' : '이전 알림',
                            style: const TextStyle(
                              fontSize: 13,
                              color: AppColors.textSecondary,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 12),
                          for (final card in cards.where(
                            (card) => card.$1 == isToday,
                          )) ...[card.$2, const SizedBox(height: 14)],
                        ],
                      if (cards.isEmpty)
                        const FigmaMutedBox(child: Text('도착한 알림이 없어요.'))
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
        ),
        bottomNavigationBar: widget.onSelectTab == null
            ? null
            : SafeArea(
                top: false,
                child: DecoratedBox(
                  decoration: const BoxDecoration(
                    border: Border(top: BorderSide(color: AppColors.border)),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(12, 9, 12, 9),
                    child: Row(
                      children: [
                        for (final (index, label) in _tabs.indexed)
                          Expanded(
                            child: InkWell(
                              onTap: () => _selectTab(index),
                              child: Container(
                                height: 50,
                                decoration: BoxDecoration(
                                  color: index == 0
                                      ? AppColors.surfaceSelected
                                      : Colors.transparent,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(
                                      _icons[index],
                                      size: 22,
                                      color: index == 0
                                          ? AppColors.primary
                                          : AppColors.textSecondary,
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      label,
                                      style: const TextStyle(fontSize: 10),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
      );
    },
  );

  Widget _serverCard(AppNotificationItem item, DateTime now) {
    final (title, body) = switch (item.kind) {
      'PROPOSAL_CREATED' => ('팀 추천이 도착했어요', '팀원 프로필을 확인하고 24시간 안에 참여를 정해 주세요.'),
      'TEAM_CONFIRMED' => ('함께할 팀이 확정됐어요', '팀 채팅에서 대화를 시작해 보세요.'),
      'PROPOSAL_REJECTED' => ('팀 참여가 마감됐어요', '참여 결과를 확인해 주세요.'),
      'PROPOSAL_EXPIRED' => ('수락 기한이 지났어요', '팀 추천의 응답이 마감됐어요.'),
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
      metadata: '매칭 · $time',
      unread: !_read.ids.contains(item.notificationId),
      onTap: () => _openServer(item),
    );
  }
}

const _muted = TextStyle(
  fontSize: 12,
  color: AppColors.textSecondary,
  height: 1.5,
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
    radius: 4,
    color: active ? AppColors.surfaceSelected : AppColors.surfaceMuted,
    borderColor: active ? AppColors.primary : Colors.transparent,
    padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 6),
    child: Text(
      label,
      style: TextStyle(
        fontSize: 11,
        fontWeight: active ? FontWeight.w700 : FontWeight.w400,
        color: active ? AppColors.primary : AppColors.textSecondary,
      ),
    ),
  );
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
  Widget build(BuildContext context) => FigmaCard(
    onTap: onTap,
    color: unread ? AppColors.surfaceMuted : AppColors.surface,
    padding: const EdgeInsets.all(14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                metadata,
                style: const TextStyle(
                  fontSize: 11,
                  color: AppColors.textSecondary,
                ),
              ),
            ),
            if (unread)
              const Icon(Icons.circle, size: 6, color: AppColors.primary),
          ],
        ),
        const SizedBox(height: 8),
        Text(
          title,
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 6),
        Text(body, style: _muted),
      ],
    ),
  );
}
