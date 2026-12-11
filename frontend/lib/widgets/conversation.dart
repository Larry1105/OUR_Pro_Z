import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/api_exception.dart';
import '../models/api_models.dart';
import '../models/demo_models.dart';
import '../state/demo_ui_state.dart';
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
    this.embeddedMode = false,
    this.showAttachmentButton = false,
    this.demoState,
    this.roomId,
    this.beforeDate = const [],
    this.beforeMessages = const [],
    this.afterMessages = const [],
    this.actions,
    this.initialDate,
  });

  final Future<List<ChatMessage>> Function({String? after, int? limit})
  loadMessages;
  final Future<ChatMessage> Function(String content) sendMessage;
  final String? myUserId;
  final bool enabled;
  final VoidCallback? onClosed;
  final bool embeddedMode;
  final bool showAttachmentButton;
  final DemoUiState? demoState;
  final String? roomId;
  final List<Widget> beforeDate;
  final List<Widget> beforeMessages;
  final List<Widget> afterMessages;
  final Widget? actions;
  final DateTime? initialDate;

  @override
  State<Conversation> createState() => _ConversationState();
}

class _ConversationState extends State<Conversation> {
  static const _pageSize = 200;
  static final _fraction = RegExp(r'\.([0-9]+)');
  final _input = TextEditingController();
  final _scroll = ScrollController();
  final _messages = <String, ChatMessage>{};
  static final _roomAttachmentTimes = Expando<Map<String, DateTime>>();
  final _temporaryAttachmentTimes = <String, DateTime>{};

  Map<String, DateTime> get _attachmentTimes {
    final demo = widget.demoState;
    return demo == null
        ? _temporaryAttachmentTimes
        : (_roomAttachmentTimes[demo] ??= {});
  }

  final _localAttachments = <LocalChatMessage>[];
  Timer? _poll;
  String? _after;
  String? _loadError;
  bool _loading = false;
  bool _hasLoaded = false;
  bool _sending = false;
  bool _closed = false;
  bool _showPicker = false;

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
    _scroll.dispose();
    super.dispose();
  }

  bool get _nearBottom =>
      _scroll.hasClients && _scroll.position.extentAfter < 120;

  void _scrollDown() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      _scroll.animateTo(
        _scroll.position.maxScrollExtent,
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
      );
    });
  }

  Future<void> _load() async {
    if (_loading) return;
    final atBottom = _hasLoaded && _nearBottom;
    var received = false;
    setState(() => _loading = true);
    try {
      while (mounted) {
        final page = await widget.loadMessages(after: _after, limit: _pageSize);
        if (!mounted) return;
        setState(() {
          _loadError = null;
          _hasLoaded = true;
          for (final message in page) {
            received |= !_messages.containsKey(message.messageId);
            _messages[message.messageId] = message;
          }
        });
        if (page.isEmpty || page.last.cursor == _after) break;
        _after = page.last.cursor;
        if (page.length < _pageSize) break;
      }
    } on ApiException catch (error) {
      if (mounted) setState(() => _loadError = error.message);
    } finally {
      if (mounted) {
        setState(() => _loading = false);
        if (received && atBottom) _scrollDown();
      }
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
      _scrollDown();
      // Only GET pages advance the cursor. A send response can arrive before other messages.
      await _load();
    } on ApiException catch (error) {
      if (!mounted) return;
      if (error.isConflict) {
        setState(() => _closed = true);
        _schedulePolling();
        widget.onClosed?.call();
      } else {
        showAppSnackBar(context, error.message, isError: true);
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _pickAttachment() async {
    final type = await showFigmaBottomSheet<String>(
      context: context,
      title: '이미지·파일 첨부',
      subtitle: '이미지 또는 파일을 선택해 대화에 첨부해요.',
      builder: (context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          OutlinedButton(
            onPressed: () => Navigator.pop(context, 'image'),
            child: const Text('이미지 선택 · wireframe.png'),
          ),
          const SizedBox(height: 8),
          OutlinedButton(
            onPressed: () => Navigator.pop(context, 'file'),
            child: const Text('파일 선택 · project_plan.pdf'),
          ),
          const SizedBox(height: 8),
          const Text('기기 선택창을 대신하는 예시 첨부 화면입니다.', style: _muted),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('취소'),
          ),
        ],
      ),
    );
    if (!mounted || type == null || !_active) return;
    final name = type == 'image' ? 'wireframe.png' : 'project_plan.pdf';
    final now = DateTime.now();
    final demo = widget.demoState;
    final roomId = widget.roomId;
    setState(() {
      final item = demo != null && roomId != null
          ? demo.addLocalAttachment(
              roomId: roomId,
              attachmentName: name,
              attachmentType: type,
              timeLabel: formatChatTime(now),
            )
          : LocalChatMessage(
              id: 'attachment-${now.microsecondsSinceEpoch}',
              senderName: '나',
              isMe: true,
              content: '',
              attachmentName: name,
              attachmentType: type,
              timeLabel: formatChatTime(now),
              isRead: true,
            );
      if (demo == null || roomId == null) _localAttachments.add(item);
      _attachmentTimes[item.id] = now;
      _showPicker = false;
    });
    _scrollDown();
  }

  String _fractionalSeconds(ChatMessage message) =>
      (_fraction.firstMatch(message.cursor)?.group(1) ?? '').padRight(6, '0');

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([widget.demoState]),
    builder: (context, _) {
      final history = _history();
      if (!widget.embeddedMode) {
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 280),
              child: ListView(
                controller: _scroll,
                shrinkWrap: true,
                children: history,
              ),
            ),
            _composer(),
          ],
        );
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: ListView(
              controller: _scroll,
              padding: EdgeInsets.fromLTRB(
                widget.showAttachmentButton ? 24 : 20,
                8,
                widget.showAttachmentButton ? 24 : 20,
                12,
              ),
              children: history,
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(
              widget.showAttachmentButton ? 24 : 20,
              4,
              widget.showAttachmentButton ? 24 : 20,
              widget.showAttachmentButton ? 18 : 12,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (widget.actions case final actions?) ...[
                  actions,
                  const SizedBox(height: 12),
                ],
                if (!_active)
                  const Text('연락이 종료되어 메시지를 보낼 수 없어요.', style: _muted),
                _composer(),
                if (_showPicker) _attachments(),
              ],
            ),
          ),
        ],
      );
    },
  );

  List<Widget> _history() {
    final attachments =
        widget.demoState?.localAttachmentsByRoom[widget.roomId] ??
        _localAttachments;
    final saved = _messages.values.toList()
      ..sort((a, b) {
        final time = a.createdAt.compareTo(b.createdAt);
        if (time != 0) return time;
        final fraction = _fractionalSeconds(a).compareTo(_fractionalSeconds(b));
        return fraction == 0 ? a.messageId.compareTo(b.messageId) : fraction;
      });
    final messages =
        [
          for (final (index, message) in saved.indexed)
            (
              message.createdAt,
              index,
              ChatBubble(
                key: ValueKey(message.messageId),
                sender: message.senderName,
                own: message.senderUserId == widget.myUserId,
                content: message.content,
                time: formatChatTime(message.createdAt),
              ),
            ),
          for (final (index, attachment) in attachments.indexed)
            (
              _attachmentTimes[attachment.id] ??
                  _attachmentDate(attachment.timeLabel),
              saved.length + index,
              ChatBubble(
                key: ValueKey(attachment.id),
                sender: attachment.senderName,
                own: attachment.isMe,
                content: attachment.content,
                time: attachment.timeLabel,
                read: attachment.isRead,
                attachmentName: attachment.attachmentName,
                attachmentType: attachment.attachmentType,
              ),
            ),
        ]..sort((a, b) {
          final time = a.$1.compareTo(b.$1);
          return time == 0 ? a.$2.compareTo(b.$2) : time;
        });

    final initialDate =
        widget.initialDate?.toLocal() ?? messages.firstOrNull?.$1.toLocal();
    var day = initialDate;
    final result = <Widget>[...widget.beforeDate];
    if (initialDate != null) result.add(ChatDatePill(date: initialDate));
    result.addAll(widget.beforeMessages);
    if (_loadError case final error?) {
      result.add(ErrorBanner(message: error, onRetry: _load));
    } else if (messages.isEmpty && _hasLoaded) {
      result.add(
        const Padding(
          padding: EdgeInsets.symmetric(vertical: 12),
          child: Text(
            '아직 메시지가 없어요.',
            style: _muted,
            textAlign: TextAlign.center,
          ),
        ),
      );
    }
    for (final (date, _, bubble) in messages) {
      final local = date.toLocal();
      if (!DateUtils.isSameDay(day, local)) {
        day = local;
        result.add(ChatDatePill(date: local));
      }
      result.add(bubble);
    }
    return [...result, ...widget.afterMessages];
  }

  DateTime _attachmentDate(String label) {
    final now = DateTime.now();
    final parts = RegExp(r'(\d{1,2}):(\d{2})').firstMatch(label);
    if (parts == null) return now;
    var hour = int.parse(parts.group(1)!);
    if (label.startsWith('오전') || label.startsWith('오후')) {
      hour = hour % 12 + (label.startsWith('오후') ? 12 : 0);
    }
    return DateTime(
      now.year,
      now.month,
      now.day,
      hour,
      int.parse(parts.group(2)!),
    );
  }

  Widget _composer() {
    final attachment = widget.showAttachmentButton;
    final field = TextField(
      controller: _input,
      enabled: _active,
      maxLength: 2000,
      textInputAction: TextInputAction.send,
      onSubmitted: (_) => _send(),
      decoration: InputDecoration(
        hintText: attachment ? '함께 잘 부탁드려요!' : '메시지 입력',
        hintStyle: TextStyle(
          color: attachment ? AppColors.textSecondary : AppColors.textPrimary,
          fontSize: 13,
          fontWeight: attachment ? FontWeight.w400 : FontWeight.w700,
        ),
        fillColor: attachment ? AppColors.surface : Colors.transparent,
        isDense: true,
        counterText: '',
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 12,
        ),
        border: InputBorder.none,
        enabledBorder: InputBorder.none,
        focusedBorder: InputBorder.none,
      ),
    );

    if (!attachment) {
      return FigmaCard(
        padding: EdgeInsets.zero,
        radius: AppRadii.control,
        elevated: false,
        child: Row(
          children: [
            Expanded(child: field),
            TextButton(
              onPressed: _active && !_sending ? _send : null,
              child: const Text('보내기', style: _muted),
            ),
          ],
        ),
      );
    }

    return Row(
      children: [
        SizedBox(
          width: 44,
          child: OutlinedButton(
            style: OutlinedButton.styleFrom(
              padding: EdgeInsets.zero,
              minimumSize: const Size(44, 48),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadii.control),
              ),
            ),
            onPressed: !_active
                ? null
                : () {
                    FocusScope.of(context).unfocus();
                    setState(() => _showPicker = !_showPicker);
                  },
            child: Icon(_showPicker ? Icons.close : Icons.add, size: 18),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(AppRadii.control),
              border: Border.all(color: AppColors.border),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(AppRadii.control),
              child: field,
            ),
          ),
        ),
        const SizedBox(width: 8),
        FilledButton(
          style: FilledButton.styleFrom(
            minimumSize: const Size(60, 48),
            padding: const EdgeInsets.symmetric(horizontal: 14),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppRadii.button),
            ),
          ),
          onPressed: _active && !_sending ? _send : null,
          child: const Text('전송'),
        ),
      ],
    );
  }

  Widget _attachments() => Padding(
    padding: const EdgeInsets.only(top: 10),
    child: FigmaMutedBox(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              for (final (label, icon) in [
                ('앨범', Icons.photo_library_outlined),
                ('카메라', Icons.photo_camera_outlined),
                ('파일', Icons.description_outlined),
              ])
                TextButton.icon(
                  onPressed: _pickAttachment,
                  icon: Icon(icon, size: 18),
                  label: Text(label),
                ),
            ],
          ),
          TextButton(onPressed: _pickAttachment, child: const Text('최근 사진')),
        ],
      ),
    ),
  );
}

const _muted = TextStyle(fontSize: 12, color: AppColors.textSecondary);
const _timeStyle = TextStyle(fontSize: 10, color: AppColors.textSecondary);

String formatChatTime(DateTime date) {
  final time = date.toLocal();
  final hour = time.hour % 12 == 0 ? 12 : time.hour % 12;
  return '${time.hour < 12 ? '오전' : '오후'} $hour:${time.minute.toString().padLeft(2, '0')}';
}

class ChatDatePill extends StatelessWidget {
  const ChatDatePill({super.key, required this.date});

  final DateTime date;

  @override
  Widget build(BuildContext context) {
    const days = ['월', '화', '수', '목', '금', '토', '일'];
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 12),
      child: Center(
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: AppColors.chatDatePill,
            borderRadius: BorderRadius.circular(999),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
            child: Text(
              '${date.month}월 ${date.day}일 ${days[date.weekday - 1]}요일',
              style: const TextStyle(
                fontSize: 11,
                color: AppColors.textSecondary,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class ChatBubble extends StatelessWidget {
  const ChatBubble({
    super.key,
    required this.sender,
    required this.own,
    required this.content,
    required this.time,
    this.read = false,
    this.attachmentName,
    this.attachmentType,
  });

  final String sender;
  final bool own;
  final String content;
  final String time;
  final bool read;
  final String? attachmentName;
  final String? attachmentType;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 13),
    child: Align(
      alignment: own ? Alignment.centerRight : Alignment.centerLeft,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final bubble = ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: constraints.maxWidth * (own ? .57 : .59),
            ),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: own ? AppColors.chatSent : AppColors.surface,
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(own ? 14 : 4),
                  topRight: Radius.circular(own ? 4 : 14),
                  bottomLeft: const Radius.circular(14),
                  bottomRight: const Radius.circular(14),
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 9,
                ),
                child: attachmentName == null
                    ? Text(
                        content,
                        style: const TextStyle(
                          fontSize: 14,
                          height: 1.45,
                          color: AppColors.textPrimary,
                        ),
                      )
                    : _attachment(context),
              ),
            ),
          );
          if (own) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    if (read)
                      const Padding(
                        padding: EdgeInsets.only(right: 6),
                        child: Text('읽음', style: _timeStyle),
                      ),
                    bubble,
                  ],
                ),
                const SizedBox(height: 3),
                Text(time, style: _timeStyle),
              ],
            );
          }
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: AppColors.avatarBg,
                  borderRadius: BorderRadius.circular(AppRadii.avatar),
                ),
                alignment: Alignment.center,
                child: Text(
                  sender.characters.firstOrNull ?? '?',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(sender, style: _muted),
                    const SizedBox(height: 3),
                    Wrap(
                      crossAxisAlignment: WrapCrossAlignment.end,
                      spacing: 5,
                      children: [
                        bubble,
                        Text(time, style: _timeStyle),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    ),
  );

  Widget _attachment(BuildContext context) {
    final isImage = attachmentType == 'image';
    return InkWell(
      onTap: () => showFigmaBottomSheet<void>(
        context: context,
        title: attachmentName!,
        builder: (context) => FigmaMutedBox(
          child: Row(
            children: [
              Icon(
                isImage ? Icons.image_outlined : Icons.picture_as_pdf_outlined,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  isImage
                      ? '예시 이미지 · wireframe.png'
                      : '예시 PDF · project_plan.pdf',
                ),
              ),
            ],
          ),
        ),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(isImage ? Icons.image_outlined : Icons.picture_as_pdf_outlined),
          const SizedBox(width: 8),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  attachmentName!,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                Text(
                  isImage ? '이미지 · 눌러서 보기' : '1.2MB · 눌러서 열기',
                  style: _timeStyle,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
