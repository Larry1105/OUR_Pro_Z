import 'package:material_ui/material_ui.dart';

class SanctionNotice extends StatefulWidget {
  const SanctionNotice({
    super.key,
    required this.detail,
    required this.blocked,
    required this.onConfirm,
  });

  final Map<String, dynamic> detail;
  final bool blocked;
  final Future<void> Function() onConfirm;

  @override
  State<SanctionNotice> createState() => _SanctionNoticeState();
}

class _SanctionNoticeState extends State<SanctionNotice> {
  bool saving = false;
  bool failed = false;

  Future<void> confirm() async {
    setState(() => saving = true);
    try {
      await widget.onConfirm();
    } catch (_) {
      if (mounted) setState(() => failed = true);
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final end = DateTime.tryParse(widget.detail['ends_at']?.toString() ?? '')
        ?.toLocal();
    final title = !widget.blocked
        ? '운영 정책 위반 경고'
        : end == null
        ? '영구 정지된 계정이에요'
        : '서비스 이용이 제한됐어요';
    return Material(
      color: widget.blocked
          ? Theme.of(context).scaffoldBackgroundColor
          : Colors.black45,
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(title, style: Theme.of(context).textTheme.titleLarge),
                  const SizedBox(height: 16),
                  Text(widget.detail['reason']?.toString() ?? ''),
                  if (end != null) ...[
                    const SizedBox(height: 12),
                    Text('이용 재개 예정  ${end.toString().substring(0, 16)}'),
                  ],
                  if (failed) const Text('확인 내용을 저장하지 못했어요. 다시 시도해 주세요.'),
                  const SizedBox(height: 24),
                  FilledButton(
                    onPressed: saving ? null : confirm,
                    child: Text(widget.blocked ? '로그인 화면으로' : '확인'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
