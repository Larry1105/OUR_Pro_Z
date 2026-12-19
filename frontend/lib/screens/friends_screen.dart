import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/api_exception.dart';
import '../core/formatters.dart';
import '../models/api_models.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common_widgets.dart';

/// 친구 관리 화면 (iOS 글라스 디자인 시스템 통일)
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
        final incoming = all
            .where((f) => f.isIncomingPending(me.userId))
            .toList();
        final outgoing = all
            .where((f) => f.isOutgoingPending(me.userId))
            .toList();
        final accepted = all.where((f) => f.status == 'ACCEPTED').toList();
        final rejected = all.where((f) => f.status == 'REJECTED').toList();

        return Scaffold(
          backgroundColor: AppColors.background,
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              FigmaSubPageHeader(
                title: '친구 관리',
                // App-only refresh action, restyled as a 12px text link
                // (no Material icon).
                trailing: InkWell(
                  key: const Key('friends-refresh-button'),
                  onTap: () => widget.appState.refreshFriendships(),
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
                    onRefresh: () => widget.appState.refreshFriendships(),
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.fromLTRB(24, 12, 24, 12),
                      children: [
                        FigmaCard(
                          elevated: false,
                          radius: 20,
                          borderColor: AppColors.p1CardBorder,
                          padding: const EdgeInsets.all(14),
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
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.textPrimary,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Material(
                                color: AppColors.lavenderTag,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(
                                    AppRadii.pill,
                                  ),
                                  side: const BorderSide(
                                    color: AppColors.borderLavender,
                                  ),
                                ),
                                clipBehavior: Clip.antiAlias,
                                child: InkWell(
                                  onTap: () {
                                    Clipboard.setData(
                                      ClipboardData(text: me.friendCode),
                                    );
                                    showAppSnackBar(
                                      context,
                                      '내 친구 코드를 복사했습니다.',
                                    );
                                  },
                                  child: const Padding(
                                    padding: EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 8,
                                    ),
                                    child: Text(
                                      '복사',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w700,
                                        color: AppColors.accent,
                                      ),
                                    ),
                                  ),
                                ),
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

                        FigmaCard(
                          elevated: false,
                          radius: 20,
                          borderColor: AppColors.p1CardBorder,
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              const SectionHeader(
                                title: '친구 코드로 사용자 찾기',
                                subtitle: '친구가 되어야 매칭 파티에 초대할 수 있습니다.',
                              ),
                              const SizedBox(height: 12),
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
                                    style: FilledButton.styleFrom(
                                      minimumSize: const Size(64, 46),
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 16,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(
                                          AppRadii.button,
                                        ),
                                      ),
                                    ),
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
                                    color: AppColors.lavenderBanner,
                                    borderRadius: BorderRadius.circular(
                                      AppRadii.control,
                                    ),
                                    border: Border.all(
                                      color: AppColors.borderLavender,
                                    ),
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
                                                color: AppColors.textPrimary,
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
                                        key: const Key(
                                          'friend-send-request-button',
                                        ),
                                        style: FilledButton.styleFrom(
                                          minimumSize: const Size(0, 38),
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 14,
                                          ),
                                          shape: RoundedRectangleBorder(
                                            borderRadius: BorderRadius.circular(
                                              AppRadii.button,
                                            ),
                                          ),
                                        ),
                                        onPressed: _sending
                                            ? null
                                            : () => _sendRequest(_foundUser!),
                                        child: const Text(
                                          '친구 요청',
                                          style: TextStyle(fontSize: 13),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(height: 18),

                        SectionHeader(title: '받은 친구 요청 (${incoming.length})'),
                        const SizedBox(height: 10),
                        if (incoming.isEmpty) ...[
                          const FigmaCard(
                            elevated: false,
                            radius: 20,
                            borderColor: AppColors.p1CardBorder,
                            padding: EdgeInsets.all(16),
                            child: Text(
                              '받은 친구 요청이 없습니다.',
                              style: TextStyle(
                                fontSize: 13,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                        ],
                        for (final f in incoming) ...[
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
                                        '보낸 사람: ${widget.appState.displayNameForUser(f.requesterUserId)}',
                                        style: const TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.textPrimary,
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
                                const SizedBox(height: 12),
                                Row(
                                  children: [
                                    Expanded(
                                      child: OutlinedButton(
                                        key: Key(
                                          'friend-reject-${f.requesterUserId}',
                                        ),
                                        onPressed: () => _respond(
                                          f.requesterUserId,
                                          'REJECTED',
                                        ),
                                        child: const Text('거절'),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: FilledButton(
                                        key: Key(
                                          'friend-accept-${f.requesterUserId}',
                                        ),
                                        onPressed: () => _respond(
                                          f.requesterUserId,
                                          'ACCEPTED',
                                        ),
                                        child: const Text('수락'),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 10),
                        ],
                        const SizedBox(height: 16),

                        SectionHeader(title: '수락된 친구 (${accepted.length})'),
                        const SizedBox(height: 10),
                        if (accepted.isEmpty) ...[
                          const FigmaCard(
                            elevated: false,
                            radius: 20,
                            borderColor: AppColors.p1CardBorder,
                            padding: EdgeInsets.all(16),
                            child: Text(
                              '아직 수락된 친구가 없습니다.',
                              style: TextStyle(
                                fontSize: 13,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                        ],
                        for (final f in accepted) ...[
                          FigmaCard(
                            elevated: false,
                            radius: 20,
                            borderColor: AppColors.p1CardBorder,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        widget.appState.displayNameForUser(
                                          f.otherUserId(me.userId),
                                        ),
                                        style: const TextStyle(
                                          fontSize: 14,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.textPrimary,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        '보낸 사람: ${f.requesterUserId == me.userId ? "나" : formatShortId(f.requesterUserId)} · ${formatDateTime(f.updatedAt)}',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                StatusPill.fromStatus(f.status),
                              ],
                            ),
                          ),
                          const SizedBox(height: 10),
                        ],
                        if (outgoing.isNotEmpty) ...[
                          const SizedBox(height: 16),
                          SectionHeader(title: '보낸 친구 요청 (${outgoing.length})'),
                          const SizedBox(height: 10),
                          for (final f in outgoing) ...[
                            FigmaCard(
                              elevated: false,
                              radius: 20,
                              borderColor: AppColors.p1CardBorder,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 12,
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          '받는 사람: ${widget.appState.displayNameForUser(f.otherUserId(me.userId))}',
                                          style: const TextStyle(
                                            fontSize: 14,
                                            fontWeight: FontWeight.w600,
                                            color: AppColors.textPrimary,
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          '보낸 사람: ${me.name} (나) · ${formatDateTime(f.requestedAt)}',
                                          style: const TextStyle(
                                            fontSize: 12,
                                            color: AppColors.textSecondary,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  StatusPill.fromStatus(f.status),
                                ],
                              ),
                            ),
                            const SizedBox(height: 10),
                          ],
                        ],
                        if (rejected.isNotEmpty) ...[
                          const SizedBox(height: 16),
                          SectionHeader(title: '거절된 요청 (${rejected.length})'),
                          const SizedBox(height: 10),
                          for (final f in rejected) ...[
                            FigmaCard(
                              elevated: false,
                              radius: 20,
                              borderColor: AppColors.p1CardBorder,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 12,
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      widget.appState.displayNameForUser(
                                        f.otherUserId(me.userId),
                                      ),
                                      style: const TextStyle(
                                        fontSize: 13,
                                        color: AppColors.textPrimary,
                                      ),
                                    ),
                                  ),
                                  StatusPill.fromStatus(f.status),
                                ],
                              ),
                            ),
                            const SizedBox(height: 8),
                          ],
                        ],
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
