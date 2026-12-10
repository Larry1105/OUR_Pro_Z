import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../core/api_exception.dart';
import '../core/config.dart';
import '../models/api_models.dart';
import '../models/demo_models.dart';
import '../state/app_state.dart';
import '../state/demo_ui_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common_widgets.dart';
import 'home_screen.dart';
import 'onboarding_screen.dart';
import 'proposal_screen.dart';

class MatchingScreen extends StatefulWidget {
  const MatchingScreen({
    super.key,
    required this.appState,
    this.demoState,
    this.onSelectTab,
    this.noCandidatesGracePeriod = const Duration(minutes: 5),
    this.clock,
  });

  final AppState appState;
  final DemoUiState? demoState;
  final ValueChanged<int>? onSelectTab;
  final Duration noCandidatesGracePeriod;
  final DateTime Function()? clock;

  @override
  State<MatchingScreen> createState() => _MatchingScreenState();
}

class _MatchingScreenState extends State<MatchingScreen> {
  static const _allGrades = [1, 2, 3, 4, 5, 6];
  static const _suggestedKeywords = ['모바일 앱', 'UX/UI', '사회 문제 해결'];
  final _search = TextEditingController();
  final _keywords = <String>{..._suggestedKeywords};
  final _regions = <String>{};
  final _departments = <String>{};
  final _neededRoles = <String>{};
  final _grades = <int>{};
  RangeValues _size = const RangeValues(3, 5);
  RangeValues _score = const RangeValues(0, 100);
  bool _sameSchool = true;
  String? _university;
  String? _myRole;
  ProjectIdea? _appliedIdea;
  bool _busy = false;
  bool _showStatus = false;
  bool _bioPromptHandled = false;
  String? _dismissedResultId;
  String? _error;
  final Map<String, DateTime> _localSubmittedAt = <String, DateTime>{};
  Timer? _graceTimer;
  String? _graceTimerRequestId;

  AppState get _app => widget.appState;
  DemoUiState get _demo =>
      widget.demoState ?? OnboardingScreen.demoStateFor(_app);
  ValueChanged<int>? get _selectTab =>
      widget.onSelectTab ?? HomeScreen.tabSelectorFor(_app);
  DateTime _now() => (widget.clock ?? DateTime.now)();

  @override
  void initState() {
    super.initState();
    _app.addListener(_syncGraceTimer);
    _demo.addListener(_syncIdea);
    _applyIdea();
    _syncGraceTimer();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _refresh();
    });
  }

  @override
  void dispose() {
    _graceTimer?.cancel();
    _graceTimer = null;
    _graceTimerRequestId = null;
    _app.removeListener(_syncGraceTimer);
    _demo.removeListener(_syncIdea);
    _search.dispose();
    _app.stopPolling();
    super.dispose();
  }

  bool _shouldShowNoCandidates(MatchRequestView? request) {
    if (request == null ||
        request.failureReason != 'no_candidates' ||
        _dismissedResultId == request.requestId) {
      return false;
    }
    if (request.status == 'FAILED') return true;
    if (!request.isActive) return false;
    final startedAt =
        _localSubmittedAt[request.requestId] ?? request.requestedAt;
    if (startedAt == null) return false;
    return _now().toUtc().difference(startedAt.toUtc()) >=
        widget.noCandidatesGracePeriod;
  }

  void _syncGraceTimer() {
    final request = _app.activeRequest;
    final waitingNoCandidates =
        request != null &&
        request.isWaiting &&
        request.failureReason == 'no_candidates' &&
        _dismissedResultId != request.requestId;
    if (!waitingNoCandidates) {
      _graceTimer?.cancel();
      _graceTimer = null;
      _graceTimerRequestId = null;
      return;
    }
    final startedAt =
        _localSubmittedAt[request.requestId] ??
        request.requestedAt ??
        (_localSubmittedAt[request.requestId] = _now());
    final remaining =
        widget.noCandidatesGracePeriod -
        _now().toUtc().difference(startedAt.toUtc());
    if (remaining <= Duration.zero) {
      _graceTimer?.cancel();
      _graceTimer = null;
      _graceTimerRequestId = null;
      return;
    }
    if (_graceTimerRequestId == request.requestId && _graceTimer != null) {
      return;
    }
    _graceTimer?.cancel();
    _graceTimerRequestId = request.requestId;
    _graceTimer = Timer(remaining, () {
      _graceTimer = null;
      _graceTimerRequestId = null;
      if (mounted) setState(() {});
    });
  }

  void _syncIdea() {
    if (_appliedIdea != _demo.pendingMatchingIdea && mounted) {
      setState(_applyIdea);
    }
  }

  void _applyIdea() {
    final next = _demo.pendingMatchingIdea;
    if (next == _appliedIdea) return;
    if (_appliedIdea case final previous?) _keywords.removeAll(previous.tags);
    _appliedIdea = next;
    if (next != null) {
      _keywords
        ..clear()
        ..addAll(next.tags.take(10));
      _showStatus = false;
    }
  }

  Future<void> _refresh() async {
    try {
      await _demo.ensureAssetsLoaded();
      await _app.refreshMatchRequests();
      if (!mounted) return;
      final active = _app.activeRequest;
      if (active?.isWaiting == true) {
        _app.startPollingRequest(active!.requestId);
      }
      if (_appliedIdea == null && active != null) {
        setState(() => _showStatus = true);
      }
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    }
  }

  void _addKeyword(String text) {
    final value = text.trim();
    if (value.isEmpty || _keywords.contains(value)) return;
    if (_keywords.length >= 10 || value.characters.length > 60) {
      showAppSnackBar(
        context,
        '키워드는 최대 10개, 각 60자까지 입력할 수 있어요.',
        isError: true,
      );
      return;
    }
    setState(() {
      _keywords.add(value);
      _search.clear();
    });
  }

  Future<void> _match({MatchRequestView? previous}) async {
    if (_busy) return;
    final current = _app.activeRequest;
    if (previous == null && current != null && current.status != 'DRAFT') {
      setState(() => _showStatus = true);
      return;
    }
    if (_keywords.isEmpty && current == null && previous == null) {
      setState(() => _error = '프로젝트 키워드를 1개 이상 골라 주세요.');
      return;
    }

    if (!_bioPromptHandled &&
        current == null &&
        previous == null &&
        _app.me?.bio?.trim().isNotEmpty != true) {
      setState(() => _busy = true);
      final result = await showFigmaBottomSheet<String>(
        context: context,
        title: '자기소개가 필요해요',
        subtitle: '팀원이 나를 이해할 수 있도록 자기소개를 남겨 주세요.',
        builder: (context) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FilledButton(
              onPressed: () => Navigator.pop(context, 'write'),
              child: const Text('자기소개 작성하기'),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: () => Navigator.pop(context, 'continue'),
              child: const Text('그래도 매칭 진행하기'),
            ),
          ],
        ),
      );
      if (!mounted) return;
      setState(() => _busy = false);
      if (result == 'write') {
        if (_selectTab case final select?) {
          select(4);
        } else {
          await Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => IntroductionScreen(appState: _app),
            ),
          );
        }
        return;
      }
      if (result != 'continue') return;
      _bioPromptHandled = true;
    }

    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (previous != null && current?.requestId == previous.requestId) {
        await _app.cancelMatchRequest(previous.requestId);
      }
      if (previous == null &&
          _myRole != null &&
          _myRole != _app.me?.primaryRole) {
        await _app.updateProfile({'primary_role': _myRole});
      }
      final draft =
          (previous == null ? current : null) ??
          await _app.createMatchRequest(
            regionFilter: previous != null || !_sameSchool
                ? 'SAME_REGION'
                : 'SAME_SCHOOL',
            gradeFilter:
                previous?.gradeFilter ??
                (_grades.isEmpty ? _allGrades : (_grades.toList()..sort())),
            keywords: previous?.keywords ?? _requestKeywords(),
            minTeamSize:
                previous?.minTeamSize ?? _size.start.round().clamp(2, 8),
            maxTeamSize: previous?.maxTeamSize ?? _size.end.round().clamp(2, 8),
            departmentFilter: previous == null
                ? _departments.toList()
                : previous.departmentFilter,
            roleFilter: previous == null
                ? {
                    ..._neededRoles,
                    ..._neededRoles.map(_serverRole),
                  }.take(20).toList()
                : previous.roleFilter,
            minPersonalScore: previous == null
                ? (_score.start == 0 ? null : _score.start.round())
                : previous.minPersonalScore,
            maxPersonalScore: previous == null
                ? (_score.end == 100 ? null : _score.end.round())
                : previous.maxPersonalScore,
          );
      if (!_app.isAuthenticated) return;
      _localSubmittedAt[draft.requestId] = _now();
      try {
        final submitted = await _app.submitMatchRequest(draft.requestId);
        _localSubmittedAt[submitted.requestId] = _now();
      } catch (_) {
        _localSubmittedAt.remove(draft.requestId);
        rethrow;
      }
      if (_appliedIdea != null) {
        _appliedIdea = null;
        _demo.setPendingMatchingIdea(null);
      }
      if (mounted) {
        setState(() => _showStatus = true);
      } else {
        _app.stopPolling();
      }
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted) setState(() => _error = '매칭을 요청할 수 없어요. 다시 시도해 주세요.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  List<String> _requestKeywords() {
    final keywords = _keywords.toList();
    if (!keywords.contains('campus-map') &&
        keywords.length < 10 &&
        _appliedIdea?.id == 'idea-empty-classrooms') {
      keywords.add('campus-map');
    }
    return keywords;
  }

  String _serverRole(String role) => switch (role) {
    '백엔드 개발자' => '백엔드',
    '프론트엔드 개발자' => '프론트엔드',
    '모바일 앱 개발자' => '개발',
    'AI/데이터 엔지니어' || '데이터 분석가' => 'AI/데이터',
    'UI/UX 디자이너' || '그래픽 디자이너' || '브랜드 디자이너' => '디자인',
    '서비스 / 비즈니스 기획자' || '사용자 조사 담당자' => '기획',
    '프로젝트 매니저' || '팀 리더' => 'PM',
    _ => role,
  };

  List<String> _restoreRoles(List<String> roleFilter) {
    final aliases = {
      for (final role in roleFilter)
        if (_serverRole(role) != role) _serverRole(role),
    };
    final filtered = roleFilter
        .where((role) => !aliases.contains(role))
        .toList();
    return filtered.isEmpty ? roleFilter : filtered;
  }

  void _restoreFromRequest(MatchRequestView request) {
    if (request.keywords.isNotEmpty) {
      final currentFolded = _keywords
          .map((k) => k.trim().toLowerCase())
          .toSet();
      final requestFolded = request.keywords
          .map((k) => k.trim().toLowerCase())
          .toSet();
      if (currentFolded.length != requestFolded.length ||
          !currentFolded.containsAll(requestFolded)) {
        final canonicalByLower = <String, String>{
          for (final item in _suggestedKeywords) item.toLowerCase(): item,
          for (final items in AppConfig.keywordCategories.values)
            for (final item in items) item.toLowerCase(): item,
        };
        _keywords
          ..clear()
          ..addAll(
            request.keywords.map((k) => canonicalByLower[k.toLowerCase()] ?? k),
          );
      }
    }
    _sameSchool = request.regionFilter == 'SAME_SCHOOL';
    if (_sameSchool) _university = null;
    final sortedGrades = [...request.gradeFilter]..sort();
    if (sortedGrades.length == _allGrades.length &&
        _allGrades.every(sortedGrades.contains)) {
      _grades.clear();
    } else {
      _grades
        ..clear()
        ..addAll(sortedGrades);
    }
    _departments
      ..clear()
      ..addAll(request.departmentFilter ?? const <String>[]);
    _size = RangeValues(
      request.minTeamSize.clamp(2, 10).toDouble(),
      request.maxTeamSize.clamp(2, 10).toDouble(),
    );
    _score = RangeValues(
      (request.minPersonalScore ?? 0).clamp(0, 100).toDouble(),
      (request.maxPersonalScore ?? 100).clamp(0, 100).toDouble(),
    );
    if (request.roleFilter != null && request.roleFilter!.isNotEmpty) {
      _neededRoles
        ..clear()
        ..addAll(_restoreRoles(request.roleFilter!));
    } else {
      _neededRoles.clear();
    }
  }

  Future<void> _cancel(MatchRequestView request) async {
    if (_busy) return;
    setState(() {
      _error = null;
      _busy = true;
    });
    try {
      await _app.cancelMatchRequest(request.requestId);
      if (mounted) {
        setState(() {
          _restoreFromRequest(request);
          _showStatus = false;
        });
      }
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: Listenable.merge([_app, _demo]),
    builder: (context, _) {
      final current = _app.activeRequest;
      final last = _app.selectedRequest ?? _app.matchRequests.firstOrNull;
      final request = current ?? last;
      final noCandidates = _shouldShowNoCandidates(request);
      final status = _showStatus && current != null || noCandidates;
      final proposalId = current?.status == 'PROPOSED'
          ? current?.proposalId
          : null;
      return Column(
        children: [
          if (status)
            FigmaSubPageHeader(
              title: noCandidates
                  ? '매칭 결과'
                  : proposalId != null
                  ? '받은 제안'
                  : current?.status == 'DRAFT'
                  ? '진행 현황'
                  : '추천 요청 완료',
              onBack: () => setState(() {
                _showStatus = false;
                if (noCandidates) _dismissedResultId = request?.requestId;
              }),
            )
          else
            const FigmaTabHeader(
              title: '매칭',
              subtitle: '부족한 역할을 채워줄 팀원을 추천해 드려요',
            ),
          Expanded(
            child: ListView(
              key: ValueKey(status),
              padding: EdgeInsets.fromLTRB(20, status ? 28 : 19, 20, 14),
              children: [
                if (status)
                  ..._statusContent(request!, noCandidates, proposalId)
                else ...[
                  Row(
                    children: [
                      Expanded(child: _tab('프로젝트 매칭', true, () {})),
                      if (current != null) ...[
                        const SizedBox(width: 6),
                        Expanded(
                          child: _tab(
                            proposalId == null ? '진행 현황' : '받은 제안',
                            false,
                            () => setState(() => _showStatus = true),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 10),
                  if (_appliedIdea case final idea?) ...[
                    FigmaMutedBox(
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              '추천 프로젝트 · ${idea.title}',
                              style: _label,
                            ),
                          ),
                          IconButton(
                            tooltip: '추천 프로젝트 제거',
                            onPressed: () => _demo.setPendingMatchingIdea(null),
                            icon: const Icon(Icons.close, size: 18),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],
                  const Text(
                    '어떤 팀원과 함께할까요?',
                    style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 17),
                  ..._form(),
                ],
                if (status && _error != null) ...[
                  const SizedBox(height: 12),
                  ErrorBanner(
                    message: _error!,
                    onDismiss: () => setState(() => _error = null),
                  ),
                ],
                const SizedBox(height: 16),
                CollapsibleDemoInfo(
                  title: '개발용',
                  children: [
                    if (request != null) ...[
                      SelectableText('request_id: ${request.requestId}'),
                      Text('status: ${request.status}'),
                      if (request.proposalId != null)
                        SelectableText('proposal_id: ${request.proposalId}'),
                      if (request.failureReason != null)
                        Text('failure_reason: ${request.failureReason}'),
                    ],
                    if (_app.me case final me?)
                      SelectableText('user_id: ${me.userId}'),
                    TextButton(onPressed: _refresh, child: const Text('새로고침')),
                  ],
                ),
              ],
            ),
          ),
          if (!status)
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 9, 20, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (_error case final error?) ...[
                    ErrorBanner(
                      message: error,
                      onDismiss: () => setState(() => _error = null),
                    ),
                    const SizedBox(height: 8),
                  ],
                  FilledButton(
                    key: const Key('matching-create-draft-button'),
                    onPressed: _busy ? null : () => _match(),
                    child: Text(_busy ? '매칭 요청 중…' : '매칭하기'),
                  ),
                ],
              ),
            ),
        ],
      );
    },
  );

  List<Widget> _statusContent(
    MatchRequestView request,
    bool noCandidates,
    String? proposalId,
  ) {
    final canCancel =
        request.isLeader(_app.me?.userId ?? '') &&
        (request.status == 'QUEUED' || request.status == 'DRAFT');
    return [
      if (noCandidates) ...[
        const _StatusHeadline(
          icon: Icons.people_outline,
          title: '추천할 팀원을 아직 찾지 못했어요',
          body: '지금 추천할 팀원이 부족해요.',
        ),
        const SizedBox(height: 16),
        FigmaMutedBox(
          child: Text(
            request.regionFilter == 'SAME_SCHOOL'
                ? '다른 대학까지 조건을 넓혀 볼 수 있어요.\n지역과 학년 조건은 유지돼요.'
                : '같은 지역의 대학까지 찾고 있어요. 프로젝트 키워드나 필요한 역할을 바꿔 볼 수 있어요.',
          ),
        ),
        const SizedBox(height: 14),
        FilledButton(
          onPressed: _busy || (request.isActive && !canCancel)
              ? null
              : () async {
                  if (request.regionFilter == 'SAME_SCHOOL') {
                    await _match(previous: request);
                  } else if (request.isActive) {
                    await _cancel(request);
                  } else {
                    setState(() => _dismissedResultId = request.requestId);
                  }
                },
          child: const Text('조건 넓혀서 다시 찾기'),
        ),
        const SizedBox(height: 8),
        OutlinedButton(
          onPressed: _selectTab == null ? null : () => _selectTab!(2),
          child: const Text('구인글 올리기'),
        ),
      ] else if (proposalId != null) ...[
        const _StatusHeadline(
          icon: Icons.people_outline,
          title: '팀 추천이 도착했어요',
          body: '팀원 프로필을 확인하고 참여를 정해 주세요.',
        ),
        const SizedBox(height: 20),
        FilledButton(
          key: const Key('matching-open-proposal-button'),
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => ProposalScreen(
                appState: _app,
                proposalId: proposalId,
                demoState: _demo,
                onSelectTab: _selectTab,
              ),
            ),
          ),
          child: const Text('확정 전 연락 열기'),
        ),
      ] else if (request.status == 'DRAFT') ...[
        const _StatusHeadline(
          icon: Icons.schedule,
          title: '매칭 요청을 제출해 주세요',
          body: '저장된 요청을 이어서 제출할 수 있어요.',
        ),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: _busy ? null : () => _match(),
          child: const Text('매칭하기'),
        ),
      ] else ...[
        const _StatusHeadline(
          icon: Icons.schedule,
          title: 'AI가 팀 구성을 분석하고 있어요',
          body: '추천 팀이 준비되면 알림을 보내드려요',
        ),
        const SizedBox(height: 20),
      ],
      if (canCancel)
        OutlinedButton(
          onPressed: _busy ? null : () => _cancel(request),
          child: const Text('대기 취소'),
        ),
      if (!noCandidates)
        TextButton(
          onPressed: () {
            if (_selectTab case final select?) {
              select(0);
            } else {
              Navigator.maybePop(context);
            }
          },
          child: const Text('홈으로'),
        ),
    ];
  }

  Widget _tab(String title, bool selected, VoidCallback onTap) => FigmaCard(
    color: selected ? AppColors.surfaceSelected : AppColors.surfaceMuted,
    borderColor: selected ? AppColors.primary : Colors.transparent,
    padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 10),
    radius: 4,
    onTap: onTap,
    child: Center(
      child: Text(
        title,
        style: const TextStyle(fontSize: 11, color: AppColors.textSecondary),
      ),
    ),
  );

  List<Widget> _form() {
    final query = _search.text.trim().toLowerCase();
    final found = AppConfig.keywordCategories.values
        .expand((items) => items)
        .followedBy(AppConfig.demoKeywords)
        .where(
          (item) =>
              item.toLowerCase().contains(query) && !_keywords.contains(item),
        );
    return [
      const Text('프로젝트 키워드', style: _label),
      const SizedBox(height: 7),
      const Text('어떤 프로젝트를 할지 키워드로 골라 주세요.', style: _helper),
      const SizedBox(height: 8),
      TextField(
        controller: _search,
        onChanged: (_) => setState(() {}),
        onSubmitted: _addKeyword,
        decoration: const InputDecoration(
          fillColor: AppColors.surfaceMuted,
          isDense: true,
          hintText: '키워드 검색 (예: 전시 기획, 임상 연구, 앱)',
          prefixIcon: Icon(Icons.search, size: 20),
        ),
      ),
      const SizedBox(height: 8),
      if (query.isNotEmpty) ...[
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final item in found.take(9))
              FigmaTagPill(label: item, onTap: () => _addKeyword(item)),
            if (found.isEmpty)
              FigmaTagPill(
                label: '${_search.text.trim()} 추가',
                onTap: () => _addKeyword(_search.text),
              ),
          ],
        ),
        const SizedBox(height: 8),
      ],
      Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final keyword in _keywords)
            FigmaTagPill(
              label: keyword,
              selected: true,
              onRemove: () => setState(() => _keywords.remove(keyword)),
            ),
        ],
      ),
      Wrap(
        spacing: 12,
        children: [
          _textLink('분야별 전체 키워드 보기 ▾', _pickKeywords),
          _textLink('직접 입력 +', _directKeyword),
        ],
      ),
      const SizedBox(height: 9),
      _field(
        '지역',
        FigmaDropdownField(
          value: _regions.isEmpty ? '지역 무관' : _regions.join(', '),
          onTap: () async {
            final result = await _pickMany(
              '대한민국 지역 선택',
              AppConfig.koreanRegions,
              _regions,
              clearLabel: '지역 무관',
            );
            if (result != null && mounted) {
              setState(
                () => _regions
                  ..clear()
                  ..addAll(result),
              );
            }
          },
        ),
      ),
      const Text('대학 범위', style: _label),
      Row(
        children: [
          SizedBox.square(
            dimension: 25,
            child: Checkbox(
              value: _sameSchool,
              onChanged: (value) => setState(() {
                _sameSchool = value!;
                if (_sameSchool) _university = null;
              }),
            ),
          ),
          const SizedBox(width: 4),
          _textLink(
            '같은 대학만',
            () => setState(() {
              _sameSchool = !_sameSchool;
              if (_sameSchool) _university = null;
            }),
          ),
        ],
      ),
      if (_sameSchool)
        const Text('같은 대학 학생만 추천받아요.', style: _helper)
      else
        FigmaDropdownField(
          value: _university ?? '다른 대학 검색',
          onTap: _pickUniversity,
        ),
      const SizedBox(height: 18),
      _field(
        '학년',
        FigmaDropdownField(
          value: _grades.isEmpty
              ? '무관'
              : (_grades.toList()..sort())
                    .map((grade) => '$grade학년')
                    .join(', '),
          onTap: () async {
            final result = await _pickMany(
              '학년 선택',
              [for (final grade in _allGrades) '$grade학년'],
              _grades.map((grade) => '$grade학년').toSet(),
              clearLabel: '무관',
            );
            if (result != null && mounted) {
              setState(
                () => _grades
                  ..clear()
                  ..addAll(result.map((grade) => int.parse(grade[0]))),
              );
            }
          },
        ),
      ),
      _field(
        '전공',
        FigmaDropdownField(
          value: _departments.isEmpty ? '전공 무관' : _departments.join(', '),
          onTap: _pickDepartments,
        ),
      ),
      _field(
        '인원 범위',
        _range(
          _size,
          min: 2,
          max: 10,
          unit: '명',
          showBounds: true,
          onChanged: (value) => setState(() => _size = value),
        ),
      ),
      _field(
        '개인 점수 (0~100)',
        _range(
          _score,
          min: 0,
          max: 100,
          unit: '점',
          onChanged: (value) => setState(() => _score = value),
        ),
      ),
      _field(
        '맡을 역할',
        FigmaMutedBox(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _myRole ?? _app.me?.primaryRole ?? '서비스 / 비즈니스 기획자',
                style: _label,
              ),
              _textLink(
                '11개 분류에서 역할 선택 · 변경하기 →',
                () => _pickRole(needed: false),
              ),
              if (_myRole != null && _myRole != _app.me?.primaryRole)
                const Text('매칭 요청 시 프로필의 대표 역할에도 적용돼요.', style: _helper),
            ],
          ),
        ),
      ),
      const Text('필요한 역할 추가', style: _label),
      const SizedBox(height: 8),
      Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final role in _neededRoles)
            FigmaTagPill(
              label: role,
              selected: true,
              onRemove: () => setState(() => _neededRoles.remove(role)),
            ),
          FigmaTagPill(label: '+ 역할 추가', onTap: () => _pickRole(needed: true)),
        ],
      ),
      if (_regions.isNotEmpty || _university != null || _size.end > 8) ...[
        const SizedBox(height: 12),
        Text(
          [
            if (_regions.isNotEmpty || _university != null)
              '현재 매칭은 같은 대학 또는 같은 지역 범위에서 진행돼요.',
            if (_size.end > 8) '현재 매칭은 최대 8명까지 지원해요.',
          ].join(' '),
          style: _helper,
        ),
      ],
    ];
  }

  Widget _range(
    RangeValues value, {
    required int min,
    required int max,
    required String unit,
    required ValueChanged<RangeValues> onChanged,
    bool showBounds = false,
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        '${value.start.round()}$unit ~ ${value.end.round()}$unit',
        style: _label,
      ),
      RangeSlider(
        values: value,
        min: min.toDouble(),
        max: max.toDouble(),
        divisions: max - min,
        labels: RangeLabels(
          '${value.start.round()}$unit',
          '${value.end.round()}$unit',
        ),
        onChanged: onChanged,
      ),
      if (showBounds)
        const Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('최소 2명', style: _helper),
            Text('최대 10명', style: _helper),
          ],
        ),
    ],
  );

  Widget _field(String label, Widget child) => Padding(
    padding: const EdgeInsets.only(bottom: 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(label, style: _label),
        const SizedBox(height: 8),
        child,
      ],
    ),
  );

  Widget _textLink(String label, VoidCallback onTap) => TextButton(
    style: TextButton.styleFrom(
      padding: EdgeInsets.zero,
      minimumSize: const Size(0, 32),
      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    ),
    onPressed: onTap,
    child: Text(
      label,
      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
    ),
  );

  Future<void> _directKeyword() async {
    final keyword = await showFigmaBottomSheet<String>(
      context: context,
      title: '키워드 직접 입력',
      builder: (context) => const _KeywordInput(),
    );
    if (keyword != null && mounted) _addKeyword(keyword);
  }

  Future<void> _pickKeywords() async {
    final picked = await showFigmaBottomSheet<String>(
      context: context,
      title: '분야별 전체 키워드',
      builder: (context) => Column(
        children: [
          for (final category in AppConfig.keywordCategories.entries)
            ExpansionTile(
              title: Text(category.key),
              children: [
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final keyword in category.value)
                        FigmaTagPill(
                          label: keyword,
                          selected: _keywords.contains(keyword),
                          onTap: () => Navigator.pop(context, keyword),
                        ),
                    ],
                  ),
                ),
              ],
            ),
        ],
      ),
    );
    if (picked != null && mounted) _addKeyword(picked);
  }

  Future<void> _pickRole({required bool needed}) async {
    final selected = await showFigmaBottomSheet<Set<String>>(
      context: context,
      title: needed ? '필요한 역할 선택' : '역할 선택',
      subtitle: '11개 분류에서 역할을 골라 주세요.',
      builder: (context) => _RolePicker(
        multiple: needed,
        selected: needed ? _neededRoles : {?(_myRole ?? _app.me?.primaryRole)},
      ),
    );
    if (selected == null || !mounted) return;
    setState(() {
      if (needed) {
        _neededRoles
          ..clear()
          ..addAll(selected);
      } else {
        _myRole = selected.single;
      }
    });
  }

  Future<void> _pickUniversity() async {
    await _demo.ensureAssetsLoaded();
    if (!mounted) return;
    final options = _demo.universities
        .map((item) => item.displayLabel)
        .toSet()
        .toList();
    final picked = await _pickMany(
      '다른 대학 검색',
      options,
      {?_university},
      clearLabel: '대학 무관',
      quickChoice: '같은 대학',
      searchHint: '대학명 검색',
      single: true,
    );
    if (picked == null || !mounted) return;
    setState(() {
      _sameSchool = picked.contains('같은 대학');
      _university = _sameSchool ? null : picked.firstOrNull;
    });
  }

  Future<void> _pickDepartments() async {
    await _demo.ensureAssetsLoaded();
    if (!mounted) return;
    final self = _app.me?.department;
    final options = <String>{
      if (self != null && self.isNotEmpty) self,
      for (final university in _demo.universities) ...university.departments,
    }.toList()..sort();
    final picked = await _pickMany(
      '다른 전공 검색',
      options,
      _departments,
      clearLabel: '전공 무관',
      searchHint: '전공명 검색',
      quickChoice: self?.isNotEmpty == true ? '동일 전공' : null,
    );
    if (picked == null || !mounted) return;
    if (picked.remove('동일 전공') && self != null) picked.add(self);
    setState(
      () => _departments
        ..clear()
        ..addAll(picked),
    );
  }

  Future<Set<String>?> _pickMany(
    String title,
    List<String> options,
    Set<String> current, {
    required String clearLabel,
    String? quickChoice,
    String? searchHint,
    bool single = false,
  }) => showFigmaBottomSheet<Set<String>>(
    context: context,
    title: title,
    builder: (context) => _ConditionPicker(
      options: options,
      selection: current,
      clearLabel: clearLabel,
      searchHint: searchHint,
      single: single,
      quickChoice: quickChoice,
    ),
  );
}

const _label = TextStyle(fontSize: 14, fontWeight: FontWeight.w700);
const _helper = TextStyle(
  fontSize: 12,
  color: AppColors.textSecondary,
  height: 1.4,
);

class _RolePicker extends StatefulWidget {
  const _RolePicker({required this.multiple, required this.selected});

  final bool multiple;
  final Set<String> selected;

  @override
  State<_RolePicker> createState() => _RolePickerState();
}

class _RolePickerState extends State<_RolePicker> {
  late final _selected = {...widget.selected};
  String _category = AppConfig.roleCategories.keys.first;

  @override
  Widget build(BuildContext context) {
    final roles = AppConfig.roleCategories[_category]!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              for (final category in AppConfig.roleCategories.keys)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: FigmaTagPill(
                    label: category,
                    selected: category == _category,
                    onTap: () => setState(() => _category = category),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        Text('$_category · ${roles.length}개 역할', style: _label),
        const SizedBox(height: 6),
        for (final role in roles)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(role),
            trailing: Icon(
              _selected.contains(role)
                  ? Icons.check_circle_outline
                  : Icons.radio_button_off,
              size: 18,
            ),
            onTap: () => setState(() {
              if (widget.multiple) {
                if (!_selected.remove(role) && _selected.length < 20) {
                  _selected.add(role);
                }
              } else {
                _selected
                  ..clear()
                  ..add(role);
              }
            }),
          ),
        const SizedBox(height: 10),
        FigmaMutedBox(
          child: Text(
            _selected.isEmpty
                ? '선택한 역할이 없어요'
                : '선택한 역할 · ${_selected.join(', ')}',
            style: _helper,
          ),
        ),
        const SizedBox(height: 10),
        FilledButton(
          onPressed: widget.multiple || _selected.isNotEmpty
              ? () => Navigator.pop(context, _selected)
              : null,
          child: const Text('선택 완료'),
        ),
      ],
    );
  }
}

class _KeywordInput extends StatefulWidget {
  const _KeywordInput();
  @override
  State<_KeywordInput> createState() => _KeywordInputState();
}

class _KeywordInputState extends State<_KeywordInput> {
  String _value = '';

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      TextField(
        autofocus: true,
        maxLength: 60,
        decoration: const InputDecoration(hintText: '프로젝트 키워드'),
        onChanged: (text) => setState(() => _value = text),
        onSubmitted: (text) => Navigator.pop(context, text),
      ),
      FilledButton(
        onPressed: _value.trim().isEmpty
            ? null
            : () => Navigator.pop(context, _value),
        child: const Text('추가'),
      ),
    ],
  );
}

class _ConditionPicker extends StatefulWidget {
  const _ConditionPicker({
    required this.options,
    required this.selection,
    required this.clearLabel,
    this.searchHint,
    this.quickChoice,
    required this.single,
  });

  final List<String> options;
  final Set<String> selection;
  final String clearLabel;
  final String? searchHint;
  final String? quickChoice;
  final bool single;

  @override
  State<_ConditionPicker> createState() => _ConditionPickerState();
}

class _ConditionPickerState extends State<_ConditionPicker> {
  late final _chosen = {...widget.selection};
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final matches = widget.options.where(
      (value) => value.toLowerCase().contains(_query),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Wrap(
          spacing: 8,
          children: [
            FigmaTagPill(
              label: widget.clearLabel,
              selected: _chosen.isEmpty,
              onTap: () => setState(_chosen.clear),
            ),
            if (widget.quickChoice case final option?)
              FigmaTagPill(
                label: option,
                selected: _chosen.contains(option),
                onTap: () => setState(
                  () => _chosen
                    ..clear()
                    ..add(option),
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),
        if (widget.searchHint case final hint?) ...[
          TextField(
            decoration: InputDecoration(
              hintText: hint,
              prefixIcon: const Icon(Icons.search),
            ),
            onChanged: (value) =>
                setState(() => _query = value.trim().toLowerCase()),
          ),
          const SizedBox(height: 8),
        ],
        if (matches.isEmpty) const FigmaMutedBox(child: Text('검색 결과가 없어요')),
        for (final option in matches.take(widget.searchHint == null ? 20 : 30))
          CheckboxListTile(
            title: Text(option),
            contentPadding: EdgeInsets.zero,
            value: _chosen.contains(option),
            controlAffinity: ListTileControlAffinity.leading,
            onChanged: (selected) => setState(() {
              if (widget.single) _chosen.clear();
              if (selected == true && _chosen.length < 20) {
                if (widget.quickChoice != null) {
                  _chosen.remove(widget.quickChoice);
                }
                _chosen.add(option);
              } else {
                _chosen.remove(option);
              }
            }),
          ),
        const SizedBox(height: 8),
        FilledButton(
          onPressed: () => Navigator.pop(context, _chosen),
          child: const Text('선택 완료'),
        ),
      ],
    );
  }
}

class _StatusHeadline extends StatelessWidget {
  const _StatusHeadline({
    required this.icon,
    required this.title,
    required this.body,
  });

  final IconData icon;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) => FigmaMutedBox(
    child: Column(
      children: [
        Icon(icon, size: 34),
        const SizedBox(height: 12),
        Text(
          title,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 8),
        Text(body, textAlign: TextAlign.center, style: _helper),
      ],
    ),
  );
}
