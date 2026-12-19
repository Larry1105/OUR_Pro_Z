import 'dart:async';

import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../core/api_exception.dart';
import '../models/api_models.dart';
import '../models/demo_models.dart';
import '../state/demo_ui_state.dart';
import '../theme/app_theme.dart';
import 'common_widgets.dart';
import 'kinetic.dart';

// Page 1 chat colors without a shared token.
const _datePillBg = Color(0xFFF1F1F5); // 날짜 표시 339:763
const _metaText = Color(0xFF8E92A0); // 시간·읽음 339:773
const _photoPlaceholder = Color(0xFFD9DAE1); // 첨부 이미지 270:656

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
    this.bottomPadding = 12,
    this.showEmptyHint = true,
  });

  final Future<List<ChatMessage>> Function({String? after, int? limit})
  loadMessages;
  final Future<ChatMessage> Function(String content) sendMessage;
  final String? myUserId;
  final bool enabled;
  final VoidCallback? onClosed;
  final bool embeddedMode;

  /// `true`: team chat (19) with the `+ · 입력 · 전송` bar.
  /// `false`: pre-confirm chat (18) with the `메시지 입력 · 보내기` box.
  final bool showAttachmentButton;
  final DemoUiState? demoState;
  final String? roomId;
  final List<Widget> beforeDate;
  final List<Widget> beforeMessages;
  final List<Widget> afterMessages;
  final Widget? actions;
  final DateTime? initialDate;

  /// Bottom padding of the pre-confirm body (88 when a tab bar floats over it).
  final double bottomPadding;

  /// App-only `아직 메시지가 없어요.` hint; off where demo bubbles are shown.
  final bool showEmptyHint;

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
    final type = await Navigator.of(context).push<String>(
      MaterialPageRoute(builder: (_) => const _AttachmentPickerPage()),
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

  /// Inserts the Page 1 body `gap-[14px]` between items.
  List<Widget> _spaced(List<Widget> items) => [
    for (final (index, item) in items.indexed) ...[
      if (index > 0) const SizedBox(height: 14),
      item,
    ],
  ];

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
                children: _spaced(history),
              ),
            ),
            const SizedBox(height: 14),
            _composer(),
          ],
        );
      }
      if (widget.showAttachmentButton) {
        // 19 팀 채팅: 본문 `px-[24px] py-[12px] gap-[14px]`, 하단 h80 bar.
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: ListView(
                controller: _scroll,
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 12,
                ),
                children: _spaced(history),
              ),
            ),
            if (!_active)
              const Padding(
                padding: EdgeInsets.fromLTRB(24, 4, 24, 0),
                child: Text('연락이 종료되어 메시지를 보낼 수 없어요.', style: _muted),
              ),
            _composer(),
            if (_showPicker) _attachments(),
          ],
        );
      }
      // 18 확정 전 연락: 본문 `pt-[12px] px-[20px] gap-[14px]`; actions and the
      // input box sit at the bottom of the same column.
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: ListView(
              controller: _scroll,
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 14),
              children: _spaced(history),
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              0,
              20,
              widget.bottomPadding + MediaQuery.paddingOf(context).bottom,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (widget.actions case final actions?) ...[
                  actions,
                  const SizedBox(height: 14),
                ],
                if (!_active) ...[
                  const Text('연락이 종료되어 메시지를 보낼 수 없어요.', style: _muted),
                  const SizedBox(height: 6),
                ],
                _composer(),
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
                unread: !attachment.isRead,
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
    } else if (messages.isEmpty && _hasLoaded && widget.showEmptyHint) {
      result.add(
        const Text('아직 메시지가 없어요.', style: _muted, textAlign: TextAlign.center),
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
    if (!widget.showAttachmentButton) {
      // 아이메시지식 캡슐 입력창.
      return DecoratedBox(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: const Color(0xFFD9D9DE)),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 6, 6, 6),
          child: Row(
            spacing: 4,
            children: [
              Expanded(
                child: TextField(
                  controller: _input,
                  enabled: _active,
                  maxLength: 2000,
                  textInputAction: TextInputAction.send,
                  onSubmitted: (_) => _send(),
                  style: const TextStyle(
                    fontSize: 15,
                    height: 1.35,
                    color: AppColors.p1Text,
                  ),
                  decoration: const InputDecoration(
                    hintText: '메시지 입력',
                    hintStyle: TextStyle(
                      fontSize: 15,
                      height: 1.35,
                      color: AppColors.p1Placeholder,
                    ),
                    filled: false,
                    isCollapsed: true,
                    counterText: '',
                    contentPadding: EdgeInsets.zero,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    disabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                  ),
                ),
              ),
              _RoundIconButton(
                tooltip: '보내기',
                icon: Icons.arrow_upward_rounded,
                filled: true,
                size: 32,
                onTap: _active && !_sending ? _send : null,
              ),
            ],
          ),
        ),
      );
    }

    // 아이메시지식 입력 바: 원형 + 버튼 · 캡슐 입력창 · 원형 보라 전송 버튼.
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 10),
      decoration: const BoxDecoration(
        color: Color(0xF2F9F9FB),
        border: Border(top: BorderSide(color: Color(0x14000000), width: 0.5)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        spacing: 8,
        children: [
          _RoundIconButton(
            tooltip: _showPicker ? '첨부 닫기' : '첨부',
            icon: _showPicker ? Icons.close_rounded : Icons.add_rounded,
            filled: false,
            onTap: !_active
                ? null
                : () {
                    FocusScope.of(context).unfocus();
                    setState(() => _showPicker = !_showPicker);
                  },
          ),
          Expanded(
            child: Container(
              constraints: const BoxConstraints(minHeight: 38),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: const Color(0xFFD9D9DE)),
              ),
              child: TextField(
                controller: _input,
                enabled: _active,
                maxLength: 2000,
                minLines: 1,
                maxLines: 4,
                textInputAction: TextInputAction.send,
                onSubmitted: (_) => _send(),
                style: const TextStyle(
                  fontSize: 15,
                  height: 1.35,
                  color: AppColors.p1Text,
                ),
                decoration: const InputDecoration(
                  hintText: '함께 잘 부탁드려요!',
                  hintStyle: TextStyle(
                    fontSize: 15,
                    height: 1.35,
                    color: AppColors.p1Placeholder,
                  ),
                  filled: false,
                  isCollapsed: true,
                  counterText: '',
                  contentPadding: EdgeInsets.zero,
                  border: InputBorder.none,
                  enabledBorder: InputBorder.none,
                  disabledBorder: InputBorder.none,
                  focusedBorder: InputBorder.none,
                ),
              ),
            ),
          ),
          _RoundIconButton(
            tooltip: '전송',
            icon: Icons.arrow_upward_rounded,
            filled: true,
            onTap: _active && !_sending ? _send : null,
          ),
        ],
      ),
    );
  }

  /// `첨부 선택 칸 · 키보드 영역` 270:727.
  Widget _attachments() => ColoredBox(
    color: AppColors.p1Fill,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            spacing: 24,
            children: [
              for (final (label, asset) in const [
                ('앨범', 'assets/icons/attach_album.svg'),
                ('카메라', 'assets/icons/attach_camera.svg'),
                ('파일', 'assets/icons/attach_file.svg'),
              ])
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: _pickAttachment,
                  child: Column(
                    spacing: 6,
                    children: [
                      Container(
                        width: 56,
                        height: 56,
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(18),
                        ),
                        alignment: Alignment.center,
                        child: SvgPicture.asset(asset, width: 24, height: 24),
                      ),
                      Text(
                        label,
                        style: const TextStyle(
                          fontSize: 12,
                          height: 1.45,
                          color: AppColors.p1Text,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
          const Text(
            '최근 사진',
            style: TextStyle(
              fontSize: 12,
              height: 1.45,
              fontWeight: FontWeight.w700,
              color: AppColors.p1TextBody,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            spacing: 6,
            children: [
              for (var i = 0; i < 4; i++)
                GestureDetector(
                  onTap: _pickAttachment,
                  child: Container(
                    width: 80,
                    height: 80,
                    decoration: BoxDecoration(
                      color: _photoPlaceholder,
                      borderRadius: BorderRadius.circular(6),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    ),
  );
}

class _RoundIconButton extends StatelessWidget {
  const _RoundIconButton({
    required this.tooltip,
    required this.icon,
    required this.filled,
    required this.onTap,
    this.size = 38,
  });

  final String tooltip;
  final IconData icon;
  final bool filled;
  final VoidCallback? onTap;
  final double size;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: tooltip,
    child: PressableScale(
      scale: 0.88,
      child: Material(
        color: filled
            ? (onTap == null ? const Color(0xFFC7C7CC) : AppColors.p1Purple)
            : AppColors.iosFill,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox.square(
            dimension: size,
            child: Icon(
              icon,
              size: size * 0.55,
              color: filled ? Colors.white : AppColors.p1TextSub,
            ),
          ),
        ),
      ),
    ),
  );
}

/// `19-F 이미지·파일 첨부` 45:1707.
class _AttachmentPickerPage extends StatelessWidget {
  const _AttachmentPickerPage();

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.background,
    body: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const FigmaSubPageHeader(title: '이미지·파일 첨부'),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            children: [
              const Text(
                '이미지 또는 파일을 선택해 대화에 첨부해요.',
                style: TextStyle(
                  fontSize: 13,
                  height: 1.5,
                  color: AppColors.p1Text,
                ),
              ),
              const SizedBox(height: 14),
              const Text(
                '기기 선택창을 대신하는 예시 첨부 화면입니다.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12,
                  height: 1.5,
                  color: AppColors.p1Text,
                ),
              ),
              const SizedBox(height: 14),
              P1OutlineButton(
                label: '이미지 선택 · wireframe.png',
                onTap: () => Navigator.pop(context, 'image'),
              ),
              const SizedBox(height: 14),
              P1OutlineButton(
                label: '파일 선택 · project_plan.pdf',
                onTap: () => Navigator.pop(context, 'file'),
              ),
            ],
          ),
        ),
        P1BottomButton(label: '취소', onPressed: () => Navigator.pop(context)),
      ],
    ),
  );
}

const _muted = TextStyle(fontSize: 12, color: AppColors.p1TextSub);
const _metaStyle = TextStyle(fontSize: 10, height: 1.45, color: _metaText);

String formatChatTime(DateTime date) {
  final time = date.toLocal();
  final hour = time.hour % 12 == 0 ? 12 : time.hour % 12;
  return '${time.hour < 12 ? '오전' : '오후'} $hour:${time.minute.toString().padLeft(2, '0')}';
}

/// `날짜 표시` 339:763: `bg-[#f1f1f5]`, pill, `px-[12px] py-[4px]`, 11px.
class ChatDatePill extends StatelessWidget {
  const ChatDatePill({super.key, required this.date});

  final DateTime date;

  @override
  Widget build(BuildContext context) {
    const days = ['월', '화', '수', '목', '금', '토', '일'];
    return Center(
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: _datePillBg,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          child: Text(
            '${date.month}월 ${date.day}일 ${days[date.weekday - 1]}요일',
            style: const TextStyle(
              fontSize: 11,
              height: 1.45,
              color: AppColors.p1TextSub,
            ),
          ),
        ),
      ),
    );
  }
}

/// Page 1 chat bubbles: `받은 메시지` 339:765 / `보낸 메시지` 339:774.
class ChatBubble extends StatelessWidget {
  const ChatBubble({
    super.key,
    required this.sender,
    required this.own,
    required this.content,
    required this.time,
    this.read = false,
    this.unread = false,
    this.attachmentName,
    this.attachmentType,
  });

  final String sender;
  final bool own;
  final String content;
  final String time;
  final bool read;

  /// Shows the bold `1` unread marker (19-FA 270:631).
  final bool unread;
  final String? attachmentName;
  final String? attachmentType;

  @override
  Widget build(BuildContext context) => Align(
    alignment: own ? Alignment.centerRight : Alignment.centerLeft,
    child: LayoutBuilder(
      builder: (context, constraints) {
        final bubble = ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: constraints.maxWidth * (own ? .76 : .72),
          ),
          // 아이메시지식 말풍선: 보낸 쪽은 로고 보라 그라데이션 + 흰 글자,
          // 받은 쪽은 iOS 회색(#E9E9EB) + 검은 글자. 꼬리 쪽 모서리만 작게.
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: own ? null : const Color(0xFFE9E9EB),
              gradient: own
                  ? const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0xFF8A72DF), Color(0xFF6C53BD)],
                    )
                  : null,
              borderRadius: BorderRadius.only(
                topLeft: const Radius.circular(19),
                topRight: const Radius.circular(19),
                bottomLeft: Radius.circular(own ? 19 : 5),
                bottomRight: Radius.circular(own ? 5 : 19),
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
              child: attachmentName == null
                  ? Text(
                      content,
                      style: TextStyle(
                        fontSize: 15,
                        height: 1.4,
                        color: own ? Colors.white : AppColors.p1Text,
                      ),
                    )
                  : _attachment(context),
            ),
          ),
        );
        if (own) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            spacing: 4,
            children: [
              Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.end,
                spacing: 6,
                children: [
                  if (unread)
                    const Text(
                      '1',
                      style: TextStyle(
                        fontSize: 10,
                        height: 1.45,
                        fontWeight: FontWeight.w700,
                        color: AppColors.p1Text,
                      ),
                    )
                  else if (read)
                    const Text('읽음', style: _metaStyle),
                  bubble,
                ],
              ),
              Text(time, style: _metaStyle),
            ],
          );
        }
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 8,
          children: [
            Container(
              width: 32,
              height: 32,
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [Color(0xFFB7A7EB), Color(0xFF8A72DF)],
                ),
              ),
              alignment: Alignment.center,
              child: Text(
                sender.characters.firstOrNull ?? '?',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                  height: 1.45,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
            Flexible(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 4,
                children: [
                  Text(
                    sender,
                    style: const TextStyle(
                      fontSize: 12,
                      height: 1.45,
                      color: AppColors.p1TextBody,
                    ),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    spacing: 6,
                    children: [
                      Flexible(child: bubble),
                      Text(time, style: _metaStyle),
                    ],
                  ),
                ],
              ),
            ),
          ],
        );
      },
    ),
  );

  Widget _attachment(BuildContext context) {
    final isImage = attachmentType == 'image';
    return GestureDetector(
      onTap: () => showFigmaBottomSheet<void>(
        context: context,
        title: attachmentName!,
        builder: (context) => FigmaMutedBox(
          color: AppColors.p1Fill,
          bordered: false,
          child: Text(
            isImage ? '예시 이미지 · wireframe.png' : '예시 PDF · project_plan.pdf',
            style: const TextStyle(
              fontSize: 13,
              height: 1.5,
              color: AppColors.p1Text,
            ),
          ),
        ),
      ),
      child: isImage
          // `첨부 이미지` 270:656: 180×120, #d9dae1, r8, 11px #3f4250.
          ? Container(
              width: 180,
              height: 120,
              decoration: BoxDecoration(
                color: _photoPlaceholder,
                borderRadius: BorderRadius.circular(8),
              ),
              alignment: Alignment.center,
              child: Text(
                attachmentName!,
                style: const TextStyle(
                  fontSize: 11,
                  height: 1.45,
                  color: AppColors.p1TextBody,
                ),
              ),
            )
          // `파일` 270:623: 32×40 white tile `PDF`, gap 10, name/size.
          : Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 10,
              children: [
                Container(
                  width: 32,
                  height: 40,
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  alignment: Alignment.center,
                  child: const Text(
                    'PDF',
                    style: TextStyle(
                      fontSize: 9,
                      height: 1.45,
                      fontWeight: FontWeight.w700,
                      color: AppColors.p1TextSub,
                    ),
                  ),
                ),
                Flexible(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    spacing: 2,
                    children: [
                      Text(
                        attachmentName!,
                        style: const TextStyle(
                          fontSize: 13,
                          height: 1.45,
                          fontWeight: FontWeight.w700,
                          color: AppColors.p1Text,
                        ),
                      ),
                      const Text(
                        '1.2MB · 눌러서 열기',
                        style: TextStyle(
                          fontSize: 11,
                          height: 1.45,
                          color: AppColors.p1TextSub,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}

/// `팀 확정 안내` 270:570: #f7f7fa, r10, `px-[14px] py-[10px]`, centered.
class TeamConfirmedNotice extends StatelessWidget {
  const TeamConfirmedNotice({super.key});

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: AppColors.p1Fill,
      borderRadius: BorderRadius.circular(10),
    ),
    child: const Padding(
      padding: EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Column(
        spacing: 2,
        children: [
          Text(
            '함께할 팀이 확정되었어요',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 12,
              height: 1.45,
              fontWeight: FontWeight.w700,
              color: AppColors.p1Text,
            ),
          ),
          Text(
            '여기에서 대화하고 프로젝트를 시작해 보세요.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 11,
              height: 1.45,
              color: AppColors.p1TextSub,
            ),
          ),
        ],
      ),
    ),
  );
}

// ---------------------------------------------------------------------------
// Page 1 building blocks shared by the chat, team, proposal, my page, settings
// and certification screens (all owned by the same screens group).
// ---------------------------------------------------------------------------

/// Chat header `헤더` 45:913 / 45:1676: back button + `gap-[10px]` + title,
/// then `gap-[4px]` and a 12px subtitle; `pt-[8px] pb-[12px] px-[24px]`.
/// - pre-confirm (18): title 21px `leading-[32px]`, subtitle regular #5f6372.
/// - team (19): title 18px `leading-[1.5]`, subtitle bold #191a23, `≡` menu.
class P1InlineHeader extends StatelessWidget {
  const P1InlineHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.teamStyle = false,
    this.onMenu,
    this.showMenu = false,
    this.onBack,
  });

  final String title;
  final String? subtitle;
  final bool teamStyle;
  final bool showMenu;
  final VoidCallback? onMenu;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;
    return ColoredBox(
      color: Colors.transparent,
      child: Padding(
        padding: EdgeInsets.fromLTRB(24, topInset + 8, 24, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 4,
          children: [
            Row(
              spacing: 10,
              children: [
                IosBackButton(onPressed: onBack),
                Expanded(
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: teamStyle ? 18 : 21,
                      height: teamStyle ? 1.5 : 32 / 21,
                      fontWeight: FontWeight.w700,
                      color: AppColors.p1Text,
                    ),
                  ),
                ),
                if (showMenu)
                  // `≡` 45:3007: 22px bold, 38×36 at the right edge.
                  Opacity(
                    opacity: onMenu == null ? 0.4 : 1,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: onMenu,
                      child: const SizedBox(
                        width: 38,
                        height: 36,
                        child: Text(
                          '≡',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 22,
                            height: 1.5,
                            fontWeight: FontWeight.w700,
                            color: AppColors.p1Text,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            if (subtitle case final text?)
              Text(
                text,
                style: TextStyle(
                  fontSize: 12,
                  height: teamStyle ? 1.5 : 18 / 12,
                  fontWeight: teamStyle ? FontWeight.w700 : FontWeight.w500,
                  color: teamStyle ? AppColors.p1Text : AppColors.p1TextSub,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Page 1 bottom primary action `하단` (45:1644): `pt-[12px] pb-[16px]
/// px-[24px]`, #6c4dc4 r14 p14, 15px bold.
class P1BottomButton extends StatelessWidget {
  const P1BottomButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.buttonKey,
    this.secondary,
  });

  final String label;
  final VoidCallback? onPressed;
  final Key? buttonKey;

  /// Optional `#f7f7fa` secondary button below (`gap-[8px]`, 18-T `홈으로`).
  final ({String label, VoidCallback? onPressed})? secondary;

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          P1PrimaryButton(key: buttonKey, label: label, onTap: onPressed),
          if (secondary case final action?)
            P1FillButton(label: action.label, onTap: action.onPressed),
        ],
      ),
    ),
  );
}

/// #6c4dc4 r14 p14 15px bold white, full width.
class P1PrimaryButton extends StatelessWidget {
  const P1PrimaryButton({super.key, required this.label, required this.onTap});

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Opacity(
    opacity: onTap == null ? 0.5 : 1,
    child: Material(
      color: AppColors.p1Purple,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: AppColors.p1Purple),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          // 1px border is part of the 53px Figma height.
          padding: const EdgeInsets.all(15),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 15,
              height: 1.5,
              fontWeight: FontWeight.w700,
              color: Colors.white,
            ),
          ),
        ),
      ),
    ),
  );
}

/// `#f7f7fa` r12 p14 15px bold #191a23 (18-T `홈으로` 350:968).
class P1FillButton extends StatelessWidget {
  const P1FillButton({super.key, required this.label, required this.onTap});

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: const Color(0xFFEDEDF2),
    borderRadius: BorderRadius.circular(14),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 15,
            height: 1.5,
            fontWeight: FontWeight.w600,
            color: AppColors.p1Purple,
          ),
        ),
      ),
    ),
  );
}

/// White, border #ececf1, r14, p14, 15px bold centered (`연락 계속하기` 45:2993).
class P1OutlineButton extends StatelessWidget {
  const P1OutlineButton({
    super.key,
    required this.label,
    required this.onTap,
    this.textColor = AppColors.p1Text,
    this.borderColor = AppColors.p1CardBorder,
  });

  /// Danger variant (`방 나가기` 650:7018): border #F2C4C4, text #D93A3A.
  const P1OutlineButton.danger({
    super.key,
    required this.label,
    required this.onTap,
  }) : textColor = p1DangerText,
       borderColor = const Color(0xFFF2C4C4);

  final String label;
  final VoidCallback? onTap;
  final Color textColor;
  final Color borderColor;

  // 애플식 회색 채움 버튼: 테두리 없이 옅은 회색 면, 글자는 보라(위험은 빨강).
  @override
  Widget build(BuildContext context) => PressableScale(
    child: Material(
      color: const Color(0xFFEDEDF2),
      borderRadius: BorderRadius.circular(14),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(15),
          child: Text(
            label,
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 15,
              height: 1.5,
              fontWeight: FontWeight.w600,
              color: textColor == AppColors.p1Text
                  ? AppColors.p1Purple
                  : textColor,
            ),
          ),
        ),
      ),
    ),
  );
}

/// `#f7f7fa` r20 p14 info card with bold 14 title and 13 body, `gap-[8px]`
/// (`참여 의사를 전달했어요` 45:2989, profile sections 45:3118).
class P1InfoCard extends StatelessWidget {
  const P1InfoCard({
    super.key,
    required this.title,
    this.body,
    this.bodyColor = AppColors.p1Text,
    this.trailing,
    this.child,
    this.onTap,
    this.radius = 20,
  });

  final String title;
  final String? body;
  final Color bodyColor;
  final Widget? trailing;
  final Widget? child;
  final VoidCallback? onTap;
  final double radius;

  @override
  Widget build(BuildContext context) => AppleGlassBox(
    radius: radius > 18 ? 18 : radius,
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: SizedBox(
        width: double.infinity,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 8,
          children: [
            Row(
              spacing: 8,
              children: [
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontSize: 14,
                      height: 1.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.p1Text,
                    ),
                  ),
                ),
                ?trailing,
              ],
            ),
            if (body case final text?)
              Text(
                text,
                style: TextStyle(fontSize: 13, height: 1.5, color: bodyColor),
              ),
            ?child,
          ],
        ),
      ),
    ),
  );
}

/// `링크 + 꺾쇠` 534:3266: 12px #5f6372 label + `gap-[4px]` + 6×11 chevron.
class P1ChevronLink extends StatelessWidget {
  const P1ChevronLink({super.key, required this.label, this.onTap});

  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: onTap,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 4,
      children: [
        Text(
          label,
          textAlign: TextAlign.right,
          style: const TextStyle(
            fontSize: 12,
            height: 18 / 12,
            color: AppColors.p1TextSub,
          ),
        ),
        SvgPicture.asset(
          'assets/icons/chevron_right_muted.svg',
          width: 6,
          height: 11,
        ),
      ],
    ),
  );
}

/// The floating Page 1 tab bar drawn over a pushed screen whose Figma frame
/// shows it; tapping a tab returns to the shell and selects that tab.
class P1RouteTabBar extends StatelessWidget {
  const P1RouteTabBar({
    super.key,
    required this.selectedIndex,
    required this.onSelectTab,
  });

  final int selectedIndex;
  final ValueChanged<int>? onSelectTab;

  @override
  Widget build(BuildContext context) => Positioned(
    left: 0,
    right: 0,
    bottom: 0,
    child: IosGlassTabBar(
      selectedIndex: selectedIndex,
      onSelectTab: (index) {
        Navigator.popUntil(context, (route) => route.isFirst);
        onSelectTab?.call(index);
      },
    ),
  );
}

/// `매칭 후 안내` 45:917 (r12, title only) / 45:3963 (r20, gap 6, lines).
class P1DeadlineNotice extends StatelessWidget {
  const P1DeadlineNotice({
    super.key,
    this.title = '24시간 안에 함께할지 정해 주세요',
    this.lines,
  });

  final String title;
  final String? lines;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: AppColors.p1Fill,
      borderRadius: BorderRadius.circular(lines == null ? 12 : 20),
    ),
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: SizedBox(
        width: double.infinity,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 6,
          children: [
            Text(
              title,
              style: const TextStyle(
                fontSize: 14,
                height: 21 / 14,
                fontWeight: FontWeight.w700,
                color: AppColors.p1Text,
              ),
            ),
            if (lines case final text?)
              Text(
                text,
                style: const TextStyle(
                  fontSize: 12,
                  height: 18 / 12,
                  color: AppColors.p1TextSub,
                ),
              ),
          ],
        ),
      ),
    ),
  );
}

/// `팀원 프로필` 45:3967: border #ececf1 r20 p14 gap 6.
class P1ProfileSummaryCard extends StatelessWidget {
  const P1ProfileSummaryCard({
    super.key,
    required this.name,
    required this.lines,
    this.onProfile,
  });

  final String name;
  final List<String> lines;
  final VoidCallback? onProfile;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    // 애플 라이트 글래스: 경계가 분명히 보이도록 흰 면 + 테두리 + 옅은 그림자.
    decoration: appleGlass(18),
    child: Padding(
      padding: const EdgeInsets.all(15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 6,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  name,
                  style: const TextStyle(
                    fontSize: 15,
                    height: 23 / 15,
                    fontWeight: FontWeight.w700,
                    color: AppColors.p1Text,
                  ),
                ),
              ),
              P1ChevronLink(label: '프로필', onTap: onProfile),
            ],
          ),
          for (final line in lines)
            Text(
              line,
              style: const TextStyle(
                fontSize: 12,
                height: 18 / 12,
                color: AppColors.p1TextSub,
              ),
            ),
        ],
      ),
    ),
  );
}

/// `매칭 결정` 45:934: 거절 (white, #ececf1) + 함께하기 (#6c4dc4), r14 p13.
class P1DecisionRow extends StatelessWidget {
  const P1DecisionRow({
    super.key,
    required this.onReject,
    required this.onAccept,
    this.rejectKey,
    this.acceptKey,
  });

  final VoidCallback? onReject;
  final VoidCallback? onAccept;
  final Key? rejectKey;
  final Key? acceptKey;

  Widget _button(String label, bool filled, VoidCallback? onTap, Key? key) =>
      Expanded(
        child: Opacity(
          opacity: onTap == null ? 0.5 : 1,
          child: Material(
            color: filled ? AppColors.p1Purple : AppColors.iosFill,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              key: key,
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14,
                    height: 21 / 14,
                    fontWeight: FontWeight.w700,
                    color: filled ? Colors.white : AppColors.p1Purple,
                  ),
                ),
              ),
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => Row(
    spacing: 8,
    children: [
      _button('거절', false, onReject, rejectKey),
      _button('함께하기', true, onAccept, acceptKey),
    ],
  );
}

/// `아이콘` 350:959: 104 circle #f7f7fa holding a Page 1 SVG.
class P1ResultIcon extends StatelessWidget {
  const P1ResultIcon({super.key, required this.asset, required this.size});

  final String asset;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: 104,
    height: 104,
    decoration: BoxDecoration(
      color: AppColors.p1Fill,
      borderRadius: BorderRadius.circular(52),
    ),
    alignment: Alignment.center,
    child: SvgPicture.asset(asset, width: size, height: size),
  );
}

/// Dashed rounded border (`QR 자리` 272:898, `빈 자리` 350:763).
class P1DashedRRectPainter extends CustomPainter {
  const P1DashedRRectPainter({
    required this.color,
    required this.radius,
    this.strokeWidth = 1,
  });

  final Color color;
  final double radius;
  final double strokeWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          (Offset.zero & size).deflate(strokeWidth / 2),
          Radius.circular(radius),
        ),
      );
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    final dash = strokeWidth * 3;
    for (final metric in path.computeMetrics()) {
      for (var d = 0.0; d < metric.length; d += dash * 2) {
        canvas.drawPath(metric.extractPath(d, d + dash), paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant P1DashedRRectPainter oldDelegate) =>
      oldDelegate.color != color ||
      oldDelegate.radius != radius ||
      oldDelegate.strokeWidth != strokeWidth;
}

/// Figma selection sheet (e.g. 16-A3 `사진 선택 시트` 324:638): #12141A99
/// scrim, white r32 sheet pt20 pb34 px24 gap4, 36×5 #D9DAE1 grabber at
/// top8, 16px bold title, 12px #5F6372 subtitle, bordered r14 py15 options
/// (15px), `#F7F7FA` r14 py14 bold cancel.
Future<T?> showP1SelectSheet<T>({
  required BuildContext context,
  required String title,
  String? subtitle,
  required List<(String, T)> options,
  String cancelLabel = '취소',
}) {
  return showModalBottomSheet<T>(
    context: context,
    useRootNavigator: false,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    barrierColor: const Color(0x9912141A),
    elevation: 0,
    builder: (context) => Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(32),
      ),
      padding: const EdgeInsets.fromLTRB(24, 20, 24, 34),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  height: 1.5,
                  color: AppColors.p1Text,
                ),
              ),
              if (subtitle != null) ...[
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 12,
                    height: 1.5,
                    color: AppColors.p1TextSub,
                  ),
                ),
              ],
              for (final (label, value) in options) ...[
                const SizedBox(height: 4),
                Material(
                  color: AppColors.iosFill,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                    side: BorderSide.none,
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => Navigator.pop(context, value),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      child: Text(
                        label,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 15,
                          height: 1.5,
                          color: AppColors.p1Text,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 4),
              Material(
                color: AppColors.p1Fill,
                borderRadius: BorderRadius.circular(14),
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => Navigator.pop(context),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    child: Text(
                      cancelLabel,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        height: 1.5,
                        color: AppColors.p1Text,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          const Positioned(
            top: -12,
            left: 0,
            right: 0,
            child: Center(
              child: SizedBox(
                width: 36,
                height: 5,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: Color(0xFFD9DAE1), // Figma 534:3364 그래버
                    borderRadius: BorderRadius.all(Radius.circular(3)),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

/// Disabled bottom CTA (Figma 324:609 `다음`): #EBEBF0 r14 p14, 15px bold
/// #8E92A0.
class P1DisabledButton extends StatelessWidget {
  const P1DisabledButton({super.key, required this.label});

  final String label;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: const Color(0xFFEBEBF0),
      borderRadius: BorderRadius.circular(14),
    ),
    child: Padding(
      padding: const EdgeInsets.all(14),
      child: Text(
        label,
        textAlign: TextAlign.center,
        style: const TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w700,
          height: 23 / 15,
          color: Color(0xFF8E92A0),
        ),
      ),
    ),
  );
}

// ── Section 15 (650:*) shared building blocks ──────────────────────────────

/// `#d93a3a` danger text (650:7019, 상태 · 반려 650:7210).
const p1DangerText = Color(0xFFD93A3A);

/// Status tag tones from the section 15 frames (`상태 · …`, px8 py3 r10).
enum P1TagTone {
  /// #E8F6EC / #1F8A4C (수락 650:6872, 승인 완료 650:7197).
  green(Color(0xFFE8F6EC), Color(0xFF1F8A4C)),

  /// #FFF4E0 / #B26A00 (대기 650:6884, 보완 요청 650:7203).
  amber(Color(0xFFFFF4E0), Color(0xFFB26A00)),

  /// #FFF4E0 / #FF7A59 (D-3 650:7140).
  orange(Color(0xFFFFF4E0), Color(0xFFFF7A59)),

  /// #FDECEC / #D93A3A (미승인 650:6691, 반려 650:7209).
  red(Color(0xFFFDECEC), p1DangerText),

  /// #F4F0FF / #5A3EAE (나 650:6823, 추천 650:6964).
  purple(AppColors.p1ModePillBg, Color(0xFF5B43A6)),

  /// #F1F1F5 / #5F6372 (팀원 650:6817, 승인 철회 650:7215).
  grey(Color(0xFFF1F1F5), AppColors.p1TextSub);

  const P1TagTone(this.background, this.foreground);
  final Color background;
  final Color foreground;
}

class P1Tag extends StatelessWidget {
  const P1Tag({super.key, required this.label, required this.tone});

  final String label;
  final P1TagTone tone;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    decoration: BoxDecoration(
      color: tone.background,
      borderRadius: BorderRadius.circular(10),
    ),
    child: Text(
      label,
      style: TextStyle(
        fontSize: 11,
        fontWeight: FontWeight.w700,
        height: 1.5,
        color: tone.foreground,
      ),
    ),
  );
}

/// List card (650:6868): white, 1px #ECECF1, r16, p14, gap10; 14px bold
/// title + gap2 + 12px #5F6372 detail, optional trailing tag.
class P1ListCard extends StatelessWidget {
  const P1ListCard({
    super.key,
    required this.title,
    required this.detail,
    this.tag,
    this.onTap,
    this.radius = 16,
    this.filled = false,
    this.selected = false,
  });

  final String title;
  final String detail;
  final Widget? tag;
  final VoidCallback? onTap;
  final double radius;

  /// `#f7f7fa` borderless variant (`선택한 파일 없음` 650:7055).
  final bool filled;

  /// App-only selected state (Figma has no selected list card): #6C4DC4.
  final bool selected;

  @override
  Widget build(BuildContext context) => AppleGlassBox(
    radius: radius,
    selected: selected,
    onTap: onTap,
    child: Padding(
      padding: EdgeInsets.all(filled ? 14 : 15),
      child: Row(
        spacing: 10,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 2,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    height: 1.5,
                    color: AppColors.p1Text,
                  ),
                ),
                Text(
                  detail,
                  style: const TextStyle(
                    fontSize: 12,
                    height: 1.5,
                    color: AppColors.p1TextSub,
                  ),
                ),
              ],
            ),
          ),
          ?tag,
        ],
      ),
    ),
  );
}

/// Input (650:7052): #F7F7FA r12 p14, 16px, hint #8E92A0.
class P1Field extends StatelessWidget {
  const P1Field({
    super.key,
    required this.controller,
    required this.hint,
    this.maxLines = 1,
    this.keyboardType,
    this.onChanged,
  });

  final TextEditingController controller;
  final String hint;
  final int maxLines;
  final TextInputType? keyboardType;
  final ValueChanged<String>? onChanged;

  @override
  Widget build(BuildContext context) => TextField(
    controller: controller,
    minLines: 1,
    maxLines: maxLines,
    keyboardType: keyboardType,
    onChanged: onChanged,
    style: const TextStyle(fontSize: 16, height: 1.5, color: AppColors.p1Text),
    decoration: InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(fontSize: 16, height: 1.5, color: _metaText),
      filled: true,
      fillColor: const Color(0xFFEDEDF2),
      isDense: true,
      contentPadding: const EdgeInsets.all(14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide.none,
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide.none,
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: const BorderSide(color: AppColors.p1Purple, width: 1.5),
      ),
    ),
  );
}

/// Segmented choice (`선택` 650:7252): equal cells gap6, px4 py10 r12, 13px;
/// selected #F1F1F5 + 1px #696969 bold, else white + 1px #ECECF1.
class P1ChoiceRow extends StatelessWidget {
  const P1ChoiceRow({
    super.key,
    required this.options,
    required this.selected,
    required this.onSelect,
  });

  final List<String> options;
  final String? selected;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) => Row(
    spacing: 6,
    children: [
      for (final option in options)
        Expanded(
          child: AppleGlassBox(
            radius: 12,
            selected: option == selected,
            onTap: () => onSelect(option),
            child: Padding(
              padding: EdgeInsets.zero,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 5,
                  vertical: 11,
                ),
                child: Text(
                  option,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.5,
                    fontWeight: option == selected
                        ? FontWeight.w700
                        : FontWeight.w500,
                    color: option == selected
                        ? AppColors.p1Purple
                        : AppColors.p1Text,
                  ),
                ),
              ),
            ),
          ),
        ),
    ],
  );
}

/// Section 15 page (650:*): white, back button + 27px title (pt8 pb12 px24,
/// gap14), body px24 py12 gap14, bottom pt12 pb16 px24.
class P1FlowPage extends StatelessWidget {
  const P1FlowPage({
    super.key,
    required this.title,
    required this.children,
    this.bottom,
    this.backdrop,
  });

  final String title;
  final List<Widget> children;
  final Widget? bottom;

  /// 화면 전체 뒤에 깔리는 움직이는 배경 (확정·대기 화면).
  final Widget? backdrop;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.background,
    body: Stack(
      children: [
        if (backdrop case final b?) Positioned.fill(child: b),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FigmaSubPageHeader(title: title),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 12,
                ),
                children: [
                  for (final (index, child) in children.indexed) ...[
                    if (index > 0) const SizedBox(height: 14),
                    FadeSlideIn(index: index, child: child),
                  ],
                ],
              ),
            ),
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
                // Figma keeps an empty 하단 (h106 incl. padding) when no CTA.
                child: bottom == null
                    ? const SizedBox(height: 78)
                    : PressableScale(child: bottom!),
              ),
            ),
          ],
        ),
      ],
    ),
  );
}

/// 14px bold label (`모집 방법 선택` 650:6959) or 13px (`결과물 제목` 650:7051).
class P1Label extends StatelessWidget {
  const P1Label(this.text, {super.key, this.size = 14});

  final String text;
  final double size;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: TextStyle(
      fontSize: size,
      fontWeight: FontWeight.w700,
      height: 1.5,
      color: AppColors.p1Text,
    ),
  );
}

/// 12px #5F6372 note (650:6974).
class P1Note extends StatelessWidget {
  const P1Note(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: const TextStyle(
      fontSize: 12,
      height: 1.5,
      color: AppColors.p1TextSub,
    ),
  );
}
