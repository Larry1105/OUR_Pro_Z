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
    final next = await showFigmaBottomSheet<_ContestFilter>(
      context: context,
      title: '공모전 조건',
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
              title: Text(contest.title),
              subtitle: sectionNote(contest.periodText),
              trailing: const Icon(Icons.chevron_right),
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
      return Column(
        children: [
          FigmaTabHeader(
            title: '캘린더',
            trailing: SizedBox(
              height: 32,
              child: IconButton(
                tooltip: '공모전 조건 열기',
                icon: const Icon(Icons.menu, size: 23),
                onPressed: _openFilters,
              ),
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 35, 20, 24),
              children: [
                _monthCard(contests, demo.events),
                const SizedBox(height: 14),
                if (_filter.labels.isNotEmpty) ...[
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
                  const SizedBox(height: 12),
                ],
                sectionTitle('${_day.month}월 ${_day.day}일', size: 16),
                const SizedBox(height: 14),
                if (visible.isEmpty) sectionNote('조건에 맞는 공모전이 없어요.'),
                if (featured) ...[
                  _contestCard(_samples.first),
                  if (visible.length > 1)
                    ExpansionTile(
                      tilePadding: EdgeInsets.zero,
                      title: sectionNote('접수 중인 다른 공모전 ${visible.length - 1}개'),
                      children: [
                        for (final contest in visible.where(
                          (item) => item != _samples.first,
                        ))
                          _contestCard(contest),
                      ],
                    ),
                ] else ...[
                  if (active.isEmpty && visible.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: sectionNote('마감이 다가오는 공모전'),
                    ),
                  for (final contest in visible) _contestCard(contest),
                ],
                for (final event in events) _eventCard(event),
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
      );
    },
  );

  Widget _monthCard(
    List<ContestItem> contests,
    List<LocalCalendarEvent> events,
  ) {
    final offset = _month.weekday % 7;
    final count = DateTime(_month.year, _month.month + 1, 0).day;
    final weeks = ((offset + count) / 7).ceil();
    return FigmaCard(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: sectionTitle(
                  '${_month.year}년 ${_month.month}월',
                  size: 18,
                ),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: '이전 달',
                iconSize: 15,
                onPressed: () => _changeMonth(-1),
                icon: const Icon(Icons.chevron_left),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                tooltip: '다음 달',
                iconSize: 15,
                onPressed: () => _changeMonth(1),
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
          Row(
            children: [
              for (final weekday in ['일', '월', '화', '수', '목', '금', '토'])
                Expanded(child: Center(child: sectionNote(weekday, size: 11))),
            ],
          ),
          const SizedBox(height: 5),
          for (var week = 0; week < weeks; week++)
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
      ),
    );
  }

  Widget _dayCell(
    int number,
    int count,
    List<ContestItem> contests,
    List<LocalCalendarEvent> events,
  ) {
    if (number < 1 || number > count) return const SizedBox(height: 42);
    final day = DateTime(_month.year, _month.month, number);
    final selected = day == _day;
    final marked =
        contests.any((contest) => contest.isDeadlineOn(day)) ||
        events.any((event) => DateUtils.isSameDay(event.date, day));
    final color = selected ? Colors.white : AppColors.textPrimary;
    return Semantics(
      selected: selected,
      button: true,
      label: '${day.month}월 $number일${marked ? ', 일정 있음' : ''}',
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 5),
        child: Material(
          color: selected ? AppColors.primary : Colors.transparent,
          borderRadius: BorderRadius.circular(6),
          child: InkWell(
            borderRadius: BorderRadius.circular(6),
            onTap: () => _selectDate(day),
            child: SizedBox(
              height: 32,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Text(
                    '$number',
                    style: TextStyle(
                      fontSize: 12,
                      color: color,
                      fontWeight: selected
                          ? FontWeight.bold
                          : FontWeight.normal,
                    ),
                  ),
                  if (marked)
                    Positioned(
                      bottom: 3,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: selected ? Colors.white : AppColors.textMuted,
                          shape: BoxShape.circle,
                        ),
                        child: const SizedBox.square(dimension: 3),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _contestCard(ContestItem contest) {
    final deadline = contest.endDate;
    final remaining = deadline == null
        ? null
        : DateTime.utc(
            deadline.year,
            deadline.month,
            deadline.day,
          ).difference(DateTime.utc(_day.year, _day.month, _day.day)).inDays;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: FigmaCard(
        padding: const EdgeInsets.all(12),
        onTap: () => _openDetail(contest),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: sectionTitle(contest.title, size: 12)),
                if (remaining != null) ...[
                  const SizedBox(width: 8),
                  sectionNote(
                    remaining == 0
                        ? 'D-Day'
                        : remaining < 0
                        ? '마감'
                        : 'D-$remaining',
                    size: 12,
                  ),
                ],
              ],
            ),
            const SizedBox(height: 4),
            sectionNote(
              widget.demoState.addedContestNumbers.contains(contest.number)
                  ? '내 캘린더에 추가됨 ✓'
                  : '공모전을 눌러 내 캘린더에 추가하기 →',
              size: 11,
            ),
          ],
        ),
      ),
    );
  }

  Widget _eventCard(LocalCalendarEvent event) => FigmaCard(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    child: ListTile(
      contentPadding: EdgeInsets.zero,
      leading: event.isTodo
          ? Checkbox(
              value: event.isDone,
              onChanged: (_) => widget.demoState.toggleEventDone(event.id),
            )
          : null,
      title: Text(event.title),
      subtitle: sectionNote(
        [
          event.visibility.label,
          ?event.sharedTeamName,
          event.memo,
        ].where((part) => part.isNotEmpty).join(' · '),
        size: 11,
      ),
      onTap: event.id.startsWith('contest-') ? null : () => _editEvent(event),
      trailing: IconButton(
        tooltip: '일정 삭제',
        icon: const Icon(Icons.close, size: 18),
        onPressed: () => widget.demoState.deleteCalendarEvent(event.id),
      ),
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: _query,
          decoration: const InputDecoration(hintText: '공모전명, 분야, 혜택 검색'),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final group in _filterOptions.keys)
              FigmaTagPill(
                label: group,
                selected: _group == group,
                onTap: () => setState(() => _group = group),
              ),
          ],
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            Expanded(child: sectionTitle(_group)),
            sectionNote('중복 선택 가능', size: 11),
          ],
        ),
        const SizedBox(height: 4),
        for (final item in _filterOptions[_group]!)
          CheckboxListTile(
            dense: true,
            contentPadding: EdgeInsets.zero,
            title: Text(item),
            value: choices.contains(item),
            onChanged: (enabled) => setState(() {
              if (enabled == true) {
                choices.add(item);
              } else {
                choices.remove(item);
              }
            }),
          ),
        OutlinedButton.icon(
          onPressed: _attach,
          icon: const Icon(Icons.add_photo_alternate_outlined),
          label: Text(_image ?? '공모전 사진 첨부 · 선택사항'),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: FilledButton(
                style: sectionSecondaryButton,
                onPressed: () => setState(() {
                  _query.clear();
                  _selected.clear();
                  _image = null;
                }),
                child: const Text('초기화'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: FilledButton(
                onPressed: () => Navigator.pop(
                  context,
                  _ContestFilter(
                    query: _query.text.trim(),
                    categories: _selected,
                    referenceImage: _image,
                  ),
                ),
                child: const Text('필터 적용하기'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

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
          if (filter.labels.isNotEmpty)
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final label in filter.labels)
                  FigmaTagPill(label: label, selected: true),
              ],
            ),
          if (filter.referenceImage case final image?)
            sectionNote('참고 이미지 · $image'),
          const SizedBox(height: 12),
          sectionTitle('조건에 맞는 공모전 ${results.length}개'),
          for (final contest in results)
            Padding(
              padding: const EdgeInsets.only(top: 10),
              child: FigmaCard(
                padding: EdgeInsets.zero,
                child: ListTile(
                  title: sectionTitle(contest.title),
                  subtitle: sectionNote(
                    '${contest.periodText}\n${contest.category}',
                  ),
                  trailing: const Icon(Icons.chevron_right),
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
  if (!demo.addedContestNumbers.contains(contest.number)) {
    final confirmed = await showFigmaBottomSheet<bool>(
      context: context,
      title: '공모전 추가',
      builder: (context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          sectionNote('${date.year}년 ${date.month}월 ${date.day}일'),
          const SizedBox(height: 6),
          sectionTitle(contest.title),
          const SizedBox(height: 8),
          sectionNote('공모전을 내 캘린더에 바로 추가해요.'),
          const SizedBox(height: 16),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('+ 공모전 추가'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return null;
    demo.addContestToCalendar(contest);
  }
  if (!context.mounted) return null;
  final showDate = await showFigmaBottomSheet<bool>(
    context: context,
    title: '공모전을 추가했어요',
    builder: (context) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        sectionNote(contestDate(date)),
        const SizedBox(height: 6),
        sectionTitle(contest.title),
        const SizedBox(height: 8),
        sectionNote('달력에서 공모전과 추가 상태를 확인하세요.'),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          child: const Text('캘린더에서 확인'),
        ),
      ],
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
          icon: Icon(saved ? Icons.bookmark : Icons.bookmark_border),
          onPressed: () => demoState.toggleContestScrap(contest.number),
        ),
        bottom: Row(
          children: [
            Expanded(
              child: FilledButton(
                style: sectionSecondaryButton,
                onPressed: contest.endDate == null && contest.startDate == null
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
            const SizedBox(width: 8),
            Expanded(
              child: FilledButton(
                onPressed: () => _join(context),
                child: const Text('프로젝트 참여하기'),
              ),
            ),
          ],
        ),
        children: [
          Container(
            height: 168,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: const Color(0xFFE1E1E1),
              borderRadius: BorderRadius.circular(8),
            ),
            child: sectionNote('포스터 이미지'),
          ),
          const SizedBox(height: 12),
          sectionTitle(contest.title, size: 19),
          const SizedBox(height: 12),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              if (contest.category.isNotEmpty) _contestTag(contest.category),
              if (date != null) _contestTag('마감 ${contestDate(date)}'),
            ],
          ),
          const SizedBox(height: 10),
          for (final entry in fields.entries)
            _detailRow(entry.key, entry.value),
          if (detail != null) ...[
            const SizedBox(height: 14),
            sectionTitle('공고 내용'),
            const SizedBox(height: 6),
            Text(detail.$3),
          ],
        ],
      );
    },
  );
}

Widget _detailRow(String label, String value) => DecoratedBox(
  decoration: const BoxDecoration(
    border: Border(bottom: BorderSide(color: AppColors.borderLight)),
  ),
  child: Padding(
    padding: const EdgeInsets.symmetric(vertical: 15),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(width: 92, child: sectionNote(label)),
        Expanded(child: Text(value.isEmpty ? '—' : value)),
      ],
    ),
  ),
);

Widget _contestTag(String label) => DecoratedBox(
  decoration: BoxDecoration(
    border: Border.all(color: const Color(0xFF3769B0)),
    borderRadius: BorderRadius.circular(AppRadii.pill),
  ),
  child: Padding(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
    child: sectionTitle(label, size: 11),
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
