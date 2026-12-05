import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/api_exception.dart';
import '../core/formatters.dart';
import '../models/api_models.dart';
import '../theme/app_theme.dart';
import 'common_widgets.dart';

class Conversation extends StatefulWidget {
  const Conversation({
    super.key,
    required this.loadMessages,
    required this.sendMessage,
    required this.myUserId,
    this.enabled = true,
    this.onClosed,
  });

  final Future<List<ChatMessage>> Function({String? after, int? limit})
  loadMessages;
  final Future<ChatMessage> Function(String content) sendMessage;
  final String? myUserId;
  final bool enabled;
  final VoidCallback? onClosed;

  @override
  State<Conversation> createState() => _ConversationState();
}

class _ConversationState extends State<Conversation> {
  static const _pageSize = 200;
  static final _fraction = RegExp(r'\.([0-9]+)');
  final _input = TextEditingController();
  final _messages = <String, ChatMessage>{};
  Timer? _poll;
  String? _after;
  String? _loadError;
  bool _loading = false;
  bool _hasLoaded = false;
  bool _sending = false;
  bool _closed = false;

  bool get _active => widget.enabled && !_closed;

  @override
  void initState() {
    super.initState();
    _load();
    _schedulePolling();
  }

  @override
  void didUpdateWidget(covariant Conversation oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.enabled != widget.enabled) {
      _schedulePolling();
      _load();
    }
  }

  void _schedulePolling() {
    _poll?.cancel();
    if (_active) {
      _poll = Timer.periodic(const Duration(seconds: 3), (_) => _load());
    }
  }

  @override
  void dispose() {
    _poll?.cancel();
    _input.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (_loading) return;
    setState(() => _loading = true);
    try {
      while (mounted) {
        final page = await widget.loadMessages(after: _after, limit: _pageSize);
        if (!mounted) return;
        setState(() {
          _loadError = null;
          _hasLoaded = true;
          for (final message in page) {
            _messages[message.messageId] = message;
          }
        });
        if (page.isEmpty || page.last.cursor == _after) break;
        _after = page.last.cursor;
        if (page.length < _pageSize) break;
      }
    } on ApiException catch (e) {
      if (mounted) setState(() => _loadError = e.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _send() async {
    final draft = _input.text;
    final content = draft.trim();
    if (!_active || _sending || content.isEmpty) return;
    setState(() => _sending = true);
    try {
      final message = await widget.sendMessage(content);
      if (!mounted) return;
      setState(() => _messages[message.messageId] = message);
      if (_input.text == draft) _input.clear();
      // Advance the cursor only from GET pages so intervening messages are fetched.
      await _load();
    } on ApiException catch (e) {
      if (!mounted) return;
      if (e.isConflict && widget.onClosed != null) {
        setState(() => _closed = true);
        _schedulePolling();
        widget.onClosed!();
      } else {
        showAppSnackBar(context, e.message, isError: true);
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  String _fractionalSeconds(ChatMessage message) =>
      (_fraction.firstMatch(message.cursor)?.group(1) ?? '').padRight(6, '0');

  @override
  Widget build(BuildContext context) {
    final messages = _messages.values.toList()
      ..sort((a, b) {
        final timeOrder = b.createdAt.compareTo(a.createdAt);
        if (timeOrder != 0) return timeOrder;
        final fractionOrder = _fractionalSeconds(b)
            .compareTo(_fractionalSeconds(a));
        return fractionOrder == 0
            ? b.messageId.compareTo(a.messageId)
            : fractionOrder;
      });
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_loadError case final error?)
          ErrorBanner(message: error, onRetry: _load),
        if (messages.isNotEmpty)
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 140),
            child: ListView.builder(
              primary: false,
              shrinkWrap: true,
              reverse: true,
              itemCount: messages.length,
              itemBuilder: (context, index) {
                final message = messages[index];
                final own = message.senderUserId == widget.myUserId;
                return Align(
                  alignment: own ? Alignment.centerRight : Alignment.centerLeft,
                  child: FractionallySizedBox(
                    widthFactor: 0.88,
                    child: Card(
                      color: own ? AppColors.surfaceMuted : AppColors.surface,
                      child: Padding(
                        padding: const EdgeInsets.all(8),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${message.senderName} · ${formatDateTime(message.createdAt)}',
                              style: const TextStyle(
                                fontSize: 11,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            Text(message.content),
                          ],
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
        if (messages.isEmpty && _hasLoaded && _loadError == null)
          const Padding(
            padding: EdgeInsets.only(bottom: 6),
            child: Text('아직 메시지가 없습니다.', style: TextStyle(fontSize: 12)),
          ),
        if (!_active)
          const Padding(
            padding: EdgeInsets.only(bottom: 6),
            child: Text(
              '제안이 종료되어 메시지를 보낼 수 없어요.',
              style: TextStyle(fontSize: 12),
            ),
          ),
        Row(
          children: [
            Expanded(
              child: TextField(
                controller: _input,
                enabled: _active,
                maxLength: 2000,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => _send(),
                decoration: const InputDecoration(
                  hintText: '메시지 입력',
                  isDense: true,
                  counterText: '',
                ),
              ),
            ),
            const SizedBox(width: 8),
            OutlinedButton(
              onPressed: _active && !_sending ? _send : null,
              child: const Text('보내기'),
            ),
          ],
        ),
      ],
    );
  }
}
