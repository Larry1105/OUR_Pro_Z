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
import '../state/app_state.dart';
import '../state/demo_ui_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common_widgets.dart';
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

/// Shared iOS Glass subpage scaffold matching Figma section 09 frames:
/// seamless white header over the 62px status bar (`‹` or `← label` + `27px`
/// bold title), `#F7F6FB` scrollable body, and `SafeArea(top: false)` bottom
/// action bar.
class _MyPageSubPage extends StatelessWidget {
  const _MyPageSubPage({
    required this.title,
    required this.children,
    this.titleLeading,
    this.backLabel,
    this.bottom,
    this.bodyPadding = const EdgeInsets.fromLTRB(24, 14, 24, 24),
  });

  final String title;
  final List<Widget> children;
  final Widget? titleLeading;
  final String? backLabel;
  final Widget? bottom;
  final EdgeInsetsGeometry bodyPadding;

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ColoredBox(
            color: AppColors.surface,
            child: Padding(
              padding: EdgeInsets.fromLTRB(24, topInset + 10, 24, 18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (backLabel case final label?)
                    InkWell(
                      onTap: () => Navigator.maybePop(context),
                      borderRadius: BorderRadius.circular(8),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: 4,
                          horizontal: 2,
                        ),
                        child: Text(
                          '←   $label',
                          style: const TextStyle(
                            fontSize: 12,
                            height: 1.5,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ),
                    )
                  else
                    InkWell(
                      onTap: () => Navigator.maybePop(context),
                      borderRadius: BorderRadius.circular(8),
                      child: const SizedBox(
                        width: 36,
                        height: 32,
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            '‹',
                            style: TextStyle(
                              fontSize: 28,
                              height: 1.1,
                              color: Color(0xFF494454),
                            ),
                          ),
                        ),
                      ),
                    ),
                  const SizedBox(height: 12),
                  if (titleLeading case final leading?)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        leading,
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            title,
                            style: const TextStyle(
                              fontSize: 27,
                              fontWeight: FontWeight.w700,
                              height: 1.4,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                      ],
                    )
                  else
                    Text(
                      title,
                      style: const TextStyle(
                        fontSize: 27,
                        fontWeight: FontWeight.w700,
                        height: 1.4,
                        color: AppColors.textPrimary,
                      ),
                    ),
                ],
              ),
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
      return ColoredBox(
        color: AppColors.background,
        child: Column(
          children: [
            FigmaTabHeader(
              title: '마이페이지',
              trailing: IconButton(
                tooltip: '설정',
                onPressed: settings,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(minWidth: 32, minHeight: 32),
                icon: SvgPicture.asset(
                  'assets/icons/settings_gear.svg',
                  width: 20,
                  height: 20,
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
                  FigmaCard(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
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
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.center,
                                    children: [
                                      Expanded(
                                        child: Text(
                                          me.name,
                                          style: const TextStyle(
                                            fontSize: 21,
                                            fontWeight: FontWeight.w700,
                                            height: 1.5,
                                            color: AppColors.textPrimary,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      InkWell(
                                        key: const Key(
                                          'mypage-edit-profile-tile',
                                        ),
                                        borderRadius: BorderRadius.circular(8),
                                        onTap: () => go(
                                          ProfileEditScreen(
                                            appState: appState,
                                            demoState: demoState,
                                          ),
                                        ),
                                        child: const SizedBox(
                                          width: 44,
                                          child: Text(
                                            '프로필\n수정',
                                            textAlign: TextAlign.right,
                                            style: TextStyle(
                                              fontSize: 12,
                                              height: 1.5,
                                              color: AppColors.accent,
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    _affiliation(me),
                                    style: const TextStyle(
                                      fontSize: 13,
                                      height: 1.5,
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
                              child: _profileAction(
                                '나의 경험치 ${me.personalScore.toStringAsFixed(0)} / 100',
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
                  FigmaCard(
                    onTap: () => go(
                      ProfileAnalysisScreen(
                        demoState: demoState,
                        appState: appState,
                      ),
                    ),
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Row(
                          crossAxisAlignment: CrossAxisAlignment.center,
                          children: [
                            FigmaIconTile(
                              assetPath: 'assets/icons/tile_sparkle.svg',
                              backgroundColor: AppColors.tileLavenderBg,
                              size: 26,
                            ),
                            SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                '자기소개서 분석',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  height: 1.5,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '강점 역할: ${(me.bioAnalysis?.strengthRoles ?? demoState.strengthRoles).isEmpty ? '분석 대기' : (me.bioAnalysis?.strengthRoles ?? demoState.strengthRoles).join(' · ')}',
                          style: const TextStyle(
                            fontSize: 12,
                            height: 1.5,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        Text(
                          '관심 프로젝트: ${(me.bioAnalysis?.interestProjects ?? demoState.interestProjects).isEmpty ? '분석 대기' : (me.bioAnalysis?.interestProjects ?? demoState.interestProjects).join(' · ')}',
                          style: const TextStyle(
                            fontSize: 12,
                            height: 1.5,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        if (me.bioAnalysis?.keywords.isNotEmpty == true)
                          Text(
                            '추출 키워드: ${me.bioAnalysis!.keywords.take(5).join(' · ')}',
                            style: const TextStyle(
                              fontSize: 12,
                              height: 1.5,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        const SizedBox(height: 6),
                        const Text(
                          '분석 결과 보기  ›',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            height: 1.5,
                            color: AppColors.accent,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 15),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      const FigmaIconTile(
                        assetPath: 'assets/icons/tile_brief.svg',
                        backgroundColor: AppColors.tileBlueBg,
                        size: 26,
                      ),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          '진행 중 프로젝트',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            height: 1.5,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                      InkWell(
                        onTap: () => go(progress()),
                        borderRadius: BorderRadius.circular(8),
                        child: const Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 4,
                          ),
                          child: Text(
                            '전체 보기 →',
                            style: TextStyle(
                              fontSize: 12,
                              height: 1.5,
                              color: AppColors.accent,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  FigmaCard(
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
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          team == null
                              ? current?.title ?? '캠퍼스 생활 서비스 만들기'
                              : teamDisplayTitle(team),
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            height: 1.5,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          team == null
                              ? '${current?.stageLabel ?? '기획 단계'} · 팀원 ${current?.memberCount ?? 3}명'
                              : '팀 확정 · 팀원 ${team.members.length}명',
                          style: const TextStyle(
                            fontSize: 12,
                            height: 1.5,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          '팀 채팅  ›',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                            height: 1.5,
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
                      height: 1.5,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  _profileRow(
                    '자기소개서 · 활동 이력',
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
                  _profileRow(
                    '프로젝트 진행 기록 · 팀원 평가',
                    () => go(progress()),
                    leading: const FigmaIconTile(
                      assetPath: 'assets/icons/tile_chart.svg',
                      backgroundColor: AppColors.tileMintBg,
                      size: 30,
                    ),
                  ),
                  const Divider(height: 24, color: AppColors.borderLight),
                  const Text(
                    '연동 기능 관리',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      height: 1.5,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 4),
                  _profileRow(
                    '친구 관리',
                    () => go(FriendsScreen(appState: appState)),
                    count: friendCount,
                  ),
                  _profileRow(
                    '받은 파티 초대',
                    () => go(InvitesScreen(appState: appState)),
                    count: inviteCount,
                  ),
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
                    _profileRow(
                      '관리자 · 학교 인증 심사',
                      () => go(AdminVerificationScreen(appState: appState)),
                      key: const Key('mypage-reviewer-tile'),
                    ),
                    _profileRow(
                      '관리자 · 자격증 심사',
                      () => go(
                        AdminCertReviewScreen(
                          appState: appState,
                          demoState: demoState,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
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

Widget _profileAction(
  String label,
  VoidCallback click, {
  Color backgroundColor = AppColors.lavenderTag,
  Color foregroundColor = AppColors.textSecondary,
}) => Material(
  color: backgroundColor,
  borderRadius: BorderRadius.circular(14.5),
  clipBehavior: Clip.antiAlias,
  child: InkWell(
    onTap: click,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 7),
      child: Center(
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 11,
            height: 1.5,
            color: foregroundColor,
          ),
        ),
      ),
    ),
  ),
);

Widget _profileRow(
  String label,
  VoidCallback onTap, {
  Key? key,
  int count = 0,
  String? description,
  Widget? leading,
}) => InkWell(
  key: key,
  onTap: onTap,
  borderRadius: BorderRadius.circular(10),
  child: Padding(
    padding: const EdgeInsets.symmetric(vertical: 11),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        if (leading != null) ...[leading, const SizedBox(width: 10)],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: const TextStyle(
                  fontSize: 13,
                  height: 1.5,
                  color: AppColors.textPrimary,
                ),
              ),
              if (description != null) ...[
                const SizedBox(height: 2),
                Text(
                  description,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ],
          ),
        ),
        if (count > 0) ...[
          FigmaDarkBadge(label: '$count'),
          const SizedBox(width: 8),
        ],
        const SizedBox(
          width: 20,
          child: Text(
            '→',
            textAlign: TextAlign.right,
            style: TextStyle(
              fontSize: 14,
              height: 1.5,
              color: AppColors.accent,
            ),
          ),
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
      return _MyPageSubPage(
        title: '나의 경험치',
        children: [
          FigmaCard(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text.rich(
                  TextSpan(
                    style: const TextStyle(fontWeight: FontWeight.w700),
                    children: [
                      TextSpan(
                        text: score.toStringAsFixed(0),
                        style: const TextStyle(
                          fontSize: 40,
                          height: 1.25,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const TextSpan(
                        text: ' / 100',
                        style: TextStyle(
                          fontSize: 18,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadii.pill),
                  child: LinearProgressIndicator(
                    value: score / 100,
                    minHeight: 8,
                    color: AppColors.progressFilled,
                    backgroundColor: const Color(0xFFDDDDDD),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  baseNote,
                  style: const TextStyle(
                    fontSize: 12,
                    height: 1.5,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          const Row(
            children: [
              Text(
                '✓ 채웠어요',
                style: TextStyle(fontSize: 12, color: Color(0xFF595959)),
              ),
              SizedBox(width: 14),
              Text(
                '△ 일부 채웠어요',
                style: TextStyle(fontSize: 12, color: Color(0xFF595959)),
              ),
              SizedBox(width: 14),
              Text(
                '○ 아직 없어요',
                style: TextStyle(fontSize: 12, color: Color(0xFF595959)),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (_error case final error?) ...[
            ErrorBanner(message: error, onRetry: _load),
            const SizedBox(height: 12),
          ],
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
          const SizedBox(height: 2),
          const FigmaCard(
            radius: AppRadii.control,
            elevated: false,
            padding: EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Text(
              '프로젝트를 등록하고 팀원 평가를 받을수록 점수가 올라요. △ 항목을 눌러 바로 채울 수 있어요.',
              style: TextStyle(
                fontSize: 12,
                height: 1.5,
                color: Color(0xFF595959),
              ),
            ),
          ),
        ],
      );
    },
  );
}

Widget _scoreRow(
  String name,
  String detail,
  String score,
  int state,
  VoidCallback onTap,
) => Padding(
  padding: const EdgeInsets.only(bottom: 12),
  child: FigmaCard(
    radius: AppRadii.control,
    elevated: false,
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
    onTap: onTap,
    child: Row(
      children: [
        Container(
          width: 28,
          height: 28,
          decoration: BoxDecoration(
            color: state == 2
                ? AppColors.primaryDark
                : const Color(0xFFDDDDDD),
            shape: BoxShape.circle,
          ),
          alignment: Alignment.center,
          child: Text(
            ['○', '△', '✓'][state],
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: state == 2 ? Colors.white : AppColors.textPrimary,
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
                  height: 1.4,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                detail,
                style: const TextStyle(
                  fontSize: 12,
                  height: 1.4,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Text(
          score,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: state == 2 ? AppColors.textPrimary : AppColors.textSecondary,
          ),
        ),
      ],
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
    'bio' =>
      (widget.profile.bio ?? '').trim().isEmpty ? '미작성' : '작성됨',
    'activities' => '활동 기록 공개',
    'certifications' => '보유 자격증 공개',
    'experienceScore' => '${widget.profile.personalScore.toStringAsFixed(0)} / 100',
    _ => null,
  };

  @override
  Widget build(BuildContext context) => _MyPageSubPage(
    title: '프로필 공개 범위',
    bottom: FilledButton(
      onPressed: () {
        final current = widget.demoState.profilePrivacy;
        for (final key in _fields.keys) {
          if (current[key] != _draft[key]) {
            widget.demoState.togglePrivacyField(key);
          }
        }
        Navigator.pop(context);
      },
      child: const Text('저장'),
    ),
    children: [
      const Text(
        '공개로 설정한 정보만 팀원이 내 프로필에서 볼 수 있어요.',
        style: TextStyle(
          fontSize: 13,
          height: 1.5,
          color: AppColors.textSecondary,
        ),
      ),
      const Padding(
        padding: EdgeInsets.only(top: 14, bottom: 8),
        child: Text(
          '항상 공개',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
        ),
      ),
      FigmaCard(
        radius: AppRadii.control,
        elevated: false,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    '학교',
                    style: TextStyle(
                      fontSize: 15,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 1),
                  Text(
                    _schoolLabel(widget.profile.school),
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textMuted,
                    ),
                  ),
                ],
              ),
            ),
            const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.lock_outline, size: 14, color: AppColors.textMuted),
                SizedBox(width: 4),
                Text(
                  '항상 공개',
                  style: TextStyle(fontSize: 12, color: AppColors.textMuted),
                ),
              ],
            ),
          ],
        ),
      ),
      const Padding(
        padding: EdgeInsets.only(top: 16, bottom: 8),
        child: Text(
          '공개 여부 선택',
          style: TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
        ),
      ),
      for (final entry in _fields.entries)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: FigmaCard(
            radius: AppRadii.control,
            elevated: false,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        entry.value,
                        style: const TextStyle(
                          fontSize: 15,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      if (_fieldPreview(entry.key) case final preview?) ...[
                        const SizedBox(height: 1),
                        Text(
                          preview,
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textMuted,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                Switch(
                  value: _draft[entry.key] ?? false,
                  activeTrackColor: AppColors.primaryDark,
                  inactiveTrackColor: const Color(0xFFDDDDDD),
                  onChanged: (checked) =>
                      setState(() => _draft[entry.key] = checked),
                ),
              ],
            ),
          ),
        ),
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

  Widget _removableTag(String label, VoidCallback onRemove) => Material(
    color: AppColors.surface,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadii.control),
      side: const BorderSide(color: AppColors.border),
    ),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onRemove,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(width: 6),
            const Text(
              '×',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
          ],
        ),
      ),
    ),
  );

  Widget _addTagPill(VoidCallback onTap) => Material(
    color: AppColors.lavenderTag,
    borderRadius: BorderRadius.circular(14),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: const Padding(
        padding: EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        child: Text(
          '추가 +',
          style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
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
      bottom: FilledButton(
        key: const Key('bio-analysis-save-button'),
        onPressed: _saving || _analyzing ? null : _save,
        child: Text(_saving ? '저장 중…' : '저장하기'),
      ),
      children: [
        const Text(
          '자기소개서 · 활동 이력 · 자격증 · 팀원 평가를 분석한 결과예요.\n잘못된 태그는 지우고, 빠진 태그는 직접 추가할 수 있어요.',
          style: TextStyle(
            fontSize: 13,
            height: 1.5,
            color: AppColors.textSecondary,
          ),
        ),
        if (hasBio && widget.appState.isAuthenticated) ...[
          const SizedBox(height: 12),
          OutlinedButton(
            key: const Key('bio-analysis-reanalyze-button'),
            onPressed: _analyzing || _saving ? null : _reanalyze,
            child: Text(_analyzing ? 'AI 분석 중…' : 'AI로 자기소개서 다시 분석하기'),
          ),
        ],
        if (_error case final error?) ...[
          const SizedBox(height: 12),
          ErrorBanner(message: error),
        ],
        for (final entry in _groups.entries) ...[
          const SizedBox(height: 14),
          Text(
            entry.key,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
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
        if (keywords.isNotEmpty) ...[
          const SizedBox(height: 14),
          const Text(
            '추출된 매칭 키워드',
            style: TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final word in keywords) FigmaTagPill(label: '#$word'),
            ],
          ),
        ],
        const SizedBox(height: 14),
        FigmaCard(
          radius: AppRadii.control,
          elevated: false,
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                '분석에 쓰인 정보',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                sources.join(' · '),
                style: const TextStyle(
                  fontSize: 13,
                  color: AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        const Text(
          'AI 분석 결과는 팀원 추천에만 쓰이고, 다른 사용자에게 그대로 공개되지 않아요.',
          style: TextStyle(
            fontSize: 12,
            height: 1.5,
            color: AppColors.textSecondary,
          ),
        ),
      ],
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
    final next = await showFigmaBottomSheet<String>(
      context: context,
      title: '학교·학과 설정',
      subtitle: '학교를 먼저 선택한 뒤 학과를 입력해 주세요.',
      builder: (_) => _SchoolPicker(
        current: _school,
        catalogSchools: [
          for (final u
              in widget.demoState?.universities ?? const <UniversityCampus>[])
            u.key,
        ],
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

  Widget _fieldLabel(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(
      text,
      style: const TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w700,
        color: AppColors.textPrimary,
      ),
    ),
  );

  Widget _radioCard({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: FigmaCard(
      onTap: onTap,
      elevated: false,
      radius: selected ? AppRadii.badge : AppRadii.control,
      color: selected ? const Color(0xFFEDEDED) : AppColors.surface,
      borderColor: selected ? const Color(0xFF696969) : AppColors.border,
      padding: const EdgeInsets.all(14),
      child: Text(
        '${selected ? '●' : '○'}   $label',
        style: TextStyle(
          fontSize: 16,
          fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
          color: AppColors.textPrimary,
        ),
      ),
    ),
  );

  String _gradeLabel(int grade) => switch (grade) {
    5 => '5학년 이상',
    6 => '대학원생',
    _ => '$grade학년',
  };

  @override
  Widget build(BuildContext context) => Form(
    key: _form,
    child: _MyPageSubPage(
      title: '프로필·학적 정보 수정',
      bottom: FilledButton(
        onPressed: _busy ? null : _save,
        child: Text(_busy ? '저장 중…' : '저장'),
      ),
      children: [
        _fieldLabel('닉네임'),
        TextFormField(
          controller: _name,
          maxLength: 100,
          onChanged: (_) => setState(() {}),
          decoration: const InputDecoration(
            hintText: '닉네임을 입력해 주세요',
            counterText: '',
          ),
          validator: (value) => value!.trim().isEmpty ? '닉네임을 입력해 주세요.' : null,
        ),
        if (_name.text.trim().isNotEmpty) ...[
          const SizedBox(height: 8),
          const Text(
            '✓ 사용할 수 있는 닉네임이에요',
            style: TextStyle(fontSize: 12, color: AppColors.textPrimary),
          ),
        ],
        const SizedBox(height: 10),
        const Text(
          '학교·학과를 누르면 검색해서 변경할 수 있어요.',
          style: TextStyle(fontSize: 12, color: Color(0xFF595959)),
        ),
        const SizedBox(height: 14),
        _fieldLabel('학교 · 캠퍼스'),
        FigmaCard(
          onTap: _chooseSchool,
          radius: AppRadii.control,
          elevated: false,
          padding: const EdgeInsets.all(14),
          child: Text(
            _schoolLabel(_school),
            style: const TextStyle(
              fontSize: 16,
              color: AppColors.textPrimary,
            ),
          ),
        ),
        const SizedBox(height: 14),
        _fieldLabel('학과'),
        TextFormField(
          controller: _department,
          maxLength: 100,
          decoration: const InputDecoration(
            hintText: '학과 · 학부 · 전공',
            counterText: '',
          ),
          validator: (value) =>
              _school != widget.appState.me?.school && value!.trim().isEmpty
              ? '학과를 입력해 주세요.'
              : null,
        ),
        const SizedBox(height: 14),
        _fieldLabel('학년'),
        for (final grade in {
          ...List.generate(6, (index) => index + 1),
          ?_grade,
        })
          _radioCard(
            label: _gradeLabel(grade),
            selected: _grade == grade,
            onTap: () => setState(() => _grade = grade),
          ),
        const SizedBox(height: 6),
        _fieldLabel('학적 상태'),
        for (final entry in _academicStatusLabels.entries)
          _radioCard(
            label: entry.value,
            selected: _academic == entry.key,
            onTap: () => setState(() => _academic = entry.key),
          ),
        const SizedBox(height: 6),
        _fieldLabel('전문 분야'),
        FigmaCard(
          onTap: _chooseRole,
          radius: AppRadii.control,
          elevated: false,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  _role ?? '전문 분야를 선택해 주세요.',
                  style: TextStyle(
                    fontSize: 15,
                    color: _role == null
                        ? AppColors.placeholder
                        : AppColors.textPrimary,
                  ),
                ),
              ),
              const Text(
                '›',
                style: TextStyle(fontSize: 18, color: AppColors.accent),
              ),
            ],
          ),
        ),
        if (widget.demoState case final demo?) ...[
          const SizedBox(height: 12),
          FigmaCard(
            onTap: () => openSection<void>(
              context,
              _ProfileAccount(app: widget.appState, demo: demo),
            ),
            radius: AppRadii.control,
            elevated: false,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            child: const Row(
              children: [
                Expanded(
                  child: Text(
                    '계정 정보',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
                Text(
                  '›',
                  style: TextStyle(fontSize: 18, color: AppColors.accent),
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 14),
        const Text(
          '학교를 변경하면 재인증이 필요해요. 승인 전까지는 이전 정보가 보여요.',
          style: TextStyle(
            fontSize: 12,
            height: 1.5,
            color: AppColors.textPrimary,
          ),
        ),
        if (_error case final error?) ...[
          const SizedBox(height: 12),
          ErrorBanner(message: error),
        ],
      ],
    ),
  );
}

class _SchoolPicker extends StatefulWidget {
  const _SchoolPicker({required this.current, this.catalogSchools = const []});
  final String? current;
  final List<String> catalogSchools;
  @override
  State<_SchoolPicker> createState() => _SchoolPickerState();
}

class _SchoolPickerState extends State<_SchoolPicker> {
  String _query = '';
  String? _selected;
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          decoration: const InputDecoration(hintText: '학교 이름을 검색해 주세요'),
          onChanged: (value) => setState(() {
            _query = value.trim().toLowerCase();
            _selected = null;
          }),
        ),
        const SizedBox(height: 8),
        for (final school in filtered)
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: Text(_schoolLabel(school)),
            trailing: Icon(
              _selected == school
                  ? Icons.radio_button_checked
                  : Icons.radio_button_off,
              color: _selected == school
                  ? AppColors.primary
                  : AppColors.textMuted,
            ),
            onTap: () => setState(() => _selected = school),
          ),
        if (_selected case final selected?) ...[
          const SizedBox(height: 8),
          sectionBlock('소속 선택 완료', _schoolLabel(selected)),
          const SizedBox(height: 8),
          FilledButton(
            onPressed: () => Navigator.pop(context, selected),
            child: const Text('이 정보로 계속'),
          ),
        ],
      ],
    );
  }
}

class _ProfileAccount extends StatelessWidget {
  const _ProfileAccount({required this.app, required this.demo});
  final AppState app;
  final DemoUiState demo;
  @override
  Widget build(BuildContext context) => _MyPageSubPage(
    title: '계정 정보',
    bottom: FilledButton(
      onPressed: () => Navigator.popUntil(context, (route) => route.isFirst),
      child: const Text('마이페이지로'),
    ),
    children: [
      FigmaCard(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              '로그인 이메일',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              app.me?.email ?? '—',
              style: const TextStyle(
                fontSize: 13,
                color: AppColors.textPrimary,
              ),
            ),
          ],
        ),
      ),
      const SizedBox(height: 14),
      OutlinedButton(
        onPressed: () => openSection<void>(
          context,
          SettingsDetailScreen(
            title: '비밀번호 변경',
            appState: app,
            demoState: demo,
          ),
        ),
        child: const Text('비밀번호 변경'),
      ),
      const SizedBox(height: 14),
      OutlinedButton(
        onPressed: () => openSection<void>(
          context,
          _MyPageSubPage(
            title: '알림·공개 범위 설정',
            children: [
              const FigmaCard(
                padding: EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '알림 설정',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                    SizedBox(height: 6),
                    Text(
                      '매칭·프로젝트 알림은 선택 항목이에요.',
                      style: TextStyle(
                        fontSize: 13,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              OutlinedButton(
                onPressed: () => openSection<void>(
                  context,
                  SettingsDetailScreen(
                    title: '알림 설정',
                    appState: app,
                    demoState: demo,
                  ),
                ),
                child: const Text('알림 설정'),
              ),
              if (app.me case final profile?) ...[
                const SizedBox(height: 12),
                OutlinedButton(
                  onPressed: () => openSection<void>(
                    context,
                    ProfilePrivacyScreen(demoState: demo, profile: profile),
                  ),
                  child: const Text('공개 범위'),
                ),
              ],
            ],
          ),
        ),
        child: const Text('알림·공개 범위 설정'),
      ),
      const SizedBox(height: 14),
      const Text(
        '닉네임과 학적 정보는 프로필 수정에서 관리해요.',
        style: TextStyle(fontSize: 12, color: AppColors.textPrimary),
      ),
    ],
  );
}

class _PrimaryRoleEditor extends StatefulWidget {
  const _PrimaryRoleEditor({required this.current});
  final String? current;
  @override
  State<_PrimaryRoleEditor> createState() => _PrimaryRoleEditorState();
}

class _PrimaryRoleEditorState extends State<_PrimaryRoleEditor> {
  late String? _role = widget.current;
  @override
  Widget build(BuildContext context) => _MyPageSubPage(
    title: '전문 분야 편집',
    bottom: FilledButton(
      onPressed: _role == null ? null : () => Navigator.pop(context, _role),
      child: const Text('저장'),
    ),
    children: [
      const Text(
        '대표 전문 분야 키워드 · 1개 선택',
        style: TextStyle(fontSize: 13, color: AppColors.textPrimary),
      ),
      const SizedBox(height: 14),
      for (final role in AppConfig.primaryRoles)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: FigmaCard(
            onTap: () => setState(() => _role = role),
            radius: AppRadii.control,
            elevated: false,
            color: role == _role ? AppColors.primarySoft : AppColors.surface,
            borderColor: role == _role ? AppColors.primary : AppColors.border,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    role,
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: role == _role
                          ? FontWeight.w700
                          : FontWeight.w400,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
                Icon(
                  role == _role
                      ? Icons.radio_button_checked
                      : Icons.radio_button_off,
                  size: 18,
                  color: role == _role
                      ? AppColors.primary
                      : AppColors.textMuted,
                ),
              ],
            ),
          ),
        ),
      const SizedBox(height: 4),
      const Text(
        '역할별 상세 업무를 확인하고 선택하세요.',
        style: TextStyle(fontSize: 11, color: AppColors.textSecondary),
      ),
    ],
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
  late String _school =
      widget.initialSchool ??
      (AppConfig.serverSchools.contains(widget.appState.me?.school)
          ? widget.appState.me!.school!
          : AppConfig.serverSchools.first);
  PickedFileData? _file;
  bool _busy = false;
  String? _error;
  String? _notice;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      await widget.appState.loadSchoolVerifications();
    } on ApiException catch (error) {
      if (mounted) setState(() => _error = error.message);
    }
  }

  Future<void> _attach() async {
    final method = await showFigmaBottomSheet<String>(
      context: context,
      title: '사진 선택',
      subtitle: '학생증이나 합격증을 가져올 방법을 골라 주세요.',
      builder: (context) => Column(
        children: [
          for (final label in ['사진 보관함', '사진 촬영', '파일 선택'])
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(label),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.pop(context, label),
            ),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('취소'),
          ),
        ],
      ),
    );
    if (!mounted || method == null) return;
    final file = await showFigmaBottomSheet<PickedFileData>(
      context: context,
      title: method,
      builder: (context) => SizedBox(
        width: double.infinity,
        child: FilledButton(
          onPressed: () async {
            final selected = await pickLocalFile(
              accept: method == '파일 선택' ? 'image/*,.pdf' : 'image/*',
            );
            if (context.mounted && selected != null) {
              Navigator.pop(context, selected);
            }
          },
          child: Text(method == '사진 촬영' ? '촬영한 사진 선택' : '자료 선택'),
        ),
      ),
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

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.appState,
    builder: (context, _) {
      final file = _file;
      final requests = widget.appState.schoolVerifications;
      final titleText = widget.affiliationChange
          ? (file == null ? '변경한 학교·학과를\n인증해 주세요' : '인증 자료 첨부 완료')
          : (file == null ? '학교 인증을 진행해 주세요' : '인증 자료 첨부 완료');
      return _MyPageSubPage(
        title: titleText,
        backLabel: widget.affiliationChange ? '학교·학과 변경' : '마이페이지',
        bodyPadding: const EdgeInsets.fromLTRB(24, 20, 24, 24),
        bottom: file == null
            ? OutlinedButton(
                onPressed: null,
                style: OutlinedButton.styleFrom(
                  disabledForegroundColor: AppColors.placeholder,
                  backgroundColor: AppColors.surface,
                  side: const BorderSide(color: AppColors.border),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppRadii.control),
                  ),
                ),
                child: const Text('사진이나 파일을 첨부해 주세요'),
              )
            : FilledButton(
                onPressed: _busy ? null : _submit,
                child: Text(
                  _busy
                      ? '요청 중…'
                      : widget.affiliationChange
                      ? '인증 요청하고 저장'
                      : '인증 요청하기',
                ),
              ),
        children: [
          FigmaCard(
            padding: const EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  file == null ? '학생증 또는 합격증' : '첨부 완료',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  file == null
                      ? '민감한 개인정보는 가린 뒤 업로드해 주세요.'
                      : '${file.name} · 선택한 자료 1개',
                  style: const TextStyle(
                    fontSize: 12,
                    height: 1.5,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 14),
                if (file == null)
                  OutlinedButton(
                    onPressed: _attach,
                    child: const Text('사진 선택'),
                  )
                else
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: _busy
                              ? null
                              : () => setState(() => _file = null),
                          child: const Text('첨부 삭제'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton(
                          onPressed: _busy ? null : _attach,
                          child: const Text('다른 자료 선택'),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          FigmaCard(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '인증 안내',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  widget.affiliationChange
                      ? '학교·학과가 바뀌면 다시 인증해야 해요.\n승인 전까지는 이전 정보가 프로필에 보여요.'
                      : '운영자가 인증 자료를 확인해요. 심사 상태는 신청 이력에서 볼 수 있어요.',
                  style: const TextStyle(
                    fontSize: 13,
                    height: 1.55,
                    color: AppColors.textSecondary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Text(
            file == null ? '선택한 파일 없음' : '선택한 파일: ${file.name}',
            style: const TextStyle(
              fontSize: 12,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 14),
          DropdownButtonFormField<String>(
            initialValue: _school,
            decoration: const InputDecoration(labelText: '학교'),
            items: [
              ...{...AppConfig.serverSchools, _school}.map(
                (school) => DropdownMenuItem(
                  value: school,
                  child: Text(_schoolLabel(school)),
                ),
              ),
            ],
            onChanged: widget.affiliationChange || _busy
                ? null
                : (value) {
                    if (value != null) setState(() => _school = value);
                  },
          ),
          if (_error case final error?) ...[
            const SizedBox(height: 12),
            ErrorBanner(message: error),
          ],
          if (_notice case final notice?) ...[
            const SizedBox(height: 12),
            FigmaMutedBox(
              child: Text(
                notice,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppColors.accent,
                ),
              ),
            ),
          ],
          if (!widget.affiliationChange) ...[
            const SizedBox(height: 18),
            const Text(
              '신청 이력',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            if (requests.isEmpty)
              const Text(
                '학교 인증 이력이 없어요.',
                style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
              ),
            for (final request in requests)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: FigmaCard(
                  radius: AppRadii.control,
                  elevated: false,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 12,
                  ),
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
                                color: AppColors.textPrimary,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              [
                                '${formatDateTime(request.requestedAt)} · ${statusLabel(request.status)}',
                                ?request.reviewNote,
                              ].join('\n'),
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: '증빙 내려받기',
                        icon: const Icon(
                          Icons.download_outlined,
                          color: AppColors.accent,
                        ),
                        onPressed: () async {
                          try {
                            final bytes = await widget.appState
                                .downloadEvidence(request.verificationId);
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

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([widget.appState, widget.demoState]),
    builder: (context, _) {
      final app = widget.appState;
      final demo = widget.demoState;
      final totalActivities =
          app.portfolioItems.length + demo.activityRecords.length;
      return _MyPageSubPage(
        title: '자기소개서・활동 이력',
        titleLeading: const FigmaIconTile(
          assetPath: 'assets/icons/tile_doc_blue.svg',
          backgroundColor: AppColors.tileBlueBg,
          size: 30,
        ),
        bottom: FilledButton(
          onPressed: _saving ? null : _save,
          child: Text(_saving ? '저장 중…' : '저장'),
        ),
        children: [
          const Text(
            '저장하면 AI가 강점 역할·관심 프로젝트·매칭 키워드를 자동 분석해요.',
            style: TextStyle(
              fontSize: 13,
              height: 1.5,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            '자기소개글',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 10),
          FigmaCard(
            padding: const EdgeInsets.all(14),
            child: TextField(
              controller: _bio,
              maxLength: 3000,
              minLines: 4,
              maxLines: 10,
              style: const TextStyle(
                fontSize: 16,
                height: 1.5,
                color: AppColors.textPrimary,
              ),
              decoration: const InputDecoration(
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                filled: false,
                contentPadding: EdgeInsets.zero,
                hintText: '프로젝트에서 하고 싶은 일과 강점을 알려 주세요.',
              ),
            ),
          ),
          const SizedBox(height: 14),
          FigmaCard(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '전문 분야',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  app.me?.primaryRole ?? '전문 분야를 선택해 주세요.',
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          OutlinedButton(
            onPressed: _editRole,
            child: const Text('전문 분야 키워드 편집'),
          ),
          const SizedBox(height: 14),
          FigmaCard(
            onTap: () => openSection<void>(
              context,
              _ActivitiesScreen(app: app, demo: demo),
            ),
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  '활동 이력  ›',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  '등록한 활동 $totalActivities개 · 눌러서 추가·관리',
                  style: const TextStyle(
                    fontSize: 13,
                    color: AppColors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            '공개할 정보만 작성해 주세요.',
            style: TextStyle(fontSize: 12, color: AppColors.textPrimary),
          ),
          if (_error case final error?) ...[
            const SizedBox(height: 12),
            ErrorBanner(message: error),
          ],
        ],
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
      final items = widget.app.portfolioItems;
      final examples = widget.demo.activityRecords;
      return _MyPageSubPage(
        title: '활동 이력',
        bottom: FilledButton(
          onPressed: _add,
          child: const Text('+ 활동 이력 추가하기'),
        ),
        children: [
          Text(
            _recent == null
                ? '프로젝트, 공모전, 대외활동을 하나씩 추가해요.'
                : '활동 이력이 등록되었어요.',
            style: const TextStyle(
              fontSize: 13,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            '등록한 활동 ${items.length + examples.length}개',
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 12),
          if (_loading) const LinearProgressIndicator(),
          if (_error case final error?) ...[
            ErrorBanner(message: error, onRetry: _load),
            const SizedBox(height: 12),
          ],
          for (final item in items)
            _activityCard(
              _activityDetails(item)['활동 종류'] ?? '활동',
              item.title,
              [
                _activityDetails(item)['기간'],
                _activityDetails(item)['맡은 역할'],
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
        ],
      );
    },
  );
}

Widget _activityCard(
  String kind,
  String name,
  String detail,
  VoidCallback onTap, {
  bool recent = false,
}) => Padding(
  padding: const EdgeInsets.only(bottom: 14),
  child: FigmaCard(
    onTap: onTap,
    padding: const EdgeInsets.all(14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 6,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(
                color: AppColors.lavenderTag,
                borderRadius: BorderRadius.circular(10.5),
              ),
              child: Text(
                kind,
                style: const TextStyle(
                  fontSize: 11,
                  color: Color(0xFF595959),
                ),
              ),
            ),
            if (recent)
              const FigmaTagPill(
                label: '방금 추가',
                selected: true,
                filledPrimary: true,
              ),
          ],
        ),
        const SizedBox(height: 6),
        Text(
          name,
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
        ),
        if (detail.isNotEmpty) ...[
          const SizedBox(height: 6),
          Text(
            detail,
            style: const TextStyle(
              fontSize: 12,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      ],
    ),
  ),
);

List<Widget> _activityContent(
  String title,
  Map<String, String> details, {
  String? source,
}) => [
  if (details['활동 종류'] case final kind?)
    Align(
      alignment: Alignment.centerLeft,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
        decoration: BoxDecoration(
          color: AppColors.lavenderTag,
          borderRadius: BorderRadius.circular(10.5),
        ),
        child: Text(
          kind,
          style: const TextStyle(fontSize: 11, color: Color(0xFF595959)),
        ),
      ),
    ),
  const SizedBox(height: 10),
  Text(
    title,
    style: const TextStyle(
      fontSize: 20,
      fontWeight: FontWeight.w700,
      color: AppColors.textPrimary,
    ),
  ),
  const SizedBox(height: 14),
  if (details['설명'] case final description? when description.isNotEmpty)
    FigmaCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '어떤 활동이었나요?',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            description,
            style: const TextStyle(
              fontSize: 13,
              height: 1.5,
              color: AppColors.textPrimary,
            ),
          ),
        ],
      ),
    ),
  for (final name in _activityFields.skip(1))
    if (details[name] case final value? when value.isNotEmpty)
      Padding(
        padding: const EdgeInsets.only(top: 12),
        child: FigmaCard(
          radius: AppRadii.control,
          elevated: false,
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                name,
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                value,
                style: const TextStyle(
                  fontSize: 14,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
        ),
      ),
  if (source != null && source.isNotEmpty) ...[
    const SizedBox(height: 12),
    FigmaCard(
      radius: AppRadii.control,
      elevated: false,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            '포트폴리오 링크',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 4),
          SelectableText(source),
        ],
      ),
    ),
  ],
];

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
        bottom: Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: () async {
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
                child: const Text('삭제'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: FilledButton(
                onPressed: () => openSection<PortfolioItem>(
                  context,
                  _ActivityEditor(app: app, existing: item),
                ),
                child: const Text('수정하기'),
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

  Widget _label(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(
      text,
      style: const TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w700,
        color: AppColors.textPrimary,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => Form(
    key: _form,
    child: _MyPageSubPage(
      title: widget.existing == null ? '활동 이력 추가' : '활동 이력 수정',
      bottom: FilledButton(
        onPressed: _saving ? null : _save,
        child: Text(
          _saving
              ? '저장 중…'
              : widget.existing == null
              ? '등록하기'
              : '수정하기',
        ),
      ),
      children: [
        _label('활동 종류'),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final kind in _activityKinds)
              FigmaTagPill(
                label: kind,
                selected: _kind == kind,
                onTap: () => setState(() => _kind = kind),
              ),
          ],
        ),
        const SizedBox(height: 14),
        _label('활동명'),
        TextFormField(
          controller: _title,
          maxLength: 120,
          decoration: const InputDecoration(
            hintText: '활동명을 입력해 주세요',
            counterText: '',
          ),
          validator: (value) => value!.trim().isEmpty ? '활동명을 입력해 주세요.' : null,
        ),
        const SizedBox(height: 14),
        for (final entry in _inputs.entries) ...[
          _label(entry.key == '결과 · 성과' ? '결과 · 성과 (선택)' : entry.key),
          TextFormField(
            controller: entry.value,
            decoration: InputDecoration(
              hintText: entry.key == '기간' ? '2025.09 ~ 2025.11' : null,
            ),
          ),
          const SizedBox(height: 14),
        ],
        _label('활동 설명'),
        TextField(
          controller: _description,
          minLines: 3,
          maxLines: 6,
          decoration: const InputDecoration(hintText: '어떤 활동이었는지 적어 주세요.'),
        ),
        const SizedBox(height: 14),
        _label('포트폴리오 링크 (선택)'),
        TextField(
          controller: _source,
          maxLength: 500,
          decoration: const InputDecoration(
            hintText: 'https://',
            counterText: '',
          ),
        ),
        if (_error case final error?) ...[
          const SizedBox(height: 12),
          ErrorBanner(message: error),
        ],
      ],
    ),
  );
}

final _ratedTeams = Expando<Set<String>>();
final _localRatings =
    Expando<Map<String, Map<String, (int, Set<String>, String)>>>();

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

class _ProjectProgressScreenState extends State<ProjectProgressScreen> {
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
        return _MyPageSubPage(
          title: '프로젝트 진행 기록',
          children: [
            Text(
              '참여 프로젝트 ${projects.length + teams.length} · 완료 프로젝트 ${completed.length}',
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              '진행 중',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 10),
            for (final project in projects.where(
              (project) => !project.isCompleted,
            ))
              _progressCard(
                project.title,
                '현재 ${project.memberCount}명 참여 중 · ${project.stageLabel}',
                '팀원 평가는 프로젝트가 끝나면 열려요.',
              ),
            for (final team in teams)
              _progressCard(
                teamDisplayTitle(team),
                '현재 ${team.members.length}명 참여 중 · 팀 확정',
                rated.contains(team.teamId) ? '✓ 팀원 평가 완료' : '팀원 평가하기',
                openRating: rated.contains(team.teamId)
                    ? null
                    : () async {
                        await openSection<void>(
                          context,
                          TeamEvaluationScreen(
                            appState: appState,
                            demoState: demoState,
                            team: team,
                          ),
                        );
                        if (mounted) setState(() {});
                      },
                openTeam: () => openSection<void>(
                  context,
                  TeamDetailScreen(
                    appState: appState,
                    teamId: team.teamId,
                    demoState: demoState,
                  ),
                ),
              ),
            const SizedBox(height: 4),
            const Text(
              '완료',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: AppColors.textSecondary,
              ),
            ),
            const SizedBox(height: 10),
            for (final project in completed)
              _progressCard(
                project.title,
                '팀원 ${project.memberCount}명 · ${project.stageLabel}',
                project.evaluationDone ? '✓ 팀원 평가 완료' : '팀원 평가하기',
                openRating: project.evaluationDone
                    ? null
                    : () => openSection<void>(
                        context,
                        TeamEvaluationScreen(
                          appState: appState,
                          demoState: demoState,
                          project: project,
                        ),
                      ),
              ),
          ],
        );
      },
    );
  }
}

Widget _progressCard(
  String title,
  String summary,
  String action, {
  VoidCallback? openRating,
  VoidCallback? openTeam,
}) => Padding(
  padding: const EdgeInsets.only(bottom: 14),
  child: FigmaCard(
    onTap: openTeam,
    padding: const EdgeInsets.all(14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          title,
          style: const TextStyle(
            fontSize: 14,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          summary,
          style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
        ),
        const SizedBox(height: 8),
        if (openRating != null)
          FilledButton(
            onPressed: openRating,
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(44),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadii.button),
              ),
              textStyle: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
              ),
            ),
            child: Text(action),
          )
        else
          Text(
            action,
            style: const TextStyle(fontSize: 12, color: AppColors.textMuted),
          ),
      ],
    ),
  ),
);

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
              () => _error =
                  '${member.name}에게 남긴 태그와 코멘트를 합쳐 500자 이하로 입력해 주세요.',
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

  Widget _memberCard(_EvaluationDraft member) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: FigmaCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  color: AppColors.avatarBg,
                  borderRadius: BorderRadius.circular(AppRadii.avatar),
                ),
                alignment: Alignment.center,
                child: Text(
                  member.name.characters.firstOrNull ?? '?',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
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
                        color: AppColors.textPrimary,
                      ),
                    ),
                    Text(
                      member.role,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
              if (member.saved)
                const FigmaTagPill(
                  label: '제출 완료',
                  selected: true,
                  filledPrimary: true,
                ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              for (var score = 1; score <= 5; score++)
                IconButton(
                  tooltip: '$score점',
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: 30,
                    minHeight: 34,
                  ),
                  onPressed: _busy || _loading || member.saved
                      ? null
                      : () => setState(() => member.score = score),
                  icon: Icon(
                    member.score >= score ? Icons.star : Icons.star_border,
                    size: 24,
                    color: AppColors.textPrimary,
                  ),
                ),
              const SizedBox(width: 6),
              Text(
                member.score.toStringAsFixed(1),
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final tag in _tags)
                FigmaTagPill(
                  label: tag,
                  selected: member.tags.contains(tag),
                  onTap: _busy || _loading || member.saved
                      ? null
                      : () => setState(() {
                          if (!member.tags.remove(tag)) member.tags.add(tag);
                        }),
                ),
            ],
          ),
          if (!member.saved) ...[
            const SizedBox(height: 10),
            const Text(
              '코멘트 (선택)',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: Color(0xFF595959),
              ),
            ),
            const SizedBox(height: 6),
            TextFormField(
              initialValue: member.comment,
              enabled: !_busy && !_loading,
              maxLength: 400,
              minLines: 2,
              maxLines: 4,
              onChanged: (value) => member.comment = value,
              decoration: const InputDecoration(
                filled: true,
                fillColor: AppColors.surface,
                hintText: '팀원에게 남기고 싶은 말을 적어 주세요.',
                counterText: '',
              ),
            ),
          ],
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final completed =
        _members.isNotEmpty && _members.every((member) => member.saved);
    return PopScope(
      canPop: !_busy,
      child: _MyPageSubPage(
        title: '팀원 평가',
        bottom: FilledButton(
          onPressed: completed
              ? () => Navigator.pop(context)
              : _loading ||
                    _busy ||
                    _members.isEmpty ||
                    _members.any((member) => member.score == 0)
              ? null
              : _submit,
          child: Text(
            completed
                ? '평가 완료 · 돌아가기'
                : _busy
                ? '제출 중…'
                : '평가 제출하기',
          ),
        ),
        children: [
          Text(
            widget.project?.title ?? teamDisplayTitle(widget.team!),
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            '평가는 익명으로 반영되고, 팀원 모두 제출한 뒤 한꺼번에 공개돼요.',
            style: TextStyle(
              fontSize: 12,
              height: 1.5,
              color: AppColors.textSecondary,
            ),
          ),
          const SizedBox(height: 12),
          if (_error case final error?) ...[
            ErrorBanner(message: error, onRetry: _load),
            const SizedBox(height: 10),
          ],
          if (_loading) const LinearProgressIndicator(),
          if (!_loading && _members.isEmpty)
            const Text(
              '평가할 팀원이 없어요.',
              style: TextStyle(fontSize: 13, color: AppColors.textSecondary),
            ),
          for (final member in _members) _memberCard(member),
        ],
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

  Future<void> _review(SchoolVerificationItem item, String status) async {
    String? reason;
    if (status == 'REJECTED') {
      reason = await showDialog<String>(
        context: context,
        builder: (_) => const _TextPrompt(
          title: '반려 사유 입력',
          label: '반려 사유',
          confirm: '반려 확정',
        ),
      );
      if (!mounted || reason == null) return;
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
        note: reason,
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
