import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../core/config.dart';
import '../core/file_helper.dart';
import '../models/demo_models.dart';
import '../state/demo_ui_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common_widgets.dart';
import 'community_screen.dart';
import 'home_screen.dart';
import 'main_shell.dart';
import 'onboarding_screen.dart';

typedef JoinContest = void Function(ContestItem contest);

final _calendarDates = Expando<DateTime>();

void focusCalendarDate(DemoUiState demo, DateTime day) {
  _calendarDates[demo] = DateUtils.dateOnly(day);
}

String contestDate(DateTime date) =>
    '${date.year}.${date.month.toString().padLeft(2, '0')}.${date.day.toString().padLeft(2, '0')}';

const _contestPalette = [
  Color(0xFF3F72AC),
  Color(0xFFA56A2C),
  Color(0xFF647BA6),
  Color(0xFF785AB4),
  Color(0xFFB4465A),
];

Color _contestColor(ContestItem contest) => switch (contest.number) {
  -1 => const Color(0xFF3F72AC),
  -2 => const Color(0xFFA56A2C),
  -3 => const Color(0xFF647BA6),
  -4 => const Color(0xFF785AB4),
  -5 => const Color(0xFFB4465A),
  final n => _contestPalette[n.abs() % _contestPalette.length],
};

final _samples = [
  _sample(
    -1,
    '대학생 서비스 아이디어 공모전',
    DateTime(2026, 11, 10),
    DateTime(2026, 11, 29),
    '대학생 창업 지원 협회 (예시)',
    '기획/아이디어',
    '전국 대학생 · 2~4인 팀',
    '총 1천만원 · 대상 300만원',
  ),
  _sample(
    -2,
    '캠퍼스 디자인 공모전',
    DateTime(2026, 11, 5),
    DateTime(2026, 11, 26),
    '캠퍼스 디자인 위원회 (예시)',
    '디자인/순수미술/공예',
    '대학생 · 개인 또는 팀',
    '총 500만원',
  ),
  _sample(
    -3,
    '청년 영상 공모전',
    DateTime(2026, 11, 20),
    DateTime(2026, 12, 15),
    '청년 미디어 센터 (예시)',
    '사진/영상/UCC',
    '만 19~34세 청년',
    '총 800만원',
  ),
  _sample(
    -4,
    '한양 창업 아이디어 경진대회',
    DateTime(2026, 12, 1),
    DateTime(2026, 12, 20),
    '한양대학교 창업지원단 (예시)',
    '창업',
    '한양대학교 재학생',
    '총 1,500만원',
  ),
  _sample(
    -5,
    '지역 문제 해결 리빙랩 공모전',
    DateTime(2026, 12, 5),
    DateTime(2027, 1, 10),
    '지역혁신 플랫폼 (예시)',
    '기획/아이디어 · 과학/공학',
    '대학생 · 3~5인 팀',
    '총 2천만원',
  ),
];

ContestItem _sample(
  int id,
  String title,
  DateTime start,
  DateTime end,
  String organizer,
  String category,
  String target,
  String prize,
) => ContestItem(
  number: id,
  title: title,
  periodText: '${contestDate(start)} ~ ${contestDate(end)}',
  startDate: start,
  endDate: end,
  organizer: organizer,
  category: category,
  target: target,
  prize: prize,
);

const _sampleDetails = {
  -1: (
    '입사 지원 시 가산점',
    '제안서 PDF 10쪽 이내',
    '대학생활 속 불편을 해결하는 서비스 아이디어를 모집해요. 문제 정의, 해결 방법, 기대 효과를 담은 제안서를 제출하면 돼요.',
  ),
  -2: ('우수작 교내 전시', '시안 이미지 3장 + 설명서', '우리 학교 공간과 브랜드를 새롭게 보여 줄 디자인을 모집해요.'),
  -3: ('상장 수여 · 해외연수 기회', '3분 이내 영상 (MP4)', '우리 동네의 오늘을 주제로 한 짧은 영상을 모집해요.'),
  -4: ('창업 공간 입주 지원', '사업계획서 + 발표 자료', '창업 아이템과 사업 모델을 겨루는 교내 경진대회예요.'),
  -5: ('실증 지원금 · 인턴 연계', '리빙랩 계획서', '지역 주민과 함께 실제 문제를 해결하는 리빙랩 프로젝트를 모집해요.'),
};

List<ContestItem> calendarContests(DemoUiState demo) => [
  ..._samples,
  ...demo.contests,
];

class CalendarScreen extends StatefulWidget {
  const CalendarScreen({
    super.key,
    required this.demoState,
    required this.demoTeamNames,
    this.onJoinProjectWithContest,
  });

  final DemoUiState demoState;
  final List<String> demoTeamNames;
  final JoinContest? onJoinProjectWithContest;

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

class _CalendarScreenState extends State<CalendarScreen> {
  late DateTime _day =
      _calendarDates[widget.demoState] ?? DateTime(2026, 11, 22);
  late DateTime _month = DateTime(_day.year, _day.month);
  _ContestFilter _filter = const _ContestFilter();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.demoState.ensureAssetsLoaded();
    });
  }

  void _changeMonth(int offset) => setState(() {
    _month = DateTime(_month.year, _month.month + offset);
    final last = DateTime(_month.year, _month.month + 1, 0).day;
    _day = DateTime(_month.year, _month.month, _day.day.clamp(1, last));
    focusCalendarDate(widget.demoState, _day);
  });

  JoinContest? get _joinHandler {
    if (widget.onJoinProjectWithContest case final callback?) return callback;
    final app = context.findAncestorWidgetOfExactType<MainShell>()?.appState;
    if (app == null) return null;
    return (contest) {
      OnboardingScreen.bindDemoState(app, widget.demoState);
      prepareContestMatching(widget.demoState, contest);
      Navigator.popUntil(context, (route) => route.isFirst);
      HomeScreen.tabSelectorFor(app)?.call(1);
    };
  }

  Future<void> _openFilters() async {
    final next = await _showCalendarModal<_ContestFilter>(
      context: context,
      builder: (_) => _ContestFilterEditor(initial: _filter),
    );
    if (!mounted || next == null) return;
    setState(() => _filter = next);
    final date = await openSection<DateTime>(
      context,
      _FilterResults(
        demo: widget.demoState,
        filter: next,
        onJoin: _joinHandler,
      ),
    );
    if (mounted && date != null) _selectDate(date);
  }

  Future<void> _openDetail(ContestItem contest) async {
    final date = await openSection<DateTime>(
      context,
      ContestDetailScreen(
        demoState: widget.demoState,
        contest: contest,
        onJoinProjectWithContest: _joinHandler,
      ),
    );
    if (mounted && date != null) _selectDate(date);
  }

  void _selectDate(DateTime day) => setState(() {
    _day = DateUtils.dateOnly(day);
    _month = DateTime(day.year, day.month);
    focusCalendarDate(widget.demoState, _day);
  });

  Future<void> _quickAdd() async {
    final selected = await showFigmaBottomSheet<ContestItem>(
      context: context,
      title: '공모전 일정 추가',
      builder: (context) => Column(
        children: [
          for (final contest in calendarContests(widget.demoState).where(
            (item) =>
                (item.endDate != null || item.startDate != null) &&
                !widget.demoState.addedContestNumbers.contains(item.number),
          ))
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Container(
                width: 4,
                height: 28,
                decoration: BoxDecoration(
                  color: _contestColor(contest),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              title: Text(
                contest.title,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              subtitle: sectionNote(contest.periodText, size: 11),
              trailing: const Icon(
                Icons.chevron_right,
                color: AppColors.chevronMuted,
              ),
              onTap: () => Navigator.pop(context, contest),
            ),
        ],
      ),
    );
    if (!mounted || selected == null) return;
    final date = await _addContest(context, widget.demoState, selected);
    if (mounted && date != null) _selectDate(date);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.demoState,
    builder: (context, _) {
      final demo = widget.demoState;
      final contests = calendarContests(demo).where(_filter.matches).toList();
      final active = contests
          .where((contest) => contest.isActiveOn(_day))
          .toList();
      final due = active
          .where((contest) => contest.isDeadlineOn(_day))
          .toList();
      final upcoming =
          contests
              .where((contest) => contest.endDate?.isAfter(_day) ?? false)
              .toList()
            ..sort((a, b) => a.endDate!.compareTo(b.endDate!));
      final matches = [
        ...due,
        ...active.where((contest) => !due.contains(contest)),
      ];
      final visible = matches.isEmpty ? upcoming.take(3).toList() : matches;
      final featured =
          _day == DateTime(2026, 11, 22) &&
          _filter.labels.isEmpty &&
          visible.contains(_samples.first);
      final events = demo.events
          .where((event) => DateUtils.isSameDay(event.date, _day))
          .toList();
      final showLegend =
          demo.addedContestNumbers.isNotEmpty ||
          _filter.labels.isNotEmpty ||
          _day != DateTime(2026, 11, 22);
      final dateHeading = _filter.labels.isNotEmpty
          ? '${_day.month}월 ${_day.day}일 · 공모전 일정'
          : (!featured && visible.length > 1)
          ? '${_day.month}월 ${_day.day}일 · 공모전 ${visible.length}개'
          : '${_day.month}월 ${_day.day}일';

      return Material(
        color: AppColors.background,
        child: Column(
          children: [
            FigmaTabHeader(
              title: '캘린더',
              trailing: SizedBox(
                height: 36,
                width: 36,
                child: IconButton(
                  tooltip: '공모전 조건 열기',
                  padding: EdgeInsets.zero,
                  icon: const Icon(
                    Icons.menu,
                    size: 24,
                    color: AppColors.textSecondary,
                  ),
                  onPressed: _openFilters,
                ),
              ),
            ),
            Expanded(
              child: ListView(
                padding: EdgeInsets.fromLTRB(
                  20,
                  12,
                  20,
                  MediaQuery.paddingOf(context).bottom +
                      IosChromeMetrics.glassTabBarClearance +
                      16,
                ),
                children: [
                  _monthCard(contests, demo.events),
                  if (showLegend) ...[
                    const SizedBox(height: 12),
                    _colorLegend(),
                  ],
                  if (_filter.labels.isNotEmpty) ...[
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (final value in _filter.labels)
                          FigmaTagPill(label: value, selected: true),
                        FigmaTagPill(
                          label: '초기화',
                          onTap: () =>
                              setState(() => _filter = const _ContestFilter()),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      SvgPicture.asset(
                        'assets/icons/tile_cal.svg',
                        width: 18,
                        height: 18,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          dateHeading,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            height: 24 / 16,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  for (final event in events) ...[
                    _eventCard(event),
                    const SizedBox(height: 10),
                  ],
                  if (visible.isEmpty)
                    sectionNote('조건에 맞는 공모전이 없어요.', size: 12)
                  else if (featured) ...[
                    _featuredContestCard(_samples.first),
                    if (visible.length > 1)
                      Theme(
                        data: Theme.of(
                          context,
                        ).copyWith(dividerColor: Colors.transparent),
                        child: ExpansionTile(
                          tilePadding: EdgeInsets.zero,
                          title: sectionNote(
                            '접수 중인 다른 공모전 ${visible.length - 1}개',
                            size: 12,
                          ),
                          children: [
                            for (final contest in visible.where(
                              (item) => item != _samples.first,
                            ))
                              _dayContestRowCard(contest),
                          ],
                        ),
                      ),
                  ] else ...[
                    if (active.isEmpty && visible.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: sectionNote('마감이 다가오는 공모전', size: 12),
                      ),
                    for (final contest in visible)
                      _filter.labels.isNotEmpty
                          ? _featuredContestCard(contest)
                          : _dayContestRowCard(contest),
                  ],
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 10,
                    children: [
                      TextButton(
                        onPressed: _quickAdd,
                        child: const Text('+ 공모전 일정 추가'),
                      ),
                      TextButton(
                        key: const Key('calendar-add-event-button'),
                        onPressed: _editEvent,
                        child: const Text('+ 내 일정 추가'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    },
  );

  Widget _colorLegend() => const Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        '● 1개는 원형 점 · 2개 이상은 색상별 분할 막대',
        style: TextStyle(
          fontSize: 10,
          height: 1.5,
          color: AppColors.textPrimary,
        ),
      ),
      SizedBox(height: 3),
      Wrap(
        spacing: 14,
        runSpacing: 4,
        children: [
          Text(
            '● 서비스 아이디어',
            style: TextStyle(
              fontSize: 10,
              height: 1.5,
              color: Color(0xFF3F72AC),
            ),
          ),
          Text(
            '● 캠퍼스 디자인',
            style: TextStyle(
              fontSize: 10,
              height: 1.5,
              color: Color(0xFFA56A2C),
            ),
          ),
          Text(
            '● 청년 영상',
            style: TextStyle(
              fontSize: 10,
              height: 1.5,
              color: Color(0xFF647BA6),
            ),
          ),
        ],
      ),
    ],
  );

  Widget _monthCard(
    List<ContestItem> contests,
    List<LocalCalendarEvent> events,
  ) {
    final offset = _month.weekday % 7;
    final count = DateTime(_month.year, _month.month + 1, 0).day;
    final weeks = ((offset + count) / 7).ceil();
    return FigmaCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${_month.year}년 ${_month.month}월',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    height: 27 / 18,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: '이전 달',
                iconSize: 16,
                color: AppColors.textSecondary,
                onPressed: () => _changeMonth(-1),
                icon: const Icon(Icons.chevron_left),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: '다음 달',
                iconSize: 16,
                color: AppColors.textSecondary,
                onPressed: () => _changeMonth(1),
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              for (final weekday in ['일', '월', '화', '수', '목', '금', '토'])
                Expanded(
                  child: Center(
                    child: Text(
                      weekday,
                      style: const TextStyle(
                        fontSize: 11,
                        height: 17 / 11,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 8),
          for (var week = 0; week < weeks; week++) ...[
            if (week > 0) const SizedBox(height: 6),
            Row(
              children: [
                for (var column = 0; column < 7; column++)
                  Expanded(
                    child: _dayCell(
                      week * 7 + column - offset + 1,
                      count,
                      contests,
                      events,
                    ),
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  List<Color> _dayMarkerColors(
    DateTime day,
    List<ContestItem> contests,
    List<LocalCalendarEvent> events,
  ) {
    final addedNumbers = widget.demoState.addedContestNumbers;
    final colors = <Color>[];
    for (final contest in contests) {
      if (contest.isDeadlineOn(day) &&
          (addedNumbers.isEmpty || addedNumbers.contains(contest.number))) {
        final color = _contestColor(contest);
        if (!colors.contains(color)) colors.add(color);
      }
    }
    if (events.any(
      (event) =>
          DateUtils.isSameDay(event.date, day) &&
          !event.id.startsWith('contest-'),
    )) {
      if (!colors.contains(AppColors.primary)) {
        colors.add(AppColors.primary);
      }
    }
    return colors.take(3).toList();
  }

  Widget _dayCell(
    int number,
    int count,
    List<ContestItem> contests,
    List<LocalCalendarEvent> events,
  ) {
    if (number < 1 || number > count) return const SizedBox(height: 36);
    final day = DateTime(_month.year, _month.month, number);
    final selected = day == _day;
    final markers = _dayMarkerColors(day, contests, events);
    final showMarkers =
        markers.isNotEmpty &&
        (widget.demoState.addedContestNumbers.isNotEmpty ||
            _filter.labels.isNotEmpty ||
            _day != DateTime(2026, 11, 22) ||
            events.any((event) => DateUtils.isSameDay(event.date, day)));
    return Semantics(
      selected: selected,
      button: true,
      label: '${day.month}월 $number일${markers.isNotEmpty ? ', 일정 있음' : ''}',
      child: Material(
        color: selected ? AppColors.primaryDark : Colors.transparent,
        borderRadius: BorderRadius.circular(6),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          borderRadius: BorderRadius.circular(6),
          onTap: () => _selectDate(day),
          child: SizedBox(
            height: 36,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  '$number',
                  style: TextStyle(
                    fontSize: 12,
                    height: 18 / 12,
                    color: selected ? Colors.white : AppColors.textPrimary,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
                  ),
                ),
                const SizedBox(height: 2),
                if (showMarkers)
                  _dayMarkerBar(markers)
                else
                  const SizedBox(height: 6),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _dayMarkerBar(List<Color> colors) {
    if (colors.length == 1) {
      return Container(
        width: 6,
        height: 6,
        decoration: BoxDecoration(
          color: colors.first,
          borderRadius: BorderRadius.circular(3),
        ),
      );
    }
    return ClipRRect(
      borderRadius: BorderRadius.circular(3),
      child: SizedBox(
        width: 27,
        height: 6,
        child: Row(
          children: [
            for (final color in colors) Expanded(child: ColoredBox(color: color)),
          ],
        ),
      ),
    );
  }

  String? _remainingLabel(ContestItem contest) {
    final deadline = contest.endDate;
    if (deadline == null) return null;
    final remaining = DateTime.utc(
      deadline.year,
      deadline.month,
      deadline.day,
    ).difference(DateTime.utc(_day.year, _day.month, _day.day)).inDays;
    return remaining == 0
        ? 'D-Day'
        : remaining < 0
        ? '마감'
        : 'D-$remaining';
  }

  Widget _featuredContestCard(ContestItem contest) {
    final dDay = _remainingLabel(contest);
    final added = widget.demoState.addedContestNumbers.contains(contest.number);
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: FigmaCard(
        elevated: false,
        radius: AppRadii.control,
        padding: const EdgeInsets.all(12),
        onTap: () => _openDetail(contest),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const FigmaIconTile(
                  assetPath: 'assets/icons/tile_trophy.svg',
                  backgroundColor: AppColors.tileCoralBg,
                  size: 26,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    contest.title,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      height: 18 / 12,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
                if (dDay != null) ...[
                  const SizedBox(width: 8),
                  Text(
                    dDay,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      height: 18 / 12,
                      color: AppColors.coralAccent,
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 4),
            Text(
              added ? '내 캘린더에 추가됨 ✓' : '내 캘린더에 추가  +',
              style: const TextStyle(
                fontSize: 11,
                height: 17 / 11,
                color: AppColors.accent,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _dayContestRowCard(ContestItem contest) {
    final dDay = _remainingLabel(contest);
    final subtitleParts = [
      if (contest.category.isNotEmpty) contest.category,
      if (widget.demoState.addedContestNumbers.contains(contest.number))
        '내 캘린더에 추가됨 ✓'
      else
        ?dDay,
    ];
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: FigmaCard(
        elevated: false,
        radius: AppRadii.control,
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 10),
        onTap: () => _openDetail(contest),
        child: Row(
          children: [
            Container(
              width: 4,
              height: 28,
              decoration: BoxDecoration(
                color: _contestColor(contest),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    contest.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      height: 20 / 13,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitleParts.join(' · '),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 10,
                      height: 15 / 10,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            const Text(
              '›',
              style: TextStyle(
                fontSize: 18,
                color: AppColors.textPrimary,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _eventCard(LocalCalendarEvent event) => FigmaCard(
    elevated: false,
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
    onTap: event.id.startsWith('contest-') ? null : () => _editEvent(event),
    child: Row(
      children: [
        if (event.isTodo) ...[
          Checkbox(
            value: event.isDone,
            visualDensity: VisualDensity.compact,
            onChanged: (_) => widget.demoState.toggleEventDone(event.id),
          ),
          const SizedBox(width: 4),
        ],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                event.title,
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                  decoration: event.isDone ? TextDecoration.lineThrough : null,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                [
                  event.visibility.label,
                  ?event.sharedTeamName,
                  event.memo,
                ].where((part) => part.isNotEmpty).join(' · '),
                style: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
        IconButton(
          tooltip: '일정 삭제',
          icon: const Icon(
            Icons.close,
            size: 18,
            color: AppColors.textSecondary,
          ),
          onPressed: () => widget.demoState.deleteCalendarEvent(event.id),
        ),
      ],
    ),
  );

  Future<void> _editEvent([LocalCalendarEvent? event]) async {
    await showFigmaBottomSheet<void>(
      context: context,
      title: event == null ? '할 일 · 일정 추가' : '할 일 · 일정 수정',
      builder: (_) => _EventEditor(
        demo: widget.demoState,
        date: _day,
        teams: widget.demoTeamNames,
        event: event,
      ),
    );
  }
}

Future<T?> _showCalendarModal<T>({
  required BuildContext context,
  required WidgetBuilder builder,
}) => showModalBottomSheet<T>(
  context: context,
  isScrollControlled: true,
  useSafeArea: true,
  barrierColor: AppColors.primary.withValues(alpha: 0.28),
  backgroundColor: AppColors.surface,
  constraints: const BoxConstraints(
    maxWidth: MobileViewportFrame.canvasWidth,
  ),
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(
      top: Radius.circular(AppRadii.bottomSheet),
    ),
  ),
  clipBehavior: Clip.antiAlias,
  builder: (sheetContext) => Padding(
    padding: EdgeInsets.only(
      bottom: MediaQuery.viewInsetsOf(sheetContext).bottom,
    ),
    child: SafeArea(
      top: false,
      child: Builder(builder: builder),
    ),
  ),
);

class _EventEditor extends StatefulWidget {
  const _EventEditor({
    required this.demo,
    required this.date,
    required this.teams,
    this.event,
  });

  final DemoUiState demo;
  final DateTime date;
  final List<String> teams;
  final LocalCalendarEvent? event;

  @override
  State<_EventEditor> createState() => _EventEditorState();
}

class _EventEditorState extends State<_EventEditor> {
  late final _title = TextEditingController(text: widget.event?.title);
  late final _memo = TextEditingController(text: widget.event?.memo);
  late final _teams = {...widget.teams, ?widget.event?.sharedTeamName}.toList();
  late String? _team = widget.event?.sharedTeamName ?? _teams.firstOrNull;
  late bool _todo = widget.event?.isTodo ?? true;
  late ScheduleVisibility _visibility =
      widget.event?.visibility ?? ScheduleVisibility.privateOnly;
  late DateTime _date = widget.event?.date ?? widget.date;

  @override
  void dispose() {
    _title.dispose();
    _memo.dispose();
    super.dispose();
  }

  void _save() {
    final title = _title.text.trim();
    if (title.isEmpty) return;
    final event = widget.event;
    if (event == null) {
      widget.demo.addCalendarEvent(
        title: title,
        date: _date,
        memo: _memo.text.trim(),
        isTodo: _todo,
        visibility: _visibility,
        sharedTeamName: _team,
      );
    } else {
      widget.demo.updateCalendarEvent(
        event.id,
        title: title,
        date: _date,
        memo: _memo.text.trim(),
        isTodo: _todo,
        visibility: _visibility,
        sharedTeamName: _team,
      );
    }
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      TextField(
        key: const Key('calendar-event-title'),
        controller: _title,
        onChanged: (_) => setState(() {}),
        decoration: const InputDecoration(labelText: '제목'),
      ),
      const SizedBox(height: 10),
      TextField(
        controller: _memo,
        maxLines: 2,
        decoration: const InputDecoration(labelText: '메모'),
      ),
      ListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('날짜'),
        trailing: Text(contestDate(_date)),
        onTap: () async {
          final picked = await showDatePicker(
            context: context,
            initialDate: _date,
            firstDate: DateTime(2000),
            lastDate: DateTime(2100),
          );
          if (mounted && picked != null) setState(() => _date = picked);
        },
      ),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        value: _todo,
        onChanged: (value) => setState(() => _todo = value),
        title: const Text('체크 가능한 할 일로 등록'),
      ),
      DropdownButtonFormField<ScheduleVisibility>(
        initialValue: _visibility,
        decoration: const InputDecoration(labelText: '공개 범위'),
        items: ScheduleVisibility.values
            .where(
              (value) =>
                  value != ScheduleVisibility.teamShared || _teams.isNotEmpty,
            )
            .map(
              (value) =>
                  DropdownMenuItem(value: value, child: Text(value.label)),
            )
            .toList(),
        onChanged: (value) {
          if (value != null) setState(() => _visibility = value);
        },
      ),
      if (_visibility == ScheduleVisibility.teamShared) ...[
        const SizedBox(height: 10),
        DropdownButtonFormField<String>(
          initialValue: _team,
          isExpanded: true,
          decoration: const InputDecoration(labelText: '공유할 팀 선택'),
          items: _teams
              .map((team) => DropdownMenuItem(value: team, child: Text(team)))
              .toList(),
          onChanged: (value) => setState(() => _team = value),
        ),
      ],
      const SizedBox(height: 12),
      FilledButton(
        key: const Key('calendar-event-save'),
        onPressed: _title.text.trim().isEmpty ? null : _save,
        child: Text(widget.event == null ? '등록하기' : '수정 저장'),
      ),
    ],
  );
}

const _filterOptions = {
  '공모분야': AppConfig.contestFilterFields,
  '시상규모': AppConfig.contestPrizeScales,
  '수상혜택': AppConfig.contestBenefits,
  '응모대상': AppConfig.contestTargets,
  '주최기관': AppConfig.contestOrganizers,
};

String _normalized(String value) =>
    value.toLowerCase().replaceAll(RegExp(r'[\s·]'), '');

bool _hasAny(String value, String words) => words
    .split('|')
    .any((word) => _normalized(value).contains(_normalized(word)));

int? _prizeAmount(String text) {
  final match = RegExp(r'([\d,]+)\s*(천만|만)\s*원').firstMatch(text);
  if (match == null) return null;
  final amount = int.parse(match[1]!.replaceAll(',', ''));
  return match[2] == '천만' ? amount * 1000 : amount;
}

const _fieldAliases = [
  '기획|아이디어',
  '광고|마케팅',
  '사진|영상|UCC|숏폼',
  '디자인|미술|공예|엠블럼',
  '네이밍|슬로건',
  '캐릭터|만화|게임|웹툰',
  '건축|건설|인테리어',
  '과학|공학|로봇',
  '예체능|패션|음악',
  '전시|페스티벌',
  '문학|시나리오',
  '해외',
  '학술',
  '창업|스타트업',
];
const _benefitAliases = ['가산점', '인턴|정규직|채용', '해외연수|전시', '상용화', '상장|표창'];
const _targetAliases = [
  '청소년|중·고|만14세',
  '제한없음|누구나|전국민',
  '대학생|대학(원)생|대학교재학생',
  '직장인|일반인|일반부',
];
const _organizerAliases = [
  '현대모비스|알리바바|삼성|SK텔레콤|LG전자',
  '중소기업',
  '공단|위원회|진흥원|정부|청|공기업|연구원|공공|특별시|광역시|도청|부',
  '외국계|알리바바',
  '중견기업',
  '협회|재단|비영리',
  '스타트업|벤처',
  '은행|금융',
  '병원',
  '동아리|학생회|학생자치',
];

bool _matchesOption(ContestItem contest, String group, String value) {
  final index = _filterOptions[group]!.indexOf(value);
  switch (group) {
    case '시상규모':
      final amount = _prizeAmount(contest.prize);
      if (amount == null) return false;
      return switch (index) {
        0 => amount < 1000,
        1 => amount >= 1000 && amount < 3000,
        2 => amount >= 3000 && amount < 5000,
        _ => amount >= 5000,
      };
    case '공모분야':
      return _matchAlias(contest.category, index, _fieldAliases);
    case '수상혜택':
      final benefits = _sampleDetails[contest.number]?.$1 ?? contest.prize;
      return _matchAlias(benefits, index, _benefitAliases);
    case '응모대상':
      return _matchAlias(contest.target, index, _targetAliases);
    case '주최기관':
      return _matchAlias(contest.organizer, index, _organizerAliases);
    default:
      return false;
  }
}

bool _matchAlias(String text, int index, List<String> aliases) =>
    index >= 0 &&
    (index >= aliases.length
        ? !aliases.any((terms) => _hasAny(text, terms))
        : _hasAny(text, aliases[index]));

class _ContestFilter {
  const _ContestFilter({
    this.query = '',
    this.categories = const {},
    this.referenceImage,
  });

  final String query;
  final Map<String, Set<String>> categories;
  final String? referenceImage;

  List<String> get labels => [
    if (query.isNotEmpty) query,
    ...categories.values.expand((items) => items),
  ];

  bool matches(ContestItem contest) {
    final benefits = _sampleDetails[contest.number]?.$1 ?? '';
    return _hasAny(
          '${contest.title} ${contest.category} ${contest.prize} $benefits',
          query,
        ) &&
        categories.entries.every(
          (entry) =>
              entry.value.isEmpty ||
              entry.value.any(
                (value) => _matchesOption(contest, entry.key, value),
              ),
        );
  }
}

class _ContestFilterEditor extends StatefulWidget {
  const _ContestFilterEditor({required this.initial});

  final _ContestFilter initial;

  @override
  State<_ContestFilterEditor> createState() => _ContestFilterEditorState();
}

class _ContestFilterEditorState extends State<_ContestFilterEditor> {
  late final _query = TextEditingController(text: widget.initial.query);
  late final _selected = widget.initial.categories.map(
    (key, values) => MapEntry(key, {...values}),
  );
  late String? _image = widget.initial.referenceImage;
  String _group = '공모분야';

  @override
  void dispose() {
    _query.dispose();
    super.dispose();
  }

  Future<void> _attach() async {
    final image = await pickLocalFile(accept: 'image/*');
    if (mounted && image != null) setState(() => _image = image.name);
  }

  @override
  Widget build(BuildContext context) {
    final choices = _selected.putIfAbsent(_group, () => <String>{});
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  '공모전 조건',
                  style: TextStyle(
                    fontSize: 19,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              _sheetCloseButton(context),
            ],
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 44,
            child: TextField(
              controller: _query,
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.textPrimary,
              ),
              decoration: InputDecoration(
                hintText: '공모전명, 분야, 혜택 검색',
                hintStyle: const TextStyle(
                  fontSize: 12,
                  color: AppColors.textPrimary,
                ),
                filled: true,
                fillColor: AppColors.surface,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 11,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppRadii.control),
                  borderSide: const BorderSide(color: AppColors.border),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppRadii.control),
                  borderSide: const BorderSide(color: AppColors.border),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppRadii.control),
                  borderSide: const BorderSide(
                    color: AppColors.primary,
                    width: 1.5,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 14),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final (index, group) in _filterOptions.keys.indexed) ...[
                  if (index > 0) const SizedBox(width: 8),
                  _categoryTabPill(
                    group,
                    selected: _group == group,
                    onTap: () => setState(() => _group = group),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: Text(
                  _group,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              const Text(
                '중복 선택 가능',
                style: TextStyle(fontSize: 11, color: AppColors.textPrimary),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 6,
            runSpacing: 8,
            children: [
              for (final item in _filterOptions[_group]!)
                _filterOptionChip(
                  item,
                  selected: choices.contains(item),
                  onTap: () => setState(() {
                    if (!choices.remove(item)) {
                      choices.add(item);
                    }
                  }),
                ),
            ],
          ),
          const SizedBox(height: 14),
          _DashedAttachBox(
            title: _image ?? '＋  공모전 사진 첨부',
            subtitle: '참고 이미지 · 선택사항',
            onTap: _attach,
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              SizedBox(
                width: 88,
                height: 48,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.surface,
                    foregroundColor: AppColors.textPrimary,
                    minimumSize: const Size(88, 48),
                    padding: EdgeInsets.zero,
                    side: const BorderSide(color: AppColors.border),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadii.control),
                    ),
                    textStyle: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  onPressed: () => setState(() {
                    _query.clear();
                    _selected.clear();
                    _image = null;
                  }),
                  child: const Text('초기화'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: SizedBox(
                  height: 48,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      minimumSize: const Size(0, 48),
                      side: const BorderSide(color: AppColors.borderDark),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppRadii.button),
                      ),
                      textStyle: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    onPressed: () => Navigator.pop(
                      context,
                      _ContestFilter(
                        query: _query.text.trim(),
                        categories: _selected,
                        referenceImage: _image,
                      ),
                    ),
                    child: const Text('필터 적용'),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _categoryTabPill(
    String label, {
    required bool selected,
    required VoidCallback onTap,
  }) {
    final radius = BorderRadius.circular(
      selected ? AppRadii.button : AppRadii.control,
    );
    return Material(
      color: selected ? AppColors.primaryDark : AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(
          color: selected ? AppColors.borderDark : AppColors.border,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        borderRadius: radius,
        child: Container(
          height: 36,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          alignment: Alignment.center,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: selected ? Colors.white : AppColors.textPrimary,
            ),
          ),
        ),
      ),
    );
  }

  Widget _filterOptionChip(
    String label, {
    required bool selected,
    required VoidCallback onTap,
  }) {
    final radius = BorderRadius.circular(AppRadii.control);
    return Material(
      color: selected ? AppColors.lavenderTag : AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: radius,
        side: BorderSide(
          color: selected ? AppColors.primary : AppColors.border,
        ),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        borderRadius: radius,
        child: Container(
          height: 34,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (selected) ...[
                const Icon(
                  Icons.check,
                  size: 13,
                  color: AppColors.primaryDark,
                ),
                const SizedBox(width: 4),
              ],
              Text(
                label,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _DashedAttachBox extends StatelessWidget {
  const _DashedAttachBox({
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: const _DashedBorderPainter(
      color: AppColors.borderControl,
      radius: 4,
    ),
    child: Material(
      color: const Color(0xFFF7F7F7),
      borderRadius: BorderRadius.circular(4),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Container(
          height: 54,
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
          alignment: Alignment.centerLeft,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  height: 20 / 13,
                  color: AppColors.textPrimary,
                ),
              ),
              Text(
                subtitle,
                style: const TextStyle(
                  fontSize: 10,
                  height: 15 / 10,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _DashedBorderPainter extends CustomPainter {
  const _DashedBorderPainter({required this.color, required this.radius});

  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 1
      ..style = PaintingStyle.stroke;
    final path = Path()
      ..addRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(0.5, 0.5, size.width - 1, size.height - 1),
          Radius.circular(radius),
        ),
      );
    for (final metric in path.computeMetrics()) {
      var distance = 0.0;
      while (distance < metric.length) {
        final next = (distance + 5).clamp(0.0, metric.length);
        canvas.drawPath(metric.extractPath(distance, next), paint);
        distance += 8;
      }
    }
  }

  @override
  bool shouldRepaint(covariant _DashedBorderPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.radius != radius;
}

Widget _sheetCloseButton(BuildContext context) => Material(
  color: AppColors.surface,
  shape: RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(AppRadii.control),
    side: const BorderSide(color: AppColors.border),
  ),
  clipBehavior: Clip.antiAlias,
  child: InkWell(
    onTap: () => Navigator.pop(context),
    child: const SizedBox(
      height: 36,
      width: 54,
      child: Center(
        child: Text(
          '닫기',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
        ),
      ),
    ),
  ),
);

class _FilterResults extends StatelessWidget {
  const _FilterResults({required this.demo, required this.filter, this.onJoin});

  final DemoUiState demo;
  final _ContestFilter filter;
  final JoinContest? onJoin;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: demo,
    builder: (context, _) {
      final results = calendarContests(demo).where(filter.matches).toList();
      return SectionPage(
        title: '필터 결과',
        children: [
          if (filter.labels.isNotEmpty) ...[
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final label in filter.labels)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.lavenderTag,
                      border: Border.all(color: AppColors.borderLavender),
                      borderRadius: BorderRadius.circular(14.5),
                    ),
                    child: Text(
                      label,
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
          ],
          if (filter.referenceImage case final image?) ...[
            sectionNote('참고 이미지 · $image', size: 12),
            const SizedBox(height: 8),
          ],
          Text(
            '선택한 조건을 모두 만족하는 공모전 ${results.length}개',
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          for (final contest in results)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: FigmaCard(
                padding: const EdgeInsets.fromLTRB(0, 12, 12, 12),
                onTap: () async {
                  final date = await openSection<DateTime>(
                    context,
                    ContestDetailScreen(
                      demoState: demo,
                      contest: contest,
                      onJoinProjectWithContest: onJoin,
                    ),
                  );
                  if (date != null && context.mounted) {
                    Navigator.pop(context, date);
                  }
                },
                child: Row(
                  children: [
                    Container(
                      width: 4,
                      height: 44,
                      decoration: BoxDecoration(
                        color: _contestColor(contest),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            contest.title,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              height: 1.5,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            contest.periodText,
                            style: const TextStyle(
                              fontSize: 12,
                              height: 1.5,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            contest.category,
                            style: const TextStyle(
                              fontSize: 12,
                              height: 1.5,
                              color: AppColors.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Text(
                      '›',
                      style: TextStyle(
                        fontSize: 18,
                        color: Color(0xFFAAAAAA),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      );
    },
  );
}

Future<DateTime?> _addContest(
  BuildContext context,
  DemoUiState demo,
  ContestItem contest,
) async {
  final date = contest.endDate ?? contest.startDate;
  if (date == null) return null;
  final dateLabel = '${date.year}년 ${date.month}월 ${date.day}일';
  if (!demo.addedContestNumbers.contains(contest.number)) {
    final confirmed = await _showCalendarModal<bool>(
      context: context,
      builder: (sheetContext) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    '공모전 추가',
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
                _sheetCloseButton(sheetContext),
              ],
            ),
            const SizedBox(height: 18),
            Text(
              dateLabel,
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              contest.title,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              '공모전을 내 캘린더에 바로 추가해요.',
              style: TextStyle(fontSize: 12, color: AppColors.textPrimary),
            ),
            const SizedBox(height: 24),
            SizedBox(
              height: 50,
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  side: const BorderSide(color: AppColors.borderDark),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadii.button),
                  ),
                  textStyle: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                onPressed: () => Navigator.pop(sheetContext, true),
                child: const Text('＋ 공모전 추가'),
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              '공개 범위 선택 없이 바로 추가됩니다.',
              style: TextStyle(fontSize: 11, color: AppColors.textPrimary),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true || !context.mounted) return null;
    demo.addContestToCalendar(contest);
  }
  if (!context.mounted) return null;
  final showDate = await _showCalendarModal<bool>(
    context: context,
    builder: (sheetContext) => Padding(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text(
                  '공모전을 추가했어요',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              _sheetCloseButton(sheetContext),
            ],
          ),
          const SizedBox(height: 18),
          Text(
            dateLabel,
            style: const TextStyle(fontSize: 12, color: AppColors.textPrimary),
          ),
          const SizedBox(height: 10),
          Text(
            contest.title,
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            '달력에서 공모전 색상과 추가 상태를 확인하세요.',
            style: TextStyle(fontSize: 12, color: AppColors.textPrimary),
          ),
          const SizedBox(height: 24),
          SizedBox(
            height: 50,
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                side: const BorderSide(color: AppColors.borderDark),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppRadii.button),
                ),
                textStyle: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                ),
              ),
              onPressed: () => Navigator.pop(sheetContext, true),
              child: const Text('캘린더에서 확인'),
            ),
          ),
        ],
      ),
    ),
  );
  return showDate == true ? date : null;
}

class ContestDetailScreen extends StatelessWidget {
  const ContestDetailScreen({
    super.key,
    required this.demoState,
    required this.contest,
    this.onJoinProjectWithContest,
  });

  final DemoUiState demoState;
  final ContestItem contest;
  final JoinContest? onJoinProjectWithContest;

  void _join(BuildContext context) {
    final callback = onJoinProjectWithContest;
    if (callback != null) {
      final navigator = Navigator.of(context);
      navigator.pop();
      callback(contest);
      return;
    }
    prepareContestMatching(demoState, contest);
    Navigator.popUntil(context, (route) => route.isFirst);
    showAppSnackBar(context, '매칭 탭에서 공모전 프로젝트를 준비할 수 있어요.');
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: demoState,
    builder: (context, _) {
      final saved = demoState.scrappedContestNumbers.contains(contest.number);
      final added = demoState.addedContestNumbers.contains(contest.number);
      final detail = _sampleDetails[contest.number];
      final date = contest.endDate;
      final fields = {
        '주최 · 주관': contest.organizer,
        '접수 기간': contest.periodText,
        '응모 대상': contest.target,
        '공모 분야': contest.category,
        '시상 규모': contest.prize,
        '수상 혜택': detail?.$1 ?? '제공된 공고에 별도 혜택 정보가 없어요.',
        if (detail != null) '제출 방법': detail.$2,
      };
      return SectionPage(
        title: '공모전 상세',
        trailing: IconButton(
          tooltip: saved ? '스크랩 취소' : '스크랩',
          icon: SvgPicture.asset(
            saved
                ? 'assets/icons/bookmark_filled.svg'
                : 'assets/icons/bookmark_outline.svg',
            width: 24,
            height: 24,
          ),
          onPressed: () => demoState.toggleContestScrap(contest.number),
        ),
        bottom: Row(
          children: [
            Expanded(
              child: SizedBox(
                height: 53,
                child: FilledButton(
                  style: sectionSecondaryButton.copyWith(
                    minimumSize: const WidgetStatePropertyAll(Size(0, 53)),
                    textStyle: const WidgetStatePropertyAll(
                      TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                    ),
                  ),
                  onPressed:
                      contest.endDate == null && contest.startDate == null
                      ? null
                      : () async {
                          final day = await _addContest(
                            context,
                            demoState,
                            contest,
                          );
                          if (day != null && context.mounted) {
                            Navigator.pop(context, day);
                          }
                        },
                  child: Text(added ? '추가 완료 ✓' : '캘린더에 추가'),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: SizedBox(
                height: 53,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    minimumSize: const Size(0, 53),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppRadii.button),
                    ),
                    textStyle: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  onPressed: () => _join(context),
                  child: const Text('프로젝트 참여하기'),
                ),
              ),
            ),
          ],
        ),
        children: [
          FigmaCard(
            padding: EdgeInsets.zero,
            child: Container(
              height: 170,
              alignment: Alignment.center,
              child: const Text(
                '포스터 이미지',
                style: TextStyle(fontSize: 13, color: AppColors.textMuted),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            contest.title,
            style: const TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              height: 1.5,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              if (contest.category.isNotEmpty) _contestTag(contest.category),
              if (date != null) _contestTag('마감 ${contestDate(date)}'),
            ],
          ),
          const SizedBox(height: 12),
          for (final entry in fields.entries)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _detailRow(entry.key, entry.value),
            ),
          if (detail != null) ...[
            FigmaCard(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    '공고 내용',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      height: 1.5,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    detail.$3,
                    style: const TextStyle(
                      fontSize: 13,
                      height: 1.5,
                      color: Color(0xFF595959),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
          ],
          const Text(
            '공고 원문에서 불러온 정보예요.  공고 원문 보기 →',
            style: TextStyle(
              fontSize: 12,
              height: 1.5,
              color: AppColors.accent,
            ),
          ),
        ],
      );
    },
  );
}

Widget _detailRow(String label, String value) => FigmaCard(
  elevated: false,
  radius: AppRadii.control,
  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
  child: Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      SizedBox(
        width: 80,
        child: Text(
          label,
          style: const TextStyle(
            fontSize: 13,
            height: 1.5,
            color: AppColors.textMuted,
          ),
        ),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: Text(
          value.isEmpty ? '—' : value,
          style: const TextStyle(
            fontSize: 14,
            height: 1.5,
            color: AppColors.textPrimary,
          ),
        ),
      ),
    ],
  ),
);

Widget _contestTag(String label) => Container(
  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
  decoration: BoxDecoration(
    color: AppColors.surface,
    border: Border.all(color: const Color(0xFF3F72AC)),
    borderRadius: BorderRadius.circular(AppRadii.pill),
  ),
  child: Text(
    label,
    style: const TextStyle(
      fontSize: 11,
      fontWeight: FontWeight.w700,
      height: 1.5,
      color: AppColors.textPrimary,
    ),
  ),
);

void prepareContestMatching(DemoUiState demoState, ContestItem contest) {
  demoState.setPendingMatchingIdea(
    ProjectIdea(
      id: 'contest-${contest.number}',
      title: contest.title,
      summary: contest.category,
      description: _sampleDetails[contest.number]?.$3 ?? contest.periodText,
      matchReason: '캘린더에서 선택한 공모전이에요.',
      tags: contest.category
          .split(RegExp(r'\s*·\s*|/'))
          .where((tag) => tag.isNotEmpty)
          .toList(),
      recommendedRoles: const [],
      teamSizeLabel: contest.target,
      durationLabel: contest.periodText,
    ),
  );
}
