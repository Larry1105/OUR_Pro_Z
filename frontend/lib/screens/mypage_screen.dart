import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../core/api_exception.dart';
import '../core/config.dart';
import '../core/file_helper.dart';
import '../core/formatters.dart';
import '../models/api_models.dart';
import '../models/demo_models.dart';
import '../core/experience_grade.dart';
import '../state/app_state.dart';
import '../state/demo_ui_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common_widgets.dart';
import '../widgets/conversation.dart';
import 'certifications_screen.dart';
import 'community_screen.dart';
import 'friends_screen.dart';
import 'invites_screen.dart';
import 'onboarding_screen.dart';
import 'settings_screen.dart';
import 'teams_screen.dart';

const _academicStatusLabels = {
  'ENROLLED': '재학',
  'LEAVE_OF_ABSENCE': '휴학',
  'EXPECTED_GRADUATION': '졸업 예정',
  'GRADUATED': '졸업',
};

String _schoolLabel(String? school) {
  if (school == null || school.isEmpty) return '학교 미등록';
  final mapped = AppConfig.serverSchoolLabels[school];
  if (mapped != null) return mapped;
  final parts = school.split('|');
  if (parts.length == 3) {
    final univ = parts[0];
    final campus = parts[1];
    final sido = parts[2];
    if (campus.isEmpty || univ.contains(campus)) {
      return '$univ ($sido)';
    }
    return '$univ · $campus ($sido)';
  }
  return school;
}

String _affiliation(UserProfile me) => [
  _schoolLabel(me.school),
  ?me.department,
  if (me.grade case final grade?) '$grade학년',
  ?_academicStatusLabels[me.academicStatus],
].join(' · ');

/// Shared iOS Glass subpage scaffold matching Figma section 09 frames
/// (e.g. 16-A 45:1551, 16-AI 405:2697): white header pt8 pb12 px24 with the
/// 36px glass back button (+ optional 12px caption, gap10), [headerGap]
/// (Figma 14, some frames 10), 27px bold title (optional 26px icon tile,
/// gap8); white body px24 py12; bottom
/// bar pt12 pb16 px24.
class _MyPageSubPage extends StatelessWidget {
  const _MyPageSubPage({
    required this.title,
    required this.children,
    this.titleLeading,
    this.backLabel,
    this.backLabelColor = AppColors.p1TextSub,
    this.headerGap = 14,
    this.headerTopPadding = 8,
    this.bottom,
    this.bodyPadding = const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
  });

  final String title;
  final List<Widget> children;
  final Widget? titleLeading;
  final String? backLabel;
  final Color backLabelColor;
  final double headerGap;
  final double headerTopPadding;
  final Widget? bottom;
  final EdgeInsetsGeometry bodyPadding;

  @override
  Widget build(BuildContext context) {
    final titleText = Text(
      title,
      style: const TextStyle(
        fontSize: 27,
        fontWeight: FontWeight.w700,
        height: 1.5,
        color: AppColors.p1Text,
      ),
    );
    return Scaffold(
      backgroundColor: AppColors.surface,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(
              24,
              MediaQuery.paddingOf(context).top + headerTopPadding,
              24,
              12,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const IosBackButton(),
                    if (backLabel case final label?) ...[
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          label,
                          style: TextStyle(
                            fontSize: 12,
                            height: 1.5,
                            color: backLabelColor,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                SizedBox(height: headerGap),
                if (titleLeading case final leading?)
                  Row(
                    children: [
                      leading,
                      const SizedBox(width: 8),
                      Expanded(child: titleText),
                    ],
                  )
                else
                  titleText,
              ],
            ),
          ),
          Expanded(
            child: ListView(
              key: ValueKey(title),
              padding: bodyPadding,
              children: children,
            ),
          ),
          if (bottom case final action?)
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(24, 12, 24, 16),
                child: action,
              ),
            ),
        ],
      ),
    );
  }
}

/// Inserts a fixed [gap] between [children] (Figma auto-layout gap).
List<Widget> _gapped(List<Widget> children, double gap) => [
  for (final (index, child) in children.indexed) ...[
    if (index > 0) SizedBox(height: gap),
    child,
  ],
];

/// `#F7F7FA` r20 box (Figma 324:593 `인증 안내`).
class _FillCard extends StatelessWidget {
  const _FillCard({
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.radius = 20,
    this.onTap,
  });

  final Widget child;
  final EdgeInsets padding;
  final double radius;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: AppColors.p1Fill,
    borderRadius: BorderRadius.circular(radius),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(padding: padding, child: child),
    ),
  );
}

class MyPageScreen extends StatelessWidget {
  const MyPageScreen({
    super.key,
    required this.appState,
    required this.demoState,
    this.onReplayOnboarding,
  });
  final AppState appState;
  final DemoUiState demoState;
  final VoidCallback? onReplayOnboarding;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([appState, demoState]),
    builder: (context, _) {
      final me = appState.me;
      if (me == null) {
        return const Center(child: Text('로그인 후 마이페이지를 확인할 수 있어요.'));
      }
      final experience = experienceGrade(me.personalScore);
      final team = appState.teams.firstOrNull;
      final current = demoState.localProjectProgress
          .where((project) => !project.isCompleted)
          .firstOrNull;
      final localRoom = demoState.localPreChatRooms.firstOrNull;
      final friendCount = appState.pendingIncomingFriendsCount;
      final inviteCount = appState.pendingIncomingInvitesCount;
      void go(Widget screen) => openSection<void>(context, screen);
      Widget progress() =>
          ProjectProgressScreen(appState: appState, demoState: demoState);
      void settings() => go(
        SettingsScreen(
          appState: appState,
          demoState: demoState,
          onReplayOnboarding:
              onReplayOnboarding ??
              () {
                demoState.startOnboardingReplay();
                go(
                  OnboardingScreen(
                    demoState: demoState,
                    appState: appState,
                    displayName: me.name,
                    isReplay: true,
                    onComplete: () => Navigator.maybePop(context),
                    onWriteIntroduction: () => go(
                      PortfolioScreen(appState: appState, demoState: demoState),
                    ),
                  ),
                );
              },
        ),
      );
      final bottomInset = MediaQuery.paddingOf(context).bottom;
      final strengths =
          me.bioAnalysis?.strengthRoles ?? demoState.strengthRoles;
      final interests =
          me.bioAnalysis?.interestProjects ?? demoState.interestProjects;
      return ColoredBox(
        color: AppColors.surface,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Figma 45:783 헤더: pt6 pb10 px24, 23px bold lh35 + 20px gear.
            Padding(
              padding: EdgeInsets.fromLTRB(
                24,
                MediaQuery.paddingOf(context).top + 6,
                24,
                10,
              ),
              child: Row(
                children: [
                  const Expanded(
                    child: Text(
                      '마이페이지',
                      style: TextStyle(
                        fontSize: 23,
                        fontWeight: FontWeight.w700,
                        height: 35 / 23,
                        color: AppColors.p1Text,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: '설정',
                    onPressed: settings,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(
                      minWidth: 24,
                      minHeight: 24,
                    ),
                    icon: SvgPicture.asset(
                      'assets/icons/settings_gear.svg',
                      width: 20,
                      height: 20,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: EdgeInsets.fromLTRB(
                  20,
                  6,
                  20,
                  bottomInset + IosChromeMetrics.glassTabBarClearance + 16,
                ),
                children: [
                  // Figma 45:789 내 프로필: border r20 p16, h151.
                  _MyCard(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SizedBox(
                          height: 76,
                          child: Row(
                            children: [
                              ClipOval(
                                child: Image.asset(
                                  'assets/images/default_profile_avatar.png',
                                  width: 48,
                                  height: 48,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, _, _) => CircleAvatar(
                                    radius: 24,
                                    backgroundColor: AppColors.avatarBg,
                                    foregroundColor: Colors.white,
                                    child: Text(
                                      me.name.characters.firstOrNull ?? '나',
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Text(
                                            me.name,
                                            style: const TextStyle(
                                              fontSize: 21,
                                              fontWeight: FontWeight.w700,
                                              height: 32 / 21,
                                              color: AppColors.p1Text,
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        InkWell(
                                          key: const Key(
                                            'mypage-edit-profile-tile',
                                          ),
                                          onTap: () => go(
                                            ProfileEditScreen(
                                              appState: appState,
                                              demoState: demoState,
                                            ),
                                          ),
                                          child: const _ChevronLink(
                                            '수정',
                                            asset: 'assets/icons/chevron_right_muted.svg',
                                          ),
                                        ),
                                      ],
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      _affiliation(me),
                                      style: const TextStyle(
                                        fontSize: 13,
                                        height: 20 / 13,
                                        color: AppColors.p1TextSub,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: _profileAction(
                                '경험치 ${experience.points} / 100 · ${experience.grade}',
                                () => go(
                                  ExperienceScoreScreen(
                                    appState: appState,
                                    demoState: demoState,
                                  ),
                                ),
                                backgroundColor: AppColors.tileAmberBg,
                                foregroundColor: AppColors.amberText,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: _profileAction(
                                '공개 범위 설정',
                                () => go(
                                  ProfilePrivacyScreen(
                                    demoState: demoState,
                                    profile: me,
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
                  // Figma 405:2765 자기소개서 분석: border r20 p14 gap6.
                  _MyCard(
                    onTap: () => go(
                      ProfileAnalysisScreen(
                        demoState: demoState,
                        appState: appState,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const SizedBox(
                          height: 24,
                          child: Row(
                            children: [
                              FigmaIconTile(
                                assetPath: 'assets/icons/tile_sparkle.svg',
                                backgroundColor: AppColors.tileLavenderBg,
                                size: 26,
                              ),
                              SizedBox(width: 8),
                              Expanded(
                                child: Text('자기소개서 분석', style: _title16),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '강점 역할: ${strengths.isEmpty ? '분석 대기' : strengths.join(' · ')}',
                          style: _sub12,
                        ),
                        Text(
                          '관심 프로젝트: ${interests.isEmpty ? '분석 대기' : interests.join(' · ')}',
                          style: _sub12,
                        ),
                        if (me.bioAnalysis?.keywords.isNotEmpty == true)
                          Text(
                            '추출 키워드: ${me.bioAnalysis!.keywords.take(5).join(' · ')}',
                            style: _sub12,
                          ),
                        const SizedBox(height: 6),
                        const _CardLink('분석 결과 확인 · 수정'),
                      ],
                    ),
                  ),
                  const SizedBox(height: 15),
                  // Figma 45:803 진행 중 프로젝트 헤더.
                  Row(
                    children: [
                      const FigmaIconTile(
                        assetPath: 'assets/icons/tile_brief.svg',
                        backgroundColor: AppColors.tileBlueBg,
                        size: 26,
                      ),
                      const SizedBox(width: 8),
                      const Expanded(child: Text('진행 중 프로젝트', style: _title16)),
                      InkWell(
                        onTap: () => go(progress()),
                        child: const _ChevronLink(
                          '전체 보기',
                          asset: 'assets/icons/chevron_right_muted.svg',
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 15),
                  // Figma 45:806 진행 중 프로젝트 카드.
                  _MyCard(
                    onTap: () {
                      if (team != null) {
                        go(
                          TeamDetailScreen(
                            appState: appState,
                            teamId: team.teamId,
                            demoState: demoState,
                          ),
                        );
                      } else if (localRoom != null) {
                        go(
                          LocalContactScreen(
                            room: localRoom,
                            appState: appState,
                            demoState: demoState,
                          ),
                        );
                      } else {
                        go(progress());
                      }
                    },
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          team == null
                              ? current?.title ?? '캠퍼스 생활 서비스 만들기'
                              : teamDisplayTitle(team),
                          style: _title16,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          team == null
                              ? '현재 ${current?.memberCount ?? 3}명 참여 중 · ${current?.stageLabel ?? '기획 단계'}'
                              : '현재 ${team.members.length}명 참여 중 · 팀 확정',
                          style: _sub12,
                        ),
                        const SizedBox(height: 6),
                        const _CardLink('팀 채팅 열기'),
                      ],
                    ),
                  ),
                  const SizedBox(height: 15),
                  const Text('나의 기록과 관리', style: _title16),
                  const SizedBox(height: 15),
                  _profileRow(
                    '자기소개서・활동 이력',
                    () => go(
                      PortfolioScreen(appState: appState, demoState: demoState),
                    ),
                    key: const Key('mypage-portfolio-tile'),
                    leading: const FigmaIconTile(
                      assetPath: 'assets/icons/tile_doc_blue.svg',
                      backgroundColor: AppColors.tileBlueBg,
                      size: 30,
                    ),
                  ),
                  const SizedBox(height: 15),
                  _profileRow(
                    '자격증',
                    () => go(
                      CertificationsScreen(
                        appState: appState,
                        demoState: demoState,
                      ),
                    ),
                    leading: const FigmaIconTile(
                      assetPath: 'assets/icons/tile_award.svg',
                      backgroundColor: AppColors.tileAmberBg,
                      size: 30,
                    ),
                  ),
                  const SizedBox(height: 15),
                  _profileRow(
                    '프로젝트 진행 기록 · 팀원 평가',
                    () => go(progress()),
                    leading: const FigmaIconTile(
                      assetPath: 'assets/icons/tile_chart.svg',
                      backgroundColor: AppColors.tileMintBg,
                      size: 30,
                    ),
                  ),
                  // App-only (not in Figma 16): linked features, admin
                  // entries and demo info, kept and restyled as rows.
                  const SizedBox(height: 15),
                  const Text('연동 기능 관리', style: _title16),
                  const SizedBox(height: 15),
                  _profileRow(
                    '친구 관리',
                    () => go(FriendsScreen(appState: appState)),
                    count: friendCount,
                  ),
                  const SizedBox(height: 15),
                  _profileRow(
                    '받은 파티 초대',
                    () => go(InvitesScreen(appState: appState)),
                    count: inviteCount,
                  ),
                  const SizedBox(height: 15),
                  _profileRow(
                    '학교 인증 관리',
                    () => go(
                      SchoolVerificationScreen(
                        appState: appState,
                        demoState: demoState,
                      ),
                    ),
                    key: const Key('mypage-school-verify-tile'),
                  ),
                  if (me.isReviewer) ...[
                    const SizedBox(height: 15),
                    _profileRow(
                      '관리자 · 학교 인증 심사',
                      () => go(AdminVerificationScreen(appState: appState)),
                      key: const Key('mypage-reviewer-tile'),
                    ),
                    const SizedBox(height: 15),
                    _profileRow(
                      '관리자 · 자격증 심사',
                      () => go(
                        AdminCertReviewScreen(
                          appState: appState,
                          demoState: demoState,
                        ),
                      ),
                    ),
                    const SizedBox(height: 15),
                    _profileRow(
                      '관리자 · 신고 처리',
                      () => go(
                        _AdminReportResolutionScreen(
                          appState: appState,
                          demoState: demoState,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 15),
                  CollapsibleDemoInfo(
                    title: '시연 정보 · 친구 코드 및 키워드',
                    children: [
                      InfoKeyValueRow(label: '이메일', value: me.email),
                      InfoKeyValueRow(label: 'user_id', value: me.userId),
                      InfoKeyValueRow(
                        label: '키워드',
                        value: me.keywords.isEmpty
                            ? '—'
                            : me.keywords.join(', '),
                      ),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          OutlinedButton(
                            onPressed: () async {
                              await Clipboard.setData(
                                ClipboardData(text: me.friendCode),
                              );
                              if (context.mounted) {
                                showAppSnackBar(context, '친구 코드를 복사했어요.');
                              }
                            },
                            child: Text('친구 코드 복사 (${me.friendCode})'),
                          ),
                          TextButton(
                            key: const Key('mypage-logout-button'),
                            onPressed: appState.logout,
                            child: const Text('로그아웃'),
                          ),
                        ],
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
}

const _title16 = TextStyle(
  fontSize: 16,
  fontWeight: FontWeight.w700,
  height: 1.5,
  color: AppColors.p1Text,
);
const _sub12 = TextStyle(fontSize: 12, height: 1.5, color: AppColors.p1TextSub);

/// Figma section 09 card: white, 1px #ECECF1 border, r20, no shadow. The
/// Figma stroke adds to the layout, so the padding grows by 1px.
class _MyCard extends StatelessWidget {
  const _MyCard({
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(14),
  });

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => FigmaCard(
    onTap: onTap,
    elevated: false,
    radius: 20,
    borderColor: AppColors.p1CardBorder,
    padding: padding + const EdgeInsets.all(1),
    child: child,
  );
}

/// `링크 + 꺾쇠`: 12px #5F6372 text, gap4, 6×11 chevron.
class _ChevronLink extends StatelessWidget {
  const _ChevronLink(this.label, {required this.asset});

  final String label;
  final String asset;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(
        label,
        style: const TextStyle(
          fontSize: 12,
          height: 1.5,
          color: AppColors.p1TextSub,
        ),
      ),
      const SizedBox(width: 4),
      SvgPicture.asset(asset, width: 6, height: 11),
    ],
  );
}

/// Card footer link: 13px bold #191A23 + dark 6×11 chevron (space-between).
class _CardLink extends StatelessWidget {
  const _CardLink(this.label);

  final String label;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: Text(
          label,
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            height: 20 / 13,
            color: AppColors.p1Text,
          ),
        ),
      ),
      SvgPicture.asset(
        'assets/icons/chevron_right_dark.svg',
        width: 6,
        height: 11,
      ),
    ],
  );
}

/// Figma 71:263 / 45:797 tag: p6 r12, 11px lh17 centered.
Widget _profileAction(
  String label,
  VoidCallback click, {
  Color backgroundColor = AppColors.p1Fill,
  Color foregroundColor = AppColors.p1TextSub,
}) => Material(
  color: backgroundColor,
  borderRadius: BorderRadius.circular(12),
  clipBehavior: Clip.antiAlias,
  child: InkWell(
    onTap: click,
    child: Padding(
      padding: const EdgeInsets.all(6),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        textAlign: TextAlign.center,
        style: TextStyle(fontSize: 11, height: 17 / 11, color: foregroundColor),
      ),
    ),
  ),
);

/// Figma 45:813 row: py7, gap8, 30px tile, 13px lh20 label, 7×12
/// disclosure chevron.
Widget _profileRow(
  String label,
  VoidCallback onTap, {
  Key? key,
  int count = 0,
  Widget? leading,
}) => InkWell(
  key: key,
  onTap: onTap,
  child: Padding(
    padding: const EdgeInsets.symmetric(vertical: 7),
    child: Row(
      children: [
        if (leading != null) ...[leading, const SizedBox(width: 8)],
        Expanded(
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 13,
              height: 20 / 13,
              color: AppColors.p1Text,
            ),
          ),
        ),
        if (count > 0) ...[
          FigmaDarkBadge(label: '$count'),
          const SizedBox(width: 8),
        ],
        SvgPicture.asset(
          'assets/icons/disclosure_chevron.svg',
          width: 7,
          height: 12,
        ),
      ],
    ),
  ),
);

class ExperienceScoreScreen extends StatefulWidget {
  const ExperienceScoreScreen({
    super.key,
    required this.appState,
    required this.demoState,
  });
  final AppState appState;
  final DemoUiState demoState;
  @override
  State<ExperienceScoreScreen> createState() => _ExperienceScoreScreenState();
}

class _ExperienceScoreScreenState extends State<ExperienceScoreScreen> {
  List<Certification>? _certs;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final certificates = await widget.appState.api.getCertifications();
      await widget.appState.loadPortfolio();
      if (mounted) {
        setState(() {
          _certs = certificates;
          _error = null;
        });
      }
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.appState,
    builder: (context, _) {
      final me = widget.appState.me;
      if (me == null) {
        return const _MyPageSubPage(title: '나의 경험치', children: []);
      }
      final breakdown = me.scoreBreakdown;
      final isV2 = breakdown?.scoreVersion == 2;
      final score = me.personalScore.clamp(0, 100);
      final experience = experienceGrade(me.personalScore);
      final bio = (me.bio ?? '').trim().runes.length;
      final certificatePoints = breakdown != null
          ? breakdown.certificationBonus
          : _certs?.fold<double>(
              0,
              (total, cert) => total + cert.difficultyScore,
            );
      final activity = widget.appState.portfolioItems.length;
      final teams = widget.appState.teams.length;
      final rating = me.peerRating;
      String fmt(double v) =>
          v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);
      final baseNote = isV2
          ? '기본 ${fmt(breakdown!.baseScore)}점${breakdown.inactivityPenalty > 0 ? ' (6개월 미접속 -${fmt(breakdown.inactivityPenalty)}점)' : ''}에 가입 가점, 프로젝트, 포트폴리오 갱신, 자격증, 팀원 평가가 반영돼요.'
          : '기본 ${fmt(breakdown?.baseScore ?? 50)}점에 자기소개서, 활동 이력, 자격증, 팀원 평가가 반영돼요.';
      // Figma 16-N 나의 경험치 (281:594): body gap12, empty 하단 h106.
      // Score keeps the app's 0–100 scale (Figma shows 4.5).
      return _MyPageSubPage(
        title: '나의 경험치',
        bottom: const SizedBox(height: 78),
        children: _gapped([
          // Figma 281:619: #F7F7FA r10 px16 py18 gap8.
          DecoratedBox(
            decoration: BoxDecoration(
              color: AppColors.p1Fill,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text(
                        experience.points.toString(),
                        style: const TextStyle(
                          fontSize: 40,
                          fontWeight: FontWeight.w700,
                          height: 1.5,
                          color: AppColors.p1Text,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '/ 100 · ${experience.grade}',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          height: 1.5,
                          color: AppColors.p1TextSub,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(999),
                    child: LinearProgressIndicator(
                      value: score / 100,
                      minHeight: 8,
                      color: AppColors.p1Purple,
                      backgroundColor: const Color(0xFFEBEBF0),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    baseNote,
                    style: const TextStyle(
                      fontSize: 12,
                      height: 1.5,
                      color: AppColors.p1TextSub,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const Row(
            children: [
              Text('✓ 채웠어요', style: _legendStyle),
              SizedBox(width: 14),
              Text('△ 일부 채웠어요', style: _legendStyle),
              SizedBox(width: 14),
              Text('○ 아직 없어요', style: _legendStyle),
            ],
          ),
          if (_error case final error?)
            ErrorBanner(message: error, onRetry: _load),
          _scoreRow(
            '학교 인증',
            me.schoolVerificationStatus == 'APPROVED'
                ? '인증 완료'
                : '학교 인증 상태를 확인해 주세요.',
            '인증 상태',
            me.schoolVerificationStatus == 'APPROVED'
                ? 2
                : me.schoolVerificationStatus == 'PENDING'
                ? 1
                : 0,
            () => openSection<void>(
              context,
              SchoolVerificationScreen(
                appState: widget.appState,
                demoState: widget.demoState,
              ),
            ),
          ),
          _scoreRow(
            isV2 ? '가입 자기소개서' : '자기소개서 · 글자 수',
            isV2
                ? (breakdown!.onboardingBioBonus >= 5
                      ? '첫 등록 500자 이상으로 +5점 획득'
                      : '$bio자 작성 · 미획득 시 포트폴리오 갱신으로 만회 가능')
                : '$bio자 작성 · 500자 이상이면 5점',
            '${fmt(breakdown?.onboardingBioBonus ?? (bio >= 500 ? 5 : 0))} / ${fmt(breakdown?.onboardingBioCap ?? 5)}',
            (breakdown?.onboardingBioBonus ?? (bio >= 500 ? 5 : 0)) >= 5
                ? 2
                : bio == 0
                ? 0
                : 1,
            () => openSection<void>(
              context,
              PortfolioScreen(
                appState: widget.appState,
                demoState: widget.demoState,
              ),
            ).then((_) => _load()),
          ),
          if (isV2) ...[
            _scoreRow(
              '가입 프로젝트 경험',
              '가입 단계 등록 1건당 +2점 (최대 10점)',
              '${fmt(breakdown!.onboardingProjectBonus)} / ${fmt(breakdown.onboardingProjectCap)}',
              breakdown.onboardingProjectBonus >= breakdown.onboardingProjectCap
                  ? 2
                  : breakdown.onboardingProjectBonus > 0
                  ? 1
                  : 0,
              () => openSection<void>(
                context,
                PortfolioScreen(
                  appState: widget.appState,
                  demoState: widget.demoState,
                ),
              ).then((_) => _load()),
            ),
            _scoreRow(
              '프로젝트 등록',
              '등록 1건당 +2점 · 가입 미획득분 이월 상한 ${fmt(breakdown.projectCap)}점',
              '${fmt(breakdown.projectBonus)} / ${fmt(breakdown.projectCap)}',
              breakdown.projectBonus >= breakdown.projectCap &&
                      breakdown.projectCap > 0
                  ? 2
                  : breakdown.projectBonus > 0
                  ? 1
                  : 0,
              () => openSection<void>(
                context,
                PortfolioScreen(
                  appState: widget.appState,
                  demoState: widget.demoState,
                ),
              ).then((_) => _load()),
            ),
            _scoreRow(
              '포트폴리오 갱신',
              '내용 수정 1건당 +1점 · 상한 ${fmt(breakdown.portfolioUpdateCap)}점',
              '${fmt(breakdown.portfolioUpdateBonus)} / ${fmt(breakdown.portfolioUpdateCap)}',
              breakdown.portfolioUpdateBonus >= breakdown.portfolioUpdateCap
                  ? 2
                  : breakdown.portfolioUpdateBonus > 0
                  ? 1
                  : 0,
              () => openSection<void>(
                context,
                PortfolioScreen(
                  appState: widget.appState,
                  demoState: widget.demoState,
                ),
              ).then((_) => _load()),
            ),
          ] else
            _scoreRow(
              '프로젝트 경험',
              '참여 $teams건 · 등록한 활동 $activity건',
              '${fmt(breakdown?.projectBonus ?? math.min(20, activity * 2).toDouble())} / ${fmt(breakdown?.projectCap ?? 20)}',
              activity >= 10
                  ? 2
                  : activity > 0 || teams > 0
                  ? 1
                  : 0,
              () => openSection<void>(
                context,
                ProjectProgressScreen(
                  appState: widget.appState,
                  demoState: widget.demoState,
                ),
              ),
            ),
          _scoreRow(
            '자격증 등록',
            _certs == null ? '자격증 점수를 불러오는 중이에요.' : '${_certs!.length}개 등록',
            certificatePoints == null
                ? '— / 10'
                : '${fmt(math.min(10, certificatePoints))} / 10',
            certificatePoints == null || certificatePoints == 0
                ? 0
                : certificatePoints >= 10
                ? 2
                : 1,
            () => openSection<void>(
              context,
              CertificationsScreen(
                appState: widget.appState,
                demoState: widget.demoState,
              ),
            ).then((_) => _load()),
          ),
          _scoreRow(
            '팀원 평가',
            rating == null
                ? '아직 받은 평가가 없어요.'
                : '평균 ${rating.toStringAsFixed(2)}점 · 가점 상한 +10점',
            rating == null
                ? '평가 대기'
                : breakdown != null
                ? '${breakdown.peerDelta >= 0 ? '+' : ''}${fmt(breakdown.peerDelta)} / 10'
                : '평가 반영',
            rating == null ? 0 : 2,
            () => openSection<void>(
              context,
              ProjectProgressScreen(
                appState: widget.appState,
                demoState: widget.demoState,
              ),
            ),
          ),
          if (isV2 && breakdown!.inactivityPenalty > 0)
            _scoreRow(
              '장기간 미접속 감점',
              '6개월 이상 미접속으로 기본점에서 1회 차감됐어요.',
              '-${fmt(breakdown.inactivityPenalty)}',
              0,
              () {},
            ),
          // Figma 281:685 올리는 방법: #F7F7FA r8 px14 py12.
          DecoratedBox(
            decoration: BoxDecoration(
              color: AppColors.p1Fill,
              borderRadius: BorderRadius.circular(8),
            ),
            child: const Padding(
              padding: EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              child: Text(
                '프로젝트를 등록하고 팀원 평가를 받을수록 점수가 올라요. △ 항목을 눌러 바로 채울 수 있어요.',
                style: _legendStyle,
              ),
            ),
          ),
        ], 12),
      );
    },
  );
}

const _legendStyle = TextStyle(
  fontSize: 12,
  height: 1.5,
  color: AppColors.p1TextBody,
);

/// Figma 588:2979 score row: white, 1px #ECECF1, r8, px14 py12, gap12;
/// 28px status circle (✓ #6C4DC4 / else #EBEBF0), 14px bold title, 12px
/// #5F6372 detail, 13px bold score.
Widget _scoreRow(
  String name,
  String detail,
  String score,
  int state,
  VoidCallback onTap,
) => Material(
  color: AppColors.surface,
  shape: RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(8),
    side: const BorderSide(color: AppColors.p1CardBorder),
  ),
  clipBehavior: Clip.antiAlias,
  child: InkWell(
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 13),
      child: Row(
        children: [
          Container(
            width: 28,
            height: 28,
            decoration: BoxDecoration(
              color: state == 2 ? AppColors.p1Purple : const Color(0xFFEBEBF0),
              shape: BoxShape.circle,
            ),
            alignment: Alignment.center,
            child: Text(
              ['○', '△', '✓'][state],
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                height: 1.5,
                color: state == 2 ? Colors.white : AppColors.p1Text,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    height: 1.5,
                    color: AppColors.p1Text,
                  ),
                ),
                const SizedBox(height: 2),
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
          const SizedBox(width: 12),
          Text(
            score,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              height: 1.5,
              color: state == 2 ? AppColors.p1Text : AppColors.p1TextSub,
            ),
          ),
        ],
      ),
    ),
  ),
);

class ProfilePrivacyScreen extends StatefulWidget {
  const ProfilePrivacyScreen({
    super.key,
    required this.demoState,
    required this.profile,
  });
  final DemoUiState demoState;
  final UserProfile profile;
  @override
  State<ProfilePrivacyScreen> createState() => _ProfilePrivacyScreenState();
}

class _ProfilePrivacyScreenState extends State<ProfilePrivacyScreen> {
  late final _draft = {...widget.demoState.profilePrivacy};
  static const _fields = {
    'department': '학과',
    'grade': '학년',
    'academicStatus': '학적 상태',
    'bio': '자기소개',
    'activities': '프로젝트 활동 이력',
    'certifications': '자격증',
    'experienceScore': '경험치',
  };

  String? _fieldPreview(String key) => switch (key) {
    'department' => widget.profile.department ?? '미입력',
    'grade' =>
      widget.profile.grade == null ? '미입력' : '${widget.profile.grade}학년',
    'academicStatus' =>
      _academicStatusLabels[widget.profile.academicStatus] ?? '미입력',
    'bio' => (widget.profile.bio ?? '').trim().isEmpty ? '미작성' : '작성됨',
    'activities' => '활동 기록 공개',
    'certifications' => '보유 자격증 공개',
    'experienceScore' =>
      '${widget.profile.personalScore.toStringAsFixed(0)} / 100',
    _ => null,
  };

  /// Figma 16-P row (324:716): 1px #ECECF1, py15 (+1 stroke), gap12; 15px
  /// title + 12px #8E92A0 value (gap1).
  Widget _row(String title, String? value, Widget trailing) => DecoratedBox(
    decoration: BoxDecoration(
      border: Border.all(color: AppColors.p1CardBorder),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 15),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 15,
                    height: 1.5,
                    color: AppColors.p1Text,
                  ),
                ),
                if (value != null) ...[
                  const SizedBox(height: 1),
                  Text(
                    value,
                    style: const TextStyle(
                      fontSize: 12,
                      height: 1.5,
                      color: Color(0xFF8E92A0),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 12),
          trailing,
        ],
      ),
    ),
  );

  // Figma 324:749 / 324:755 toggles (44×26 SVG). `onChanged == null` draws
  // the Figma-only rows that have no backing field as disabled.
  Widget _toggle(bool value, ValueChanged<bool>? onChanged) => Opacity(
    opacity: onChanged == null ? 0.4 : 1,
    child: GestureDetector(
      onTap: onChanged == null ? null : () => onChanged(!value),
      child: SvgPicture.asset(
        value ? 'assets/icons/toggle_on.svg' : 'assets/icons/toggle_off.svg',
        width: 44,
        height: 26,
      ),
    ),
  );

  Widget _section(String title) => Padding(
    padding: const EdgeInsets.only(top: 14, bottom: 6),
    child: Text(
      title,
      style: const TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w700,
        height: 1.5,
        color: AppColors.p1Text,
      ),
    ),
  );

  Widget _fieldRow(String key) => _row(
    _fields[key]!,
    _fieldPreview(key),
    _toggle(
      _draft[key] ?? false,
      (checked) => setState(() => _draft[key] = checked),
    ),
  );

  /// Figma 16-P 프로필 공개 범위 (324:683): header pt12, body without gap.
  @override
  Widget build(BuildContext context) => _MyPageSubPage(
    title: '프로필 공개 범위',
    headerTopPadding: 12,
    bottom: P1PrimaryButton(
      label: '저장',
      onTap: () {
        final current = widget.demoState.profilePrivacy;
        for (final key in _fields.keys) {
          if (current[key] != _draft[key]) {
            widget.demoState.togglePrivacyField(key);
          }
        }
        Navigator.pop(context);
      },
    ),
    children: [
      const Text(
        '공개로 설정한 정보만 팀원이 내 프로필에서 볼 수 있어요.',
        style: TextStyle(fontSize: 13, height: 1.5, color: AppColors.p1TextSub),
      ),
      _section('항상 공개'),
      _row(
        '학교',
        _schoolLabel(widget.profile.school),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SvgPicture.asset(
              'assets/icons/lock_always_public.svg',
              width: 14,
              height: 14,
            ),
            const SizedBox(width: 4),
            const Text(
              '항상 공개',
              style: TextStyle(
                fontSize: 12,
                height: 1.5,
                color: Color(0xFF8E92A0),
              ),
            ),
          ],
        ),
      ),
      _section('공개 여부 선택'),
      // 학과 · 학년 · 학적 상태 stay toggleable (Figma lists them under
      // 항상 공개; the app stores a switch for each).
      _fieldRow('department'),
      _fieldRow('grade'),
      _fieldRow('academicStatus'),
      // Figma-only rows without a backing field: drawn, disabled.
      _row('나이', null, _toggle(false, null)),
      _row('성별', null, _toggle(false, null)),
      _fieldRow('certifications'),
      _row('팀원에게 전하고 싶은 말', '선택 사항', _toggle(false, null)),
      Padding(
        padding: const EdgeInsets.only(top: 4, bottom: 16),
        child: Container(
          height: 112,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFFF1F1F5), // Figma 324:773
            borderRadius: BorderRadius.circular(16),
          ),
          child: const Text(
            '팀원에게 전하고 싶은 말을 직접 적어 주세요.',
            style: TextStyle(
              fontSize: 13,
              height: 20 / 13,
              color: Color(0xFF8E92A0),
            ),
          ),
        ),
      ),
      _fieldRow('activities'),
      _row('이메일', null, _toggle(false, null)),
      // App-only toggles.
      _fieldRow('bio'),
      _fieldRow('experienceScore'),
    ],
  );
}

class ProfileAnalysisScreen extends StatefulWidget {
  const ProfileAnalysisScreen({
    super.key,
    required this.demoState,
    required this.appState,
  });
  final DemoUiState demoState;
  final AppState appState;
  @override
  State<ProfileAnalysisScreen> createState() => _ProfileAnalysisScreenState();
}

class _ProfileAnalysisScreenState extends State<ProfileAnalysisScreen> {
  late Map<String, List<String>> _groups = _initialGroups();
  bool _saving = false;
  bool _analyzing = false;
  String? _error;

  Map<String, List<String>> _initialGroups() {
    final analysis = widget.appState.me?.bioAnalysis;
    if (analysis != null) {
      return {
        '강점 역할': [...analysis.strengthRoles],
        '관심 프로젝트': [...analysis.interestProjects],
        '협업 스타일': [...analysis.collaborationStyles],
      };
    }
    return {
      '강점 역할': [...widget.demoState.strengthRoles],
      '관심 프로젝트': [...widget.demoState.interestProjects],
      '협업 스타일': [...widget.demoState.collaborationStyles],
    };
  }

  Future<void> _add(String title, List<String> tags) async {
    final value = await showDialog<String>(
      context: context,
      builder: (_) => _TextPrompt(title: title, label: '태그'),
    );
    if (mounted && value != null && !tags.contains(value)) {
      setState(() => tags.add(value));
    }
  }

  Future<void> _reanalyze() async {
    if (_analyzing || _saving) return;
    setState(() {
      _analyzing = true;
      _error = null;
    });
    try {
      final updated = await widget.appState.reanalyzeBio();
      if (!mounted) return;
      final analysis = updated.bioAnalysis;
      if (analysis != null) {
        widget.demoState.saveProfileAnalysis(
          strengthRoles: analysis.strengthRoles,
          interestProjects: analysis.interestProjects,
          collaborationStyles: analysis.collaborationStyles,
        );
      }
      setState(() {
        _groups = _initialGroups();
        _analyzing = false;
      });
    } on ApiException catch (error) {
      if (mounted) {
        setState(() {
          _analyzing = false;
          _error = error.message;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _analyzing = false;
          _error = '자기소개서를 분석할 수 없어요. 다시 시도해 주세요.';
        });
      }
    }
  }

  Future<void> _save() async {
    if (_saving || _analyzing) return;
    final roles = _groups['강점 역할']!;
    final projects = _groups['관심 프로젝트']!;
    final styles = _groups['협업 스타일']!;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      if (widget.appState.isAuthenticated) {
        await widget.appState.updateProfile({
          'bio_analysis': {
            'strength_roles': roles,
            'interest_projects': projects,
            'collaboration_styles': styles,
          },
        });
      }
      widget.demoState.saveProfileAnalysis(
        strengthRoles: roles,
        interestProjects: projects,
        collaborationStyles: styles,
      );
      if (mounted) Navigator.pop(context);
    } on ApiException catch (error) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = error.message;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          _saving = false;
          _error = '분석 결과를 저장할 수 없어요. 다시 시도해 주세요.';
        });
      }
    }
  }

  // Figma 405:2734 tag: white, 1px #6C4DC4, r16, px12 py6 (+1 stroke),
  // 13px bold #5A3EAE '{label}  ×'.
  Widget _removableTag(String label, VoidCallback onRemove) => Material(
    color: AppColors.surface,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(16),
      side: const BorderSide(color: AppColors.p1Purple),
    ),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onRemove,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
        child: Text(
          '$label  ×',
          style: const TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: Color(0xFF5A3EAE),
          ),
        ),
      ),
    ),
  );

  // Figma 405:2738 태그 추가: #F1F1F5 r16 px12 py6, 13px #5F6372.
  Widget _addTagPill(VoidCallback onTap) => Material(
    color: const Color(0xFFF1F1F5),
    borderRadius: BorderRadius.circular(16),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: const Padding(
        padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Text(
          '추가 +',
          style: TextStyle(fontSize: 13, color: AppColors.p1TextSub),
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final profile = widget.appState.me;
    final hasBio = profile?.bio?.trim().isNotEmpty == true;
    final keywords =
        profile?.bioAnalysis?.keywords ?? profile?.keywords ?? const [];
    final sources = [
      hasBio ? '자기소개서' : '자기소개서 미작성',
      '활동 이력 ${widget.appState.portfolioItems.length}건',
      profile?.peerRating == null ? '팀원 평가 대기' : '팀원 평가',
    ];
    return _MyPageSubPage(
      title: '자기소개서 분석',
      titleLeading: const FigmaIconTile(
        assetPath: 'assets/icons/tile_sparkle.svg',
        backgroundColor: AppColors.tileLavenderBg,
        size: 26,
      ),
      backLabel: '마이페이지',
      // Figma 16-AI (405:2697): body gap14, bottom 저장하기.
      bottom: P1PrimaryButton(
        key: const Key('bio-analysis-save-button'),
        label: _saving ? '저장 중…' : '저장하기',
        onTap: _saving || _analyzing ? null : _save,
      ),
      children: _gapped([
        const Text(
          '자기소개서 · 활동 이력 · 자격증 · 팀원 평가를 분석한 결과예요.\n잘못된 태그는 지우고, 빠진 태그는 직접 추가할 수 있어요.',
          style: TextStyle(fontSize: 13, color: AppColors.p1TextSub),
        ),
        // App-only: re-run AI analysis.
        if (hasBio && widget.appState.isAuthenticated)
          P1OutlineButton(
            key: const Key('bio-analysis-reanalyze-button'),
            label: _analyzing ? 'AI 분석 중…' : 'AI로 자기소개서 다시 분석하기',
            onTap: _analyzing || _saving ? null : _reanalyze,
          ),
        if (_error case final error?) ErrorBanner(message: error),
        for (final entry in _groups.entries)
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                entry.key,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: AppColors.p1Text,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final tag in entry.value)
                    _removableTag(
                      tag,
                      () => setState(() => entry.value.remove(tag)),
                    ),
                  _addTagPill(() => _add(entry.key, entry.value)),
                ],
              ),
            ],
          ),
        // App-only: extracted matching keywords.
        if (keywords.isNotEmpty)
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                '추출된 매칭 키워드',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: AppColors.p1Text,
                ),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [for (final word in keywords) _kindTag('#$word')],
              ),
            ],
          ),
        // Figma 405:2760: #F7F7FA r8 p14 gap4.
        _FillCard(
          padding: const EdgeInsets.all(14),
          radius: 8,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                '분석에 쓰인 정보',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: AppColors.p1Text,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                sources.join(' · '),
                style: const TextStyle(
                  fontSize: 13,
                  color: AppColors.p1TextSub,
                ),
              ),
            ],
          ),
        ),
        const Text(
          'AI 분석 결과는 팀원 추천에만 쓰이고, 다른 사용자에게 그대로 공개되지 않아요.',
          style: TextStyle(fontSize: 12, color: AppColors.p1TextSub),
        ),
      ], 14),
    );
  }
}

class _TextPrompt extends StatefulWidget {
  const _TextPrompt({
    required this.title,
    required this.label,
    this.confirm = '추가',
  });
  final String title;
  final String label;
  final String confirm;
  @override
  State<_TextPrompt> createState() => _TextPromptState();
}

class _TextPromptState extends State<_TextPrompt> {
  String _value = '';
  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    content: TextFormField(
      autofocus: true,
      maxLength: 100,
      decoration: InputDecoration(labelText: widget.label),
      onChanged: (value) => setState(() => _value = value.trim()),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('취소'),
      ),
      FilledButton(
        onPressed: _value.isEmpty ? null : () => Navigator.pop(context, _value),
        child: Text(widget.confirm),
      ),
    ],
  );
}

class ProfileEditScreen extends StatefulWidget {
  const ProfileEditScreen({super.key, required this.appState, this.demoState});
  final AppState appState;
  final DemoUiState? demoState;
  @override
  State<ProfileEditScreen> createState() => _ProfileEditScreenState();
}

class _ProfileEditScreenState extends State<ProfileEditScreen> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.appState.me?.name);
  late final _department = TextEditingController(
    text: widget.appState.me?.department,
  );
  late String? _school = widget.appState.me?.school;
  late int? _grade = widget.appState.me?.grade;
  late String? _academic = widget.appState.me?.academicStatus;
  late String? _role = widget.appState.me?.primaryRole;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _department.dispose();
    super.dispose();
  }

  Future<void> _chooseSchool() async {
    await widget.demoState?.ensureAssetsLoaded();
    if (!mounted) return;
    if (_school != null && _school!.isNotEmpty) {
      final confirmed = await _showSchoolReverifySheet(context);
      if (!mounted || !confirmed) return;
    }
    final next = await Navigator.of(context).push<String>(
      MaterialPageRoute<String>(
        fullscreenDialog: true,
        builder: (_) => _SchoolPicker(
          current: _school,
          currentDepartment: _department.text,
          catalogSchools: [
            for (final u
                in widget.demoState?.universities ?? const <UniversityCampus>[])
              u.key,
          ],
        ),
      ),
    );
    if (!mounted || next == null || next == _school) return;
    setState(() {
      _school = next;
      final current = widget.appState.me;
      _department.text = next == current?.school
          ? current?.department ?? ''
          : '';
    });
  }

  /// Figma 16-A5 학교 변경 · 재인증 필요 (650:6169).
  Future<bool> _showSchoolReverifySheet(BuildContext context) async {
    final choice = await showModalBottomSheet<String>(
      context: context,
      useRootNavigator: true,
      isScrollControlled: true,
      backgroundColor: AppColors.surface,
      barrierColor: const Color(0x47000000),
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(32)),
      ),
      builder: (context) => Stack(
        children: [
          Positioned(
            top: 8,
            left: 0,
            right: 0,
            child: Center(
              child: Container(
                width: 36,
                height: 5,
                decoration: BoxDecoration(
                  color: const Color(0xFFD9DAE1),
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 28, 20, 48),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  '학교를 변경하면 다시 인증해야 해요',
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    height: 1.5,
                    color: AppColors.p1Text,
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  '학교·학과를 바꾸면 학생증 또는 합격증으로\n재인증을 받아야 해요.',
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.5,
                    color: AppColors.p1Text,
                  ),
                ),
                const SizedBox(height: 12),
                const Text(
                  '승인 전까지는 이전 정보가 프로필에 보여요.',
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.5,
                    color: AppColors.p1TextSub,
                  ),
                ),
                const SizedBox(height: 16),
                P1PrimaryButton(
                  label: '재인증하기',
                  onTap: () => Navigator.pop(context, '재인증하기'),
                ),
                const SizedBox(height: 12),
                P1OutlineButton(
                  label: '취소',
                  onTap: () => Navigator.pop(context, '취소'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
    return choice == '재인증하기';
  }

  Future<void> _chooseRole() async {
    final next = await openSection<String>(
      context,
      _PrimaryRoleEditor(current: _role),
    );
    if (mounted && next != null) setState(() => _role = next);
  }

  Future<void> _save() async {
    final app = widget.appState;
    final original = app.me;
    if (_busy || original == null || !_form.currentState!.validate()) return;
    final school = _school;
    final schoolChanged = school != null && school != original.school;
    final needsReview =
        schoolChanged && original.schoolVerificationStatus == 'APPROVED';
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (needsReview) {
        final submitted = await openSection<bool>(
          context,
          SchoolVerificationScreen(
            appState: app,
            demoState: widget.demoState,
            initialSchool: school,
            affiliationChange: true,
          ),
        );
        if (!mounted || submitted != true) return;
      }
      final name = _name.text.trim();
      final department = _department.text.trim();
      final patch = <String, dynamic>{
        if (name != original.name) 'name': name,
        if (schoolChanged && !needsReview) 'school': school,
        if (!needsReview &&
            original.department != (department.isEmpty ? null : department))
          'department': department.isEmpty ? null : department,
        if (_grade != original.grade) 'grade': _grade,
        if (_academic != original.academicStatus) 'academic_status': _academic,
        if (_role != original.primaryRole) 'primary_role': _role,
      };
      if (patch.isNotEmpty) await app.updateProfile(patch);
      if (!mounted) return;
      if (needsReview) {
        showAppSnackBar(context, '학교 변경 인증을 요청했어요. 승인 후 학과를 저장할 수 있어요.');
      }
      Navigator.pop(context);
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  // Figma 16-A 45:1551: labels 13px bold lh1.5, body gap14.
  Widget _fieldLabel(String text) => Text(
    text,
    style: const TextStyle(
      fontSize: 13,
      fontWeight: FontWeight.w700,
      height: 1.5,
      color: AppColors.p1Text,
    ),
  );

  // Figma 45:2786 input: #F7F7FA r12 p14, 16px lh1.5.
  InputDecoration _fieldDecoration(String hint) => InputDecoration(
    hintText: hint,
    counterText: '',
    filled: true,
    fillColor: AppColors.p1Fill,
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
      borderSide: BorderSide.none,
    ),
  );

  static const _fieldText = TextStyle(
    fontSize: 16,
    height: 1.5,
    color: AppColors.p1Text,
  );

  Widget _fillBox({required VoidCallback onTap, required Widget child}) =>
      Material(
        color: AppColors.p1Fill,
        borderRadius: BorderRadius.circular(12),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(padding: const EdgeInsets.all(14), child: child),
        ),
      );

  // Figma 45:2227 / 45:2229 option: r12, selected #EDEDED + #696969 border,
  // unselected white + #E5E5EA border, p14 (+1px stroke), 16px #242424.
  Widget _radioCard({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) => Material(
    color: selected ? AppColors.p1OptionSelectedBg : AppColors.surface,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
      side: BorderSide(
        color: selected
            ? AppColors.p1OptionSelectedBorder
            : AppColors.p1FieldBorder,
      ),
    ),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(15),
        child: Text(
          '${selected ? '●' : '○'}   $label',
          style: TextStyle(
            fontSize: 16,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
            color: AppColors.p1Ink,
          ),
        ),
      ),
    ),
  );

  Widget _radioGroup(List<Widget> cards) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      for (final (index, card) in cards.indexed) ...[
        if (index > 0) const SizedBox(height: 12),
        card,
      ],
    ],
  );

  String _gradeLabel(int grade) => switch (grade) {
    5 => '5학년 이상',
    6 => '대학원생',
    _ => '$grade학년',
  };

  @override
  Widget build(BuildContext context) {
    final children = <Widget>[
      _fieldLabel('닉네임'),
      TextFormField(
        controller: _name,
        maxLength: 100,
        style: _fieldText,
        onChanged: (_) => setState(() {}),
        decoration: _fieldDecoration('닉네임을 입력해 주세요'),
        validator: (value) => value!.trim().isEmpty ? '닉네임을 입력해 주세요.' : null,
      ),
      if (_name.text.trim().isNotEmpty)
        const Text(
          '✓ 사용할 수 있는 닉네임이에요',
          style: TextStyle(fontSize: 12, height: 1.5, color: AppColors.p1Text),
        ),
      const Text(
        '학교·학과를 누르면 검색해서 변경할 수 있어요.',
        style: TextStyle(
          fontSize: 12,
          height: 18 / 12,
          color: AppColors.p1TextBody,
        ),
      ),
      _fieldLabel('학교 · 캠퍼스'),
      _fillBox(
        onTap: _chooseSchool,
        child: Text(_schoolLabel(_school), style: _fieldText),
      ),
      _fieldLabel('학과'),
      TextFormField(
        controller: _department,
        maxLength: 100,
        style: _fieldText,
        decoration: _fieldDecoration('학과 · 학부 · 전공'),
        validator: (value) =>
            _school != widget.appState.me?.school && value!.trim().isEmpty
            ? '학과를 입력해 주세요.'
            : null,
      ),
      _fieldLabel('학년'),
      _radioGroup([
        for (final grade in {
          ...List.generate(6, (index) => index + 1),
          ?_grade,
        })
          _radioCard(
            label: _gradeLabel(grade),
            selected: _grade == grade,
            onTap: () => setState(() => _grade = grade),
          ),
      ]),
      // App-only label (Figma shows the status options without a label).
      _fieldLabel('학적 상태'),
      _radioGroup([
        for (final entry in _academicStatusLabels.entries)
          _radioCard(
            label: entry.value,
            selected: _academic == entry.key,
            onTap: () => setState(() => _academic = entry.key),
          ),
      ]),
      // App-only: 전문 분야 and 계정 정보 (not in Figma 16-A), restyled.
      _fieldLabel('전문 분야'),
      _fillBox(
        onTap: _chooseRole,
        child: Row(
          children: [
            Expanded(
              child: Text(
                _role ?? '전문 분야를 선택해 주세요.',
                style: _fieldText.copyWith(
                  color: _role == null ? AppColors.placeholder : null,
                ),
              ),
            ),
            SvgPicture.asset(
              'assets/icons/disclosure_chevron.svg',
              width: 7,
              height: 12,
            ),
          ],
        ),
      ),
      if (widget.demoState case final demo?)
        _fillBox(
          onTap: () => openSection<void>(
            context,
            _ProfileAccount(app: widget.appState, demo: demo),
          ),
          child: Row(
            children: [
              const Expanded(child: Text('계정 정보', style: _fieldText)),
              SvgPicture.asset(
                'assets/icons/disclosure_chevron.svg',
                width: 7,
                height: 12,
              ),
            ],
          ),
        ),
      const Text(
        '학교를 변경하면 재인증이 필요해요. 승인 전까지는 이전 정보가 보여요.',
        style: TextStyle(fontSize: 12, height: 1.5, color: AppColors.p1Text),
      ),
      if (_error case final error?) ErrorBanner(message: error),
    ];
    return Form(
      key: _form,
      child: _MyPageSubPage(
        title: '프로필·학적 정보 수정',
        bottom: P1PrimaryButton(
          label: _busy ? '저장 중…' : '저장',
          onTap: _busy ? null : _save,
        ),
        children: [
          for (final (index, child) in children.indexed) ...[
            if (index > 0) const SizedBox(height: 14),
            child,
          ],
        ],
      ),
    );
  }
}

/// Figma 학교·학과 설정 · 검색 전 (167:632) / 선택 완료 (167:633).
/// Full page; returns the chosen school key (the department is still
/// typed in the profile form, as before).
class _SchoolPicker extends StatefulWidget {
  const _SchoolPicker({
    required this.current,
    this.currentDepartment,
    this.catalogSchools = const [],
  });
  final String? current;
  final String? currentDepartment;
  final List<String> catalogSchools;
  @override
  State<_SchoolPicker> createState() => _SchoolPickerState();
}

class _SchoolPickerState extends State<_SchoolPicker> {
  final _search = TextEditingController();
  String _query = '';
  String? _selected;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  void _setQuery(String value) {
    _search.text = value;
    setState(() {
      _query = value.trim().toLowerCase();
      _selected = null;
    });
  }

  static const _label13 = TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w700,
    height: 19.5 / 13,
    color: AppColors.p1Text,
  );
  static const _note12 = TextStyle(
    fontSize: 12,
    height: 18 / 12,
    color: AppColors.p1TextSub,
  );

  // Figma 167:645 / 167:653: #F7F7FA r5, px14.
  static BoxDecoration get _fieldBox => BoxDecoration(
    color: AppColors.p1Fill,
    borderRadius: BorderRadius.circular(5),
  );

  // Figma 167:649 / 167:750: white, 1px #ECECF1, r5, text + chevron.right.
  Widget _linkBox(
    String label,
    double height,
    TextStyle style,
    VoidCallback onTap,
  ) => Material(
    color: AppColors.surface,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(5),
      side: const BorderSide(color: AppColors.p1CardBorder),
    ),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: SizedBox(
        height: height,
        child: Padding(
          padding: const EdgeInsets.only(left: 13, right: 4),
          child: Row(
            children: [
              Expanded(child: Text(label, style: style)),
              SvgPicture.asset(
                'assets/icons/chevron_right_dark.svg',
                width: 6,
                height: 11,
              ),
            ],
          ),
        ),
      ),
    ),
  );

  // Figma 167:657 / 167:754: h50 r14, 14px bold lh21.
  Widget _button(String label, VoidCallback? onTap) => Material(
    color: onTap == null ? const Color(0xFFEBEBF0) : AppColors.p1Purple,
    borderRadius: BorderRadius.circular(14),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: SizedBox(
        height: 50,
        child: Center(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              height: 1.5,
              color: onTap == null ? AppColors.p1TextSub : Colors.white,
            ),
          ),
        ),
      ),
    ),
  );

  Widget _selectedBox(String text) => Container(
    height: 62,
    padding: const EdgeInsets.symmetric(horizontal: 14),
    alignment: Alignment.centerLeft,
    decoration: _fieldBox,
    child: Text(
      text,
      style: const TextStyle(
        fontSize: 16,
        fontWeight: FontWeight.w700,
        height: 1.5,
        color: AppColors.p1Text,
      ),
    ),
  );

  List<Widget> _searchBody(List<String> filtered) => [
    const Text('학교 · 캠퍼스', style: _label13),
    const SizedBox(height: 8),
    Container(
      height: 52,
      decoration: _fieldBox,
      alignment: Alignment.centerLeft,
      child: TextField(
        controller: _search,
        style: const TextStyle(
          fontSize: 14,
          height: 1.5,
          color: AppColors.p1Text,
        ),
        decoration: const InputDecoration(
          hintText: '학교 이름을 검색해 주세요',
          hintStyle: TextStyle(
            fontSize: 14,
            height: 1.5,
            color: Color(0xFF8E92A0),
          ),
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
          filled: false,
          isDense: true,
          contentPadding: EdgeInsets.symmetric(horizontal: 14),
        ),
        onChanged: (value) => setState(() {
          _query = value.trim().toLowerCase();
          _selected = null;
        }),
      ),
    ),
    if (_query.isEmpty) ...[
      const SizedBox(height: 20),
      const Text('검색 예시', style: _note12),
      const SizedBox(height: 8),
      _linkBox('한양대학교 검색하기', 44, _label13, () => _setQuery('한양대학교')),
    ] else ...[
      // App-only: search results.
      const SizedBox(height: 8),
      for (final school in filtered)
        InkWell(
          onTap: () => setState(() => _selected = school),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(
              _schoolLabel(school),
              style: const TextStyle(
                fontSize: 14,
                height: 1.5,
                color: AppColors.p1Text,
              ),
            ),
          ),
        ),
    ],
    const SizedBox(height: 36),
    const Text('학과 · 학부 · 전공', style: _label13),
    const SizedBox(height: 8),
    // Figma 167:653: department field disabled until a school is chosen.
    Container(
      height: 52,
      padding: const EdgeInsets.symmetric(horizontal: 14),
      alignment: Alignment.centerLeft,
      decoration: _fieldBox,
      child: const Text(
        '학교를 먼저 선택해 주세요',
        style: TextStyle(fontSize: 14, height: 1.5, color: Color(0xFF8E92A0)),
      ),
    ),
    const SizedBox(height: 20),
    const Text(
      '선택한 학교에 등록된 학과만 검색할 수 있어요.\n학교를 바꾸면 학과를 다시 선택해 주세요.',
      style: _note12,
    ),
    const SizedBox(height: 114),
    const Text(
      '제공된 대학·학과 목록 기준\n과거 명칭·신설·변경 항목이 포함될 수 있어요.',
      style: TextStyle(
        fontSize: 11,
        height: 16.5 / 11,
        color: AppColors.p1TextSub,
      ),
    ),
  ];

  List<Widget> _selectedBody(String selected) => [
    const Text('선택한 학교', style: _label13),
    const SizedBox(height: 10),
    _selectedBox(_schoolLabel(selected)),
    const SizedBox(height: 32),
    const Text('선택한 학과 · 학부 · 전공', style: _label13),
    const SizedBox(height: 10),
    _selectedBox(
      selected == widget.current
          ? (widget.currentDepartment ?? '').trim().isEmpty
                ? '—'
                : widget.currentDepartment!.trim()
          : '—',
    ),
    const SizedBox(height: 32),
    _linkBox(
      '학교·학과 다시 선택',
      48,
      const TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w700,
        height: 1.5,
        color: AppColors.p1Text,
      ),
      () => setState(() => _selected = null),
    ),
    const SizedBox(height: 48),
    const Text(
      '학교가 바뀌면 학과는 다시 선택해야 해요.\n소속 정보 선택은 학교 인증 승인을 의미하지 않아요.',
      style: _note12,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final schools = {
      ...AppConfig.serverSchools,
      ...widget.catalogSchools,
      ?widget.current,
    };
    final filtered = schools
        .where((school) => _schoolLabel(school).toLowerCase().contains(_query))
        .take(30)
        .toList();
    final selected = _selected;
    return Scaffold(
      backgroundColor: AppColors.surface,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: ListView(
              padding: EdgeInsets.fromLTRB(
                23,
                MediaQuery.paddingOf(context).top + 13,
                23,
                16,
              ),
              children: [
                // Figma 529:3149: back button + 12px caption (search state);
                // 167:741 caption only (selected state).
                if (selected == null)
                  const Row(
                    children: [
                      IosBackButton(),
                      SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          '학교·학과',
                          style: TextStyle(
                            fontSize: 12,
                            height: 1.5,
                            color: AppColors.p1Text,
                          ),
                        ),
                      ),
                    ],
                  )
                else
                  const Text(
                    '학교·학과 설정',
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.5,
                      color: AppColors.p1Text,
                    ),
                  ),
                SizedBox(height: selected == null ? 0 : 15),
                Text(
                  selected == null ? '소속을 알려주세요' : '소속 선택 완료',
                  style: const TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.w700,
                    height: 1.5,
                    color: AppColors.p1Text,
                  ),
                ),
                const SizedBox(height: 9),
                Text(
                  selected == null
                      ? '학교를 먼저 선택하면 해당 학과를 찾을 수 있어요.'
                      : '학교와 학과가 맞는지 확인해 주세요.',
                  style: const TextStyle(
                    fontSize: 13,
                    height: 1.5,
                    color: AppColors.p1TextSub,
                  ),
                ),
                SizedBox(height: selected == null ? 41 : 51),
                ...selected == null
                    ? _searchBody(filtered)
                    : _selectedBody(selected),
              ],
            ),
          ),
          SafeArea(
            top: false,
            minimum: const EdgeInsets.only(bottom: 10),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(23, 0, 23, 0),
              child: selected == null
                  ? _button('학교와 학과를 선택해 주세요', null)
                  : _button('이 정보로 계속', () => Navigator.pop(context, selected)),
            ),
          ),
        ],
      ),
    );
  }
}

/// Figma `#F7F7FA` r20 p14 gap8 info card: 14px bold title + 13px body,
/// both #191A23 lh1.5 (16-B 45:2821, 16-E 45:2864).
Widget _infoCard(String title, String body, {VoidCallback? onTap}) => _FillCard(
  padding: const EdgeInsets.all(14),
  onTap: onTap,
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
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
      const SizedBox(height: 8),
      Text(
        body,
        style: const TextStyle(
          fontSize: 13,
          height: 1.5,
          color: AppColors.p1Text,
        ),
      ),
    ],
  ),
);

/// Centered 12px #191A23 note (16-B 45:2830).
Widget _centerNote(String text) => Text(
  text,
  textAlign: TextAlign.center,
  style: const TextStyle(fontSize: 12, height: 1.5, color: AppColors.p1Text),
);

/// Figma 16-B 계정 정보 (45:1563).
class _ProfileAccount extends StatelessWidget {
  const _ProfileAccount({required this.app, required this.demo});
  final AppState app;
  final DemoUiState demo;
  @override
  Widget build(BuildContext context) => _MyPageSubPage(
    title: '계정 정보',
    bottom: P1PrimaryButton(
      label: '마이페이지로',
      onTap: () => Navigator.popUntil(context, (route) => route.isFirst),
    ),
    children: _gapped([
      _infoCard('로그인 이메일', app.me?.email ?? '—'),
      _centerNote('닉네임과 학적 정보는 프로필 수정에서 관리해요.'),
      P1OutlineButton(
        label: '비밀번호 변경',
        onTap: () => openSection<void>(
          context,
          SettingsDetailScreen(
            title: '비밀번호 변경',
            appState: app,
            demoState: demo,
          ),
        ),
      ),
      P1OutlineButton(
        label: '알림·공개 범위 설정',
        onTap: () => openSection<void>(
          context,
          _NotifyPrivacyPage(app: app, demo: demo),
        ),
      ),
    ], 14),
  );
}

/// Figma 16-E 알림·공개 범위 설정 (45:1599).
class _NotifyPrivacyPage extends StatelessWidget {
  const _NotifyPrivacyPage({required this.app, required this.demo});
  final AppState app;
  final DemoUiState demo;
  @override
  Widget build(BuildContext context) {
    final profile = app.me;
    return _MyPageSubPage(
      title: '알림·공개 범위 설정',
      bottom: P1PrimaryButton(
        label: '확인',
        onTap: () => Navigator.maybePop(context),
      ),
      children: _gapped([
        _infoCard('알림 설정', '매칭·프로젝트 알림은 선택 항목이에요.'),
        _centerNote('세부 공개 항목과 알림 기본값은 운영 정책 확인 후 적용합니다.'),
        P1OutlineButton(
          label: '매칭·프로젝트 알림 동의 내용',
          onTap: () => openSection<void>(
            context,
            SettingsDetailScreen(
              title: '알림 설정',
              appState: app,
              demoState: demo,
            ),
          ),
        ),
        _infoCard(
          '공개 범위',
          '팀원에게는 사용자가 공개한 프로필 정보만 보여요.',
          onTap: profile == null
              ? null
              : () => openSection<void>(
                  context,
                  ProfilePrivacyScreen(demoState: demo, profile: profile),
                ),
        ),
      ], 14),
    );
  }
}

/// Figma 16-D 전문 분야 편집 (45:1587).
class _PrimaryRoleEditor extends StatefulWidget {
  const _PrimaryRoleEditor({required this.current});
  final String? current;
  @override
  State<_PrimaryRoleEditor> createState() => _PrimaryRoleEditorState();
}

class _PrimaryRoleEditorState extends State<_PrimaryRoleEditor> {
  late String? _role = widget.current;
  bool _expanded = false;

  @override
  Widget build(BuildContext context) => _MyPageSubPage(
    title: '전문 분야 편집',
    bottom: P1PrimaryButton(
      label: '저장',
      onTap: _role == null ? null : () => Navigator.pop(context, _role),
    ),
    children: _gapped([
      const Text(
        '대표 전문 분야 키워드 · 1개 선택',
        style: TextStyle(fontSize: 13, height: 1.5, color: AppColors.p1Text),
      ),
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Figma 167:575 `20개 역할 중 선택`: #F5F5F5, 1px #CCC, r5, h64,
          // px14 py10, 13px bold #242424 lh19.5.
          Material(
            color: const Color(0xFFF5F5F5),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(5),
              side: const BorderSide(color: Color(0xFFCCCCCC)),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => setState(() => _expanded = !_expanded),
              child: SizedBox(
                height: 64,
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 15,
                    vertical: 11,
                  ),
                  child: Align(
                    alignment: Alignment.topLeft,
                    child: Text(
                      _role ?? '전문 분야를 선택해 주세요.',
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        height: 19.5 / 13,
                        color: AppColors.p1Ink,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
          // App-only: the role list (Figma shows only the selector box).
          if (_expanded)
            for (final role in AppConfig.primaryRoles)
              InkWell(
                onTap: () => setState(() {
                  _role = role;
                  _expanded = false;
                }),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 10,
                  ),
                  child: Text(
                    '${role == _role ? '●' : '○'}   $role',
                    style: TextStyle(
                      fontSize: 13,
                      height: 19.5 / 13,
                      fontWeight: role == _role
                          ? FontWeight.w700
                          : FontWeight.w400,
                      color: AppColors.p1Ink,
                    ),
                  ),
                ),
              ),
          const SizedBox(height: 8),
          const Text(
            '역할별 상세 업무를 확인하고 선택하세요.',
            style: TextStyle(
              fontSize: 11,
              height: 16.5 / 11,
              color: AppColors.p1Ink,
            ),
          ),
        ],
      ),
    ], 14),
  );
}

class SchoolVerificationScreen extends StatefulWidget {
  const SchoolVerificationScreen({
    super.key,
    required this.appState,
    this.demoState,
    this.initialSchool,
    this.affiliationChange = false,
  });
  final AppState appState;
  final DemoUiState? demoState;
  final String? initialSchool;
  final bool affiliationChange;
  @override
  State<SchoolVerificationScreen> createState() =>
      _SchoolVerificationScreenState();
}

class _SchoolVerificationScreenState extends State<SchoolVerificationScreen> {
  late String _school = widget.initialSchool ?? _profileSchool();
  PickedFileData? _file;
  bool _busy = false;
  String? _error;
  String? _notice;

  @override
  void initState() {
    super.initState();
    _load();
  }

  String _profileSchool() {
    final school = widget.appState.me?.school;
    return school == null || school.isEmpty
        ? AppConfig.serverSchools.first
        : school;
  }

  Future<void> _chooseSchool() async {
    await widget.demoState?.ensureAssetsLoaded();
    if (!mounted) return;
    final next = await Navigator.of(context).push<String>(
      MaterialPageRoute<String>(
        fullscreenDialog: true,
        builder: (_) => _SchoolPicker(
          current: _school,
          catalogSchools: [
            for (final u
                in widget.demoState?.universities ?? const <UniversityCampus>[])
              u.key,
          ],
        ),
      ),
    );
    if (!mounted || next == null) return;
    setState(() => _school = next);
  }

  Future<void> _load() async {
    try {
      await widget.appState.loadSchoolVerifications();
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    }
  }

  Future<void> _attach() async {
    // Figma 16-A3 사진 선택 시트 (324:638).
    final method = await showP1SelectSheet<String>(
      context: context,
      title: '사진 선택',
      subtitle: '학생증이나 합격증 사진을 가져올 방법을 골라 주세요.',
      options: [
        for (final label in ['사진 보관함', '사진 촬영', '파일 선택']) (label, label),
      ],
    );
    if (!mounted || method == null) return;
    final file = await pickLocalFile(
      accept: method == '파일 선택' ? 'image/*,.pdf' : 'image/*',
    );
    if (!mounted || file == null) return;
    if (file.bytes.isEmpty || file.bytes.length > 2 * 1024 * 1024) {
      setState(() => _error = '증빙 파일은 1바이트 이상 2MB 이하여야 해요.');
      return;
    }
    setState(() {
      _file = file;
      _error = null;
      _notice = null;
    });
  }

  Future<void> _submit() async {
    final file = _file;
    if (_busy || file == null) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.appState.submitSchoolVerification(
        school: _school,
        evidenceBase64: base64Encode(file.bytes),
      );
      if (!mounted) return;
      if (widget.affiliationChange) {
        Navigator.pop(context, true);
      } else {
        setState(() {
          _file = null;
          _notice = '학교 인증 신청을 접수했어요.';
        });
      }
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  static const _sub12 = TextStyle(
    fontSize: 12,
    height: 18 / 12,
    color: AppColors.p1TextSub,
  );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.appState,
    builder: (context, _) {
      final file = _file;
      final requests = widget.appState.schoolVerifications;
      final titleText = widget.affiliationChange
          ? (file == null ? '변경한 학교·학과를\n인증해 주세요' : '인증 자료 첨부 완료')
          : (file == null ? '학교 인증을 진행해 주세요' : '인증 자료 첨부 완료');
      // App-only (not in Figma 16-A2..A4): school dropdown, notices and the
      // request history of the standalone 학교 인증 관리 entry.
      final appOnly = <Widget>[
        InkWell(
          key: const Key('school-verify-school-field'),
          borderRadius: BorderRadius.circular(12),
          onTap: widget.affiliationChange || _busy ? null : _chooseSchool,
          child: InputDecorator(
            decoration: InputDecoration(
              labelText: '학교',
              filled: true,
              fillColor: AppColors.p1Fill,
              suffixIcon: widget.affiliationChange
                  ? null
                  : const Icon(Icons.chevron_right),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: BorderSide.none,
              ),
            ),
            child: Text(_schoolLabel(_school)),
          ),
        ),
        if (_error case final error?) ErrorBanner(message: error),
        if (_notice case final notice?)
          _FillCard(
            child: Text(
              notice,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                height: 1.5,
                color: AppColors.p1Purple,
              ),
            ),
          ),
        if (!widget.affiliationChange) ...[
          const Text(
            '신청 이력',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              height: 1.5,
              color: AppColors.p1Text,
            ),
          ),
          if (requests.isEmpty) const Text('학교 인증 이력이 없어요.', style: _sub12),
          for (final request in requests)
            _FillCard(
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _schoolLabel(request.school),
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            height: 1.5,
                            color: AppColors.p1Text,
                          ),
                        ),
                        Text(
                          [
                            '${formatDateTime(request.requestedAt)} · ${statusLabel(request.status)}',
                            ?request.reviewNote,
                          ].join('\n'),
                          style: _sub12,
                        ),
                      ],
                    ),
                  ),
                  InkWell(
                    onTap: () async {
                      try {
                        final bytes = await widget.appState.downloadEvidence(
                          request.verificationId,
                        );
                        triggerBytesDownload(
                          bytes,
                          'school-evidence-${request.verificationId}.bin',
                        );
                      } on ApiException catch (error) {
                        if (context.mounted) {
                          showAppSnackBar(
                            context,
                            error.message,
                            isError: true,
                          );
                        }
                      }
                    },
                    child: const Text(
                      '증빙 내려받기',
                      style: TextStyle(
                        fontSize: 12,
                        height: 1.5,
                        color: AppColors.p1Purple,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ];
      if (file != null) {
        // Figma 16-A4 첨부 완료 (324:651): header gap14, body py12 gap14.
        return _MyPageSubPage(
          title: titleText,
          backLabel: widget.affiliationChange ? '학교·학과 변경' : '마이페이지',
          backLabelColor: AppColors.p1Text,
          bottom: P1PrimaryButton(
            label: _busy
                ? '요청 중…'
                : widget.affiliationChange
                ? '인증 요청하고 저장'
                : '인증 요청하기',
            onTap: _busy ? null : _submit,
          ),
          children: _gapped([
            _FillCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    '첨부 완료',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      height: 1.5,
                      color: AppColors.p1Text,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    '${file.name}\n선택한 ${file.mimeType.startsWith('image/') ? '이미지' : '파일'} 1개',
                    style: const TextStyle(
                      fontSize: 13,
                      height: 1.5,
                      color: AppColors.p1Text,
                    ),
                  ),
                ],
              ),
            ),
            P1OutlineButton(
              label: '첨부 삭제',
              onTap: _busy ? null : () => setState(() => _file = null),
            ),
            P1OutlineButton(label: '다른 자료 선택', onTap: _busy ? null : _attach),
            ...appOnly,
          ], 14),
        );
      }
      // Figma 16-A2 (324:579): header gap10, title lh41, body pt24 gap16.
      return _MyPageSubPage(
        title: titleText,
        backLabel: widget.affiliationChange ? '학교·학과 변경' : '마이페이지',
        headerGap: 10,
        bodyPadding: const EdgeInsets.fromLTRB(24, 24, 24, 12),
        bottom: const P1DisabledButton(label: '사진이나 파일을 첨부해 주세요'),
        children: _gapped([
          _FillCard(
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  '학생증 또는 합격증',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    height: 1.5,
                    color: AppColors.p1Text,
                  ),
                ),
                const SizedBox(height: 12),
                const Text('민감한 개인정보는 가린 뒤 업로드해 주세요.', style: _sub12),
                const SizedBox(height: 12),
                P1OutlineButton(label: '사진 선택', onTap: _attach),
              ],
            ),
          ),
          _FillCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  '인증 안내',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    height: 1.5,
                    color: AppColors.p1Text,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  widget.affiliationChange
                      ? '학교·학과가 바뀌면 다시 인증해야 해요.\n승인 전까지는 이전 정보가 프로필에 보여요.'
                      : '운영자가 인증 자료를 확인해요. 심사 상태는 신청 이력에서 볼 수 있어요.',
                  style: const TextStyle(
                    fontSize: 13,
                    height: 20 / 13,
                    color: AppColors.p1TextSub,
                  ),
                ),
              ],
            ),
          ),
          const Text('선택한 파일 없음', style: _sub12),
          ...appOnly,
        ], 16),
      );
    },
  );
}

class PortfolioScreen extends StatefulWidget {
  const PortfolioScreen({
    super.key,
    required this.appState,
    required this.demoState,
  });
  final AppState appState;
  final DemoUiState demoState;
  @override
  State<PortfolioScreen> createState() => _PortfolioScreenState();
}

class _PortfolioScreenState extends State<PortfolioScreen> {
  late final _bio = TextEditingController(text: widget.appState.me?.bio);
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadActivities();
  }

  Future<void> _loadActivities() async {
    try {
      await widget.appState.loadPortfolio();
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    }
  }

  @override
  void dispose() {
    _bio.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final bio = _bio.text.trim();
    if (bio == (widget.appState.me?.bio ?? '')) {
      Navigator.pop(context);
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      await widget.appState.updateProfile({'bio': bio.isEmpty ? null : bio});
      if (mounted) Navigator.pop(context);
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _editRole() async {
    final role = await openSection<String>(
      context,
      _PrimaryRoleEditor(current: widget.appState.me?.primaryRole),
    );
    if (!mounted || role == null || role == widget.appState.me?.primaryRole) {
      return;
    }
    try {
      await widget.appState.updateProfile({'primary_role': role});
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    }
  }

  /// Figma 16-C 자기소개서・활동 이력 (45:1575).
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([widget.appState, widget.demoState]),
    builder: (context, _) {
      final app = widget.appState;
      final demo = widget.demoState;
      final titles = [
        ...app.portfolioItems.map((item) => item.title),
        ...demo.activityRecords.map((record) => record.title),
      ];
      final activitySummary = switch (titles.length) {
        0 => '등록한 활동 0개',
        1 => titles.first,
        _ => '${titles.first} 외 ${titles.length - 1}개',
      };
      return _MyPageSubPage(
        title: '자기소개서・활동 이력',
        titleLeading: const FigmaIconTile(
          assetPath: 'assets/icons/tile_doc_blue.svg',
          backgroundColor: AppColors.tileBlueBg,
          size: 30,
        ),
        bottom: P1PrimaryButton(
          label: _saving ? '저장 중…' : '저장',
          onTap: _saving ? null : _save,
        ),
        children: _gapped([
          const Text(
            '튜토리얼에서 작성한 자기소개를 확인·수정해요.',
            style: TextStyle(
              fontSize: 13,
              height: 1.5,
              color: AppColors.p1Text,
            ),
          ),
          const Text(
            '자기소개글',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              height: 1.5,
              color: AppColors.p1Text,
            ),
          ),
          _FillCard(
            padding: const EdgeInsets.all(14),
            child: TextField(
              controller: _bio,
              maxLength: 3000,
              minLines: 2,
              maxLines: 10,
              style: const TextStyle(
                fontSize: 16,
                height: 1.5,
                color: AppColors.p1Text,
              ),
              decoration: const InputDecoration(
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                filled: false,
                isDense: true,
                counterText: '',
                contentPadding: EdgeInsets.zero,
                hintText: '프로젝트에서 하고 싶은 일과 강점을 알려 주세요.',
              ),
            ),
          ),
          _infoCard('전문 분야', app.me?.primaryRole ?? '전문 분야를 선택해 주세요.'),
          _centerNote('공개할 정보만 작성해 주세요.'),
          P1OutlineButton(label: '전문 분야 키워드 편집', onTap: _editRole),
          _infoCard(
            '활동 이력  ›',
            '$activitySummary · 눌러서 추가·관리',
            onTap: () => openSection<void>(
              context,
              _ActivitiesScreen(app: app, demo: demo),
            ),
          ),
          // App-only entry to Figma 16-F5 포트폴리오 링크 입력 (650:7066).
          _infoCard(
            '포트폴리오 링크  ›',
            (_portfolioLinks[demo]?.isNotEmpty ?? false)
                ? '${_portfolioLinks[demo]!.first}${_portfolioLinks[demo]!.length > 1 ? ' 외 ${_portfolioLinks[demo]!.length - 1}개' : ''}'
                : 'GitHub, Notion, Behance 등 링크 등록',
            onTap: () async {
              await openSection<void>(
                context,
                _PortfolioLinksScreen(
                  appState: widget.appState,
                  demoState: demo,
                ),
              );
              if (mounted) setState(() {});
            },
          ),
          if (_error case final error?) ErrorBanner(message: error),
        ], 14),
      );
    },
  );
}

const _activityKinds = ['프로젝트', '공모전', '대외활동', '동아리', '인턴', '기타'];
const _activityFields = [
  '활동 종류',
  '기간',
  '맡은 역할',
  '팀 구성',
  '사용한 툴',
  '기여 내용',
  '결과 · 성과',
];

/// Reads the structured lines written by the activity editor and preserves
/// plain-text portfolio entries created before that editor existed.
Map<String, String> _activityDetails(PortfolioItem item) {
  final separator = item.rawText.indexOf('\n\n');
  final header = separator < 0
      ? item.rawText
      : item.rawText.substring(0, separator);
  final details = <String, String>{};
  for (final line in header.split('\n')) {
    final split = line.indexOf(': ');
    if (split < 0) continue;
    final field = line.substring(0, split);
    if (_activityFields.contains(field)) {
      details[field] = line.substring(split + 2);
    }
  }
  if (!_activityKinds.contains(details['활동 종류'])) {
    return {
      '설명': item.rawText,
      if (item.normalizedText case final value?) ...{
        '맡은 역할': value.role,
        '기여 내용': value.contribution,
        '결과 · 성과': value.result,
      },
    };
  }
  if (separator >= 0) details['설명'] = item.rawText.substring(separator + 2);
  return details;
}

/// Figma 16-H 활동 이력 (279:539) / 16-J 등록 완료 (279:619).
class _ActivitiesScreen extends StatefulWidget {
  const _ActivitiesScreen({required this.app, required this.demo});
  final AppState app;
  final DemoUiState demo;
  @override
  State<_ActivitiesScreen> createState() => _ActivitiesScreenState();
}

class _ActivitiesScreenState extends State<_ActivitiesScreen> {
  PortfolioItem? _recent;
  String? _error;
  bool _loading = true;
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await widget.app.loadPortfolio();
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _add() async {
    final item = await openSection<PortfolioItem>(
      context,
      _ActivityEditor(app: widget.app),
    );
    if (mounted && item != null) setState(() => _recent = item);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([widget.app, widget.demo]),
    builder: (context, _) {
      final items = [...widget.app.portfolioItems]
        ..sort(
          (a, b) =>
              (b.itemId == _recent?.itemId ? 1 : 0) -
              (a.itemId == _recent?.itemId ? 1 : 0),
        );
      final examples = widget.demo.activityRecords;
      return _MyPageSubPage(
        title: '활동 이력',
        bottom: P1PrimaryButton(label: '+ 활동 이력 추가하기', onTap: _add),
        children: _gapped([
          Text(
            _recent == null ? '프로젝트, 공모전, 대외활동을 하나씩 추가해요.' : '활동 이력이 등록되었어요.',
            style: const TextStyle(
              fontSize: 13,
              height: 1.5,
              color: AppColors.p1TextSub,
            ),
          ),
          Text(
            '등록한 활동 ${items.length + examples.length}개',
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              height: 1.5,
              color: AppColors.p1Text,
            ),
          ),
          if (_loading) const LinearProgressIndicator(),
          if (_error case final error?)
            ErrorBanner(message: error, onRetry: _load),
          for (final item in items)
            _activityCard(
              _activityDetails(item)['활동 종류'] ?? '활동',
              item.title,
              [
                _activityDetails(item)['기간'],
                _activityDetails(item)['맡은 역할'],
                _activityDetails(item)['결과 · 성과'],
              ].nonNulls.where((value) => value.isNotEmpty).join(' · '),
              () => openSection<void>(
                context,
                _ServerActivityDetail(app: widget.app, initial: item),
              ),
              recent: item.itemId == _recent?.itemId,
            ),
          for (final item in examples)
            _activityCard(
              item.kind,
              item.title,
              [
                item.period,
                item.role,
                item.result,
              ].where((value) => value.isNotEmpty).join(' · '),
              () => openSection<void>(
                context,
                _MyPageSubPage(
                  title: '활동 상세',
                  children: _activityContent(item.title, {
                    '활동 종류': item.kind,
                    '설명': item.description,
                    '기간': item.period,
                    '맡은 역할': item.role,
                    '기여 내용': item.contribution,
                    '결과 · 성과': item.result,
                  }),
                ),
              ),
            ),
        ], 14),
      );
    },
  );
}

/// `활동 종류` tag: #F7F7FA r8 px8 py2, 11px #3F4250 (279:563).
Widget _kindTag(String label, {bool recent = false}) => DecoratedBox(
  decoration: BoxDecoration(
    color: recent ? const Color(0xFFFFEFE9) : AppColors.p1Fill,
    borderRadius: BorderRadius.circular(8),
  ),
  child: Padding(
    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
    child: Text(
      label,
      style: TextStyle(
        fontSize: 11,
        height: 1.5,
        fontWeight: recent ? FontWeight.w700 : FontWeight.w400,
        // Figma 279:646 `방금 추가` #D9542F.
        color: recent ? const Color(0xFFD9542F) : AppColors.p1TextBody,
      ),
    ),
  ),
);

/// Figma 279:561 activity card: white, 1px #ECECF1 (recent: 1.5px
/// #6C4DC4), r8, p14, gap6.
Widget _activityCard(
  String kind,
  String name,
  String detail,
  VoidCallback onTap, {
  bool recent = false,
}) => Material(
  color: AppColors.surface,
  shape: RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(8),
    side: recent
        ? const BorderSide(color: AppColors.p1Purple, width: 1.5)
        : const BorderSide(color: AppColors.p1CardBorder),
  ),
  clipBehavior: Clip.antiAlias,
  child: InkWell(
    onTap: onTap,
    child: Padding(
      padding: EdgeInsets.all(recent ? 15.5 : 15),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              _kindTag(kind),
              if (recent) ...[
                const SizedBox(width: 6),
                _kindTag('방금 추가', recent: true),
              ],
            ],
          ),
          const SizedBox(height: 6),
          Text(
            name,
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              height: 1.5,
              color: recent ? const Color(0xFF5A3EAE) : AppColors.p1Text,
            ),
          ),
          if (detail.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              detail,
              style: const TextStyle(
                fontSize: 12,
                height: 1.5,
                color: AppColors.p1TextSub,
              ),
            ),
          ],
        ],
      ),
    ),
  ),
);

bool _hasBatchim(String word) {
  if (word.isEmpty) return false;
  final code = word.runes.last;
  if (code < 0xAC00 || code > 0xD7A3) return false;
  return (code - 0xAC00) % 28 != 0;
}

/// `#F7F7FA` r8 p14 gap6 block: 14px bold title, 13px #3F4250 body
/// (322:614, 322:629).
Widget _detailBlock(String title, String body) => DecoratedBox(
  decoration: BoxDecoration(
    color: AppColors.p1Fill,
    borderRadius: BorderRadius.circular(8),
  ),
  child: Padding(
    padding: const EdgeInsets.all(14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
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
        const SizedBox(height: 6),
        Text(
          body,
          style: const TextStyle(
            fontSize: 13,
            height: 1.5,
            color: AppColors.p1TextBody,
          ),
        ),
      ],
    ),
  ),
);

/// Bordered row (322:617): 1px #ECECF1, py10 (+1 stroke), gap12, 84px
/// 13px #8E92A0 label, 14px #191A23 value.
Widget _detailRow(String label, Widget value) => DecoratedBox(
  decoration: BoxDecoration(border: Border.all(color: AppColors.p1CardBorder)),
  child: Padding(
    padding: const EdgeInsets.symmetric(vertical: 10),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 84,
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 13,
              height: 1.5,
              color: Color(0xFF8E92A0),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(child: value),
      ],
    ),
  ),
);

const _detailValueStyle = TextStyle(
  fontSize: 14,
  height: 1.5,
  color: AppColors.p1Text,
);

/// Figma 16-H1..H3 활동 상세 (322:586, 322:632, 322:678): body gap12.
List<Widget> _activityContent(
  String title,
  Map<String, String> details, {
  String? source,
}) {
  final kind = details['활동 종류'];
  final noun = kind == null || kind == '기타' ? '활동' : kind;
  return _gapped([
    if (kind != null)
      Align(alignment: Alignment.centerLeft, child: _kindTag(kind)),
    Text(
      title,
      style: const TextStyle(
        fontSize: 20,
        fontWeight: FontWeight.w700,
        height: 1.5,
        color: AppColors.p1Text,
      ),
    ),
    if (details['설명'] case final description? when description.isNotEmpty)
      _detailBlock(
        '어떤 $noun${_hasBatchim(noun) ? '이었나요?' : '였나요?'}',
        description,
      ),
    for (final name in ['기간', '맡은 역할', '팀 구성', '사용한 툴'])
      if (details[name] case final value? when value.isNotEmpty)
        _detailRow(name, Text(value, style: _detailValueStyle)),
    // App-only field (not drawn in Figma 16-H1).
    if (details['기여 내용'] case final value? when value.isNotEmpty)
      _detailBlock('기여 내용', value),
    if (details['결과 · 성과'] case final value? when value.isNotEmpty)
      _detailBlock('결과 · 성과', value),
    // App-only: portfolio link.
    if (source != null && source.isNotEmpty)
      _detailRow('포트폴리오 링크', SelectableText(source, style: _detailValueStyle)),
  ], 12);
}

class _ServerActivityDetail extends StatelessWidget {
  const _ServerActivityDetail({required this.app, required this.initial});
  final AppState app;
  final PortfolioItem initial;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: app,
    builder: (context, _) {
      final item =
          app.portfolioItems
              .where((value) => value.itemId == initial.itemId)
              .firstOrNull ??
          initial;
      return _MyPageSubPage(
        title: '활동 상세',
        // App-only bottom actions (Figma 16-H1 has no bottom bar).
        bottom: Row(
          children: [
            Expanded(
              child: P1OutlineButton(
                label: '삭제',
                onTap: () async {
                  final approved = await showDialog<bool>(
                    context: context,
                    builder: (context) => AlertDialog(
                      title: const Text('활동 이력을 삭제할까요?'),
                      content: Text(item.title),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(context, false),
                          child: const Text('취소'),
                        ),
                        FilledButton(
                          onPressed: () => Navigator.pop(context, true),
                          child: const Text('삭제'),
                        ),
                      ],
                    ),
                  );
                  if (approved != true || !context.mounted) return;
                  try {
                    await app.removePortfolioItem(item.itemId);
                    if (context.mounted) Navigator.pop(context);
                  } on ApiException catch (error) {
                    if (context.mounted) {
                      showAppSnackBar(context, error.message, isError: true);
                    }
                  }
                },
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: P1PrimaryButton(
                label: '수정하기',
                onTap: () => openSection<PortfolioItem>(
                  context,
                  _ActivityEditor(app: app, existing: item),
                ),
              ),
            ),
          ],
        ),
        children: _activityContent(
          item.title,
          _activityDetails(item),
          source: item.sourceFileRef,
        ),
      );
    },
  );
}

/// Figma 16-I 활동 이력 추가 (279:573).
class _ActivityEditor extends StatefulWidget {
  const _ActivityEditor({required this.app, this.existing});
  final AppState app;
  final PortfolioItem? existing;
  @override
  State<_ActivityEditor> createState() => _ActivityEditorState();
}

class _ActivityEditorState extends State<_ActivityEditor> {
  final _form = GlobalKey<FormState>();
  late final _details = widget.existing == null
      ? <String, String>{}
      : _activityDetails(widget.existing!);
  late final _title = TextEditingController(text: widget.existing?.title);
  late final _description = TextEditingController(text: _details['설명']);
  late final _source = TextEditingController(
    text: widget.existing?.sourceFileRef,
  );
  late final _inputs = {
    for (final name in _activityFields.skip(1))
      name: TextEditingController(text: _details[name]),
  };
  late String _kind = _details['활동 종류'] ?? _activityKinds.first;
  bool _saving = false;
  String? _error;

  @override
  void dispose() {
    for (final field in [_title, _description, _source, ..._inputs.values]) {
      field.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving || !_form.currentState!.validate()) return;
    final title = _title.text.trim();
    final body = [
      '활동 종류: $_kind',
      for (final entry in _inputs.entries)
        if (entry.value.text.trim().isNotEmpty)
          '${entry.key}: ${entry.value.text.trim()}',
      if (_description.text.trim().isNotEmpty) '\n${_description.text.trim()}',
    ].join('\n');
    if (body.runes.length > 8000) {
      setState(() => _error = '활동 내용 전체를 8,000자 이하로 입력해 주세요.');
      return;
    }
    final source = _source.text.trim();
    final existing = widget.existing;
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final item = existing == null
          ? await widget.app.addPortfolioItem(
              title: title,
              rawText: body,
              sourceFileRef: source.isEmpty ? null : source,
            )
          : await widget.app.editPortfolioItem(
              itemId: existing.itemId,
              patchFields: {
                'title': title,
                'raw_text': body,
                'source_file_ref': source.isEmpty ? null : source,
              },
            );
      if (mounted) Navigator.pop(context, item);
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _label(String text) => Text(
    text,
    style: const TextStyle(
      fontSize: 13,
      fontWeight: FontWeight.w700,
      height: 1.5,
      color: AppColors.p1Text,
    ),
  );

  // Figma 279:608 input: #F7F7FA r12 p14, 15px lh1.5.
  Widget _input(
    TextEditingController controller, {
    String? hint,
    int? maxLength,
    int minLines = 1,
    int maxLines = 1,
    String? Function(String?)? validator,
  }) => TextFormField(
    controller: controller,
    maxLength: maxLength,
    minLines: minLines,
    maxLines: maxLines,
    validator: validator,
    style: const TextStyle(fontSize: 15, height: 1.5, color: AppColors.p1Text),
    decoration: InputDecoration(
      hintText: hint,
      counterText: '',
      filled: true,
      fillColor: AppColors.p1Fill,
      isDense: true,
      contentPadding: const EdgeInsets.all(14),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide.none,
      ),
    ),
  );

  // Figma 279:595 / 279:599 chip: pill px12 py6 12px; selected #F4F0FF +
  // 1px #6C4DC4, bold #5A3EAE; unselected #F7F7FA #5F6372.
  Widget _chip(String kind) {
    final selected = _kind == kind;
    return Material(
      color: selected ? AppColors.p1ModePillBg : AppColors.p1Fill,
      shape: StadiumBorder(
        side: selected
            ? const BorderSide(color: AppColors.p1Purple)
            : BorderSide.none,
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => setState(() => _kind = kind),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: selected ? 13 : 12,
            vertical: selected ? 7 : 6,
          ),
          child: Text(
            kind,
            style: TextStyle(
              fontSize: 12,
              height: 1.5,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
              color: selected ? const Color(0xFF5A3EAE) : AppColors.p1TextSub,
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Form(
    key: _form,
    child: _MyPageSubPage(
      title: widget.existing == null ? '활동 이력 추가' : '활동 이력 수정',
      bottom: P1PrimaryButton(
        label: _saving
            ? '저장 중…'
            : widget.existing == null
            ? '등록하기'
            : '수정하기',
        onTap: _saving ? null : _save,
      ),
      children: _gapped([
        _label('활동 종류'),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [for (final kind in _activityKinds) _chip(kind)],
        ),
        _label('활동명'),
        _input(
          _title,
          hint: '활동명을 입력해 주세요',
          maxLength: 120,
          validator: (value) => value!.trim().isEmpty ? '활동명을 입력해 주세요.' : null,
        ),
        // Figma fields first (기간, 맡은 역할, 결과 · 성과), then the app-only
        // fields (팀 구성, 사용한 툴, 기여 내용, 활동 설명, 포트폴리오 링크).
        for (final key in [
          '기간',
          '맡은 역할',
          '결과 · 성과',
          '팀 구성',
          '사용한 툴',
          '기여 내용',
        ]) ...[
          _label(key == '결과 · 성과' ? '결과 · 성과 (선택)' : key),
          _input(_inputs[key]!, hint: key == '기간' ? '2025.09 ~ 2025.11' : null),
        ],
        _label('활동 설명'),
        _input(
          _description,
          hint: '어떤 활동이었는지 적어 주세요.',
          minLines: 3,
          maxLines: 6,
        ),
        _label('포트폴리오 링크 (선택)'),
        _input(_source, hint: 'https://', maxLength: 500),
        if (_error case final error?) ErrorBanner(message: error),
      ], 14),
    ),
  );
}

final _ratedTeams = Expando<Set<String>>();
final _localRatings =
    Expando<Map<String, Map<String, (int, Set<String>, String)>>>();
final _portfolioLinks = Expando<List<String>>();
final _submittedDeliverables =
    Expando<Map<String, (String, String, String)>> ();
final _resolvedAdminReports = Expando<Map<String, String>>();

class ProjectProgressScreen extends StatefulWidget {
  const ProjectProgressScreen({
    super.key,
    required this.appState,
    required this.demoState,
  });
  final AppState appState;
  final DemoUiState demoState;

  @override
  State<ProjectProgressScreen> createState() => _ProjectProgressScreenState();
}

/// Figma 16-F 프로젝트 진행 기록 (45:1611) / 16-F2 평가 완료 (280:558).
class _ProjectProgressScreenState extends State<ProjectProgressScreen> {
  static const _sectionStyle = TextStyle(
    fontSize: 12,
    fontWeight: FontWeight.w700,
    height: 1.5,
    color: AppColors.p1TextSub,
  );

  @override
  Widget build(BuildContext context) {
    final appState = widget.appState;
    final demoState = widget.demoState;
    return ListenableBuilder(
      listenable: Listenable.merge([appState, demoState]),
      builder: (context, _) {
        final projects = demoState.localProjectProgress;
        final completed = projects
            .where((project) => project.isCompleted)
            .toList();
        final teams = appState.teams;
        final rated = _ratedTeams[appState] ?? {};
        final applications = demoState.sentApplications;
        return _MyPageSubPage(
          title: '프로젝트 진행 기록',
          // Figma 45:1620 empty 하단 (h106 incl. pt12 pb16).
          bottom: const SizedBox(height: 78),
          children: _gapped([
            Text(
              '참여 프로젝트 ${projects.length + teams.length} · 완료 프로젝트 ${completed.length}',
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                height: 1.5,
                color: AppColors.p1Text,
              ),
            ),
            // Figma 16-F3 프로젝트 현황 · 미승인 (650:6653).
            if (applications.isNotEmpty) ...[
              const Text('지원한 프로젝트', style: _sectionStyle),
              for (final item in applications) _applicationStatusCard(item),
            ],
            const Text('진행 중', style: _sectionStyle),
            for (final project in projects.where(
              (project) => !project.isCompleted,
            ))
              _progressCard(
                project.title,
                '현재 ${project.memberCount}명 참여 중 · ${project.stageLabel}',
                note: '팀원 평가는 프로젝트가 끝나면 열려요.',
                openTeam: () => openSection<void>(
                  context,
                  _DeliverableSubmitScreen(
                    demoState: demoState,
                    project: project,
                  ),
                ),
              ),
            // Confirmed active teams can submit deliverables; ratings unlock after completion.
            for (final team in teams.where((t) => t.status == 'ACTIVE'))
              _progressCard(
                teamDisplayTitle(team),
                '현재 ${team.members.length}명 참여 중 · 팀 확정',
                note: '팀원 평가는 프로젝트가 끝나면 열려요.',
                openTeam: () => openSection<void>(
                  context,
                  _DeliverableSubmitScreen(
                    appState: appState,
                    demoState: demoState,
                    team: team,
                  ),
                ),
              ),
            const Text('완료', style: _sectionStyle),
            for (final team in teams.where((t) => t.status == 'COMPLETED'))
              _progressCard(
                teamDisplayTitle(team),
                '팀원 ${team.members.length}명 · 종료됨',
                rated: rated.contains(team.teamId),
                openRating: rated.contains(team.teamId)
                    ? null
                    : () async {
                        await openSection<void>(
                          context,
                          _EvaluationDeadlineScreen(
                            appState: appState,
                            demoState: demoState,
                            team: team,
                          ),
                        );
                        if (mounted) setState(() {});
                      },
                openTeam: () => openSection<void>(
                  context,
                  _DeliverableSubmitScreen(
                    appState: appState,
                    demoState: demoState,
                    team: team,
                  ),
                ),
              ),
            for (final project in completed)
              _progressCard(
                project.title,
                '팀원 ${project.memberCount}명 · ${project.stageLabel}',
                rated: project.evaluationDone,
                openRating: project.evaluationDone
                    ? null
                    : () => openSection<void>(
                        context,
                        _EvaluationDeadlineScreen(
                          appState: appState,
                          demoState: demoState,
                          project: project,
                        ),
                      ),
              ),
          ], 14),
        );
      },
    );
  }
}

/// Progress cards: running (#F7F7FA r8 p14 gap6 + 12px #8E92A0 note),
/// rateable (white, 1.5px #6C4DC4, title #5A3EAE, `팀원 평가하기` button) and
/// rated (white, 1px #ECECF1, `✓ 팀원 평가 완료` #F7F7FA pill).
Widget _progressCard(
  String title,
  String summary, {
  String? note,
  bool rated = false,
  VoidCallback? openRating,
  VoidCallback? openTeam,
}) {
  final running = note != null;
  final rateable = !running && !rated;
  final children = <Widget>[
    Text(
      title,
      style: TextStyle(
        fontSize: 14,
        fontWeight: FontWeight.w700,
        height: 1.5,
        color: rateable ? const Color(0xFF5A3EAE) : AppColors.p1Text,
      ),
    ),
    SizedBox(height: running ? 6 : 8),
    Text(
      summary,
      style: const TextStyle(
        fontSize: 13,
        height: 1.5,
        color: AppColors.p1TextSub,
      ),
    ),
    SizedBox(height: running ? 6 : 8),
    if (running)
      Text(
        note,
        style: const TextStyle(
          fontSize: 12,
          height: 1.5,
          color: Color(0xFF8E92A0),
        ),
      )
    else
      Material(
        color: rated ? AppColors.p1Fill : AppColors.p1Purple,
        borderRadius: BorderRadius.circular(12),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: openRating,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
            child: Text(
              rated ? '✓ 팀원 평가 완료' : '팀원 평가하기',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                height: 1.5,
                color: rated ? AppColors.p1TextSub : Colors.white,
              ),
            ),
          ),
        ),
      ),
  ];
  return Material(
    color: running ? AppColors.p1Fill : AppColors.surface,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(8),
      side: running
          ? BorderSide.none
          : rateable
          ? const BorderSide(color: AppColors.p1Purple, width: 1.5)
          : const BorderSide(color: AppColors.p1CardBorder),
    ),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: openTeam,
      child: Padding(
        padding: EdgeInsets.all(
          running
              ? 14
              : rateable
              ? 15.5
              : 15,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      ),
    ),
  );
}

class TeamEvaluationScreen extends StatefulWidget {
  const TeamEvaluationScreen({
    super.key,
    required this.appState,
    required this.demoState,
    this.team,
    this.project,
  }) : assert(team != null || project != null);
  final AppState appState;
  final DemoUiState demoState;
  final TeamView? team;
  final LocalProjectProgress? project;
  @override
  State<TeamEvaluationScreen> createState() => _TeamEvaluationScreenState();
}

class _EvaluationDraft {
  _EvaluationDraft(this.id, this.name, this.role);
  final String id;
  final String name;
  final String role;
  int score = 0;
  final tags = <String>{};
  String comment = '';
  bool saved = false;
}

class _TeamEvaluationScreenState extends State<TeamEvaluationScreen> {
  static const _tags = [
    '약속을 잘 지켜요',
    '소통이 빨라요',
    '결과물 품질이 좋아요',
    '아이디어가 좋아요',
    '참여가 아쉬워요',
  ];
  late final List<_EvaluationDraft> _members;
  bool _loading = false;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final team = widget.team;
    final project = widget.project;
    if (team != null) {
      _members = [
        for (final member in team.members.where(
          (value) => value.userId != widget.appState.me?.userId,
        ))
          _EvaluationDraft(member.userId, member.name, '팀원'),
      ];
      _load();
    } else {
      const sample = [('캠퍼스메이커', '개발 · 프론트엔드'), ('기획하는토끼', '디자인 · UI/UX')];
      _members = project!.id == 'project-service-contest'
          ? [
              for (final (name, role) in sample)
                _EvaluationDraft(name, name, role),
            ]
          : [
              for (final member in project.teammates)
                _EvaluationDraft(member, member, '팀원'),
            ];
      final stored = _localRatings[widget.demoState]?[project.id] ?? {};
      for (final draft in _members) {
        final saved = stored[draft.id];
        if (saved != null) {
          draft.score = saved.$1;
          draft.tags.addAll(saved.$2);
          draft.comment = saved.$3;
          draft.saved = true;
        }
      }
    }
  }

  Future<void> _load() async {
    final team = widget.team;
    if (team == null || _loading) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final saved = await widget.appState.api.getTeamRatings(team.teamId);
      if (!mounted) return;
      setState(() {
        for (final member in _members) {
          final rating = saved
              .where((item) => item.rateeUserId == member.id)
              .firstOrNull;
          if (rating != null) {
            member.score = rating.score;
            member.saved = true;
          }
        }
        if (_members.isNotEmpty && _members.every((member) => member.saved)) {
          (_ratedTeams[widget.appState] ??= {}).add(team.teamId);
        }
      });
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _submit() async {
    if (_busy ||
        _members.isEmpty ||
        _members.any((member) => member.score == 0)) {
      return;
    }
    final project = widget.project;
    final team = widget.team;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (project != null) {
        (_localRatings[widget.demoState] ??= {})[project.id] = {
          for (final member in _members)
            member.id: (member.score, {...member.tags}, member.comment.trim()),
        };
        widget.demoState.markLocalProjectEvaluated(project.id);
      } else if (team != null) {
        for (final member in _members.where((member) => !member.saved)) {
          final comment = [
            ...member.tags,
            member.comment.trim(),
          ].where((text) => text.isNotEmpty).join(' · ');
          if (comment.runes.length > 500) {
            setState(
              () =>
                  _error = '${member.name}에게 남긴 태그와 코멘트를 합쳐 500자 이하로 입력해 주세요.',
            );
            return;
          }
          try {
            await widget.appState.api.createTeamRating(
              team.teamId,
              member.id,
              member.score,
              comment,
            );
            member.saved = true;
          } on ApiException catch (error) {
            if (error.code != 'rating_already_submitted') rethrow;
            member.saved = true;
          }
        }
        (_ratedTeams[widget.appState] ??= {}).add(team.teamId);
      }
      if (mounted) {
        showAppSnackBar(context, '팀원 평가를 제출했어요.');
        Navigator.pop(context);
      }
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  // Figma 280:613 / 280:615 tag: pill px10 py5 11px; selected #F4F0FF +
  // 1px #6C4DC4 bold #5A3EAE, unselected #F7F7FA #5F6372.
  Widget _tag(_EvaluationDraft member, String tag) {
    final selected = member.tags.contains(tag);
    final locked = _busy || _loading || member.saved;
    return Material(
      color: selected ? AppColors.p1ModePillBg : AppColors.p1Fill,
      shape: StadiumBorder(
        side: selected
            ? const BorderSide(color: AppColors.p1Purple)
            : BorderSide.none,
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: locked
            ? null
            : () => setState(() {
                if (!member.tags.remove(tag)) member.tags.add(tag);
              }),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: selected ? 11 : 10,
            vertical: selected ? 6 : 5,
          ),
          child: Text(
            tag,
            style: TextStyle(
              fontSize: 11,
              height: 1.5,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
              color: selected ? const Color(0xFF5A3EAE) : AppColors.p1TextSub,
            ),
          ),
        ),
      ),
    );
  }

  // Figma 280:602 member card: white, 1px #ECECF1, r8, p14, gap10.
  Widget _memberCard(_EvaluationDraft member) {
    final locked = _busy || _loading || member.saved;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.p1CardBorder),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: _gapped([
            Row(
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: const Color(0xFFE4E0F2), // Figma 280:604
                    borderRadius: BorderRadius.circular(14),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    member.name.characters.firstOrNull ?? '?',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      height: 1.5,
                      color: Colors.white,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        member.name,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          height: 1.5,
                          color: AppColors.p1Text,
                        ),
                      ),
                      Text(
                        member.role,
                        style: const TextStyle(
                          fontSize: 12,
                          height: 1.5,
                          color: AppColors.p1TextSub,
                        ),
                      ),
                    ],
                  ),
                ),
                // App-only: submitted badge.
                if (member.saved) _kindTag('제출 완료'),
              ],
            ),
            // Figma 280:609 별점: 22px ★/☆ + 13px bold score, gap4.
            Row(
              children: [
                for (var score = 1; score <= 5; score++)
                  Semantics(
                    button: true,
                    label: '$score점',
                    child: GestureDetector(
                      onTap: locked
                          ? null
                          : () => setState(() => member.score = score),
                      child: Text(
                        member.score >= score ? '★' : '☆',
                        style: const TextStyle(
                          fontSize: 22,
                          height: 1.5,
                          color: AppColors.p1Text,
                        ),
                      ),
                    ),
                  ),
                const SizedBox(width: 4),
                Text(
                  '  ${member.score.toStringAsFixed(1)}',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    height: 1.5,
                    color: AppColors.p1Text,
                  ),
                ),
              ],
            ),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [for (final tag in _tags) _tag(member, tag)],
            ),
            if (!member.saved) ...[
              const Text(
                '코멘트 (선택)',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  height: 1.5,
                  color: AppColors.p1TextBody,
                ),
              ),
              // Figma 322:581: #F7F7FA r20 h72 p12, 13px hint #8E92A0.
              TextFormField(
                initialValue: member.comment,
                enabled: !_busy && !_loading,
                maxLength: 400,
                minLines: 2,
                maxLines: 4,
                onChanged: (value) => member.comment = value,
                style: const TextStyle(
                  fontSize: 13,
                  height: 1.5,
                  color: AppColors.p1Text,
                ),
                decoration: InputDecoration(
                  filled: true,
                  fillColor: AppColors.p1Fill,
                  isDense: true,
                  contentPadding: const EdgeInsets.all(12),
                  hintText: '팀원에게 남기고 싶은 말을 적어 주세요.',
                  hintStyle: const TextStyle(
                    fontSize: 13,
                    height: 1.5,
                    color: Color(0xFF8E92A0),
                  ),
                  counterText: '',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(20),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ],
          ], 10),
        ),
      ),
    );
  }

  /// Figma 16-K 팀원 평가 (280:539): body gap12.
  @override
  Widget build(BuildContext context) {
    final completed =
        _members.isNotEmpty && _members.every((member) => member.saved);
    final canSubmit =
        !_loading &&
        !_busy &&
        _members.isNotEmpty &&
        _members.every((member) => member.score > 0);
    return PopScope(
      canPop: !_busy,
      child: _MyPageSubPage(
        title: '팀원 평가',
        bottom: P1PrimaryButton(
          label: completed
              ? '평가 완료 · 돌아가기'
              : _busy
              ? '제출 중…'
              : '평가 제출하기',
          onTap: completed
              ? () => Navigator.pop(context)
              : canSubmit
              ? _submit
              : null,
        ),
        children: _gapped([
          Text(
            widget.project?.title ?? teamDisplayTitle(widget.team!),
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              height: 1.5,
              color: AppColors.p1Text,
            ),
          ),
          const Text(
            '평가는 익명으로 진행되며, 팀원 모두 제출하거나 평가 마감 후 한꺼번에 반영돼요.',
            style: TextStyle(
              fontSize: 12,
              height: 1.5,
              color: AppColors.p1TextSub,
            ),
          ),
          if (_error case final error?)
            ErrorBanner(message: error, onRetry: _load),
          if (_loading) const LinearProgressIndicator(),
          if (!_loading && _members.isEmpty)
            const Text(
              '평가할 팀원이 없어요.',
              style: TextStyle(
                fontSize: 13,
                height: 1.5,
                color: AppColors.p1TextSub,
              ),
            ),
          for (final member in _members) _memberCard(member),
        ], 12),
      ),
    );
  }
}

class AdminVerificationScreen extends StatefulWidget {
  const AdminVerificationScreen({super.key, required this.appState});
  final AppState appState;
  @override
  State<AdminVerificationScreen> createState() =>
      _AdminVerificationScreenState();
}

class _AdminVerificationScreenState extends State<AdminVerificationScreen> {
  String _filter = 'PENDING';
  String? _error;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await widget.appState.loadAdminSchoolVerifications(status: _filter);
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _review(
    SchoolVerificationItem item,
    String status, {
    String? reason,
  }) async {
    var note = reason;
    if (status == 'REJECTED' && note == null) {
      note = await showDialog<String>(
        context: context,
        builder: (_) => const _TextPrompt(
          title: '반려 사유 입력',
          label: '반려 사유',
          confirm: '반려 확정',
        ),
      );
      if (!mounted || note == null) return;
    }
    if (_loading || !mounted) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await widget.appState.reviewSchoolVerification(
        verificationId: item.verificationId,
        status: status,
        note: note,
        reloadStatus: _filter,
      );
      if (mounted) showAppSnackBar(context, '${statusLabel(status)} 처리했어요.');
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _download(SchoolVerificationItem item) async {
    try {
      final bytes = await widget.appState.downloadEvidence(item.verificationId);
      triggerBytesDownload(bytes, 'evidence-${item.verificationId}.bin');
    } on ApiException catch (error) {
      if (mounted) showAppSnackBar(context, error.message, isError: true);
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.appState,
    builder: (context, _) {
      final app = widget.appState;
      final items = app.adminVerifications.where(
        (item) => item.status == _filter,
      );
      return _MyPageSubPage(
        title: '검수자 학교 인증 심사',
        backLabel: '마이페이지',
        children: [
          if (app.me?.isReviewer != true)
            const Text('검수자만 심사 화면을 열 수 있어요.')
          else ...[
            Wrap(
              spacing: 8,
              children: [
                for (final status in ['PENDING', 'APPROVED', 'REJECTED'])
                  FigmaTagPill(
                    label: statusLabel(status),
                    selected: status == _filter,
                    filledPrimary: true,
                    onTap: _loading
                        ? null
                        : () {
                            setState(() => _filter = status);
                            _load();
                          },
                  ),
              ],
            ),
            const SizedBox(height: 14),
            if (_loading) const LinearProgressIndicator(),
            if (_error case final error?) ...[
              ErrorBanner(message: error, onRetry: _load),
              const SizedBox(height: 12),
            ],
            if (!_loading && _error == null && items.isEmpty)
              const FigmaCard(
                radius: AppRadii.control,
                elevated: false,
                color: AppColors.surfaceMuted,
                borderColor: Colors.transparent,
                padding: EdgeInsets.all(16),
                child: Text(
                  '해당 상태의 학교 인증 신청이 없어요.',
                  style: TextStyle(
                    fontSize: 13,
                    color: AppColors.textSecondary,
                  ),
                ),
              ),
            for (final item in items)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: FigmaCard(
                  onTap: () => openSection<void>(
                    context,
                    _AdminSchoolVerificationDetailScreen(
                      item: item,
                      onDownload: () => _download(item),
                      onReview: (status, {reason}) =>
                          _review(item, status, reason: reason),
                    ),
                  ),
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              _schoolLabel(item.school),
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: AppColors.textPrimary,
                              ),
                            ),
                          ),
                          StatusPill.fromStatus(item.status),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '신청자 · ${item.userId}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      Text(
                        '신청일 · ${formatDateTime(item.requestedAt)}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      if (item.reviewNote case final note?)
                        Text(
                          '심사 메모 · $note',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          OutlinedButton(
                            onPressed: () => _download(item),
                            style: OutlinedButton.styleFrom(
                              minimumSize: const Size(0, 40),
                            ),
                            child: const Text('증빙 보기'),
                          ),
                          if (item.status == 'PENDING') ...[
                            OutlinedButton(
                              onPressed: _loading
                                  ? null
                                  : () => _review(item, 'REJECTED'),
                              style: OutlinedButton.styleFrom(
                                minimumSize: const Size(0, 40),
                              ),
                              child: const Text('반려'),
                            ),
                            FilledButton(
                              onPressed: _loading
                                  ? null
                                  : () => _review(item, 'APPROVED'),
                              style: FilledButton.styleFrom(
                                minimumSize: const Size(0, 40),
                              ),
                              child: const Text('승인'),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ],
      );
    },
  );
}


/// Figma 16-F3 지원한 프로젝트 카드 (650:6653): white, 1px #ECECF1, r20, p14,
/// gap8; 14 bold title + P1Tag, 13 #191A23 detail.
Widget _applicationStatusCard(CommunityApplication item) {
  final (label, tone) = switch (item.status) {
    'REJECTED' => ('미승인', P1TagTone.red),
    'ACCEPTED' => ('승인', P1TagTone.green),
    _ => ('심사 대기', P1TagTone.amber),
  };
  final date =
      '${item.createdAt.month}.${item.createdAt.day.toString().padLeft(2, '0')}';
  return Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(20),
      border: Border.all(color: AppColors.p1CardBorder),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 8,
      children: [
        Row(
          spacing: 8,
          children: [
            Expanded(
              child: Text(
                item.postTitle,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  height: 1.5,
                  color: AppColors.p1Text,
                ),
              ),
            ),
            P1Tag(label: label, tone: tone),
          ],
        ),
        Text(
          '커뮤니티 모집글 · ${item.applicantRole} 지원 · $date $label',
          style: const TextStyle(
            fontSize: 13,
            height: 1.5,
            color: AppColors.p1Text,
          ),
        ),
      ],
    ),
  );
}

/// Figma 16-F4 결과물 제출 (650:7020).
class _DeliverableSubmitScreen extends StatefulWidget {
  const _DeliverableSubmitScreen({
    required this.demoState,
    this.appState,
    this.project,
    this.team,
  }) : assert(project != null || team != null);

  final DemoUiState demoState;
  final AppState? appState;
  final LocalProjectProgress? project;
  final TeamView? team;

  @override
  State<_DeliverableSubmitScreen> createState() =>
      _DeliverableSubmitScreenState();
}

class _DeliverableSubmitScreenState extends State<_DeliverableSubmitScreen> {
  final _title = TextEditingController();
  final _desc = TextEditingController();
  PickedFileData? _file;
  List<TeamDeliverable> _serverDeliverables = const [];
  bool _busy = false;

  String get _displayTitle =>
      widget.team != null ? teamDisplayTitle(widget.team!) : widget.project!.title;

  int get _memberCount =>
      widget.team?.members.length ?? widget.project!.memberCount;

  @override
  void initState() {
    super.initState();
    if (widget.team != null && widget.appState != null) {
      _loadServerDeliverables();
    } else if (widget.project != null) {
      final saved = _submittedDeliverables[widget.demoState]?[widget.project!.id];
      if (saved != null) {
        _title.text = saved.$1;
        _desc.text = saved.$3;
      }
    }
  }

  Future<void> _loadServerDeliverables() async {
    try {
      final items = await widget.appState!.api.getTeamDeliverables(
        widget.team!.teamId,
      );
      if (mounted) {
        setState(() => _serverDeliverables = items);
      }
    } on ApiException {
      // Keep form usable even if list fetch fails.
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _desc.dispose();
    super.dispose();
  }

  Future<void> _pickFile() async {
    final file = await pickLocalFile(
      accept: 'image/*,.pdf,.doc,.docx,.ppt,.pptx',
    );
    if (mounted && file != null) setState(() => _file = file);
  }

  Future<void> _submit() async {
    if (_busy) return;
    final title = _title.text.trim();
    if (title.isEmpty) {
      showAppSnackBar(context, '결과물 제목을 입력해 주세요.', isError: true);
      return;
    }
    if (widget.team != null && widget.appState != null) {
      setState(() => _busy = true);
      try {
        await widget.appState!.api.createTeamDeliverable(
          teamId: widget.team!.teamId,
          title: title,
          description: _desc.text.trim(),
          fileBytes: _file?.bytes,
          fileName: _file?.name,
        );
        if (!mounted) return;
        showAppSnackBar(context, '결과물을 제출했어요.');
        Navigator.pop(context);
      } on ApiException catch (e) {
        if (mounted) showAppSnackBar(context, e.message, isError: true);
      } finally {
        if (mounted) setState(() => _busy = false);
      }
      return;
    }
    (_submittedDeliverables[widget.demoState] ??= {})[widget.project!.id] = (
      title,
      _file?.name ?? '첨부 없음',
      _desc.text.trim(),
    );
    showAppSnackBar(context, '결과물을 제출했어요.');
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final project = widget.project;
    final savedFile = project == null
        ? null
        : _submittedDeliverables[widget.demoState]?[project.id]?.$2;
    final fileName = _file?.name ?? savedFile;
    return P1FlowPage(
      title: '결과물 제출',
      bottom: P1PrimaryButton(
        label: _busy ? '제출 중…' : '결과물 제출하기',
        onTap: _busy ? null : _submit,
      ),
      children: [
        P1InfoCard(
          title: _displayTitle,
          body: '팀원 $_memberCount명 · 결과물은 팀원 중 한 명이 제출하면 돼요.',
        ),
        const P1Label('결과물 제목', size: 13),
        P1Field(
          controller: _title,
          hint: '예: 캠퍼스 생활 서비스 최종 발표 자료',
        ),
        const P1Label('파일 첨부'),
        P1ListCard(
          filled: true,
          title: fileName ?? '선택한 파일 없음',
          detail: _file == null
              ? 'PDF, 이미지, 문서 파일을 올릴 수 있어요.'
              : '${(_file!.bytes.length / 1024).ceil()}KB',
          tag: const P1Tag(label: '파일 선택', tone: P1TagTone.purple),
          onTap: _pickFile,
        ),
        const P1Label('설명 · 선택', size: 13),
        P1Field(
          controller: _desc,
          hint: '결과물에 대한 설명을 적어 주세요.',
          maxLines: 3,
        ),
        if (_serverDeliverables.isNotEmpty) ...[
          const P1Label('제출된 결과물'),
          for (final item in _serverDeliverables)
            P1ListCard(
              title: item.title,
              detail: [
                item.submittedByName,
                if (item.fileName != null) item.fileName!,
              ].join(' · '),
              tag: const P1Tag(label: '제출 완료', tone: P1TagTone.green),
            ),
        ],
      ],
    );
  }
}

/// Figma 16-F5 포트폴리오 링크 입력 (650:7066).
class _PortfolioLinksScreen extends StatefulWidget {
  const _PortfolioLinksScreen({
    required this.demoState,
    this.appState,
  });

  final DemoUiState demoState;
  final AppState? appState;

  @override
  State<_PortfolioLinksScreen> createState() => _PortfolioLinksScreenState();
}

class _PortfolioLinksScreenState extends State<_PortfolioLinksScreen> {
  final _url = TextEditingController();
  late List<String> _links;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    final serverLinks = widget.appState?.me?.portfolioLinks;
    if (serverLinks != null) {
      _links = List<String>.from(serverLinks);
    } else {
      _links = List<String>.from(
        _portfolioLinks[widget.demoState] ??
            const ['https://github.com/campus-runner'],
      );
    }
  }

  @override
  void dispose() {
    _url.dispose();
    super.dispose();
  }

  Future<void> _persist(List<String> next, {required bool popIfEmpty}) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      if (widget.appState != null) {
        final saved = await widget.appState!.api.putPortfolioLinks(next);
        _links = List<String>.from(saved);
        await widget.appState!.refreshMe();
      } else {
        _links = List<String>.from(next);
      }
      _portfolioLinks[widget.demoState] = List<String>.from(_links);
      if (!mounted) return;
      if (popIfEmpty) {
        Navigator.pop(context);
      } else {
        setState(() {});
      }
    } on ApiException catch (e) {
      if (mounted) showAppSnackBar(context, e.message, isError: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _save() async {
    final text = _url.text.trim();
    if (text.isNotEmpty) {
      if (!text.startsWith('http://') && !text.startsWith('https://')) {
        showAppSnackBar(context, 'http:// 또는 https://로 시작하는 링크를 입력해 주세요.', isError: true);
        return;
      }
      final next = [text, ..._links.where((e) => e != text)];
      _url.clear();
      await _persist(next, popIfEmpty: false);
      if (mounted) showAppSnackBar(context, '포트폴리오 링크를 저장했어요.');
      return;
    }
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) => P1FlowPage(
    title: '포트폴리오 링크',
    bottom: P1PrimaryButton(
      label: _busy ? '저장 중…' : '저장',
      onTap: _busy ? null : _save,
    ),
    children: [
      const P1InfoCard(
        title: '포트폴리오 링크를 등록해 주세요',
        body: '팀원이 내 프로필에서 작업물을 바로 볼 수 있어요.',
      ),
      const P1Label('링크', size: 13),
      P1Field(
        controller: _url,
        hint: 'https://',
        keyboardType: TextInputType.url,
      ),
      const P1Note('GitHub, Notion, Behance 등 공개된 링크를 입력해 주세요.'),
      for (final url in _links)
        P1ListCard(
          title: url,
          detail: '등록된 링크',
          tag: const P1Tag(label: '삭제', tone: P1TagTone.grey),
          onTap: _busy
              ? null
              : () => _persist(
                  _links.where((e) => e != url).toList(),
                  popIfEmpty: false,
                ),
        ),
    ],
  );
}

/// Figma 16-K2 평가 기한 · 미제출 (650:7109).
class _EvaluationDeadlineScreen extends StatefulWidget {
  const _EvaluationDeadlineScreen({
    required this.appState,
    required this.demoState,
    this.project,
    this.team,
  }) : assert(project != null || team != null);

  final AppState appState;
  final DemoUiState demoState;
  final LocalProjectProgress? project;
  final TeamView? team;

  @override
  State<_EvaluationDeadlineScreen> createState() =>
      _EvaluationDeadlineScreenState();
}

class _EvaluationDeadlineScreenState extends State<_EvaluationDeadlineScreen> {
  EvaluationStatusView? _serverStatus;

  @override
  void initState() {
    super.initState();
    if (widget.team != null) {
      _loadStatus();
    }
  }

  Future<void> _loadStatus() async {
    try {
      final status = await widget.appState.api.getTeamEvaluationStatus(
        widget.team!.teamId,
      );
      if (mounted) setState(() => _serverStatus = status);
    } on ApiException {
      // Fallback to team metadata if fetch fails.
    }
  }

  @override
  Widget build(BuildContext context) {
    final meId = widget.appState.me?.userId;
    final meName = widget.appState.me?.name ?? '나';
    final server = _serverStatus;
    final deadline =
        server?.deadline ??
        widget.team?.evaluationDeadline ??
        DateTime.now().add(const Duration(days: 3));
    final localDeadline = deadline.toLocal();
    final deadlineLabel =
        '${localDeadline.month}.${localDeadline.day.toString().padLeft(2, '0')}';
    final daysRemaining = server?.daysRemaining ?? 3;
    final isClosed = server?.isClosed ?? false;
    final title = widget.team != null
        ? teamDisplayTitle(widget.team!)
        : widget.project!.title;

    final memberCards = <Widget>[];
    if (server != null) {
      final others = server.members.where((m) => m.userId != meId);
      final self = server.members.where((m) => m.userId == meId);
      for (final m in [...others, ...self]) {
        final isMe = m.userId == meId;
        memberCards.add(
          P1ListCard(
            title: isMe ? '${m.name} · 나' : m.name,
            detail: m.submitted ? '평가를 제출했어요' : '아직 평가하지 않았어요',
            tag: m.submitted
                ? const P1Tag(label: '제출', tone: P1TagTone.green)
                : const P1Tag(label: '미제출', tone: P1TagTone.red),
          ),
        );
      }
    } else if (widget.team != null) {
      for (final m in widget.team!.members) {
        memberCards.add(
          P1ListCard(
            title: m.userId == meId ? '${m.name} · 나' : m.name,
            detail: '아직 평가하지 않았어요',
            tag: const P1Tag(label: '미제출', tone: P1TagTone.red),
          ),
        );
      }
    } else {
      final project = widget.project!;
      for (final (index, mate) in project.teammates.indexed) {
        memberCards.add(
          P1ListCard(
            title: mate,
            detail: index == 0 ? '평가를 제출했어요' : '아직 평가하지 않았어요',
            tag: index == 0
                ? const P1Tag(label: '제출', tone: P1TagTone.green)
                : const P1Tag(label: '미제출', tone: P1TagTone.red),
          ),
        );
      }
      memberCards.add(
        P1ListCard(
          title: '$meName · 나',
          detail: project.evaluationDone ? '평가를 제출했어요' : '아직 평가하지 않았어요',
          tag: project.evaluationDone
              ? const P1Tag(label: '제출', tone: P1TagTone.green)
              : const P1Tag(label: '미제출', tone: P1TagTone.red),
        ),
      );
    }

    return P1FlowPage(
      title: '팀원 평가',
      bottom: P1PrimaryButton(
        label: isClosed ? '평가 마감됨' : '팀원 평가하기',
        onTap: isClosed
            ? null
            : () => Navigator.pushReplacement(
                context,
                MaterialPageRoute<void>(
                  builder: (_) => TeamEvaluationScreen(
                    appState: widget.appState,
                    demoState: widget.demoState,
                    project: widget.project,
                    team: widget.team,
                  ),
                ),
              ),
      ),
      children: [
        P1InfoCard(
          title: isClosed
              ? '평가 기한이 마감됐어요'
              : '평가 마감까지 $daysRemaining일 남았어요',
          body: '$title · $deadlineLabel 마감',
          child: P1Tag(
            label: isClosed ? '마감' : 'D-$daysRemaining',
            tone: isClosed ? P1TagTone.grey : P1TagTone.orange,
          ),
        ),
        const P1Label('팀원 평가 현황'),
        ...memberCards,
        const P1Note('평가는 팀원 전원 제출 시 즉시, 미제출 시 마감 후 일괄 반영돼요.'),
      ],
    );
  }
}

/// Figma 관리자 · 학교 인증 심사 (650:6208).
class _AdminSchoolVerificationDetailScreen extends StatefulWidget {
  const _AdminSchoolVerificationDetailScreen({
    required this.item,
    required this.onDownload,
    required this.onReview,
  });

  final SchoolVerificationItem item;
  final VoidCallback onDownload;
  final Future<void> Function(String status, {String? reason}) onReview;

  @override
  State<_AdminSchoolVerificationDetailScreen> createState() =>
      _AdminSchoolVerificationDetailScreenState();
}

class _AdminSchoolVerificationDetailScreenState
    extends State<_AdminSchoolVerificationDetailScreen> {
  final _reason = TextEditingController();
  bool _busy = false;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _submit(String status) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await widget.onReview(
        status,
        reason: status == 'REJECTED' ? _reason.text.trim() : null,
      );
      if (mounted) Navigator.pop(context);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final (tagLabel, tone) = switch (item.status) {
      'APPROVED' => ('승인 완료', P1TagTone.green),
      'REJECTED' => ('반려', P1TagTone.red),
      _ => ('심사 대기', P1TagTone.amber),
    };
    final pending = item.status == 'PENDING';
    return P1FlowPage(
      title: '학교 인증 심사',
      bottom: pending
          ? P1PrimaryButton(
              label: '승인',
              onTap: _busy ? null : () => _submit('APPROVED'),
            )
          : null,
      children: [
        const P1Note('관리자 전용 · 심사 화면 예시'),
        P1InfoCard(
          title: '신청자',
          body: '${item.userId} · ${_schoolLabel(item.school)}',
        ),
        P1InfoCard(
          title: '제출된 인증 자료',
          body: 'evidence-${item.verificationId}.bin\n민감한 개인정보가 가려졌는지 확인해 주세요.',
          onTap: widget.onDownload,
        ),
        P1InfoCard(
          title: '현재 상태',
          child: P1Tag(label: tagLabel, tone: tone),
        ),
        if (pending) ...[
          const P1Label('반려 사유 · 반려 시 선택'),
          P1Field(
            controller: _reason,
            hint: '예: 학교명이 보이지 않아요',
          ),
          P1OutlineButton.danger(
            label: '반려',
            onTap: _busy ? null : () => _submit('REJECTED'),
          ),
        ],
      ],
    );
  }
}

/// Figma 관리자 · 신고 처리 (650:7351).
class _AdminReportResolutionScreen extends StatefulWidget {
  const _AdminReportResolutionScreen({
    required this.appState,
    required this.demoState,
  });

  final AppState appState;
  final DemoUiState demoState;

  @override
  State<_AdminReportResolutionScreen> createState() =>
      _AdminReportResolutionScreenState();
}

class _AdminReportResolutionScreenState
    extends State<_AdminReportResolutionScreen> {
  static const _options = ['경고', '이용 제한', '신고 기각'];
  static const _reportId = 'demo-report-1';
  String _selected = '경고';

  void _submit() {
    if (widget.appState.me?.isReviewer != true) return;
    (_resolvedAdminReports[widget.demoState] ??= {})[_reportId] = _selected;
    showAppSnackBar(context, '$_selected 처리했어요.');
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    final resolved = _resolvedAdminReports[widget.demoState]?[_reportId];
    return P1FlowPage(
      title: '신고 처리',
      bottom: P1PrimaryButton(label: '처리 완료', onTap: _submit),
      children: [
        const P1Note('관리자 전용 · 신고 처리 화면 예시'),
        P1InfoCard(
          title: '신고 대상 · 김도윤',
          body: '신고 유형  욕설·괴롭힘\n신고자  이서연 · 12.10 접수',
          bodyColor: AppColors.p1TextSub,
          child: P1Tag(
            label: resolved == null ? '처리 대기' : '처리 완료',
            tone: resolved == null ? P1TagTone.amber : P1TagTone.green,
          ),
        ),
        const P1InfoCard(
          title: '상세 내용',
          body: '팀 채팅에서 반복적으로 비방하는 표현을 사용했어요.',
        ),
        const P1Label('처리 결과 선택'),
        P1ChoiceRow(
          options: _options,
          selected: _selected,
          onSelect: (value) => setState(() => _selected = value),
        ),
        const P1Note('처리 결과는 신고자와 대상자에게 알림으로 보내져요.'),
      ],
    );
  }
}
