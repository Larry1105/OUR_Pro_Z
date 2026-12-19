import 'dart:async';
import 'dart:math' as math;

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
import '../widgets/kinetic.dart';
import 'login_screen.dart';
import 'home_screen.dart';
import 'onboarding_screen.dart';
import 'proposal_screen.dart';
import 'signup_demo_screen.dart' show SchoolReviewPendingScreen;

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
  final _searchFocus = FocusNode();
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
    _searchFocus.dispose();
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
    // 05-WD 승인 전 이용 제한 (650:5993).
    if (!await ensureSchoolApproved(context, _app)) return;
    if (!mounted) return;
    if (_keywords.isEmpty && current == null && previous == null) {
      // 13-X 매칭 조건 미작성 (650:5726).
      await showP1Sheet(
        context,
        title: '프로젝트 키워드 카테고리를\n작성하지 않았습니다',
        body: '매칭 조건을 모두 작성해야 다음 단계로 넘어갈 수 있어요.\n작성하지 않은 항목으로 이동할게요.',
        primary: '작성하러 가기',
        stadiumButtons: true,
      );
      if (mounted) _searchFocus.requestFocus();
      return;
    }

    if (current == null &&
        previous == null &&
        _app.me?.bio?.trim().isNotEmpty != true) {
      setState(() => _busy = true);
      // 13-BS 매칭하기 · 자기소개 제한 (650:5789): section-15 sheet that
      // replaces the 13-B page; matching stays blocked without a bio.
      final result = await showBioRequiredSheet(context);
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
      return;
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

      return BrandSheetScaffold(
        displayTitle: 'MATCHING',
        semanticsTitle: '매칭',
        subtitle: _appliedIdea != null
            ? '추천 프로젝트 · ${_appliedIdea!.title}'
            : 'AI가 꼭 맞는 팀원을 찾아드려요',
        action: _appliedIdea != null
            ? BrandHeaderIconButton(
                icon: Icons.close_rounded,
                tooltip: '추천 프로젝트 제거',
                onTap: () => _demo.setPendingMatchingIdea(null),
              )
            : null,
        // 매칭하기 (45:1177): 하단 탭 바 바로 위에 상시 고정.
        bottomBarHeight: _error == null ? 52 : 120,
        bottomBar: Column(
          mainAxisSize: MainAxisSize.min,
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
              style: p1PrimaryButtonStyle,
              onPressed: _busy ? null : () => _match(),
              child: Text(_busy ? '매칭 요청 중…' : '매칭하기'),
            ),
          ],
        ),
        children: [
          const SizedBox(height: 6),
          ...[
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
            const SizedBox(height: 10),
          ],
          const Text(
            '어떤 팀원과 함께할까요?',
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w700,
              height: 1.5,
              color: AppColors.p1Text,
            ),
          ),
          const SizedBox(height: 18),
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
      );
    },
  );

  Widget _buildStatusScaffold({
    required MatchRequestView request,
    required bool noCandidates,
    required String? proposalId,
    required bool canCancel,
  }) {
    final isWaiting =
        !noCandidates && proposalId == null && request.status != 'DRAFT';
    final headerTitle = noCandidates
        ? '매칭 결과'
        : proposalId != null
        ? '받은 제안'
        : request.status == 'DRAFT'
        ? '진행 현황'
        : null;

    return Stack(
      children: [
        // 매칭 상태 화면 전체: 유체형 보라 배경(오디오 재생 화면 스타일).
        const Positioned.fill(child: FluidAuraBackdrop()),
        if (isWaiting)
          const Align(
            alignment: Alignment(0, -0.38),
            child: IgnorePointer(child: ProzLogo(size: 168)),
          ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _ImmersiveStatusHeader(
              title: headerTitle,
              onBack: () => setState(() {
                _showStatus = false;
                if (noCandidates) _dismissedResultId = request.requestId;
              }),
            ),
            // 본문 (45:1475 / 350:902): vertically centered, gap 14.
            Expanded(
              // 아래쪽만 자른다: 위로는 로켓 배기가 헤더 영역까지 자연스럽게 퍼진다.
              child: ClipRect(
                clipper: const _OpenTopClipper(),
                child: LayoutBuilder(
                  builder: (context, constraints) => SingleChildScrollView(
                    key: const ValueKey(true),
                    // 로켓 배기가 스크롤 영역 경계에서 잘리지 않게.
                    clipBehavior: Clip.none,
                    padding: const EdgeInsets.fromLTRB(24, 12, 24, 12),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(
                        minHeight: math.max(0, constraints.maxHeight - 24),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.end,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (noCandidates) ...[
                            Align(
                              alignment: Alignment.centerLeft,
                              child: Container(
                                width: 104,
                                height: 104,
                                decoration: const BoxDecoration(
                                  color: Color(0x2EFFFFFF),
                                  shape: BoxShape.circle,
                                ),
                                alignment: Alignment.center,
                                child: SvgPicture.asset(
                                  'assets/icons/matching_no_candidates.svg',
                                  width: 46,
                                  height: 46,
                                ),
                              ),
                            ),
                            const SizedBox(height: 14),
                            const Text(
                              '추천할 팀원을\n아직 찾지 못했어요',
                              textAlign: TextAlign.start,
                              style: TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.w700,
                                height: 1.5,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(height: 14),
                            const Text(
                              '지금 추천할 팀원이 부족해요.',
                              textAlign: TextAlign.start,
                              style: TextStyle(
                                fontSize: 14,
                                height: 1.5,
                                color: Color(0xC7FFFFFF),
                              ),
                            ),
                            const SizedBox(height: 14),
                            // 조건 넓히기 제안 (350:925): #F7F7FA, r8, p14, gap 4.
                            Container(
                              padding: const EdgeInsets.all(14),
                              decoration: BoxDecoration(
                                color: Color(0x2EFFFFFF),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Column(
                                children: [
                                  // Figma shows a candidate count ('후보 12명'); the API
                                  // returns no count, so the app keeps its own sentence.
                                  Text(
                                    request.regionFilter == 'SAME_SCHOOL'
                                        ? '‘다른 대학’까지 넓혀서 다시 찾을 수 있어요'
                                        : '같은 지역의 대학까지 찾고 있어요',
                                    textAlign: TextAlign.start,
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                      height: 1.5,
                                      color: Colors.white,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    request.regionFilter == 'SAME_SCHOOL'
                                        ? '지역 · 학년 조건은 그대로 유지돼요.'
                                        : '프로젝트 키워드나 필요한 역할을 바꿔 볼 수 있어요.',
                                    textAlign: TextAlign.start,
                                    style: const TextStyle(
                                      fontSize: 12,
                                      height: 1.5,
                                      color: Color(0xC7FFFFFF),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ] else if (proposalId != null) ...[
                            Align(
                              alignment: Alignment.centerLeft,
                              child: PulseBurst(
                                size: 240,
                                child: Container(
                                  width: 104,
                                  height: 104,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    gradient: const LinearGradient(
                                      begin: Alignment.topLeft,
                                      end: Alignment.bottomRight,
                                      colors: [
                                        Color(0x995EF2D6),
                                        Color(0x665468FF),
                                      ],
                                    ),
                                    border: Border.all(
                                      color: const Color(0x66FFFFFF),
                                    ),
                                    boxShadow: const [
                                      BoxShadow(
                                        color: Color(0x995EF2D6),
                                        blurRadius: 40,
                                      ),
                                    ],
                                  ),
                                  child: const Icon(
                                    Icons.groups_rounded,
                                    size: 52,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(height: 14),
                            const Text(
                              '팀 추천이\n도착했어요',
                              textAlign: TextAlign.start,
                              style: TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.w700,
                                height: 1.25,
                                letterSpacing: -0.8,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(height: 14),
                            const Text(
                              '팀원 프로필을 확인하고 참여를 정해 주세요.',
                              textAlign: TextAlign.start,
                              style: TextStyle(
                                fontSize: 14,
                                height: 1.5,
                                color: Color(0xD9FFFFFF),
                              ),
                            ),
                          ] else if (request.status == 'DRAFT') ...[
                            Align(
                              alignment: Alignment.centerLeft,
                              child: Container(
                                width: 112,
                                height: 112,
                                // App-only state: 104 #F7F7FA circle as in 350:919.
                                decoration: const BoxDecoration(
                                  color: Color(0x2EFFFFFF),
                                  shape: BoxShape.circle,
                                ),
                                alignment: Alignment.center,
                                child: SvgPicture.asset(
                                  'assets/icons/clock_expired.svg',
                                  width: 46,
                                  height: 46,
                                ),
                              ),
                            ),
                            const SizedBox(height: 14),
                            const Text(
                              '매칭 요청을 제출해 주세요',
                              textAlign: TextAlign.start,
                              style: TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.w700,
                                height: 1.5,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(height: 14),
                            const Text(
                              '저장된 요청을 이어서 제출할 수 있어요.',
                              textAlign: TextAlign.start,
                              style: TextStyle(
                                fontSize: 14,
                                height: 1.5,
                                color: Color(0xC7FFFFFF),
                              ),
                            ),
                          ] else ...[
                            // 매칭 중: 로고는 화면 위쪽 정중앙에 고정(아래 Stack 레이어).
                            const Text(
                              'AI가 팀 구성을\n분석하고 있어요',
                              textAlign: TextAlign.start,
                              style: TextStyle(
                                fontSize: 24,
                                fontWeight: FontWeight.w700,
                                height: 1.25,
                                letterSpacing: -0.8,
                                color: Colors.white,
                              ),
                            ),
                            const SizedBox(height: 14),
                            const Text(
                              '추천 팀이 준비되면 알림을 보내드려요',
                              textAlign: TextAlign.start,
                              style: TextStyle(
                                fontSize: 14,
                                height: 1.5,
                                color: Color(0xD9FFFFFF),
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
                          const SizedBox(height: 8),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(
                24,
                12,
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
                      style: _onDarkPrimary,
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
                    // 구인글 올리기 (350:931): #F7F7FA, r12, p14, 15pt bold.
                    FilledButton(
                      style: _onDarkOutlined,
                      onPressed: _selectTab == null
                          ? null
                          : () => _selectTab!(2),
                      child: const Text('구인글 올리기'),
                    ),
                    if (canCancel) ...[
                      const SizedBox(height: 6),
                      TextButton(
                        style: TextButton.styleFrom(
                          foregroundColor: Colors.white,
                        ),
                        onPressed: _busy ? null : () => _cancel(request),
                        child: const Text('대기 취소'),
                      ),
                    ],
                  ] else if (proposalId != null) ...[
                    FilledButton(
                      key: const Key('matching-open-proposal-button'),
                      style: _onDarkPrimary,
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
                      style: _onDarkOutlined,
                      onPressed: _goHome,
                      child: const Text('홈으로'),
                    ),
                  ] else if (request.status == 'DRAFT') ...[
                    FilledButton(
                      style: _onDarkPrimary,
                      onPressed: _busy ? null : () => _match(),
                      child: const Text('매칭하기'),
                    ),
                    if (canCancel) ...[
                      const SizedBox(height: 8),
                      OutlinedButton(
                        style: _onDarkOutlined,
                        onPressed: _busy ? null : () => _cancel(request),
                        child: const Text('대기 취소'),
                      ),
                    ],
                  ] else if (isWaiting) ...[
                    FilledButton(
                      style: _onDarkPrimary,
                      onPressed: _goHome,
                      child: const Text('홈으로'),
                    ),
                    if (canCancel) ...[
                      const SizedBox(height: 8),
                      OutlinedButton(
                        style: _onDarkOutlined,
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
      ],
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
        const SizedBox(height: 8),
        const Text('어떤 프로젝트를 할지 키워드로 골라 주세요.', style: _helper),
        const SizedBox(height: 8),
        // 키워드 검색창 (349:686): #F4F4F4, r12, px14 py12, 13pt.
        DecoratedBox(
          decoration: BoxDecoration(
            color: AppColors.p1FieldBg,
            borderRadius: BorderRadius.circular(12),
          ),
          child: TextField(
            controller: _search,
            focusNode: _searchFocus,
            onChanged: (_) => setState(() {}),
            onSubmitted: _addKeyword,
            style: const TextStyle(
              fontSize: 13,
              height: 1.5,
              color: AppColors.p1Ink,
            ),
            decoration: InputDecoration(
              filled: true,
              fillColor: AppColors.p1FieldBg,
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 12,
              ),
              hintText: '키워드 검색 (예: 전시 기획, 임상 연구, 앱)',
              hintStyle: const TextStyle(
                fontSize: 13,
                height: 1.5,
                color: AppColors.p1Placeholder,
              ),
              prefixIcon: Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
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
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(
                  color: AppColors.p1Purple,
                  width: 1.5,
                ),
              ),
            ),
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
              _KeywordChip(
                label: keyword,
                onRemove: () => setState(() => _keywords.remove(keyword)),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 12,
          children: [
            _textLink('분야별 전체 키워드 보기 ▾', _pickKeywords, color: AppColors.p1Ink),
            _textLink('직접 입력 +', _directKeyword, color: AppColors.p1Gray),
          ],
        ),
        const SizedBox(height: 18),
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
        const SizedBox(height: 18),
      ],
      if (_appliedIdea == null) ...[
        const Text(
          '프로젝트 설명',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            height: 1.5,
            color: AppColors.p1Text,
          ),
        ),
        const SizedBox(height: 18),
        // 프로젝트 설명 입력 (45:2568): #F7F7FA, r20, p14, 13pt.
        TextField(
          controller: _description,
          minLines: 2,
          maxLines: 4,
          style: const TextStyle(
            fontSize: 13,
            height: 1.5,
            color: AppColors.p1Text,
          ),
          decoration: InputDecoration(
            filled: true,
            fillColor: AppColors.p1Fill,
            contentPadding: const EdgeInsets.all(14),
            hintText: '대학생활의 작은 불편을 해결하는\n캠퍼스 서비스를 함께 만들고 싶어요.',
            hintStyle: const TextStyle(
              fontSize: 13,
              height: 1.5,
              color: AppColors.p1Placeholder,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(20),
              borderSide: BorderSide.none,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(20),
              borderSide: BorderSide.none,
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(20),
              borderSide: const BorderSide(
                color: AppColors.p1Purple,
                width: 1.5,
              ),
            ),
          ),
        ),
        const SizedBox(height: 18),
      ],
      _field(
        '지역',
        FigmaDropdownField(
          value: _regions.isEmpty ? '지역 무관' : _regions.join(', '),
          onTap: _pickRegions,
        ),
      ),
      const Text('대학 범위', style: _fieldLabel),
      const SizedBox(height: 8),
      InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: () => setState(() {
          _sameSchool = !_sameSchool;
          if (_sameSchool) _university = null;
        }),
        child: Padding(
          padding: EdgeInsets.zero,
          child: Row(
            children: [
              AppleCheck(checked: _sameSchool, size: 22),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  '같은 대학만',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    height: 1.5,
                    color: AppColors.p1Ink,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      const SizedBox(height: 8),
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
      // App-only: 개인 점수 (Figma keeps an empty 21pt slot, 45:2430).
      const Text('개인 점수', style: _fieldLabel),
      const SizedBox(height: 8),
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
      const SizedBox(height: 18),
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
      const SizedBox(height: 18),
      const Text(
        '맡을 역할',
        style: TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w700,
          height: 21 / 14,
          color: AppColors.p1Ink,
        ),
      ),
      const SizedBox(height: 8),
      // 20개 역할 중 선택 (167:540): #F5F5F5, #CCCCCC border, r5, h44.
      GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _pickRole(needed: false),
        child: Container(
          height: 44,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: _roleBoxBg,
            border: Border.all(color: _roleBoxBorder),
            borderRadius: BorderRadius.circular(5),
          ),
          child: Text(
            _myRole ?? _app.me?.primaryRole ?? '서비스 / 비즈니스 기획자',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              height: 19.5 / 13,
              color: AppColors.p1Ink,
            ),
          ),
        ),
      ),
      const SizedBox(height: 8),
      // 링크 + 꺾쇠 (534:3120)
      GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _pickRole(needed: false),
        child: Row(
          children: [
            const Expanded(
              child: Text(
                '11개 분류에서 역할 선택 · 변경하기',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  height: 18 / 12,
                  color: AppColors.p1Ink,
                ),
              ),
            ),
            SvgPicture.asset(
              'assets/icons/chevron_right_black.svg',
              width: 6,
              height: 11,
            ),
          ],
        ),
      ),
      if (_myRole != null && _myRole != _app.me?.primaryRole) ...[
        const SizedBox(height: 4),
        const Text('매칭 요청 시 프로필의 대표 역할에도 적용돼요.', style: _helper),
      ],
      const SizedBox(height: 18),
      const Text('필요한 역할 추가', style: _fieldLabel),
      const SizedBox(height: 8),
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
                fontSize: 14,
                fontWeight: FontWeight.w700,
                height: 1.5,
                color: AppColors.p1Ink,
              ),
            ),
          ),
          Text(
            '${value.start.round()}$unit ~ ${value.end.round()}$unit',
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              height: 1.5,
              color: AppColors.p1Ink,
            ),
          ),
        ],
      ),
      const SizedBox(height: 10),
      SliderTheme(
        data: SliderTheme.of(context).copyWith(
          trackHeight: 4,
          activeTrackColor: AppColors.p1Ink,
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
              style: TextStyle(fontSize: 11, height: 1.5, color: _boundText),
            ),
            Text(
              '최대 10명',
              style: TextStyle(fontSize: 11, height: 1.5, color: _boundText),
            ),
          ],
        ),
    ],
  );

  Widget _field(String label, Widget child) => Padding(
    padding: const EdgeInsets.only(bottom: 18),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(label, style: _fieldLabel),
        const SizedBox(height: 8),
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
      padding: EdgeInsets.zero,
      child: Text(
        label,
        style: TextStyle(
          fontSize: 12,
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
    final result = await Navigator.of(context).push<Set<String>>(
      MaterialPageRoute<Set<String>>(
        fullscreenDialog: true,
        builder: (context) => _RegionGridPicker(selection: _regions),
      ),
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
    final selected = await Navigator.of(context).push<Set<String>>(
      MaterialPageRoute<Set<String>>(
        fullscreenDialog: true,
        builder: (context) => _RolePicker(
          title: needed ? '필요한 역할 선택' : '역할 선택',
          subtitle: needed
              ? '프로젝트에 필요한 역할을 골라 주세요. 여러 개 선택할 수 있어요.'
              : '프로젝트에서 맡을 역할을 1개 이상 선택해 주세요.',
          multiple: needed,
          selected: needed
              ? _neededRoles
              : {?(_myRole ?? _app.me?.primaryRole)},
        ),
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
  }) => Navigator.of(context).push<Set<String>>(
    MaterialPageRoute<Set<String>>(
      fullscreenDialog: true,
      builder: (context) => _ConditionPicker(
        title: title,
        subtitle: subtitle,
        options: options,
        selection: current,
        clearLabel: clearLabel,
        searchHint: searchHint,
        single: single,
        quickChoice: quickChoice,
      ),
    ),
  );
}

// Condition label / helper (150:328, 349:685).
const _fieldLabel = TextStyle(
  fontSize: 14,
  fontWeight: FontWeight.w700,
  height: 1.5,
  color: AppColors.p1Ink,
);

const _helper = TextStyle(fontSize: 12, color: AppColors.p1Gray, height: 1.5);

// Colors from the matching frame without AppColors tokens.
const _roleBoxBg = Color(0xFFF5F5F5); // 167:540
const _roleBoxBorder = Color(0xFFCCCCCC); // 167:540
const _boundText = Color(0xFF8C8C8C); // 331:607
const _modePillText = AppColors.p1TextSub; // 45:510

/// 헤더 (45:1472 / 350:899): iOS back button, optional 27pt title.
class _OpenTopClipper extends CustomClipper<Rect> {
  const _OpenTopClipper();

  @override
  Rect getClip(Size size) =>
      Rect.fromLTRB(-size.width, -2000, size.width * 2, size.height);

  @override
  bool shouldReclip(covariant _OpenTopClipper oldClipper) => false;
}

/// 몰입형 상태 화면 헤더: 오른쪽 위 유리 닫기 버튼, 제목은 왼쪽 흰 글자.
class _ImmersiveStatusHeader extends StatelessWidget {
  const _ImmersiveStatusHeader({required this.title, required this.onBack});

  final String? title;
  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;
    return Padding(
      padding: EdgeInsets.fromLTRB(24, topInset + 10, 16, 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Expanded(
            child: title == null
                ? const SizedBox(height: 44)
                : Text(
                    title!,
                    style: const TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
          ),
          Semantics(
            button: true,
            label: MaterialLocalizations.of(context).backButtonTooltip,
            child: PressableScale(
              scale: 0.9,
              child: GestureDetector(
                onTap: onBack,
                behavior: HitTestBehavior.opaque,
                child: Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: const Color(0x40FFFFFF),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0x4DFFFFFF)),
                  ),
                  child: const Icon(
                    Icons.close_rounded,
                    size: 24,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 보라 배경 위 버튼: 흰 바탕 + 보라 글자 / 흰 테두리.
final ButtonStyle _onDarkPrimary = FilledButton.styleFrom(
  backgroundColor: Colors.white,
  foregroundColor: AppColors.p1Purple,
  minimumSize: const Size(double.infinity, 52),
  elevation: 0,
  shape: RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(AppRadii.button),
  ),
  textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
);

final ButtonStyle _onDarkOutlined = OutlinedButton.styleFrom(
  backgroundColor: const Color(0x1FFFFFFF),
  foregroundColor: Colors.white,
  minimumSize: const Size(double.infinity, 52),
  side: const BorderSide(color: Color(0x66FFFFFF)),
  shape: RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(AppRadii.button),
  ),
  textStyle: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
);

class _ModeTabPill extends StatelessWidget {
  const _ModeTabPill({
    required this.title,
    required this.selected,
    required this.onTap,
  });

  final String title;
  final bool selected;
  final VoidCallback onTap;

  // 프로젝트 매칭 (45:509): #F4F0FF, #6C4DC4 border, r12, p6, 11pt.
  @override
  Widget build(BuildContext context) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    onTap: onTap,
    child: Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: selected ? AppColors.p1ModePillBg : AppColors.p1Fill,
        border: Border.all(
          color: selected ? AppColors.p1Purple : Colors.transparent,
        ),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        title,
        textAlign: TextAlign.center,
        style: const TextStyle(
          fontSize: 11,
          height: 17 / 11,
          color: _modePillText,
        ),
      ),
    ),
  );
}

class _KeywordChip extends StatelessWidget {
  const _KeywordChip({required this.label, required this.onRemove});

  final String label;
  final VoidCallback onRemove;

  // 선택한 키워드 chip (349:692): #EAEAEA, #242424 border, pill,
  // px10 py5, '$label  ✕' 12pt bold.
  @override
  Widget build(BuildContext context) => Tooltip(
    message: '$label 삭제',
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onRemove,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: AppColors.p1PurpleTint,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          '$label  ✕',
          style: const TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
            height: 1.5,
            color: AppColors.p1Purple,
          ),
        ),
      ),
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
    color: selected ? AppColors.p1PurpleTint : AppColors.surface,
    borderColor: selected ? AppColors.borderLavender : AppColors.border,
    radius: selected ? AppRadii.badge : AppRadii.control,
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
    child: AppleRadioText(
      '${selected ? '●' : '○'} $label',
      markSize: 18,
      style: TextStyle(
        fontSize: 13,
        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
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
  const _RolePicker({
    required this.title,
    required this.subtitle,
    required this.multiple,
    required this.selected,
  });

  final String title;
  final String subtitle;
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
    return FigmaPickerPage(
      title: widget.title,
      subtitle: widget.subtitle,
      bottom: Padding(
        padding: const EdgeInsets.only(top: 8, bottom: 10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              widget.multiple ? '추가할 역할 · ${_selected.length}개' : '선택한 역할',
              style: const TextStyle(
                fontSize: 11,
                height: 17 / 11,
                color: AppColors.p1TextSub,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              _selected.isEmpty ? '선택한 역할이 없어요' : _selected.join(', '),
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                height: 21 / 14,
                color: AppColors.p1Text,
              ),
            ),
            const SizedBox(height: 10),
            FilledButton(
              style: p1PrimaryButtonStyle,
              onPressed: widget.multiple || _selected.isNotEmpty
                  ? () => Navigator.pop(context, _selected)
                  : null,
              child: const Text('선택 완료'),
            ),
          ],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // 역할 분류 탭 · 가로 스크롤 (241:670): gap6, r12, px10 py6,
          // selected #6C4DC4 white bold, unselected #F7F7FA #3F4250.
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final category in AppConfig.roleCategories.keys)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: Material(
                      color: category == _category
                          ? AppColors.p1Purple
                          : AppColors.p1Fill,
                      borderRadius: BorderRadius.circular(12),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () => setState(() => _category = category),
                        child: Padding(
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
                                  : FontWeight.w500,
                              color: category == _category
                                  ? Colors.white
                                  : AppColors.p1TextBody,
                            ),
                          ),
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
              color: AppColors.p1Text,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            '${roles.length}개 역할 · ${widget.multiple ? '여러 개 선택할 수 있어요' : '1개 선택해 주세요'}',
            style: const TextStyle(
              fontSize: 11,
              height: 1.5,
              color: AppColors.p1TextSub,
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
        ],
      ),
    );
  }
}

/// Figma 역할 카드 (241:706 / 339:712): r6, p12, gap10; selected #F4F0FF
/// + 1.5px #6C4DC4, unselected white + 1px #ECECF1.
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
    color: selected ? AppColors.p1ModePillBg : AppColors.surface,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(6),
      side: BorderSide(
        color: selected ? AppColors.p1Purple : AppColors.p1CardBorder,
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
            AppleCheck(checked: selected, size: 22),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                role,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  height: 1.5,
                  color: Color(0xFF242424),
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

/// Figma 대한민국 지역 선택 (161:1060): 3-col grid gap8, h44 r12 #F7F7FA
/// centered 13pt, reset #F7F7FA h44 r12, bottom pinned #6C4DC4 h44 r14.
class _RegionGridPickerState extends State<_RegionGridPicker> {
  static const _figmaRegionOrder = [
    '서울',
    '부산',
    '대구',
    '인천',
    '광주',
    '대전',
    '울산',
    '세종',
    '경기',
    '강원',
    '충북',
    '충남',
    '전북',
    '전남',
    '경북',
    '경남',
    '제주',
  ];

  late final _chosen = {...widget.selection};

  @override
  Widget build(BuildContext context) => FigmaPickerPage(
    title: '대한민국 지역 선택',
    subtitle: '여러 지역을 선택할 수 있어요. 선택한 지역은 태그로 표시돼요.',
    bottom: Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: AppColors.p1Purple,
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => Navigator.pop(context, _chosen),
          child: const SizedBox(
            height: 44,
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 12),
              child: Align(
                alignment: Alignment.center,
                child: Text(
                  '적용하기',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    height: 1.5,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final tileWidth = (constraints.maxWidth - 16) / 3;
            return Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final region in _figmaRegionOrder)
                  SizedBox(
                    width: tileWidth,
                    height: 44,
                    child: Material(
                      color: _chosen.contains(region)
                          ? AppColors.p1ModePillBg
                          : AppColors.p1Fill,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                        side: _chosen.contains(region)
                            ? const BorderSide(color: AppColors.p1Purple)
                            : BorderSide.none,
                      ),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: () => setState(() {
                          if (!_chosen.remove(region)) {
                            _chosen.add(region);
                          }
                        }),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          child: Center(
                            child: Text(
                              region,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 13,
                                height: 1.5,
                                fontWeight: _chosen.contains(region)
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                                color: AppColors.p1Text,
                              ),
                            ),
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
        Material(
          color: AppColors.p1Fill,
          borderRadius: BorderRadius.circular(12),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => setState(_chosen.clear),
            child: const SizedBox(
              height: 44,
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: 12),
                child: Align(
                  alignment: Alignment.center,
                  child: Text(
                    '선택 초기화',
                    style: TextStyle(
                      fontSize: 13,
                      height: 1.5,
                      color: AppColors.p1Text,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    ),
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
    required this.title,
    this.subtitle,
    required this.options,
    required this.selection,
    required this.clearLabel,
    this.searchHint,
    this.quickChoice,
    required this.single,
  });

  final String title;
  final String? subtitle;
  final List<String> options;
  final Set<String> selection;
  final String clearLabel;
  final String? searchHint;
  final String? quickChoice;
  final bool single;

  @override
  State<_ConditionPicker> createState() => _ConditionPickerState();
}

/// Figma 다른 대학 검색 (161:1629) / 다른 전공 검색 (161:1651) / 학년 선택
/// (161:1640) / 인원 범위 선택하기 (161:1662): #F7F7FA r12 borderless rows
/// (h44), search bar + #6C4DC4 검색 button (w70 h44 r12), bottom #6C4DC4
/// h48 r14 선택 완료.
class _ConditionPickerState extends State<_ConditionPicker> {
  late final _chosen = {...widget.selection};
  final _searchCtrl = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Widget _tile({
    required String label,
    required bool selected,
    required VoidCallback onTap,
    double height = 44,
    bool showCheck = false,
  }) => Material(
    color: selected ? AppColors.p1ModePillBg : AppColors.p1Fill,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
      side: selected
          ? const BorderSide(color: AppColors.p1Purple)
          : BorderSide.none,
    ),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: SizedBox(
        height: height,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: height >= 48 ? 14 : 13,
                    height: 1.5,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                    color: AppColors.p1Text,
                  ),
                ),
              ),
              if (showCheck && selected)
                const AppleCheck(checked: true, size: 20),
            ],
          ),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final matches = widget.options.where(
      (value) => value.toLowerCase().contains(_query),
    );
    return FigmaPickerPage(
      title: widget.title,
      subtitle: widget.subtitle,
      bottom: Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Material(
          color: AppColors.p1Purple,
          borderRadius: BorderRadius.circular(14),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () => Navigator.pop(context, _chosen),
            child: const SizedBox(
              height: 48,
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: 12),
                child: Align(
                  alignment: Alignment.center,
                  child: Text(
                    '선택 완료',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      height: 1.5,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: _tile(
                  label: widget.clearLabel,
                  selected: _chosen.isEmpty,
                  onTap: () => setState(_chosen.clear),
                ),
              ),
              if (widget.quickChoice case final option?) ...[
                const SizedBox(width: 8),
                Expanded(
                  child: _tile(
                    label: option,
                    selected: _chosen.contains(option),
                    onTap: () => setState(
                      () => _chosen
                        ..clear()
                        ..add(option),
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 12),
          if (widget.searchHint case final hint?) ...[
            Row(
              children: [
                Expanded(
                  child: SizedBox(
                    height: 44,
                    child: TextField(
                      controller: _searchCtrl,
                      style: const TextStyle(
                        fontSize: 13,
                        height: 1.5,
                        color: AppColors.p1Text,
                      ),
                      decoration: InputDecoration(
                        hintText: hint,
                        hintStyle: const TextStyle(
                          fontSize: 13,
                          height: 1.5,
                          color: AppColors.p1Text,
                        ),
                        filled: true,
                        fillColor: AppColors.p1Fill,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                      ),
                      onChanged: (value) =>
                          setState(() => _query = value.trim().toLowerCase()),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Material(
                  color: AppColors.p1Purple,
                  borderRadius: BorderRadius.circular(12),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => setState(
                      () => _query = _searchCtrl.text.trim().toLowerCase(),
                    ),
                    child: const SizedBox(
                      width: 70,
                      height: 44,
                      child: Padding(
                        padding: EdgeInsets.symmetric(horizontal: 12),
                        child: Align(
                          alignment: Alignment.center,
                          child: Text(
                            '검색',
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w700,
                              height: 1.5,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (_query.isEmpty) ...[
              const Text(
                '추천 목록',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  height: 1.5,
                  color: AppColors.p1Text,
                ),
              ),
              const SizedBox(height: 8),
            ],
          ],
          if (matches.isEmpty)
            const FigmaMutedBox(child: Text('검색 결과가 없어요', style: _helper)),
          for (final option in matches.take(
            widget.searchHint == null ? 20 : 30,
          ))
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _tile(
                label: option,
                selected: _chosen.contains(option),
                showCheck: true,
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
              ),
            ),
        ],
      ),
    );
  }
}

/// 자기소개 제한 시트 (13-BS 650:5789 · 14-B2 650:5857 · 15-K6 650:5890).
/// Returns `'write'` when the user taps 자기소개 작성하러 가기.
Future<String?> showBioRequiredSheet(BuildContext context) async {
  final picked = await showP1Sheet(
    context,
    title: '자기소개를 작성하지 않아\n매칭이 제한돼요',
    body: '추천 매칭 · 구인글 지원 · 공모전 매칭 모두\n자기소개를 작성해야 이용할 수 있어요.',
    primary: '자기소개 작성하러 가기',
    secondary: '닫기',
    stadiumButtons: true,
    primaryKey: const Key('bio-required-write-button'),
  );
  return picked == '자기소개 작성하러 가기' ? 'write' : null;
}

/// 05-WD 승인 전 이용 제한 (650:5993): blocks 글 작성 · 매칭 while the school
/// verification is `PENDING`. 인증 상태 보기 opens 05-W (650:5953).
Future<bool> ensureSchoolApproved(BuildContext context, AppState? app) async {
  if (app?.me?.schoolVerificationStatus != 'PENDING') return true;
  final picked = await showP1Sheet(
    context,
    title: '학교 인증 승인 후 이용할 수 있어요',
    body: '승인 전에는 글 작성과 매칭을 할 수 없어요.\n인증 결과는 알림으로 알려드려요.',
    bodyColor: AppColors.p1Text,
    primary: '인증 상태 보기',
    secondary: '닫기',
  );
  if (picked == '인증 상태 보기' && context.mounted) {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => SchoolReviewPendingScreen(
          onBrowseHome: () {
            Navigator.of(context).popUntil((route) => route.isFirst);
            if (app != null) HomeScreen.tabSelectorFor(app)?.call(0);
          },
        ),
      ),
    );
  }
  return false;
}

/// Section-15 gate for 구인글 지원 (14-B2) and 공모전 매칭 (15-K6): returns
/// `true` when the signed-in user has a bio. Without a bound [AppState]
/// (local demo / tests) the action is allowed as before.
Future<bool> ensureBioForAction(
  BuildContext context,
  DemoUiState demoState,
) async {
  final app = OnboardingScreen.appStateFor(demoState);
  if (app == null || app.me?.bio?.trim().isNotEmpty == true) return true;
  final result = await showBioRequiredSheet(context);
  if (result == 'write' && context.mounted) {
    if (HomeScreen.tabSelectorFor(app) case final select?) {
      Navigator.of(context).popUntil((route) => route.isFirst);
      select(4);
    } else {
      await Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => IntroductionScreen(appState: app)),
      );
    }
  }
  return false;
}
