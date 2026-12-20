import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../core/api_exception.dart';
import '../core/onboarding_storage.dart';
import '../state/app_state.dart';
import '../state/demo_ui_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common_widgets.dart';
import '../widgets/kinetic.dart';
import 'calendar_screen.dart';
import 'community_screen.dart';
import 'home_screen.dart';
import 'login_screen.dart';
import 'matching_screen.dart';
import 'mypage_screen.dart';
import 'teams_screen.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({
    super.key,
    required this.demoState,
    this.appState,
    this.displayName,
    this.isReplay = false,
    this.onComplete,
    this.onWriteIntroduction,
  });

  // The shell and the signed-out entry point share the same local data.
  static final _demoStates = Expando<DemoUiState>();

  static final _appStates = Expando<AppState>();

  static void bindDemoState(AppState appState, DemoUiState demoState) {
    _demoStates[appState] = demoState;
    _appStates[demoState] = appState;
  }

  /// Reverse lookup used by screens that only receive [DemoUiState]
  /// (e.g. the section-15 자기소개 제한 checks in community/calendar).
  static AppState? appStateFor(DemoUiState demoState) => _appStates[demoState];

  static DemoUiState demoStateFor(AppState appState) =>
      _demoStates[appState] ??= DemoUiState();

  final DemoUiState demoState;
  final AppState? appState;
  final String? displayName;
  final bool isReplay;
  final VoidCallback? onComplete;
  final VoidCallback? onWriteIntroduction;

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  static const _tabItems = [
    ('홈', 'assets/icons/tab_home_active.svg'),
    ('매칭', 'assets/icons/tab_matching_active.svg'),
    ('커뮤니티', 'assets/icons/tab_community_active.svg'),
    ('캘린더', 'assets/icons/tab_calendar_active.svg'),
    ('마이페이지', 'assets/icons/tab_mypage_active.svg'),
  ];

  // Section 03 tutorial frames (T-01 96:255 … T-08 96:659). Text is copied
  // from each frame's "짧은 기능 설명" card; the trailing numbers are the
  // spotlight top/height/right inset and the tooltip top on the 874pt canvas.
  static const _steps = [
    (
      0,
      '홈',
      '이곳에서 팀 찾기를 시작해요',
      '매칭 시작하기를 누르면\n함께할 팀원의 조건을 정할 수 있어요.',
      149.0,
      170.0,
      15.0,
      337.0,
    ),
    (
      1,
      '매칭',
      '원하는 팀원의 조건을 골라요',
      '프로젝트 키워드와 지역 등 조건을 선택해 보세요.\n아래로 내려 더 많은 조건도 설정할 수 있어요.',
      238.0,
      273.0,
      33.0,
      531.0,
    ),
    (
      1,
      '매칭 대기',
      '함께할 팀원을 먼저 알아봐요',
      '팀원 프로필과 프로젝트 개요를 확인하고\n대화를 나눠 보세요.',
      287.0,
      113.0,
      15.0,
      418.0,
    ),
    (
      1,
      '매칭 확정 전 연락',
      '24시간 안에 참여를 정해요',
      '함께하기나 거절을 눌러 24시간 안에\n프로젝트 참여 여부를 결정해 주세요.',
      638.0,
      61.0,
      15.0,
      437.0,
    ),
    (
      2,
      '커뮤니티',
      '모집글을 보고 지원해요',
      '프로젝트 설명과 모집 중인 역할을 확인하고\n원하는 프로젝트에 지원해 보세요.',
      292.0,
      112.0,
      15.0,
      422.0,
    ),
    (
      3,
      '캘린더',
      '☰를 눌러 공모전 필터를 열어요',
      '오른쪽 위 ☰를 누르면 필터 바가 열려요.\n다섯 가지 조건으로 공모전을 골라 보세요.',
      123.0,
      172.0,
      25.0,
      315.0,
    ),
    (
      4,
      '마이페이지',
      '자격증은 여기서 등록해요',
      '가지고 있는 자격증을 등록해 보세요.\n등록한 자격증은 경험치에 반영돼요.',
      539.0,
      47.0,
      15.0,
      338.0,
    ),
    (
      4,
      '마이페이지',
      '자기소개는 여기서 관리해요',
      '관심 분야와 내가 잘하는 일을 적어 보세요.\n자기소개서는 나중에도 수정할 수 있어요.',
      489.0,
      47.0,
      15.0,
      554.0,
    ),
  ];

  int _step = 0;
  bool _completing = false;

  // Project experience step fields
  final _projectTitle = TextEditingController();
  final _projectText = TextEditingController();
  bool _savingProject = false;
  String? _projectError;
  String? _projectNotice;
  final _addedProjects = <String>[];
  String? _projectIdempotencyKey;
  String? _projectSignature;

  bool get _isServerOnboarding =>
      !widget.isReplay &&
      widget.appState?.me?.needsFirstLoginOnboarding == true;

  String? get _storageUserId =>
      widget.isReplay ? null : widget.appState?.me?.userId;

  @override
  void initState() {
    super.initState();
    final userId = _storageUserId;
    if (userId != null) {
      final saved = readSavedOnboardingStep(userId);
      final maxStep = _isServerOnboarding ? _steps.length + 1 : _steps.length;
      if (saved != null && saved >= 0 && saved <= maxStep) {
        _step = saved;
      }
    }
  }

  @override
  void dispose() {
    _projectTitle.dispose();
    _projectText.dispose();
    super.dispose();
  }

  void _setStep(int next) {
    setState(() {
      _step = next;
      _projectError = null;
    });
    final userId = _storageUserId;
    if (userId != null) {
      saveOnboardingStep(userId, next);
    }
  }

  Future<void> _finish() async {
    if (_completing) return;
    setState(() => _completing = true);
    try {
      if (_isServerOnboarding && widget.appState?.isAuthenticated == true) {
        await widget.appState!.completeOnboarding();
      }
      final userId = _storageUserId;
      if (userId != null) {
        clearSavedOnboardingStep(userId);
      }
      widget.demoState.completeOnboarding();
      if (!mounted) return;
      if (widget.onComplete case final complete?) {
        complete();
      } else {
        Navigator.maybePop(context);
      }
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() => _completing = false);
      showAppSnackBar(context, error.message, isError: true);
    } catch (_) {
      if (!mounted) return;
      setState(() => _completing = false);
      showAppSnackBar(
        context,
        '튜토리얼 완료를 저장하지 못했어요. 다시 시도해 주세요.',
        isError: true,
      );
    }
  }

  Future<void> _writeIntroduction() async {
    final app = widget.appState;
    if (app?.isAuthenticated == true) {
      final saved = await Navigator.push<bool>(
        context,
        MaterialPageRoute(builder: (_) => IntroductionScreen(appState: app)),
      );
      if (!mounted) return;
      if (saved == true) {
        if (_isServerOnboarding) {
          _setStep(_steps.length + 1);
        } else {
          await _finish();
        }
      }
      return;
    }

    final open = widget.onWriteIntroduction;
    if (open != null) {
      widget.demoState.completeOnboarding();
      if (widget.onComplete case final complete?) {
        complete();
      } else {
        await Navigator.maybePop(context);
      }
      open();
      return;
    }
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => IntroductionScreen(appState: widget.appState),
      ),
    );
    if (mounted && saved == true) await _finish();
  }

  String _generateKey() {
    final random = math.Random.secure();
    final bytes = List<int>.generate(16, (_) => random.nextInt(256));
    return base64UrlEncode(bytes).replaceAll('=', '');
  }

  Future<void> _addProjectExperience() async {
    final app = widget.appState;
    if (_savingProject || app == null || !app.isAuthenticated) return;
    final title = _projectTitle.text.trim();
    final rawText = _projectText.text.trim();
    if (title.isEmpty || rawText.isEmpty) {
      setState(() => _projectError = '프로젝트 제목과 내용을 모두 입력해 주세요.');
      return;
    }

    final signature = '$title\x1f$rawText';
    if (_projectSignature != signature || _projectIdempotencyKey == null) {
      _projectSignature = signature;
      _projectIdempotencyKey = _generateKey();
    }

    setState(() {
      _savingProject = true;
      _projectError = null;
      _projectNotice = null;
    });
    try {
      await app.addPortfolioItem(
        title: title,
        rawText: rawText,
        idempotencyKey: _projectIdempotencyKey,
      );
      if (!mounted) return;
      final score = app.me?.personalScore;
      setState(() {
        _addedProjects.add(title);
        _projectTitle.clear();
        _projectText.clear();
        _projectSignature = null;
        _projectIdempotencyKey = null;
        _savingProject = false;
        if (score != null) {
          _projectNotice =
              '✓ 프로젝트 경험을 등록했어요. 현재 경험치 ${score.toStringAsFixed(0)}점';
        }
      });
    } on ApiException catch (error) {
      if (!mounted) return;
      setState(() {
        _savingProject = false;
        _projectError = error.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _savingProject = false;
        _projectError = '프로젝트 경험을 저장할 수 없어요. 다시 시도해 주세요.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_step == _steps.length) return _invitation();
    if (_step > _steps.length) return _projectExperienceStep();
    final (tab, label, title, description, spotY, spotH, spotRight, tipY) =
        _steps[_step];
    final isLastStep = _step == _steps.length - 1;
    final padding = MediaQuery.paddingOf(context);
    final topInset = padding.top;
    final bottomInset = padding.bottom;

    final real = _realPreview();
    if (real != null) {
      return _realTutorial(
        real,
        tab: tab,
        label: label,
        title: title,
        description: description,
        isLastStep: isLastStep,
      );
    }
    return Scaffold(
      backgroundColor: AppColors.background,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxHeight < 680;
          final tallCanvas = constraints.maxHeight >= 800;
          final isRowSpotlight = _step == 6 || _step == 7;
          // Figma frames are 874pt tall with a 62pt status bar; on that
          // canvas the spotlight and tooltip use the frame coordinates.
          final targetTop = tallCanvas
              ? topInset + spotY - 62
              : topInset + (compact ? 56.0 : 87.0);
          final targetHeight = tallCanvas
              ? spotH
              : _step == 0
              ? (compact ? 166.0 : 176.0)
              : isRowSpotlight
              ? 58.0
              : (compact ? 136.0 : 154.0);
          final tipTop = topInset + tipY - 62;
          final tipAbove = tallCanvas && tipTop < targetTop;
          final barHorizontalInset = 12.0;
          final slotWidth = (constraints.maxWidth - barHorizontalInset * 2) / 5;
          final tabBarBottom =
              bottomInset + IosChromeMetrics.glassTabBarBottomGap;

          return Stack(
            children: [
              // 1. Underlying iOS Glass screen preview
              Positioned.fill(
                child: ExcludeSemantics(
                  child: Column(
                    children: [
                      _previewHeader(),
                      Expanded(
                        child: ListView(
                          physics: const NeverScrollableScrollPhysics(),
                          padding: EdgeInsets.fromLTRB(
                            20,
                            12,
                            20,
                            IosChromeMetrics.glassTabBarClearance + bottomInset,
                          ),
                          children: _previewBody(),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: ExcludeSemantics(
                  child: IosGlassTabBar(
                    selectedIndex: tab,
                    onSelectTab: (_) {},
                  ),
                ),
              ),

              // 2. Dark tutorial scrim (#12141a99)
              const Positioned.fill(
                child: ColoredBox(color: Color(0x9912141A)),
              ),

              // 3. Top-right dark pill "건너뛰기" (#12141aa6, 88×36, rounded-18)
              if (!isLastStep)
                Positioned(
                  top: topInset + 7,
                  right: 30,
                  child: SizedBox(
                    width: 88,
                    height: 36,
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xA612141A),
                        foregroundColor: Colors.white,
                        minimumSize: const Size(88, 36),
                        padding: EdgeInsets.zero,
                        shape: const StadiumBorder(),
                        textStyle: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                          height: 18 / 12,
                        ),
                      ),
                      onPressed: () => _setStep(_steps.length),
                      child: const Text('건너뛰기'),
                    ),
                  ),
                ),

              // 4. Spotlight highlighted card (bg-white, border-2 #E3E0EB, rounded-21)
              Positioned(
                top: targetTop,
                left: 15,
                right: tallCanvas ? spotRight : 15,
                height: targetHeight,
                child: Container(
                  padding: const EdgeInsets.all(6),
                  clipBehavior: Clip.antiAlias,
                  // 강조 · … (96:864): white, 2pt #3159D9 border, r20.
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    border: Border.all(
                      color: AppColors.onboardingAccent,
                      width: 2,
                    ),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  // Short canvases clip the copied Figma block instead of
                  // throwing a layout overflow.
                  child: ExcludeSemantics(
                    child: OverflowBox(
                      alignment: Alignment.topCenter,
                      minHeight: 0,
                      maxHeight: double.infinity,
                      child: _target(compact: compact),
                    ),
                  ),
                ),
              ),

              // 5. White pointer diamond + floating tooltip card
              Positioned(
                top: tallCanvas
                    ? (tipAbove ? tipTop : tipTop - 14)
                    : targetTop + targetHeight + 2,
                left: 24,
                right: 24,
                bottom: tallCanvas
                    ? null
                    : tabBarBottom + IosChromeMetrics.glassTabBarHeight + 8,
                child: Align(
                  alignment: Alignment.topCenter,
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (!tipAbove) _tooltipPointer(6),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(18),
                          // 짧은 기능 설명 (96:871): white, r24, no shadow.
                          decoration: BoxDecoration(
                            color: AppColors.surface,
                            borderRadius: BorderRadius.circular(24),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Text(
                                '${_step + 1} / 8  ·  $label',
                                style: const TextStyle(
                                  fontSize: 12,
                                  height: 18 / 12,
                                  color: AppColors.onboardingAccent,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                title,
                                style: const TextStyle(
                                  fontSize: 18,
                                  height: 27 / 18,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                description,
                                style: const TextStyle(
                                  fontSize: 13,
                                  height: 20 / 13,
                                  color: AppColors.p1TextSub,
                                ),
                              ),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  if (_step > 0) ...[
                                    // 이전 단계 (96:911): 68×38, #F1F1F5, r19.
                                    TextButton(
                                      style: TextButton.styleFrom(
                                        backgroundColor: _prevButtonBg,
                                        foregroundColor: AppColors.p1Text,
                                        minimumSize: const Size(68, 38),
                                        fixedSize: const Size(68, 38),
                                        padding: EdgeInsets.zero,
                                        shape: const StadiumBorder(),
                                        textStyle: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w500,
                                          height: 20 / 13,
                                        ),
                                      ),
                                      onPressed: () => _setStep(_step - 1),
                                      child: const Text('이전'),
                                    ),
                                    const SizedBox(width: 8),
                                  ],
                                  Expanded(
                                    // 다음 단계 (96:913): h38, #6C4DC4, r19.
                                    child: FilledButton(
                                      style: FilledButton.styleFrom(
                                        backgroundColor: AppColors.p1Purple,
                                        foregroundColor: Colors.white,
                                        minimumSize: const Size(0, 38),
                                        fixedSize: const Size.fromHeight(38),
                                        padding: EdgeInsets.zero,
                                        shape: const StadiumBorder(),
                                        textStyle: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                          height: 20 / 13,
                                        ),
                                      ),
                                      onPressed: () => _setStep(_step + 1),
                                      child: Text(isLastStep ? '시작하기' : '다음'),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        if (tipAbove) _tooltipPointer(-6),
                      ],
                    ),
                  ),
                ),
              ),

              // 6. Highlighted active tab pill above scrim ("현재 탭 · ...")
              Positioned(
                bottom: tabBarBottom + 5,
                left: barHorizontalInset + slotWidth * tab,
                width: slotWidth,
                height: 52,
                child: ExcludeSemantics(
                  // 현재 탭 · 홈 (132:337): white, r26, p4, gap 4.
                  child: Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(26),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        SvgPicture.asset(
                          _tabItems[tab].$2,
                          width: 24,
                          height: 24,
                          colorFilter: const ColorFilter.mode(
                            AppColors.textPrimary,
                            BlendMode.srcIn,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Flexible(
                          child: Text(
                            _tabItems[tab].$1,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 10,
                              height: 15 / 10,
                              fontWeight: FontWeight.w700,
                              color: AppColors.p1Text,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  /// 지금 앱의 실제 화면(리디자인 반영)을 튜토리얼 배경으로 쓴다.
  /// 로그인 상태가 아닐 때(앱 상태 없음)는 기존 미리보기로 대신한다.
  Widget? _realPreview() {
    final app = widget.appState;
    if (app == null) return null;
    final demo = widget.demoState;
    final me = app.me;
    return switch (_step) {
      0 => HomeScreen(appState: app, demoState: demo, onSelectTab: (_) {}),
      1 => MatchingScreen(appState: app, demoState: demo, onSelectTab: (_) {}),
      2 || 3 => switch (demo.localPreChatRooms.firstOrNull) {
        final room? => LocalContactScreen(
          room: room,
          appState: app,
          demoState: demo,
        ),
        null => null,
      },
      4 => CommunityScreen(
        demoState: demo,
        currentUserName: me?.name ?? '학생',
        currentUserSchool: me?.school ?? 'hanbit',
        currentUserDepartment: me?.department ?? '전공',
      ),
      5 => CalendarScreen(demoState: demo, demoTeamNames: const []),
      _ => BrandSheetPreviewOffset(
        offset: 300,
        child: MyPageScreen(appState: app, demoState: demo),
      ),
    };
  }

  /// 단계별 강조 위치(실제 화면 기준, 상단 안전 영역 아래로부터의 거리).
  /// (top, height, left, right)
  static const _realSpots = <(double, double, double, double)>[
    (177, 246, 12, 12), // 홈 · AI 팀 매칭
    (244, 170, 10, 10), // 매칭 · 키워드·조건
    (210, 110, 12, 12), // 매칭 대기 · 프로필 카드
    (545, 58, 12, 12), // 확정 전 연락 · 거절/함께하기
    (353, 104, 10, 10), // 커뮤니티 · 첫 모집글
    (8, 54, 324, 12), // 캘린더 · 오른쪽 위 필터
    (420, 56, 10, 10), // 마이페이지 · 자격증
    (360, 56, 10, 10), // 마이페이지 · 자기소개서·활동 이력
  ];

  Widget _realTutorial(
    Widget real, {
    required int tab,
    required String label,
    required String title,
    required String description,
    required bool isLastStep,
  }) {
    final padding = MediaQuery.paddingOf(context);
    final topInset = padding.top;
    final bottomInset = padding.bottom;
    final (sTop, sH, sL, sR) = _realSpots[_step];
    return Scaffold(
      backgroundColor: AppColors.background,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final w = constraints.maxWidth;
          final h = constraints.maxHeight;
          final hole = RRect.fromLTRBR(
            sL,
            topInset + sTop,
            w - sR,
            topInset + sTop + sH,
            const Radius.circular(20),
          );
          final below = hole.bottom + 230 < h - 120;
          final barHorizontalInset = 12.0;
          final slotWidth = (w - barHorizontalInset * 2) / 5;
          final tabBarBottom =
              bottomInset + IosChromeMetrics.glassTabBarBottomGap;
          final showTabBar = _step != 2 && _step != 3;
          return Stack(
            children: [
              Positioned.fill(
                child: IgnorePointer(child: ExcludeSemantics(child: real)),
              ),
              if (showTabBar)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: IgnorePointer(
                    child: ExcludeSemantics(
                      child: IosGlassTabBar(
                        selectedIndex: tab,
                        onSelectTab: (_) {},
                      ),
                    ),
                  ),
                ),
              // 강조 영역만 뚫린 어두운 막 + 강조 테두리.
              Positioned.fill(
                child: IgnorePointer(
                  child: CustomPaint(painter: _SpotlightPainter(hole)),
                ),
              ),
              if (!isLastStep)
                Positioned(
                  top: topInset + 7,
                  right: _step == 5 ? 80 : 30,
                  child: SizedBox(
                    width: 88,
                    height: 36,
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0x33FFFFFF),
                        foregroundColor: Colors.white,
                        minimumSize: const Size(88, 36),
                        padding: EdgeInsets.zero,
                        shape: const StadiumBorder(
                          side: BorderSide(color: Color(0x59FFFFFF)),
                        ),
                        textStyle: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          height: 18 / 12,
                        ),
                      ),
                      onPressed: () => _setStep(_steps.length),
                      child: const Text('건너뛰기'),
                    ),
                  ),
                ),
              Positioned(
                left: 24,
                right: 24,
                top: below ? hole.bottom + 14 : null,
                bottom: below ? null : h - hole.top + 14,
                child: _tipCard(label, title, description, isLastStep),
              ),
              if (showTabBar)
                Positioned(
                  bottom: tabBarBottom + 5,
                  left: barHorizontalInset + slotWidth * tab,
                  width: slotWidth,
                  height: 52,
                  child: ExcludeSemantics(
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(26),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          SvgPicture.asset(
                            _tabItems[tab].$2,
                            width: 24,
                            height: 24,
                            colorFilter: const ColorFilter.mode(
                              AppColors.p1Purple,
                              BlendMode.srcIn,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Flexible(
                            child: Text(
                              _tabItems[tab].$1,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 10,
                                height: 15 / 10,
                                fontWeight: FontWeight.w700,
                                color: AppColors.p1Purple,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _tipCard(
    String label,
    String title,
    String description,
    bool isLastStep,
  ) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(24),
      boxShadow: const [
        BoxShadow(
          color: Color(0x331E1240),
          blurRadius: 24,
          offset: Offset(0, 8),
        ),
      ],
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          '${_step + 1} / 8  ·  $label',
          style: const TextStyle(
            fontSize: 12,
            height: 18 / 12,
            color: AppColors.p1Purple,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          title,
          style: const TextStyle(
            fontSize: 18,
            height: 27 / 18,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          description,
          style: const TextStyle(
            fontSize: 13,
            height: 20 / 13,
            color: AppColors.p1TextSub,
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            if (_step > 0) ...[
              TextButton(
                style: TextButton.styleFrom(
                  backgroundColor: AppColors.iosFill,
                  foregroundColor: AppColors.p1Purple,
                  minimumSize: const Size(68, 40),
                  fixedSize: const Size(68, 40),
                  padding: EdgeInsets.zero,
                  shape: const StadiumBorder(),
                  textStyle: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                onPressed: () => _setStep(_step - 1),
                child: const Text('이전'),
              ),
              const SizedBox(width: 8),
            ],
            Expanded(
              child: FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.p1Purple,
                  foregroundColor: Colors.white,
                  minimumSize: const Size(0, 40),
                  fixedSize: const Size.fromHeight(40),
                  padding: EdgeInsets.zero,
                  shape: const StadiumBorder(),
                  textStyle: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                onPressed: () => _setStep(_step + 1),
                child: Text(isLastStep ? '시작하기' : '다음'),
              ),
            ),
          ],
        ),
      ],
    ),
  );

  // 이전 단계 button fill (96:911); not an AppColors token.
  static const _prevButtonBg = Color(0xFFF1F1F5);

  // 강조 위치를 가리키는 말풍선 (96:878): 12pt white square rotated 45°.
  Widget _tooltipPointer(double dy) => Transform.translate(
    offset: Offset(0, dy),
    child: Transform.rotate(
      angle: math.pi / 4,
      child: const ColoredBox(
        color: Colors.transparent,
        child: SizedBox.square(dimension: 12),
      ),
    ),
  );

  Widget _previewHeader() {
    if (_step == 2 || _step == 3) {
      return const FigmaSubPageHeader(title: '캠퍼스 서비스 팀');
    }
    return FigmaTabHeader(
      title: switch (_step) {
        0 => '홈',
        1 => '매칭',
        4 => '커뮤니티',
        5 => '캘린더',
        _ => '마이페이지',
      },
      subtitle: _step == 1 ? '프로젝트에 필요한 역할과 조건을 골라주세요.' : null,
      trailing: _step == 0
          ? const Text(
              '알림  2',
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary),
            )
          : (_step == 6 || _step == 7)
          ? SvgPicture.asset(
              'assets/icons/settings_gear.svg',
              width: 20,
              height: 20,
            )
          : null,
    );
  }

  // T-S 자기소개 작성 안내 (45:1455).
  Widget _invitation() {
    final score = widget.appState?.me?.personalScore;
    return AuthStepLayout(
      label: '',
      title: '자기소개 작성 안내',
      onBack: () => _setStep(_steps.length - 1),
      bodyGap: 12,
      action: FilledButton(
        key: const Key('onboarding-skip-home-button'),
        style: p1PrimaryButtonStyle,
        onPressed: _completing ? null : _finish,
        child: const Text('나중에 작성하고 홈으로'),
      ),
      children: [
        // 자기소개 미작성 안내 (45:2077)
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: AppColors.p1Fill,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                '작성을 안할 시 매칭에 제한돼요',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  height: 1.55,
                  color: AppColors.p1Text,
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                '자기소개는 마이페이지에서 나중에 작성할 수 있어요.',
                style: TextStyle(
                  fontSize: 13,
                  height: 1.55,
                  color: AppColors.p1Text,
                ),
              ),
              // App-only: current score from the server profile.
              if (score != null) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.p1ModePillBg,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '현재 경험치 ${score.toStringAsFixed(0)} / 100',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.p1Purple,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 14),
        // 지금 작성하기 (45:2080)
        OutlinedButton(
          key: const Key('onboarding-write-bio-button'),
          style: p1OutlinedButtonStyle,
          onPressed: _completing ? null : _writeIntroduction,
          child: const Text('지금 작성하기'),
        ),
        // App-only: first-login flow can register projects first.
        if (_isServerOnboarding) ...[
          const SizedBox(height: 14),
          OutlinedButton(
            key: const Key('onboarding-skip-to-projects-button'),
            style: p1OutlinedButtonStyle,
            onPressed: _completing ? null : () => _setStep(_steps.length + 1),
            child: const Text('프로젝트 경험 먼저 등록하기'),
          ),
        ],
      ],
    );
  }

  Widget _projectExperienceStep() {
    final me = widget.appState?.me;
    final breakdown = me?.scoreBreakdown;
    final currentScore = me?.personalScore ?? 45.0;
    final onbProjectBonus =
        breakdown?.onboardingProjectBonus ??
        math.min(10.0, _addedProjects.length * 2.0);
    return AuthStepLayout(
      label: '가입 선택 단계',
      title: '프로젝트 경험을\n등록해 볼까요?',
      onBack: () => _setStep(_steps.length),
      bodyGap: 20,
      action: FilledButton(
        key: const Key('onboarding-complete-button'),
        style: p1PrimaryButtonStyle,
        onPressed: _completing || _savingProject ? null : _finish,
        child: Text(_addedProjects.isEmpty ? '건너뛰고 홈으로' : '완료하고 홈으로'),
      ),
      children: [
        FigmaCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '현재 경험치 ${currentScore.toStringAsFixed(0)} / 100 · 가입 경험 +${onbProjectBonus.toStringAsFixed(0)} / 10점',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                '가입 단계에서 프로젝트 경험을 등록하면 건당 +2점(최대 +10점)을 받을 수 있어요. 지금 채우지 못한 점수는 이후 프로젝트 등록에서 만회할 수 있어요.',
                style: authHelperStyle,
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        TextField(
          key: const Key('onboarding-project-title'),
          controller: _projectTitle,
          maxLength: 120,
          decoration: const InputDecoration(
            labelText: '프로젝트 제목',
            hintText: '예: 캠퍼스 지도 서비스',
          ),
        ),
        const SizedBox(height: 8),
        TextField(
          key: const Key('onboarding-project-text'),
          controller: _projectText,
          maxLines: 4,
          maxLength: 8000,
          decoration: const InputDecoration(
            labelText: '역할 · 기여 · 결과',
            hintText: '맡은 역할과 진행한 프로젝트 내용을 입력해 주세요.',
          ),
        ),
        if (_projectError != null) ...[
          const SizedBox(height: 8),
          Text(
            _projectError!,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppColors.danger,
            ),
          ),
        ],
        if (_projectNotice != null) ...[
          const SizedBox(height: 8),
          AppleCheckLine(
            _projectNotice!,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w600,
              color: AppColors.accent,
            ),
          ),
        ],
        const SizedBox(height: 10),
        OutlinedButton(
          key: const Key('onboarding-project-add-button'),
          style: p1OutlinedButtonStyle,
          onPressed: _savingProject || _completing
              ? null
              : _addProjectExperience,
          child: Text(_savingProject ? '등록 중…' : '경험 추가하기 (+2점)'),
        ),
        if (_addedProjects.isNotEmpty) ...[
          const SizedBox(height: 14),
          Text('이번에 등록한 경험 (${_addedProjects.length}건)', style: authLabelStyle),
          const SizedBox(height: 8),
          for (final title in _addedProjects)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: FigmaCard(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                radius: AppRadii.control,
                elevated: false,
                child: AppleCheckLine(
                  title,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
            ),
        ],
      ],
    );
  }

  // Spotlight contents, copied from each "강조 · …" node of section 03.
  Widget _target({bool compact = false}) {
    const sub12 = TextStyle(
      fontSize: 12,
      height: 18 / 12,
      color: AppColors.p1TextSub,
    );
    const bold15 = TextStyle(
      fontSize: 15,
      height: 23 / 15,
      fontWeight: FontWeight.w700,
      color: AppColors.p1Text,
    );
    BoxDecoration outlined() => BoxDecoration(
      border: Border.all(color: AppColors.p1CardBorder),
      borderRadius: BorderRadius.circular(20),
    );

    switch (_step) {
      // 나에게 맞는 팀 찾기 (96:865)
      case 0:
        return Container(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: _heroBg,
            borderRadius: BorderRadius.circular(20),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '${widget.displayName ?? widget.appState?.me?.name ?? '모으는사람'}님, 반가워요',
                style: sub12,
              ),
              const SizedBox(height: 6),
              Text(
                '첫 프로젝트를 함께할\n팀원을 만나보세요',
                maxLines: 2,
                style: TextStyle(
                  fontSize: compact ? 20 : 23,
                  height: 35 / 23,
                  fontWeight: FontWeight.w700,
                  color: AppColors.p1Text,
                ),
              ),
              const SizedBox(height: 6),
              const _PreviewButton(label: '매칭 시작하기 '),
            ],
          ),
        );
      // 프로토타입 조건 / 프로젝트 키워드 검색 (349:683) + 지역 선택 (150:327)
      case 1:
        const ink14 = TextStyle(
          fontSize: 14,
          height: 1.5,
          fontWeight: FontWeight.w700,
          color: AppColors.p1Ink,
        );
        Widget chip(String label) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: _keywordChipBg,
            border: Border.all(color: AppColors.p1Ink),
            borderRadius: BorderRadius.circular(999),
          ),
          child: Text(
            '$label  ✕',
            style: const TextStyle(
              fontSize: 12,
              height: 1.5,
              fontWeight: FontWeight.w700,
              color: AppColors.p1Ink,
            ),
          ),
        );
        return SingleChildScrollView(
          physics: const NeverScrollableScrollPhysics(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('프로젝트 키워드', style: ink14),
              const SizedBox(height: 8),
              const Text(
                '어떤 프로젝트를 할지 키워드로 골라 주세요.',
                style: TextStyle(
                  fontSize: 12,
                  height: 1.5,
                  color: AppColors.p1Gray,
                ),
              ),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: _fieldBg,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    SvgPicture.asset(
                      'assets/icons/search_icon.svg',
                      width: 18,
                      height: 18,
                    ),
                    const SizedBox(width: 8),
                    const Expanded(
                      child: Text(
                        '키워드 검색 (예: 전시 기획, 임상 연구, 앱)',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13,
                          height: 1.5,
                          color: AppColors.p1Placeholder,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [chip('모바일 앱'), chip('UX/UI'), chip('사회 문제 해결')],
              ),
              const SizedBox(height: 8),
              const Row(
                children: [
                  Text(
                    '분야별 전체 키워드 보기 ▾',
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.p1Ink,
                    ),
                  ),
                  SizedBox(width: 12),
                  Text(
                    '직접 입력 +',
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.p1Gray,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              const Text('지역', style: ink14),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: _fieldBg,
                  border: Border.all(color: AppColors.p1FieldBorder),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    const Expanded(
                      child: Text(
                        '지역 무관',
                        style: TextStyle(
                          fontSize: 13,
                          height: 1.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.p1Ink,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    SvgPicture.asset(
                      'assets/icons/dropdown_chevron.svg',
                      width: 16,
                      height: 16,
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      // 팀원 프로필 (123:377)
      case 2:
        return Container(
          padding: const EdgeInsets.all(14),
          decoration: outlined(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Expanded(child: Text('캠퍼스메이커', style: bold15)),
                  const SizedBox(width: 4),
                  const Text('프로필', style: sub12),
                  const SizedBox(width: 4),
                  SvgPicture.asset(
                    'assets/icons/chevron_right_muted.svg',
                    width: 6,
                    height: 11,
                  ),
                ],
              ),
              const SizedBox(height: 6),
              const Text('한양대학교 · 3학년 · 개발', style: sub12),
              const SizedBox(height: 6),
              const Text('웹 서비스 프로젝트 2회 참여', style: sub12),
            ],
          ),
        );
      // 매칭 결정 (123:342)
      case 3:
        Widget decision(String label, {required bool primary}) => Expanded(
          child: Container(
            padding: const EdgeInsets.all(13),
            decoration: BoxDecoration(
              color: primary ? AppColors.p1Purple : AppColors.surface,
              border: Border.all(
                color: primary ? AppColors.p1Purple : AppColors.p1CardBorder,
              ),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                height: 21 / 14,
                fontWeight: FontWeight.w700,
                color: primary ? Colors.white : AppColors.p1Text,
              ),
            ),
          ),
        );
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            decision('거절', primary: false),
            const SizedBox(width: 8),
            decision('함께하기', primary: true),
          ],
        );
      // 앱 서비스 기획자 한 분 구해요 (123:338)
      case 4:
        return Container(
          padding: const EdgeInsets.all(14),
          decoration: outlined(),
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('앱 서비스 기획자 한 분 구해요', style: bold15),
              SizedBox(height: 6),
              Text('캠퍼스 생활 앱을 같이 만들고 있어요.', style: sub12),
              SizedBox(height: 6),
              Text(
                '한양대 · 10분 전 · 댓글 3',
                style: TextStyle(
                  fontSize: 11,
                  height: 17 / 11,
                  color: AppColors.p1TextSub,
                ),
              ),
            ],
          ),
        );
      // 조건별 공모전 필터 (123:409)
      case 5:
        Widget tab(String label, {bool selected = false}) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          decoration: BoxDecoration(
            color: selected ? AppColors.p1ModePillBg : AppColors.p1Fill,
            border: selected ? Border.all(color: AppColors.p1Purple) : null,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 11,
              height: 17 / 11,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: selected ? _selectedTabText : AppColors.p1TextSub,
            ),
          ),
        );
        return Container(
          padding: const EdgeInsets.all(14),
          decoration: outlined(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('조건별 공모전', style: bold15),
              const SizedBox(height: 10),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                physics: const NeverScrollableScrollPhysics(),
                child: Row(
                  children: [
                    tab('공모분야', selected: true),
                    for (final label in const [
                      '시상규모',
                      '수상혜택',
                      '응모대상',
                      '주최기관',
                    ]) ...[const SizedBox(width: 6), tab(label)],
                  ],
                ),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final tag in const [
                    '기획/아이디어',
                    '광고/마케팅',
                    '사진/영상/UCC',
                    '디자인/순수미술/공연',
                    '네이밍/슬로건',
                    '캐릭터/만화/게임',
                  ])
                    FigmaTagPill(label: tag),
                ],
              ),
            ],
          ),
        );
      // 자격증 (130:414) / 자기소개서・활동 이력 (96:973)
      default:
        final isCert = _step == 6;
        return Padding(
          padding: const EdgeInsets.symmetric(vertical: 1),
          child: Row(
            children: [
              FigmaIconTile(
                assetPath: isCert
                    ? 'assets/icons/tile_award.svg'
                    : 'assets/icons/tile_doc_blue.svg',
                backgroundColor: isCert
                    ? AppColors.tileAmberBg
                    : AppColors.tileBlueBg,
                size: 30,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  isCert ? '자격증' : '자기소개서・활동 이력',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 13,
                    height: 20 / 13,
                    color: AppColors.p1Text,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              SvgPicture.asset(
                'assets/icons/disclosure_chevron.svg',
                width: 7,
                height: 12,
              ),
            ],
          ),
        );
    }
  }

  // Colors used by the spotlight contents that have no AppColors token.
  static const _heroBg = Color(0xFFF2EEFF); // 96:865
  static const _keywordChipBg = Color(0xFFEAEAEA); // 349:692
  static const _fieldBg = Color(0xFFF4F4F4); // 349:686
  static const _selectedTabText = Color(0xFF5B43A6); // 123:413

  List<Widget> _previewBody() {
    if (_step == 0) {
      return [
        // Hero placeholder behind spotlight
        Container(
          height: 158,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(23),
            gradient: const LinearGradient(
              begin: Alignment(-0.85, -0.75),
              end: Alignment(0.85, 0.85),
              colors: [Color(0xFF625898), Color(0xFF8074B8)],
            ),
          ),
        ),
        const SizedBox(height: 14),
        const FigmaCard(
          padding: EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  FigmaIconTile(
                    assetPath: 'assets/icons/tile_chat.svg',
                    backgroundColor: AppColors.tileMintBg,
                    size: 24,
                    iconSize: 13,
                    radius: 7,
                  ),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      '나의 팀 채팅',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  Text('1개', style: authHelperStyle),
                ],
              ),
              SizedBox(height: 6),
              Text(
                '캠퍼스 서비스 팀  ·  새 메시지 2개',
                style: TextStyle(fontSize: 12, color: AppColors.accent),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        const Row(
          children: [
            Expanded(
              child: Text(
                '관심 공모전 · 프로젝트 아이디어',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
            Text(
              '아이디어 보기',
              style: TextStyle(fontSize: 12, color: AppColors.accent),
            ),
          ],
        ),
        const SizedBox(height: 14),
        const _HomePreviewIdeaCard(
          title: '캠퍼스 생활 서비스 만들기',
          subtitle: '서비스 기획부터 화면 설계까지 함께해요.',
          tags: ['기획', '디자인', '대학생활'],
        ),
        const SizedBox(height: 14),
        const _HomePreviewIdeaCard(
          title: '대학생 서비스 아이디어 공모전',
          subtitle: '대학생활의 문제를 해결할 아이디어를 제안해요.',
          tags: ['기획', '개발', '공모전'],
        ),
      ];
    }

    if (_step == 4) {
      return [
        Row(
          children: [
            Expanded(
              child: Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: AppColors.lavenderTag,
                  border: Border.all(color: AppColors.borderLavender),
                  borderRadius: BorderRadius.circular(15.5),
                ),
                alignment: Alignment.center,
                child: const Text(
                  '팀원 모집',
                  style: TextStyle(
                    fontSize: 11,
                    height: 17 / 11,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 6),
            for (final chip in const ['로컬', '캠퍼스']) ...[
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(6),
                  decoration: BoxDecoration(
                    color: AppColors.lavenderTag,
                    borderRadius: BorderRadius.circular(14.5),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    chip,
                    style: const TextStyle(
                      fontSize: 11,
                      height: 17 / 11,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ),
              ),
              if (chip != '캠퍼스') const SizedBox(width: 6),
            ],
          ],
        ),
        const SizedBox(height: 14),
        const FigmaCard(
          padding: EdgeInsets.all(12),
          radius: AppRadii.control,
          elevated: false,
          child: Text(
            '제목·프로젝트 키워드 검색',
            style: TextStyle(
              fontSize: 13,
              height: 20 / 13,
              color: AppColors.textSecondary,
            ),
          ),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            const FigmaIconTile(
              assetPath: 'assets/icons/tile_mega_coral.svg',
              backgroundColor: AppColors.tileCoralBg,
              size: 26,
            ),
            const SizedBox(width: 8),
            const Expanded(
              child: Text(
                '팀원 모집 게시판',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  height: 24 / 16,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                border: Border.all(color: const Color(0xFFA6A6A6)),
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Text('최신순 ↓', style: authHelperStyle),
            ),
          ],
        ),
        const SizedBox(height: 14),
        for (final (title, body, meta) in const [
          ('앱 서비스 기획자 한 분 구해요', '캠퍼스 생활 앱을 같이 만들고 있어요.', '한양대 · 10분 전 · 댓글 3'),
          ('공모전 함께 나갈 디자이너 모집', '기획 1명, 개발 1명이 함께하고 있어요.', '서울 · 32분 전 · 댓글 1'),
          (
            '이번 학기 사이드 프로젝트 하실 분',
            '작은 프로젝트부터 완성해 보고 싶어요.',
            '한양대 · 1시간 전 · 댓글 5',
          ),
        ]) ...[
          FigmaCard(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    height: 23 / 15,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(body, style: authHelperStyle),
                const SizedBox(height: 6),
                Text(
                  meta,
                  style: const TextStyle(
                    fontSize: 11,
                    height: 17 / 11,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
        ],
      ];
    }

    if (_step == 6 || _step == 7) {
      return [
        FigmaCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: const BoxDecoration(
                      color: AppColors.avatarBg,
                      shape: BoxShape.circle,
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                '모으는사람',
                                style: TextStyle(
                                  fontSize: 21,
                                  fontWeight: FontWeight.w700,
                                  height: 32 / 21,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                            ),
                            Text(
                              '수정',
                              style: TextStyle(
                                fontSize: 12,
                                height: 18 / 12,
                                color: AppColors.accent,
                              ),
                            ),
                          ],
                        ),
                        SizedBox(height: 2),
                        Text(
                          '한양대학교 · 정보시스템학과 · 3학년 · 재학',
                          style: TextStyle(
                            fontSize: 13,
                            height: 20 / 13,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: AppColors.tileAmberBg,
                        borderRadius: BorderRadius.circular(14.5),
                      ),
                      alignment: Alignment.center,
                      child: const Text(
                        '나의 경험치  3.1 / 4.5',
                        style: TextStyle(
                          fontSize: 11,
                          height: 17 / 11,
                          color: AppColors.amberText,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Container(
                      padding: const EdgeInsets.all(6),
                      decoration: BoxDecoration(
                        color: AppColors.lavenderTag,
                        borderRadius: BorderRadius.circular(14.5),
                      ),
                      alignment: Alignment.center,
                      child: const Text(
                        '공개 범위 설정',
                        style: TextStyle(
                          fontSize: 11,
                          height: 17 / 11,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 15),
        const Row(
          children: [
            FigmaIconTile(
              assetPath: 'assets/icons/tile_brief.svg',
              backgroundColor: AppColors.tileBlueBg,
              size: 26,
            ),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                '진행 중 프로젝트',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  height: 24 / 16,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
            Text(
              '전체 보기',
              style: TextStyle(
                fontSize: 12,
                height: 18 / 12,
                color: AppColors.accent,
              ),
            ),
          ],
        ),
        const SizedBox(height: 15),
        const FigmaCard(
          padding: EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '캠퍼스 생활 서비스 만들기',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  height: 24 / 16,
                  color: AppColors.textPrimary,
                ),
              ),
              SizedBox(height: 6),
              Text('현재 3명 참여 중 · 기획 단계', style: authHelperStyle),
              SizedBox(height: 6),
              Text(
                '팀 채팅 열기',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  height: 20 / 13,
                  color: AppColors.accent,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 15),
        const Text(
          '나의 기록과 관리',
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            height: 24 / 16,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 8),
        for (final (asset, bg, label) in const [
          (
            'assets/icons/tile_doc_blue.svg',
            AppColors.tileBlueBg,
            '자기소개서・활동 이력',
          ),
          ('assets/icons/tile_award.svg', AppColors.tileAmberBg, '자격증'),
          (
            'assets/icons/tile_chart.svg',
            AppColors.tileMintBg,
            '프로젝트 진행 기록 · 팀원 평가',
          ),
        ])
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 7),
            child: Row(
              children: [
                FigmaIconTile(assetPath: asset, backgroundColor: bg, size: 30),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    label,
                    style: const TextStyle(
                      fontSize: 13,
                      height: 20 / 13,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                const Icon(
                  Icons.chevron_right_rounded,
                  size: 18,
                  color: AppColors.textMuted,
                ),
              ],
            ),
          ),
      ];
    }

    final rows = switch (_step) {
      1 => [('지역', '지역 무관'), ('대학 범위', '같은 대학만'), ('학년', '무관')],
      2 || 3 => [
        ('캠퍼스메이커', '안녕하세요! 이번 프로젝트에서 어떤 역할을 맡고 싶으신가요?'),
        ('오후 2:12 · 읽음', '서비스 기획과 사용자 조사를 함께하고 싶어요!'),
        ('메시지 입력', '보내기'),
      ],
      _ => [
        ('2026년 11월', '일     월     화     수     목     금     토'),
        ('11월 22일 · 대학생 서비스 아이디어 공모전', '내 캘린더에 추가 +'),
      ],
    };

    return [
      const SizedBox(height: 160),
      for (final (title, body) in rows) ...[
        const SizedBox(height: 12),
        FigmaCard(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 6),
              Text(body, style: authHelperStyle),
            ],
          ),
        ),
      ],
    ];
  }
}

class _HomePreviewIdeaCard extends StatelessWidget {
  const _HomePreviewIdeaCard({
    required this.title,
    required this.subtitle,
    required this.tags,
  });

  final String title;
  final String subtitle;
  final List<String> tags;

  @override
  Widget build(BuildContext context) {
    return FigmaCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 6),
          Text(subtitle, style: authHelperStyle),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 6,
            children: [for (final tag in tags) FigmaTagPill(label: tag)],
          ),
        ],
      ),
    );
  }
}

class _PreviewButton extends StatelessWidget {
  const _PreviewButton({required this.label});

  final String label;

  // 매칭 시작하기 버튼 (123:337): #6C4DC4, r8, h38, 13 bold white.
  @override
  Widget build(BuildContext context) => Container(
    height: 38,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: AppColors.p1Purple,
      borderRadius: BorderRadius.circular(8),
    ),
    child: Text(
      label,
      style: const TextStyle(
        color: Colors.white,
        fontSize: 13,
        height: 20 / 13,
        fontWeight: FontWeight.w700,
      ),
    ),
  );
}

class IntroductionScreen extends StatefulWidget {
  const IntroductionScreen({super.key, this.appState});

  final AppState? appState;

  @override
  State<IntroductionScreen> createState() => _IntroductionScreenState();
}

class _IntroductionScreenState extends State<IntroductionScreen> {
  late final _bio = TextEditingController(text: widget.appState?.me?.bio);
  bool _saving = false;

  @override
  void dispose() {
    _bio.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving || _bio.text.trim().isEmpty) return;
    setState(() => _saving = true);
    try {
      if (widget.appState?.isAuthenticated == true) {
        await widget.appState!.updateProfile({'bio': _bio.text.trim()});
      }
      if (mounted) Navigator.pop(context, true);
    } catch (_) {
      if (mounted) {
        setState(() => _saving = false);
        showAppSnackBar(context, '자기소개를 저장할 수 없어요. 다시 시도해 주세요.', isError: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final trimmedLength = _bio.text.trim().runes.length;
    final remaining = math.max(0, 500 - trimmedLength);
    return AuthStepLayout(
      label: '',
      title: '자기소개 작성',
      onBack: () => Navigator.pop(context),
      bodyGap: 16,
      action: FilledButton(
        key: const Key('intro-save-button'),
        onPressed: _saving || trimmedLength == 0 ? null : _save,
        child: Text(_saving ? '저장 중…' : '완료'),
      ),
      children: [
        AppleCheckLine(
          trimmedLength >= 500
              ? '✓ $trimmedLength자 작성 · 500자 이상 가입 가점(+5점) 기준 충족'
              : '$trimmedLength자 작성 · 500자 이상까지 $remaining자 남았어요',
          showMark: trimmedLength >= 500,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: trimmedLength >= 500
                ? AppColors.accent
                : AppColors.textSecondary,
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          key: const Key('intro-bio-field'),
          controller: _bio,
          maxLines: 8,
          maxLength: 3000,
          onChanged: (_) => setState(() {}),
          decoration: const InputDecoration(
            hintText: '관심 분야와 함께하고 싶은 프로젝트를 소개해 주세요.',
            filled: true,
            fillColor: AppColors.surface,
          ),
        ),
      ],
    );
  }
}

/// 강조 영역만 남기고 화면을 어둡게 덮는다.
class _SpotlightPainter extends CustomPainter {
  _SpotlightPainter(this.hole);
  final RRect hole;

  @override
  void paint(Canvas canvas, Size size) {
    final outer = Path()..addRect(Offset.zero & size);
    final cut = Path()..addRRect(hole);
    canvas.drawPath(
      Path.combine(PathOperation.difference, outer, cut),
      Paint()..color = const Color(0x9912141A),
    );
    canvas.drawRRect(
      hole,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.5
        ..color = Colors.white,
    );
  }

  @override
  bool shouldRepaint(covariant _SpotlightPainter old) => old.hole != hole;
}
