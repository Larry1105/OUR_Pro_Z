import 'dart:async';

import 'package:flutter_svg/flutter_svg.dart';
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
  final _description = TextEditingController();
  final _keywords = <String>{..._suggestedKeywords};
  final _regions = <String>{};
  final _departments = <String>{};
  final _neededRoles = <String>{};
  final _grades = <int>{};
  RangeValues _size = const RangeValues(3, 5);
  RangeValues _score = const RangeValues(0, 100);
  bool _scoreRangeEnabled = false;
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
    _description.dispose();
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
        builder: (context) => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const FigmaCard(
              padding: EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '자기소개를 작성하지 않아 매칭이 제한돼요',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                      height: 1.55,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  SizedBox(height: 12),
                  Text(
                    '추천 매칭 · 구인글 지원 · 공모전 매칭 모두\n자기소개를 작성해야 이용할 수 있어요.',
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.55,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            FilledButton(
              onPressed: () => Navigator.pop(context, 'write'),
              child: const Text('자기소개 작성하러 가기'),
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
                ? (!_scoreRangeEnabled || _score.start == 0
                      ? null
                      : _score.start.round())
                : previous.minPersonalScore,
            maxPersonalScore: previous == null
                ? (!_scoreRangeEnabled || _score.end == 100
                      ? null
                      : _score.end.round())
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
    _scoreRangeEnabled =
        request.minPersonalScore != null || request.maxPersonalScore != null;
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

  void _goHome() {
    if (_selectTab case final select?) {
      select(0);
    } else {
      Navigator.maybePop(context);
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
      final canCancel =
          request != null &&
          request.isLeader(_app.me?.userId ?? '') &&
          (request.status == 'QUEUED' || request.status == 'DRAFT');

      if (status) {
        return _buildStatusScaffold(
          request: request!,
          noCandidates: noCandidates,
          proposalId: proposalId,
          canCancel: canCancel,
        );
      }

      return ColoredBox(
        color: AppColors.background,
        child: Column(
          children: [
            FigmaTabHeader(
              title: '매칭',
              titleStyle: const TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.w700,
                height: 35 / 26,
                color: AppColors.textPrimary,
              ),
              subtitle: _appliedIdea != null
                  ? '추천 프로젝트 · ${_appliedIdea!.title}'
                  : '프로젝트에 필요한 역할과 조건을 골라주세요.',
              trailing: _appliedIdea != null
                  ? IconButton(
                      tooltip: '추천 프로젝트 제거',
                      onPressed: () => _demo.setPendingMatchingIdea(null),
                      icon: const Icon(
                        Icons.close,
                        size: 20,
                        color: AppColors.textSecondary,
                      ),
                    )
                  : null,
            ),
            Expanded(
              child: ListView(
                key: const ValueKey(false),
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 14),
                children: [
                  if (current != null || _appliedIdea != null) ...[
                    Row(
                      children: [
                        Expanded(
                          child: _ModeTabPill(
                            title: '프로젝트 매칭',
                            selected: true,
                            onTap: () {},
                          ),
                        ),
                        if (current != null) ...[
                          const SizedBox(width: 6),
                          Expanded(
                            child: _ModeTabPill(
                              title: proposalId == null ? '진행 현황' : '받은 제안',
                              selected: false,
                              onTap: () => setState(() => _showStatus = true),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 12),
                  ],
                  Text(
                    _appliedIdea != null ? '어떤 팀원과 함께할까요?' : '팀원 조건',
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      height: 1.5,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 20),
                  ..._form(),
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
            Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                8,
                20,
                MediaQuery.paddingOf(context).bottom +
                    IosChromeMetrics.glassTabBarHeight +
                    IosChromeMetrics.glassTabBarBottomGap +
                    12,
              ),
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
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 53),
                      textStyle: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        height: 1.5,
                      ),
                    ),
                    onPressed: _busy ? null : () => _match(),
                    child: Text(
                      _busy
                          ? '매칭 요청 중…'
                          : (_appliedIdea != null ? '매칭하기' : '팀원 찾기'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    },
  );

  Widget _buildStatusScaffold({
    required MatchRequestView request,
    required bool noCandidates,
    required String? proposalId,
    required bool canCancel,
  }) {
    final isWaiting = !noCandidates && proposalId == null && request.status != 'DRAFT';
    final headerTitle = noCandidates
        ? '매칭 결과'
        : proposalId != null
        ? '받은 제안'
        : request.status == 'DRAFT'
        ? '진행 현황'
        : null;

    return ColoredBox(
      color: AppColors.background,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _MatchingStatusHeader(
            title: headerTitle,
            onBack: () => setState(() {
              _showStatus = false;
              if (noCandidates) _dismissedResultId = request.requestId;
            }),
          ),
          Expanded(
            child: ListView(
              key: const ValueKey(true),
              padding: const EdgeInsets.fromLTRB(24, 36, 24, 16),
              children: [
                if (noCandidates) ...[
                  Center(
                    child: Container(
                      width: 104,
                      height: 104,
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(AppRadii.card),
                      ),
                      alignment: Alignment.center,
                      child: SvgPicture.asset(
                        'assets/icons/matching_empty_search.svg',
                        width: 46,
                        height: 46,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 210),
                      child: const Text(
                        '추천할 팀원을 아직 찾지 못했어요',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          height: 1.5,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    '지금 추천할 팀원이 부족해요.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 14,
                      height: 1.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 14),
                  FigmaCard(
                    elevated: false,
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      children: [
                        Text(
                          request.regionFilter == 'SAME_SCHOOL'
                              ? '‘다른 대학’까지 넓혀서 다시 찾을 수 있어요'
                              : '같은 지역의 대학까지 찾고 있어요',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            height: 1.5,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          request.regionFilter == 'SAME_SCHOOL'
                              ? '지역 · 학년 조건은 그대로 유지돼요.'
                              : '프로젝트 키워드나 필요한 역할을 바꿔 볼 수 있어요.',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            fontSize: 12,
                            height: 1.5,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ] else if (proposalId != null) ...[
                  Center(
                    child: Container(
                      width: 112,
                      height: 112,
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(AppRadii.card),
                      ),
                      alignment: Alignment.center,
                      child: const Icon(
                        Icons.people_outline,
                        size: 48,
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    '팀 추천이 도착했어요',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      height: 1.5,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    '팀원 프로필을 확인하고 참여를 정해 주세요.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 14,
                      height: 1.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ] else if (request.status == 'DRAFT') ...[
                  Center(
                    child: Container(
                      width: 112,
                      height: 112,
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(AppRadii.card),
                      ),
                      alignment: Alignment.center,
                      child: const Icon(
                        Icons.schedule,
                        size: 48,
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    '매칭 요청을 제출해 주세요',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      height: 1.5,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    '저장된 요청을 이어서 제출할 수 있어요.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 14,
                      height: 1.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ] else ...[
                  const SizedBox(height: 24),
                  Center(
                    child: Container(
                      width: 112,
                      height: 112,
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(AppRadii.card),
                      ),
                      alignment: Alignment.center,
                      child: SvgPicture.asset(
                        'assets/icons/paper_plane.svg',
                        width: 52,
                        height: 52,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'AI가 팀 구성을 분석하고 있어요',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w700,
                      height: 1.5,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    '추천 팀이 준비되면 알림을 보내드려요',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 14,
                      height: 1.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
                if (_error != null) ...[
                  const SizedBox(height: 14),
                  ErrorBanner(
                    message: _error!,
                    onDismiss: () => setState(() => _error = null),
                  ),
                ],
                const SizedBox(height: 24),
                CollapsibleDemoInfo(
                  title: '개발용',
                  children: [
                    SelectableText('request_id: ${request.requestId}'),
                    Text('status: ${request.status}'),
                    if (request.proposalId != null)
                      SelectableText('proposal_id: ${request.proposalId}'),
                    if (request.failureReason != null)
                      Text('failure_reason: ${request.failureReason}'),
                    if (_app.me case final me?)
                      SelectableText('user_id: ${me.userId}'),
                    TextButton(onPressed: _refresh, child: const Text('새로고침')),
                  ],
                ),
              ],
            ),
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(
              24,
              10,
              24,
              MediaQuery.paddingOf(context).bottom +
                  IosChromeMetrics.glassTabBarHeight +
                  IosChromeMetrics.glassTabBarBottomGap +
                  12,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (noCandidates) ...[
                  FilledButton(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 53),
                    ),
                    onPressed: _busy || (request.isActive && !canCancel)
                        ? null
                        : () async {
                            if (request.regionFilter == 'SAME_SCHOOL') {
                              await _match(previous: request);
                            } else if (request.isActive) {
                              await _cancel(request);
                            } else {
                              setState(
                                () => _dismissedResultId = request.requestId,
                              );
                            }
                          },
                    child: const Text('조건 넓혀서 다시 찾기'),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton(
                    onPressed: _selectTab == null ? null : () => _selectTab!(2),
                    child: const Text('구인글 올리기'),
                  ),
                  if (canCancel) ...[
                    const SizedBox(height: 6),
                    TextButton(
                      onPressed: _busy ? null : () => _cancel(request),
                      child: const Text('대기 취소'),
                    ),
                  ],
                ] else if (proposalId != null) ...[
                  FilledButton(
                    key: const Key('matching-open-proposal-button'),
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 53),
                    ),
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
                  const SizedBox(height: 8),
                  OutlinedButton(
                    onPressed: _goHome,
                    child: const Text('홈으로'),
                  ),
                ] else if (request.status == 'DRAFT') ...[
                  FilledButton(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 53),
                    ),
                    onPressed: _busy ? null : () => _match(),
                    child: const Text('매칭하기'),
                  ),
                  if (canCancel) ...[
                    const SizedBox(height: 8),
                    OutlinedButton(
                      onPressed: _busy ? null : () => _cancel(request),
                      child: const Text('대기 취소'),
                    ),
                  ],
                ] else if (isWaiting) ...[
                  FilledButton(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size(0, 53),
                    ),
                    onPressed: _goHome,
                    child: const Text('홈으로'),
                  ),
                  if (canCancel) ...[
                    const SizedBox(height: 8),
                    OutlinedButton(
                      onPressed: _busy ? null : () => _cancel(request),
                      child: const Text('대기 취소'),
                    ),
                  ],
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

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
      if (_appliedIdea == null) ...[
        const Text('프로젝트 키워드', style: _fieldLabel),
        const SizedBox(height: 10),
        const Text('어떤 프로젝트를 할지 키워드로 골라 주세요.', style: _helper),
        const SizedBox(height: 10),
        DecoratedBox(
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(AppRadii.control),
          ),
          child: TextField(
            controller: _search,
            onChanged: (_) => setState(() {}),
            onSubmitted: _addKeyword,
            style: const TextStyle(fontSize: 15, color: AppColors.textPrimary),
            decoration: InputDecoration(
              filled: true,
              fillColor: AppColors.surface,
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 13,
              ),
              hintText: '키워드 검색 (예: 전시 기획, 임상 연구, 앱)',
              hintStyle: const TextStyle(
                fontSize: 15,
                color: AppColors.placeholder,
              ),
              prefixIcon: Padding(
                padding: const EdgeInsets.fromLTRB(14, 13, 8, 13),
                child: SvgPicture.asset(
                  'assets/icons/search_icon.svg',
                  width: 18,
                  height: 18,
                ),
              ),
              prefixIconConstraints: const BoxConstraints(
                minWidth: 40,
                minHeight: 40,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppRadii.control),
                borderSide: BorderSide.none,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(AppRadii.control),
                borderSide: BorderSide.none,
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
        const SizedBox(height: 10),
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
          const SizedBox(height: 10),
        ],
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final keyword in _keywords)
              _KeywordChip(
                label: keyword,
                onRemove: () => setState(() => _keywords.remove(keyword)),
              ),
          ],
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 12,
          children: [
            _textLink(
              '분야별 전체 키워드 보기 ▾',
              _pickKeywords,
              color: AppColors.textPrimary,
            ),
            _textLink(
              '직접 입력 +',
              _directKeyword,
              color: AppColors.textSecondary,
            ),
          ],
        ),
        const SizedBox(height: 20),
      ] else ...[
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final keyword in _keywords)
              _KeywordChip(
                label: keyword,
                onRemove: () => setState(() => _keywords.remove(keyword)),
              ),
          ],
        ),
        const SizedBox(height: 20),
      ],
      _field(
        '지역',
        FigmaDropdownField(
          value: _regions.isEmpty ? '지역 무관' : _regions.join(', '),
          onTap: _pickRegions,
        ),
      ),
      const Text('대학 범위', style: _fieldLabel),
      const SizedBox(height: 10),
      InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: () => setState(() {
          _sameSchool = !_sameSchool;
          if (_sameSchool) _university = null;
        }),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 2),
          child: Row(
            children: [
              SvgPicture.asset(
                _sameSchool
                    ? 'assets/icons/checkbox_checked.svg'
                    : 'assets/icons/checkbox_unchecked.svg',
                width: 20,
                height: 20,
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  '같은 대학만',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    height: 1.5,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 10),
      if (_sameSchool)
        const Text('같은 대학 학생만 추천받아요.', style: _helper)
      else
        FigmaDropdownField(
          value: _university ?? '다른 대학 검색',
          onTap: _pickUniversity,
        ),
      const SizedBox(height: 20),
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
      _rangeSection(
        label: '인원 범위',
        value: _size,
        min: 2,
        max: 10,
        unit: '명',
        showBounds: true,
        onChanged: (value) => setState(() => _size = value),
      ),
      const SizedBox(height: 20),
      const Text('개인 점수', style: _fieldLabel),
      const SizedBox(height: 10),
      Row(
        children: [
          Expanded(
            child: _ScoreOptionButton(
              label: '무관',
              selected: !_scoreRangeEnabled,
              onTap: () => setState(() => _scoreRangeEnabled = false),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: _ScoreOptionButton(
              label: '범위 지정',
              selected: _scoreRangeEnabled,
              onTap: () => setState(() => _scoreRangeEnabled = true),
            ),
          ),
        ],
      ),
      if (_scoreRangeEnabled) ...[
        const SizedBox(height: 12),
        _rangeSection(
          label: '개인 점수 (0~100)',
          value: _score,
          min: 0,
          max: 100,
          unit: '점',
          onChanged: (value) => setState(() => _score = value),
        ),
      ],
      if (_appliedIdea == null) ...[
        const SizedBox(height: 20),
        const Text('프로젝트 설명', style: _fieldLabel),
        const SizedBox(height: 10),
        TextField(
          controller: _description,
          minLines: 2,
          maxLines: 4,
          style: const TextStyle(
            fontSize: 15,
            height: 1.5,
            color: AppColors.textPrimary,
          ),
          decoration: InputDecoration(
            filled: true,
            fillColor: AppColors.surface,
            contentPadding: const EdgeInsets.all(14),
            hintText: '대학생활의 작은 불편을 해결하는\n캠퍼스 서비스를 함께 만들고 싶어요.',
            hintStyle: const TextStyle(
              fontSize: 15,
              height: 1.5,
              color: AppColors.placeholder,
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
      ],
      const SizedBox(height: 20),
      const Text('맡을 역할', style: _fieldLabel),
      const SizedBox(height: 10),
      FigmaCard(
        elevated: false,
        radius: AppRadii.control,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        onTap: () => _pickRole(needed: false),
        child: Text(
          _myRole ?? _app.me?.primaryRole ?? '서비스 / 비즈니스 기획자',
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            height: 19.5 / 15,
            color: AppColors.textPrimary,
          ),
        ),
      ),
      const SizedBox(height: 10),
      Align(
        alignment: Alignment.centerLeft,
        child: _textLink(
          '11개 분류에서 역할 선택 · 변경하기 →',
          () => _pickRole(needed: false),
          color: AppColors.accent,
        ),
      ),
      if (_myRole != null && _myRole != _app.me?.primaryRole) ...[
        const SizedBox(height: 4),
        const Text('매칭 요청 시 프로필의 대표 역할에도 적용돼요.', style: _helper),
      ],
      const SizedBox(height: 20),
      const Text('필요한 역할 추가', style: _fieldLabel),
      const SizedBox(height: 10),
      Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final role in _neededRoles)
            _KeywordChip(
              label: role,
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

  Widget _rangeSection({
    required String label,
    required RangeValues value,
    required int min,
    required int max,
    required String unit,
    required ValueChanged<RangeValues> onChanged,
    bool showBounds = false,
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                height: 1.5,
                color: AppColors.borderDark,
              ),
            ),
          ),
          Text(
            '${value.start.round()}$unit ~ ${value.end.round()}$unit',
            style: const TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              height: 1.5,
              color: AppColors.borderDark,
            ),
          ),
        ],
      ),
      const SizedBox(height: 6),
      SliderTheme(
        data: SliderTheme.of(context).copyWith(
          trackHeight: 4,
          activeTrackColor: AppColors.borderDark,
          inactiveTrackColor: const Color(0xFFDDDDDD),
          rangeThumbShape: const _FigmaRangeThumbShape(),
          overlayShape: const RoundSliderOverlayShape(overlayRadius: 16),
          overlayColor: AppColors.primary.withValues(alpha: 0.12),
        ),
        child: RangeSlider(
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
      ),
      if (showBounds)
        const Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              '최소 2명',
              style: TextStyle(
                fontSize: 13,
                height: 1.5,
                color: AppColors.textMuted,
              ),
            ),
            Text(
              '최대 10명',
              style: TextStyle(
                fontSize: 13,
                height: 1.5,
                color: AppColors.textMuted,
              ),
            ),
          ],
        ),
    ],
  );

  Widget _field(String label, Widget child) => Padding(
    padding: const EdgeInsets.only(bottom: 20),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(label, style: _fieldLabel),
        const SizedBox(height: 10),
        child,
      ],
    ),
  );

  Widget _textLink(
    String label,
    VoidCallback onTap, {
    Color color = AppColors.accent,
  }) => InkWell(
    borderRadius: BorderRadius.circular(6),
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w700,
          height: 1.5,
          color: color,
        ),
      ),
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
              title: Text(
                category.key,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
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

  Future<void> _pickRegions() async {
    final result = await showFigmaBottomSheet<Set<String>>(
      context: context,
      title: '대한민국 지역 선택',
      subtitle: '여러 지역을 선택할 수 있어요. 선택한 지역은 태그로 표시돼요.',
      builder: (context) => _RegionGridPicker(selection: _regions),
    );
    if (result != null && mounted) {
      setState(
        () => _regions
          ..clear()
          ..addAll(result),
      );
    }
  }

  Future<void> _pickRole({required bool needed}) async {
    final selected = await showFigmaBottomSheet<Set<String>>(
      context: context,
      title: needed ? '필요한 역할 선택' : '역할 선택',
      subtitle: needed
          ? '프로젝트에 필요한 역할을 골라 주세요. 여러 개 선택할 수 있어요.'
          : '11개 분류에서 역할을 골라 주세요.',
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
      subtitle: '대학명을 검색하고 모집할 대학을 선택해 주세요.',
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
      subtitle: '전공명을 검색하고 모집할 전공을 선택해 주세요.',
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
    String? subtitle,
    String? quickChoice,
    String? searchHint,
    bool single = false,
  }) => showFigmaBottomSheet<Set<String>>(
    context: context,
    title: title,
    subtitle: subtitle,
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

const _fieldLabel = TextStyle(
  fontSize: 16,
  fontWeight: FontWeight.w700,
  height: 1.5,
  color: AppColors.textPrimary,
);

const _helper = TextStyle(
  fontSize: 13,
  color: AppColors.textSecondary,
  height: 1.5,
);

class _MatchingStatusHeader extends StatelessWidget {
  const _MatchingStatusHeader({required this.title, required this.onBack});

  final String? title;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;
    return ColoredBox(
      color: AppColors.surface,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          24,
          topInset + 12,
          24,
          title == null ? 24 : 18,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: onBack,
                child: const Padding(
                  padding: EdgeInsets.only(right: 12, top: 2, bottom: 2),
                  child: Text(
                    '‹',
                    style: TextStyle(
                      fontSize: 28,
                      height: 32 / 28,
                      color: Color(0xFF494454),
                    ),
                  ),
                ),
              ),
            ),
            if (title case final text?) ...[
              const SizedBox(height: 14),
              Text(
                text,
                style: const TextStyle(
                  fontSize: 27,
                  fontWeight: FontWeight.w700,
                  height: 1.5,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ModeTabPill extends StatelessWidget {
  const _ModeTabPill({
    required this.title,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => FigmaCard(
    elevated: false,
    color: AppColors.lavenderTag,
    borderColor: selected ? AppColors.borderLavender : Colors.transparent,
    padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 10),
    radius: selected ? 15.5 : 14.5,
    onTap: onTap,
    child: Center(
      child: Text(
        title,
        style: TextStyle(
          fontSize: 13,
          height: 17 / 13,
          fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
          color: AppColors.textSecondary,
        ),
      ),
    ),
  );
}

class _KeywordChip extends StatelessWidget {
  const _KeywordChip({required this.label, required this.onRemove});

  final String label;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) => FigmaCard(
    elevated: false,
    color: AppColors.lavenderTag,
    borderColor: AppColors.borderLavender,
    radius: AppRadii.control,
    padding: EdgeInsets.zero,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 5, 4, 5),
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              height: 1.5,
              color: AppColors.textPrimary,
            ),
          ),
        ),
        Tooltip(
          message: '$label 삭제',
          child: InkWell(
            onTap: onRemove,
            child: const Padding(
              padding: EdgeInsets.fromLTRB(2, 5, 10, 5),
              child: Text(
                '✕',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}

class _ScoreOptionButton extends StatelessWidget {
  const _ScoreOptionButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => FigmaCard(
    elevated: false,
    onTap: onTap,
    color: selected ? const Color(0xFFE6E6E6) : AppColors.surface,
    borderColor: selected ? const Color(0xFF696969) : AppColors.border,
    radius: selected ? AppRadii.badge : AppRadii.control,
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
    child: Text(
      '${selected ? '●' : '○'} $label',
      style: TextStyle(
        fontSize: 13,
        fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
        height: 1.5,
        color: AppColors.textPrimary,
      ),
    ),
  );
}

class _FigmaRangeThumbShape extends RangeSliderThumbShape {
  const _FigmaRangeThumbShape();

  static const double _radius = 11;

  @override
  Size getPreferredSize(bool isEnabled, bool isDiscrete) =>
      const Size.fromRadius(_radius);

  @override
  void paint(
    PaintingContext context,
    Offset center, {
    required Animation<double> activationAnimation,
    required Animation<double> enableAnimation,
    bool isDiscrete = false,
    bool isEnabled = false,
    bool? isOnTop,
    required SliderThemeData sliderTheme,
    TextDirection? textDirection,
    Thumb? thumb,
    bool? isPressed,
  }) {
    final canvas = context.canvas;
    canvas.drawCircle(center, _radius, Paint()..color = Colors.white);
    canvas.drawCircle(
      center,
      _radius - 1,
      Paint()
        ..color = AppColors.borderDark
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }
}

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
                  child: FigmaCard(
                    elevated: false,
                    onTap: () => setState(() => _category = category),
                    color: category == _category
                        ? AppColors.primaryDark
                        : AppColors.surfaceMuted,
                    borderColor: Colors.transparent,
                    radius: category == _category ? 16 : 15,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    child: Text(
                      category,
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.5,
                        fontWeight: category == _category
                            ? FontWeight.w700
                            : FontWeight.w400,
                        color: category == _category
                            ? Colors.white
                            : const Color(0xFF4D4D4D),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        Text(
          _category,
          style: const TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w700,
            height: 1.5,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          '${roles.length}개 역할 · ${widget.multiple ? '여러 개 선택할 수 있어요' : '1개 선택해 주세요'}',
          style: const TextStyle(
            fontSize: 11,
            height: 1.5,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 10),
        for (final role in roles) ...[
          _RoleCardTile(
            role: role,
            selected: _selected.contains(role),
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
          const SizedBox(height: 6),
        ],
        const SizedBox(height: 12),
        Text(
          widget.multiple
              ? '추가할 역할 · ${_selected.length}개'
              : '선택한 역할',
          style: const TextStyle(
            fontSize: 11,
            height: 17 / 11,
            color: AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 2),
        Text(
          _selected.isEmpty ? '선택한 역할이 없어요' : _selected.join(', '),
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            height: 21 / 14,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 12),
        FilledButton(
          style: FilledButton.styleFrom(minimumSize: const Size(0, 53)),
          onPressed: widget.multiple || _selected.isNotEmpty
              ? () => Navigator.pop(context, _selected)
              : null,
          child: const Text('선택 완료'),
        ),
      ],
    );
  }
}

class _RoleCardTile extends StatelessWidget {
  const _RoleCardTile({
    required this.role,
    required this.selected,
    required this.onTap,
  });

  final String role;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: AppColors.surface,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadii.control),
      side: BorderSide(
        color: selected ? AppColors.borderLavender : AppColors.border,
        width: selected ? 1.5 : 1,
      ),
    ),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          children: [
            SvgPicture.asset(
              selected
                  ? 'assets/icons/checkbox_checked_filled.svg'
                  : 'assets/icons/checkbox_unchecked.svg',
              width: 20,
              height: 20,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                role,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  height: 1.5,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _RegionGridPicker extends StatefulWidget {
  const _RegionGridPicker({required this.selection});

  final Set<String> selection;

  @override
  State<_RegionGridPicker> createState() => _RegionGridPickerState();
}

class _RegionGridPickerState extends State<_RegionGridPicker> {
  late final _chosen = {...widget.selection};

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      LayoutBuilder(
        builder: (context, constraints) {
          final tileWidth = (constraints.maxWidth - 16) / 3;
          return Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final region in AppConfig.koreanRegions)
                SizedBox(
                  width: tileWidth,
                  height: 44,
                  child: FigmaCard(
                    elevated: false,
                    radius: AppRadii.badge,
                    color: _chosen.contains(region)
                        ? AppColors.lavenderTag
                        : AppColors.surfaceMuted,
                    borderColor: _chosen.contains(region)
                        ? AppColors.primary
                        : AppColors.borderControl,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    onTap: () => setState(() {
                      if (!_chosen.remove(region)) {
                        _chosen.add(region);
                      }
                    }),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        region,
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: _chosen.contains(region)
                              ? FontWeight.w700
                              : FontWeight.w400,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
      const SizedBox(height: 12),
      FigmaCard(
        elevated: false,
        radius: AppRadii.badge,
        color: AppColors.surfaceMuted,
        borderColor: AppColors.borderControl,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        onTap: () => setState(_chosen.clear),
        child: const Text(
          '선택 초기화',
          style: TextStyle(fontSize: 13, color: AppColors.textPrimary),
        ),
      ),
      const SizedBox(height: 12),
      FilledButton(
        onPressed: () => Navigator.pop(context, _chosen),
        child: const Text('적용하기'),
      ),
    ],
  );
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
      const SizedBox(height: 8),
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
        Row(
          children: [
            Expanded(
              child: FigmaCard(
                elevated: false,
                radius: AppRadii.badge,
                color: _chosen.isEmpty
                    ? AppColors.lavenderTag
                    : AppColors.surfaceMuted,
                borderColor: _chosen.isEmpty
                    ? AppColors.primary
                    : AppColors.borderControl,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 11,
                ),
                onTap: () => setState(_chosen.clear),
                child: Text(
                  widget.clearLabel,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: _chosen.isEmpty
                        ? FontWeight.w700
                        : FontWeight.w400,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
            ),
            if (widget.quickChoice case final option?) ...[
              const SizedBox(width: 8),
              Expanded(
                child: FigmaCard(
                  elevated: false,
                  radius: AppRadii.badge,
                  color: _chosen.contains(option)
                      ? AppColors.lavenderTag
                      : AppColors.surfaceMuted,
                  borderColor: _chosen.contains(option)
                      ? AppColors.primary
                      : AppColors.borderControl,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 11,
                  ),
                  onTap: () => setState(
                    () => _chosen
                      ..clear()
                      ..add(option),
                  ),
                  child: Text(
                    option,
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: _chosen.contains(option)
                          ? FontWeight.w700
                          : FontWeight.w400,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
              ),
            ],
          ],
        ),
        const SizedBox(height: 12),
        if (widget.searchHint case final hint?) ...[
          TextField(
            decoration: InputDecoration(
              hintText: hint,
              fillColor: AppColors.surfaceMuted,
              prefixIcon: Padding(
                padding: const EdgeInsets.all(12),
                child: SvgPicture.asset(
                  'assets/icons/search_icon.svg',
                  width: 18,
                  height: 18,
                ),
              ),
            ),
            onChanged: (value) =>
                setState(() => _query = value.trim().toLowerCase()),
          ),
          const SizedBox(height: 10),
        ],
        if (matches.isEmpty)
          const FigmaMutedBox(
            child: Text('검색 결과가 없어요', style: _helper),
          ),
        for (final option in matches.take(widget.searchHint == null ? 20 : 30))
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: FigmaCard(
              elevated: false,
              radius: AppRadii.badge,
              color: _chosen.contains(option)
                  ? AppColors.lavenderTag
                  : AppColors.surfaceMuted,
              borderColor: _chosen.contains(option)
                  ? AppColors.primary
                  : AppColors.borderControl,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
              onTap: () => setState(() {
                final selected = !_chosen.contains(option);
                if (widget.single) _chosen.clear();
                if (selected && _chosen.length < 20) {
                  if (widget.quickChoice != null) {
                    _chosen.remove(widget.quickChoice);
                  }
                  _chosen.add(option);
                } else {
                  _chosen.remove(option);
                }
              }),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      option,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: _chosen.contains(option)
                            ? FontWeight.w700
                            : FontWeight.w400,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  if (_chosen.contains(option))
                    SvgPicture.asset(
                      'assets/icons/checkbox_checked_filled.svg',
                      width: 18,
                      height: 18,
                    ),
                ],
              ),
            ),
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
