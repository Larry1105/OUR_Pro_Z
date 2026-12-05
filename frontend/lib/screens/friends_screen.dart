import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';

import '../core/api_exception.dart';
import '../core/formatters.dart';
import '../models/api_models.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common_widgets.dart';

/// 친구 관리 화면 (흑·백 와이어프레임 일관 스타일)
class FriendsScreen extends StatefulWidget {
  const FriendsScreen({super.key, required this.appState});

  final AppState appState;

  @override
  State<FriendsScreen> createState() => _FriendsScreenState();
}

class _FriendsScreenState extends State<FriendsScreen> {
  final _codeController = TextEditingController();
  PublicUserProfile? _foundUser;
  bool _searching = false;
  bool _sending = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      widget.appState.refreshFriendships();
    });
  }

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  Future<void> _search() async {
    final code = _codeController.text.trim();
    if (code.isEmpty) {
      setState(() => _error = '친구 코드를 입력해 주세요.');
      return;
    }
    setState(() {
      _searching = true;
      _error = null;
      _foundUser = null;
    });
    try {
      final user = await widget.appState.searchFriendCode(code);
      if (!mounted) return;
      setState(() => _foundUser = user);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _searching = false);
    }
  }

  Future<void> _sendRequest(PublicUserProfile target) async {
    if (_sending) return;
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      final res = await widget.appState.sendFriendRequest(target.userId);
      if (!mounted) return;
      showAppSnackBar(
        context,
        '${target.name}님과의 친구 요청 상태: ${statusLabel(res.status)}',
      );
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _respond(String senderUserId, String status) async {
    try {
      final res = await widget.appState.respondFriendRequest(
        otherUserId: senderUserId,
        status: status,
      );
      if (!mounted) return;
      showAppSnackBar(context, '친구 요청을 ${statusLabel(res.status)} 처리했습니다.');
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.message);
      if (e.isConflict) {
        await widget.appState.refreshFriendships();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.appState,
      builder: (context, _) {
        final me = widget.appState.me;
        if (me == null) return const SizedBox.shrink();

        final all = widget.appState.friendships;
        final incoming =
            all.where((f) => f.isIncomingPending(me.userId)).toList();
        final outgoing =
            all.where((f) => f.isOutgoingPending(me.userId)).toList();
        final accepted = all.where((f) => f.status == 'ACCEPTED').toList();
        final rejected = all.where((f) => f.status == 'REJECTED').toList();

        return Scaffold(
          appBar: AppBar(
            title: const Text('친구 관리'),
            actions: [
              IconButton(
                key: const Key('friends-refresh-button'),
                icon: const Icon(Icons.refresh, size: 20),
                onPressed: () => widget.appState.refreshFriendships(),
              ),
            ],
          ),
          body: RefreshIndicator(
            onRefresh: () => widget.appState.refreshFriendships(),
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
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              '내 친구 코드',
                              style: TextStyle(
                                fontSize: 11,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            const SizedBox(height: 2),
                            SelectableText(
                              me.friendCode,
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ],
                        ),
                      ),
                      OutlinedButton(
                        onPressed: () {
                          Clipboard.setData(ClipboardData(text: me.friendCode));
                          showAppSnackBar(context, '내 친구 코드를 복사했습니다.');
                        },
                        child: const Text('복사'),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                if (_error != null) ...[
                  ErrorBanner(
                    message: _error!,
                    onDismiss: () => setState(() => _error = null),
                  ),
                  const SizedBox(height: 12),
                ],

                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const SectionHeader(
                          title: '친구 코드로 사용자 찾기',
                          subtitle: '친구가 되어야 매칭 파티에 초대할 수 있습니다.',
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            Expanded(
                              child: TextField(
                                key: const Key('friend-code-input'),
                                controller: _codeController,
                                decoration: const InputDecoration(
                                  hintText: '친구 코드 입력 (예: dalrigi02)',
                                  isDense: true,
                                ),
                                onSubmitted: (_) => _search(),
                              ),
                            ),
                            const SizedBox(width: 8),
                            FilledButton(
                              key: const Key('friend-search-button'),
                              onPressed: _searching ? null : _search,
                              child: _searching
                                  ? const SizedBox(
                                      width: 16,
                                      height: 16,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Text('검색'),
                            ),
                          ],
                        ),
                        if (_foundUser != null) ...[
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: AppColors.surfaceMuted,
                              borderRadius: BorderRadius.circular(8),
                              border: Border.all(color: AppColors.borderLight),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '${_foundUser!.name} (${_foundUser!.friendCode})',
                                        style: const TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      Text(
                                        'ID: ${formatShortId(_foundUser!.userId)}',
                                        style: const TextStyle(
                                          fontSize: 11,
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                FilledButton(
                                  key: const Key('friend-send-request-button'),
                                  onPressed: _sending
                                      ? null
                                      : () => _sendRequest(_foundUser!),
                                  child: const Text('친구 요청'),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                SectionHeader(title: '받은 친구 요청 (${incoming.length})'),
                const SizedBox(height: 8),
                if (incoming.isEmpty)
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(16),
                      child: Text(
                        '받은 친구 요청이 없습니다.',
                        style: TextStyle(
                          fontSize: 13,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                  ),
                for (final f in incoming) ...[
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  '보낸 사람: ${widget.appState.displayNameForUser(f.requesterUserId)}',
                                  style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              StatusPill.fromStatus(f.status),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '받는 사람: ${me.name} (나) · ${formatDateTime(f.requestedAt)}',
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton(
                                  key: Key('friend-reject-${f.requesterUserId}'),
                                  onPressed: () =>
                                      _respond(f.requesterUserId, 'REJECTED'),
                                  child: const Text('거절'),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: FilledButton(
                                  key: Key('friend-accept-${f.requesterUserId}'),
                                  onPressed: () =>
                                      _respond(f.requesterUserId, 'ACCEPTED'),
                                  child: const Text('수락'),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
                const SizedBox(height: 14),

                SectionHeader(title: '수락된 친구 (${accepted.length})'),
                const SizedBox(height: 8),
                if (accepted.isEmpty)
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(16),
                      child: Text(
                        '아직 수락된 친구가 없습니다.',
                        style: TextStyle(
                          fontSize: 13,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                  ),
                for (final f in accepted) ...[
                  Card(
                    child: ListTile(
                      title: Text(
                        widget.appState.displayNameForUser(
                          f.otherUserId(me.userId),
                        ),
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      subtitle: Text(
                        '보낸 사람: ${f.requesterUserId == me.userId ? "나" : formatShortId(f.requesterUserId)} · ${formatDateTime(f.updatedAt)}',
                        style: const TextStyle(fontSize: 12),
                      ),
                      trailing: StatusPill.fromStatus(f.status),
                    ),
                  ),
                  const SizedBox(height: 8),
                ],
                if (outgoing.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  SectionHeader(title: '보낸 친구 요청 (${outgoing.length})'),
                  const SizedBox(height: 8),
                  for (final f in outgoing) ...[
                    Card(
                      child: ListTile(
                        title: Text(
                          '받는 사람: ${widget.appState.displayNameForUser(f.otherUserId(me.userId))}',
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        subtitle: Text(
                          '보낸 사람: ${me.name} (나) · ${formatDateTime(f.requestedAt)}',
                          style: const TextStyle(fontSize: 12),
                        ),
                        trailing: StatusPill.fromStatus(f.status),
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                ],
                if (rejected.isNotEmpty) ...[
                  const SizedBox(height: 14),
                  SectionHeader(title: '거절된 요청 (${rejected.length})'),
                  const SizedBox(height: 8),
                  for (final f in rejected) ...[
                    Card(
                      child: ListTile(
                        title: Text(
                          widget.appState.displayNameForUser(
                            f.otherUserId(me.userId),
                          ),
                          style: const TextStyle(fontSize: 13),
                        ),
                        trailing: StatusPill.fromStatus(f.status),
                      ),
                    ),
                    const SizedBox(height: 6),
                  ],
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}
