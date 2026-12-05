import 'package:material_ui/material_ui.dart';

import '../models/demo_models.dart';
import '../state/demo_ui_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common_widgets.dart';

/// Figma 15 일정·할 일 (캘린더 탭) — 흑·백 와이어프레임 기준, STRICTLY UI-ONLY (ZERO HTTP!)
class CalendarScreen extends StatefulWidget {
  const CalendarScreen({
    super.key,
    required this.demoState,
    required this.demoTeamNames,
  });

  final DemoUiState demoState;
  final List<String> demoTeamNames;

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  DateTime _focusedMonth = DateTime(2026, 11, 1);
  DateTime _selectedDay = DateTime(2026, 11, 30);
  String _selectedField = '전체';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      widget.demoState.ensureAssetsLoaded();
    });
  }

  List<String> _availableFields(List<ContestItem> contests) {
    final fields = <String>{'전체'};
    for (final c in contests) {
      final primary = c.category.split('/').first.trim();
      if (primary.isNotEmpty) fields.add(primary);
    }
    return fields.toList();
  }

  Future<void> _openEventEditor({LocalCalendarEvent? existing}) async {
    final titleCtrl = TextEditingController(text: existing?.title ?? '');
    final memoCtrl = TextEditingController(text: existing?.memo ?? '');
    DateTime pickedDate = existing?.date ?? _selectedDay;
    bool isTodo = existing?.isTodo ?? true;
    ScheduleVisibility visibility =
        existing?.visibility ?? ScheduleVisibility.privateOnly;
    final teamChoices = widget.demoTeamNames.isEmpty
        ? ['캠퍼스 서비스 팀', '공모전 기획 팀']
        : widget.demoTeamNames;
    String sharedTeam = existing?.sharedTeamName ?? teamChoices.first;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: EdgeInsets.only(
            left: 18,
            right: 18,
            top: 18,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
          ),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  existing == null ? '할 일 · 일정 추가' : '할 일 · 일정 수정',
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 12),
                TextField(
                  key: const Key('calendar-event-title'),
                  controller: titleCtrl,
                  decoration: const InputDecoration(labelText: '제목'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: memoCtrl,
                  maxLines: 2,
                  decoration: const InputDecoration(labelText: '메모'),
                ),
                const SizedBox(height: 8),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: isTodo,
                  onChanged: (v) => setModalState(() => isTodo = v),
                  title: const Text('체크 가능한 할 일로 등록'),
                ),
                const SizedBox(height: 8),
                const Text(
                  '누구에게 보여줄까요? (공개 범위)',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                SegmentedButton<ScheduleVisibility>(
                  segments: ScheduleVisibility.values
                      .map((v) => ButtonSegment(value: v, label: Text(v.label)))
                      .toList(),
                  selected: {visibility},
                  onSelectionChanged: (s) =>
                      setModalState(() => visibility = s.first),
                ),
                if (visibility == ScheduleVisibility.teamShared) ...[
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    initialValue: teamChoices.contains(sharedTeam)
                        ? sharedTeam
                        : teamChoices.first,
                    decoration: const InputDecoration(labelText: '공유할 팀 선택'),
                    items: teamChoices
                        .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setModalState(() => sharedTeam = v);
                    },
                  ),
                ],
                const SizedBox(height: 14),
                FilledButton(
                  key: const Key('calendar-event-save'),
                  onPressed: () {
                    final title = titleCtrl.text.trim();
                    if (title.isEmpty) return;
                    if (existing == null) {
                      widget.demoState.addCalendarEvent(
                        title: title,
                        date: pickedDate,
                        memo: memoCtrl.text.trim(),
                        isTodo: isTodo,
                        visibility: visibility,
                        sharedTeamName: sharedTeam,
                      );
                    } else {
                      widget.demoState.updateCalendarEvent(
                        existing.id,
                        title: title,
                        date: pickedDate,
                        memo: memoCtrl.text.trim(),
                        isTodo: isTodo,
                        visibility: visibility,
                        sharedTeamName: sharedTeam,
                      );
                    }
                    Navigator.of(ctx).pop();
                    showAppSnackBar(
                      context,
                      '일정이 로컬 상태에 저장되었습니다 (서버 요청 없음).',
                    );
                  },
                  child: Text(existing == null ? '등록하기' : '수정 저장'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showContestDetail(ContestItem contest) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(contest.title, style: const TextStyle(fontSize: 16)),
        content: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              InfoKeyValueRow(label: '접수 기간', value: contest.periodText),
              InfoKeyValueRow(label: '주최/주관', value: contest.organizer),
              InfoKeyValueRow(label: '분야', value: contest.category),
              InfoKeyValueRow(label: '참가 대상', value: contest.target),
              InfoKeyValueRow(label: '주요 시상', value: contest.prize),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('닫기'),
          ),
          FilledButton(
            onPressed: () {
              widget.demoState.addCalendarEvent(
                title: '[공모전 마감] ${contest.title}',
                date: contest.endDate ?? _selectedDay,
                memo: '${contest.organizer} · ${contest.prize}',
                isTodo: true,
                visibility: ScheduleVisibility.privateOnly,
              );
              Navigator.of(ctx).pop();
              showAppSnackBar(context, '캘린더에 공모전 일정을 추가했습니다.');
            },
            child: const Text('캘린더에 추가'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.demoState,
      builder: (context, _) {
        final allContests = widget.demoState.contests;
        final fields = _availableFields(allContests);
        final filteredContests = allContests.where((c) {
          if (_selectedField == '전체') return true;
          return c.category.contains(_selectedField);
        }).toList();

        final contestsOnSelected = filteredContests
            .where((c) => c.isActiveOn(_selectedDay))
            .toList();

        final eventsOnSelected = widget.demoState.events.where((e) {
          return e.date.year == _selectedDay.year &&
              e.date.month == _selectedDay.month &&
              e.date.day == _selectedDay.day;
        }).toList();

        final daysInMonth = DateUtils.getDaysInMonth(
          _focusedMonth.year,
          _focusedMonth.month,
        );
        final firstWeekday =
            DateTime(_focusedMonth.year, _focusedMonth.month, 1).weekday % 7;

        return Column(
          children: [
            const WireframeTabHeader(
              title: '일정·할 일',
              subtitle: '마감부터 오늘 할 일까지 한눈에',
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(18),
                children: [
                  // Month calendar card (monochrome)
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Text(
                                '${_focusedMonth.year}년 ${_focusedMonth.month}월',
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const Spacer(),
                              IconButton(
                                onPressed: () {
                                  setState(() {
                                    _focusedMonth = DateTime(
                                      _focusedMonth.year,
                                      _focusedMonth.month - 1,
                                      1,
                                    );
                                  });
                                },
                                icon: const Icon(Icons.chevron_left, size: 20),
                              ),
                              IconButton(
                                onPressed: () {
                                  setState(() {
                                    _focusedMonth = DateTime(
                                      _focusedMonth.year,
                                      _focusedMonth.month + 1,
                                      1,
                                    );
                                  });
                                },
                                icon: const Icon(Icons.chevron_right, size: 20),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          const Row(
                            children: [
                              _WeekdayLabel('일'),
                              _WeekdayLabel('월'),
                              _WeekdayLabel('화'),
                              _WeekdayLabel('수'),
                              _WeekdayLabel('목'),
                              _WeekdayLabel('금'),
                              _WeekdayLabel('토'),
                            ],
                          ),
                          const SizedBox(height: 6),
                          GridView.builder(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            gridDelegate:
                                const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 7,
                              mainAxisSpacing: 4,
                              crossAxisSpacing: 4,
                              childAspectRatio: 0.95,
                            ),
                            itemCount: firstWeekday + daysInMonth,
                            itemBuilder: (context, idx) {
                              if (idx < firstWeekday) {
                                return const SizedBox.shrink();
                              }
                              final dayNum = idx - firstWeekday + 1;
                              final date = DateTime(
                                _focusedMonth.year,
                                _focusedMonth.month,
                                dayNum,
                              );
                              final isSelected =
                                  date.year == _selectedDay.year &&
                                      date.month == _selectedDay.month &&
                                      date.day == _selectedDay.day;
                              final hasDeadline = filteredContests
                                  .any((c) => c.isDeadlineOn(date));
                              final hasEvent = widget.demoState.events.any(
                                (e) =>
                                    e.date.year == date.year &&
                                    e.date.month == date.month &&
                                    e.date.day == date.day,
                              );

                              return InkWell(
                                borderRadius: BorderRadius.circular(8),
                                onTap: () =>
                                    setState(() => _selectedDay = date),
                                child: Container(
                                  decoration: BoxDecoration(
                                    color: isSelected
                                        ? AppColors.primary
                                        : Colors.transparent,
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Text(
                                        '$dayNum',
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: isSelected
                                              ? FontWeight.w800
                                              : FontWeight.w500,
                                          color: isSelected
                                              ? Colors.white
                                              : AppColors.textPrimary,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Row(
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          if (hasDeadline)
                                            Container(
                                              width: 4,
                                              height: 4,
                                              margin:
                                                  const EdgeInsets.symmetric(
                                                      horizontal: 1),
                                              decoration: BoxDecoration(
                                                shape: BoxShape.circle,
                                                color: isSelected
                                                    ? Colors.white
                                                    : AppColors.textMuted,
                                              ),
                                            ),
                                          if (hasEvent)
                                            Container(
                                              width: 4,
                                              height: 4,
                                              margin:
                                                  const EdgeInsets.symmetric(
                                                      horizontal: 1),
                                              decoration: BoxDecoration(
                                                shape: BoxShape.circle,
                                                color: isSelected
                                                    ? Colors.white
                                                    : AppColors.primary,
                                              ),
                                            ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Selected day header with inline "+ 일정 추가" matching Figma 15
                  Row(
                    children: [
                      Text(
                        '${_selectedDay.month}월 ${_selectedDay.day}일 · 오늘',
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const Spacer(),
                      TextButton(
                        key: const Key('calendar-add-event-button'),
                        onPressed: () => _openEventEditor(),
                        child: const Text('+ 일정 추가'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),

                  if (eventsOnSelected.isEmpty)
                    const Card(
                      child: Padding(
                        padding: EdgeInsets.all(14),
                        child: Text(
                          '등록된 일정이 없습니다. 우측 상단 "+ 일정 추가"를 눌러 보세요.',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                    ),
                  for (final ev in eventsOnSelected) ...[
                    Card(
                      child: ListTile(
                        leading: ev.isTodo
                            ? Checkbox(
                                value: ev.isDone,
                                onChanged: (_) =>
                                    widget.demoState.toggleEventDone(ev.id),
                              )
                            : const Icon(Icons.event_note,
                                color: AppColors.primary),
                        title: Text(
                          ev.title,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            decoration:
                                ev.isDone ? TextDecoration.lineThrough : null,
                          ),
                        ),
                        subtitle: Text(
                          '${ev.visibility.label}${ev.sharedTeamName != null ? " (${ev.sharedTeamName})" : ""}${ev.memo.isNotEmpty ? "\n${ev.memo}" : ""}',
                          style: const TextStyle(fontSize: 12),
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.edit_outlined, size: 18),
                              onPressed: () => _openEventEditor(existing: ev),
                            ),
                            IconButton(
                              icon: const Icon(Icons.delete_outline, size: 18),
                              onPressed: () =>
                                  widget.demoState.deleteCalendarEvent(ev.id),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                  ],
                  const SizedBox(height: 14),

                  // Contest category filter & list (contestsCSV.csv)
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: fields.map((f) {
                        return Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ChoiceChip(
                            label: Text(f),
                            selected: _selectedField == f,
                            onSelected: (_) =>
                                setState(() => _selectedField = f),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                  const SizedBox(height: 8),
                  SectionHeader(
                    title: '공모전 일정 (${contestsOnSelected.length})',
                    subtitle: 'contestsCSV.csv (${allContests.length}건 로드됨)',
                  ),
                  const SizedBox(height: 8),
                  if (contestsOnSelected.isEmpty)
                    const Card(
                      child: Padding(
                        padding: EdgeInsets.all(14),
                        child: Text(
                          '이 날짜에 접수 중인 공모전이 없습니다.',
                          style: TextStyle(color: AppColors.textSecondary),
                        ),
                      ),
                    ),
                  for (final contest in contestsOnSelected) ...[
                    Card(
                      child: ListTile(
                        title: Text(
                          contest.title,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        subtitle: Text(
                          '${contest.periodText}\n${contest.organizer} · ${contest.category}',
                          style: const TextStyle(fontSize: 12),
                        ),
                        isThreeLine: true,
                        trailing: contest.isDeadlineOn(_selectedDay)
                            ? const StatusPill(label: 'D-0', filled: true)
                            : const Icon(Icons.chevron_right, size: 18),
                        onTap: () => _showContestDetail(contest),
                      ),
                    ),
                    const SizedBox(height: 6),
                  ],
                  const SizedBox(height: 10),
                  const DemoOnlyBanner(
                    title: '공모전 · 캘린더',
                    description:
                        'contestsCSV.csv와 로컬 상태로 동작합니다. 일정 추가·수정·완료·팀 공유는 서버 요청을 만들지 않습니다.',
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

class _WeekdayLabel extends StatelessWidget {
  const _WeekdayLabel(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Text(
        text,
        textAlign: TextAlign.center,
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: AppColors.textSecondary,
        ),
      ),
    );
  }
}
