import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/services.dart';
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
      return Column(
        children: [
          FigmaTabHeader(
            title: '마이페이지',
            trailing: SizedBox(
              height: 32,
              child: IconButton(
                tooltip: '설정',
                onPressed: settings,
                icon: const Icon(Icons.settings_outlined, size: 21),
              ),
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
              children: [
                FigmaCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          CircleAvatar(
                            radius: 25,
                            backgroundColor: AppColors.avatarBg,
                            foregroundColor: AppColors.textPrimary,
                            child: Text(me.name.characters.firstOrNull ?? '나'),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: sectionTitle(me.name, size: 19),
                                    ),
                                    TextButton(
                                      key: const Key(
                                        'mypage-edit-profile-tile',
                                      ),
                                      style: TextButton.styleFrom(
                                        padding: EdgeInsets.zero,
                                        minimumSize: const Size(48, 32),
                                      ),
                                      onPressed: () => go(
                                        ProfileEditScreen(
                                          appState: appState,
                                          demoState: demoState,
                                        ),
                                      ),
                                      child: sectionNote('수정 →', size: 12),
                                    ),
                                  ],
                                ),
                                sectionNote(_affiliation(me), size: 12),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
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
                const SizedBox(height: 14),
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
                      sectionTitle('자기소개서 분석', size: 16),
                      const SizedBox(height: 7),
                      sectionNote(
                        '강점 역할: ${(me.bioAnalysis?.strengthRoles ?? demoState.strengthRoles).isEmpty ? '분석 대기' : (me.bioAnalysis?.strengthRoles ?? demoState.strengthRoles).join(' · ')}',
                        size: 12,
                      ),
                      sectionNote(
                        '관심 프로젝트: ${(me.bioAnalysis?.interestProjects ?? demoState.interestProjects).isEmpty ? '분석 대기' : (me.bioAnalysis?.interestProjects ?? demoState.interestProjects).join(' · ')}',
                        size: 12,
                      ),
                      if (me.bioAnalysis?.keywords.isNotEmpty == true)
                        sectionNote(
                          '추출 키워드: ${me.bioAnalysis!.keywords.take(5).join(' · ')}',
                          size: 12,
                        ),
                      const SizedBox(height: 6),
                      sectionTitle('분석 결과 확인 · 수정 →', size: 13),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(child: sectionTitle('진행 중 프로젝트', size: 16)),
                    TextButton(
                      onPressed: () => go(progress()),
                      child: sectionNote('전체 보기 →', size: 12),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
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
                      sectionTitle(
                        team == null
                            ? current?.title ?? '캠퍼스 생활 서비스 만들기'
                            : teamDisplayTitle(team),
                        size: 16,
                      ),
                      const SizedBox(height: 7),
                      sectionNote(
                        team == null
                            ? '현재 ${current?.memberCount ?? 3}명 참여 중 · ${current?.stageLabel ?? '기획 단계'}'
                            : '현재 ${team.members.length}명 참여 중 · 팀 확정',
                        size: 12,
                      ),
                      const SizedBox(height: 6),
                      sectionTitle('팀 채팅 열기 →', size: 13),
                    ],
                  ),
                ),
                const SizedBox(height: 15),
                sectionTitle('나의 기록과 관리', size: 16),
                const SizedBox(height: 7),
                _profileRow(
                  '자기소개서 · 활동 이력',
                  () => go(
                    PortfolioScreen(appState: appState, demoState: demoState),
                  ),
                  key: const Key('mypage-portfolio-tile'),
                ),
                _profileRow(
                  '자격증',
                  () => go(
                    CertificationsScreen(
                      appState: appState,
                      demoState: demoState,
                    ),
                  ),
                ),
                _profileRow('프로젝트 진행 기록 · 팀원 평가', () => go(progress())),
                const Divider(height: 24),
                sectionTitle('연동 기능 관리'),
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
                const SizedBox(height: 10),
                CollapsibleDemoInfo(
                  title: '시연 정보 · 친구 코드 및 키워드',
                  children: [
                    InfoKeyValueRow(label: '이메일', value: me.email),
                    InfoKeyValueRow(label: 'user_id', value: me.userId),
                    InfoKeyValueRow(
                      label: '키워드',
                      value: me.keywords.isEmpty ? '—' : me.keywords.join(', '),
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
      );
    },
  );
}

Widget _profileAction(String label, VoidCallback click) => FigmaMutedBox(
  bordered: false,
  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 7),
  onTap: click,
  child: Center(child: sectionNote(label, size: 11)),
);

Widget _profileRow(
  String label,
  VoidCallback onTap, {
  Key? key,
  int count = 0,
  String? description,
}) => ListTile(
  key: key,
  contentPadding: EdgeInsets.zero,
  minTileHeight: 49,
  visualDensity: VisualDensity.compact,
  title: Text(label, style: const TextStyle(fontSize: 13)),
  subtitle: description == null ? null : sectionNote(description),
  trailing: Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      if (count > 0) ...[
        FigmaDarkBadge(label: '$count'),
        const SizedBox(width: 8),
      ],
      const Icon(Icons.arrow_forward, size: 15, color: AppColors.textSecondary),
    ],
  ),
  onTap: onTap,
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
      if (me == null) return const SectionPage(title: '나의 경험치', children: []);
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
      return SectionPage(
        title: '나의 경험치',
        children: [
          FigmaMutedBox(
            bordered: false,
            radius: 11,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text.rich(
                  TextSpan(
                    style: const TextStyle(fontWeight: FontWeight.w700),
                    children: [
                      TextSpan(
                        text: score.toStringAsFixed(0),
                        style: const TextStyle(fontSize: 40),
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
                const SizedBox(height: 8),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: score / 100,
                    minHeight: 8,
                    color: AppColors.primary,
                    backgroundColor: AppColors.border,
                  ),
                ),
                const SizedBox(height: 8),
                sectionNote(baseNote, size: 12),
              ],
            ),
          ),
          const SizedBox(height: 10),
          sectionNote('✓ 채웠어요    △ 일부 채웠어요    ○ 아직 없어요', size: 12),
          const SizedBox(height: 12),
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
            isV2 ? '가입 자기소개서' : '자기소개서',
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
              '프로젝트 참여',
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
  padding: const EdgeInsets.only(bottom: 10),
  child: FigmaCard(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
    onTap: onTap,
    child: Row(
      children: [
        CircleAvatar(
          radius: 14,
          backgroundColor: state == 2 ? AppColors.primary : AppColors.border,
          foregroundColor: state == 2 ? Colors.white : AppColors.textPrimary,
          child: Text(['○', '△', '✓'][state]),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              sectionTitle(name, size: 14),
              const SizedBox(height: 3),
              sectionNote(detail, size: 12),
            ],
          ),
        ),
        const SizedBox(width: 8),
        sectionTitle(score, size: 13),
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
    'activities': '활동 이력',
    'certifications': '자격증',
    'experienceScore': '경험치',
  };

  @override
  Widget build(BuildContext context) => SectionPage(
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
      sectionNote('공개로 설정한 정보만 팀원이 내 프로필에서 볼 수 있어요.'),
      const SizedBox(height: 14),
      FigmaCard(
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  sectionTitle('학교'),
                  sectionNote(_schoolLabel(widget.profile.school)),
                ],
              ),
            ),
            const FigmaTagPill(label: '항상 공개'),
          ],
        ),
      ),
      const SizedBox(height: 12),
      sectionTitle('공개 여부 선택'),
      for (final entry in _fields.entries)
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(entry.value),
          value: _draft[entry.key] ?? false,
          onChanged: (checked) => setState(() => _draft[entry.key] = checked),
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

  @override
  Widget build(BuildContext context) {
    final profile = widget.appState.me;
    final hasBio = profile?.bio?.trim().isNotEmpty == true;
    final keywords = profile?.bioAnalysis?.keywords ?? profile?.keywords ?? const [];
    final sources = [
      hasBio ? '자기소개서' : '자기소개서 미작성',
      '활동 이력 ${widget.appState.portfolioItems.length}건',
      profile?.peerRating == null ? '팀원 평가 대기' : '팀원 평가',
    ];
    return SectionPage(
      title: '자기소개서 분석',
      backLabel: '마이페이지',
      bottom: FilledButton(
        key: const Key('bio-analysis-save-button'),
        onPressed: _saving || _analyzing ? null : _save,
        child: Text(_saving ? '저장 중…' : '저장하기'),
      ),
      children: [
        sectionNote(
          '자기소개서를 저장하면 AI가 강점 역할·관심 프로젝트·협업 스타일·매칭 키워드를 추출해요.\n잘못된 태그는 지우고, 빠진 태그는 직접 추가할 수 있어요.',
        ),
        if (hasBio && widget.appState.isAuthenticated) ...[
          const SizedBox(height: 10),
          OutlinedButton(
            key: const Key('bio-analysis-reanalyze-button'),
            onPressed: _analyzing || _saving ? null : _reanalyze,
            child: Text(_analyzing ? 'AI 분석 중…' : 'AI로 자기소개서 다시 분석하기'),
          ),
        ],
        if (_error case final error?) ...[
          const SizedBox(height: 10),
          ErrorBanner(message: error),
        ],
        for (final entry in _groups.entries) ...[
          const SizedBox(height: 12),
          sectionTitle(entry.key),
          const SizedBox(height: 7),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final tag in entry.value)
                FigmaTagPill(
                  label: tag,
                  selected: true,
                  onRemove: () => setState(() => entry.value.remove(tag)),
                ),
              FigmaTagPill(
                label: '추가 +',
                onTap: () => _add(entry.key, entry.value),
              ),
            ],
          ),
        ],
        if (keywords.isNotEmpty) ...[
          const SizedBox(height: 14),
          sectionTitle('추출된 매칭 키워드'),
          const SizedBox(height: 7),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final word in keywords) FigmaTagPill(label: '#$word'),
            ],
          ),
        ],
        const SizedBox(height: 14),
        sectionBlock('분석에 쓰인 정보', sources.join(' · ')),
        const SizedBox(height: 13),
        sectionNote('AI 분석 결과는 팀원 추천에만 쓰이고, 다른 사용자에게 그대로 공개되지 않아요.', size: 12),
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
          for (final u in widget.demoState?.universities ?? const <UniversityCampus>[])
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

  @override
  Widget build(BuildContext context) => Form(
    key: _form,
    child: SectionPage(
      title: '프로필·학적 정보 수정',
      topSpacing: 42,
      bottom: FilledButton(
        onPressed: _busy ? null : _save,
        child: Text(_busy ? '저장 중…' : '저장'),
      ),
      children: [
        TextFormField(
          controller: _name,
          maxLength: 100,
          decoration: const InputDecoration(labelText: '닉네임'),
          validator: (value) => value!.trim().isEmpty ? '닉네임을 입력해 주세요.' : null,
        ),
        const SizedBox(height: 8),
        sectionNote('학교·학과를 누르면 검색해서 변경할 수 있어요.'),
        _profileRow(
          '학교 · 캠퍼스',
          _chooseSchool,
          description: _schoolLabel(_school),
        ),
        TextFormField(
          controller: _department,
          maxLength: 100,
          decoration: const InputDecoration(labelText: '학과 · 학부 · 전공'),
          validator: (value) =>
              _school != widget.appState.me?.school && value!.trim().isEmpty
              ? '학과를 입력해 주세요.'
              : null,
        ),
        const SizedBox(height: 8),
        DropdownButtonFormField<int>(
          initialValue: _grade,
          decoration: const InputDecoration(labelText: '학년'),
          items: [
            for (final grade in {
              ...List.generate(6, (index) => index + 1),
              ?_grade,
            })
              DropdownMenuItem(value: grade, child: Text('$grade학년')),
          ],
          onChanged: (value) => setState(() => _grade = value),
        ),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
          initialValue: _academic,
          decoration: const InputDecoration(labelText: '학적 상태'),
          items: [
            for (final entry in _academicStatusLabels.entries)
              DropdownMenuItem(value: entry.key, child: Text(entry.value)),
          ],
          onChanged: (value) => setState(() => _academic = value),
        ),
        _profileRow(
          '전문 분야 편집',
          _chooseRole,
          description: _role ?? '전문 분야를 선택해 주세요.',
        ),
        if (widget.demoState case final demo?) ...[
          _profileRow(
            '계정 정보',
            () => openSection<void>(
              context,
              _ProfileAccount(app: widget.appState, demo: demo),
            ),
          ),
        ],
        if (_school != widget.appState.me?.school)
          sectionNote('학교 인증을 완료한 계정은 새 학교 증빙을 제출해야 해요.'),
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
        .where(
          (school) => _schoolLabel(school).toLowerCase().contains(_query),
        )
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
  Widget build(BuildContext context) => SectionPage(
    title: '계정 정보',
    children: [
      sectionBlock('로그인 이메일', app.me?.email ?? '—'),
      _profileRow(
        '비밀번호 변경',
        () => openSection<void>(
          context,
          SettingsDetailScreen(
            title: '비밀번호 변경',
            appState: app,
            demoState: demo,
          ),
        ),
      ),
      _profileRow(
        '알림·공개 범위 설정',
        () => openSection<void>(
          context,
          SectionPage(
            title: '알림·공개 범위 설정',
            children: [
              sectionBlock('알림 설정', '매칭·프로젝트 알림은 선택 항목이에요.'),
              _profileRow(
                '알림 설정',
                () => openSection<void>(
                  context,
                  SettingsDetailScreen(
                    title: '알림 설정',
                    appState: app,
                    demoState: demo,
                  ),
                ),
              ),
              if (app.me case final profile?)
                _profileRow(
                  '공개 범위',
                  () => openSection<void>(
                    context,
                    ProfilePrivacyScreen(demoState: demo, profile: profile),
                  ),
                ),
            ],
          ),
        ),
      ),
      sectionNote('닉네임과 학적 정보는 프로필 수정에서 관리해요.'),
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
  Widget build(BuildContext context) => SectionPage(
    title: '전문 분야 편집',
    bottom: FilledButton(
      onPressed: _role == null ? null : () => Navigator.pop(context, _role),
      child: const Text('저장'),
    ),
    children: [
      sectionNote('대표 전문 분야 키워드 · 1개 선택'),
      const SizedBox(height: 8),
      for (final role in AppConfig.primaryRoles)
        ListTile(
          contentPadding: EdgeInsets.zero,
          title: Text(role),
          trailing: Icon(
            role == _role ? Icons.radio_button_checked : Icons.radio_button_off,
          ),
          onTap: () => setState(() => _role = role),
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
      return SectionPage(
        title: file == null ? '학교 인증을 진행해 주세요' : '인증 자료 첨부 완료',
        backLabel: widget.affiliationChange ? '학교·학과 변경' : '마이페이지',
        bottom: FilledButton(
          onPressed: _busy || file == null ? null : _submit,
          child: Text(
            _busy
                ? '요청 중…'
                : widget.affiliationChange
                ? '인증 요청하고 저장'
                : '인증 요청하기',
          ),
        ),
        children: [
          if (file == null) ...[
            sectionBlock('학생증 또는 합격증', '민감한 개인정보는 가린 뒤 업로드해 주세요.'),
            const SizedBox(height: 10),
            OutlinedButton(onPressed: _attach, child: const Text('파일 선택')),
          ] else ...[
            sectionBlock('첨부 완료', '${file.name} · 선택한 자료 1개'),
            Wrap(
              spacing: 8,
              children: [
                TextButton(
                  onPressed: _busy ? null : () => setState(() => _file = null),
                  child: const Text('첨부 삭제'),
                ),
                TextButton(
                  onPressed: _busy ? null : _attach,
                  child: const Text('다른 자료 선택'),
                ),
              ],
            ),
          ],
          const SizedBox(height: 12),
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
          const SizedBox(height: 12),
          sectionBlock('인증 안내', '운영자가 인증 자료를 확인해요. 심사 상태는 신청 이력에서 볼 수 있어요.'),
          if (_error case final error?) ...[
            const SizedBox(height: 10),
            ErrorBanner(message: error),
          ],
          if (_notice case final notice?) ...[
            const SizedBox(height: 10),
            sectionTitle(notice),
          ],
          if (!widget.affiliationChange) ...[
            const SizedBox(height: 15),
            sectionTitle('신청 이력'),
            if (requests.isEmpty) sectionNote('학교 인증 이력이 없어요.'),
            for (final request in requests)
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(_schoolLabel(request.school)),
                subtitle: sectionNote(
                  [
                    '${formatDateTime(request.requestedAt)} · ${statusLabel(request.status)}',
                    ?request.reviewNote,
                  ].join('\n'),
                ),
                trailing: IconButton(
                  tooltip: '증빙 내려받기',
                  icon: const Icon(Icons.download_outlined),
                  onPressed: () async {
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
                        showAppSnackBar(context, error.message, isError: true);
                      }
                    }
                  },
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
      return SectionPage(
        title: '자기소개서 · 활동 이력',
        bottom: FilledButton(
          onPressed: _saving ? null : _save,
          child: Text(_saving ? '저장 중…' : '저장'),
        ),
        children: [
          sectionNote('저장하면 AI가 강점 역할·관심 프로젝트·매칭 키워드를 자동 분석해요.'),
          const SizedBox(height: 14),
          sectionTitle('자기소개글'),
          const SizedBox(height: 8),
          TextField(
            controller: _bio,
            maxLength: 3000,
            minLines: 5,
            maxLines: 10,
            decoration: const InputDecoration(
              hintText: '프로젝트에서 하고 싶은 일과 강점을 알려 주세요.',
            ),
          ),
          const SizedBox(height: 12),
          _profileRow(
            '전문 분야 키워드 편집',
            _editRole,
            description: app.me?.primaryRole ?? '전문 분야 선택',
          ),
          const Divider(height: 16),
          _profileRow(
            '활동 이력',
            () => openSection<void>(
              context,
              _ActivitiesScreen(app: app, demo: demo),
            ),
            description:
                '등록한 활동 ${app.portfolioItems.length + demo.activityRecords.length}개 · 눌러서 추가·관리',
          ),
          const SizedBox(height: 10),
          sectionNote('공개할 정보만 작성해 주세요.'),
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
      return SectionPage(
        title: '활동 이력',
        bottom: FilledButton(
          onPressed: _add,
          child: const Text('+ 활동 이력 추가하기'),
        ),
        children: [
          sectionNote(
            _recent == null ? '프로젝트, 공모전, 대외활동을 하나씩 추가해요.' : '활동 이력이 등록되었어요.',
          ),
          const SizedBox(height: 12),
          sectionTitle('등록한 활동 ${items.length + examples.length}개'),
          const SizedBox(height: 10),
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
                SectionPage(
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
  padding: const EdgeInsets.only(bottom: 10),
  child: FigmaCard(
    onTap: onTap,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 6,
          children: [
            FigmaTagPill(label: kind),
            if (recent) const FigmaTagPill(label: '방금 추가', selected: true),
          ],
        ),
        const SizedBox(height: 7),
        sectionTitle(name),
        if (detail.isNotEmpty) ...[
          const SizedBox(height: 4),
          sectionNote(detail),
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
      child: FigmaTagPill(label: kind),
    ),
  const SizedBox(height: 10),
  sectionTitle(title, size: 20),
  const SizedBox(height: 14),
  if (details['설명'] case final description? when description.isNotEmpty)
    sectionBlock('어떤 활동이었나요?', description),
  for (final name in _activityFields.skip(1))
    if (details[name] case final value? when value.isNotEmpty)
      Padding(
        padding: const EdgeInsets.only(top: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            sectionTitle(name),
            const SizedBox(height: 5),
            Text(value),
          ],
        ),
      ),
  if (source != null && source.isNotEmpty) ...[
    const SizedBox(height: 14),
    sectionTitle('포트폴리오 링크'),
    const SizedBox(height: 5),
    SelectableText(source),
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
      return SectionPage(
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

  @override
  Widget build(BuildContext context) => Form(
    key: _form,
    child: SectionPage(
      title: widget.existing == null ? '활동 이력 추가' : '활동 이력 수정',
      topSpacing: 36,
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
        sectionTitle('활동 종류'),
        const SizedBox(height: 8),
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
        TextFormField(
          controller: _title,
          maxLength: 120,
          decoration: const InputDecoration(labelText: '활동명'),
          validator: (value) => value!.trim().isEmpty ? '활동명을 입력해 주세요.' : null,
        ),
        for (final entry in _inputs.entries)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: TextFormField(
              controller: entry.value,
              decoration: InputDecoration(
                labelText: entry.key == '결과 · 성과' ? '결과 · 성과 (선택)' : entry.key,
                hintText: entry.key == '기간' ? '2025.09 ~ 2025.11' : null,
              ),
            ),
          ),
        TextField(
          controller: _description,
          minLines: 3,
          maxLines: 6,
          decoration: const InputDecoration(labelText: '활동 설명'),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _source,
          maxLength: 500,
          decoration: const InputDecoration(labelText: '포트폴리오 링크 (선택)'),
        ),
        if (_error case final error?) ...[
          const SizedBox(height: 10),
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
        return SectionPage(
          title: '프로젝트 진행 기록',
          children: [
            sectionNote(
              '참여 프로젝트 ${projects.length + teams.length} · 완료 프로젝트 ${completed.length}',
            ),
            const SizedBox(height: 15),
            sectionTitle('진행 중'),
            const SizedBox(height: 9),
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
            const SizedBox(height: 6),
            sectionTitle('완료'),
            const SizedBox(height: 9),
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
  padding: const EdgeInsets.only(bottom: 12),
  child: FigmaCard(
    onTap: openTeam,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        sectionTitle(title, size: 16),
        const SizedBox(height: 5),
        sectionNote(summary),
        const SizedBox(height: 8),
        if (openRating != null)
          OutlinedButton(onPressed: openRating, child: Text(action))
        else
          sectionNote(action),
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

  Widget _memberCard(_EvaluationDraft member) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: FigmaCard(
      radius: 8,
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: AppColors.avatarBg,
                foregroundColor: Colors.white,
                child: Text(member.name.characters.firstOrNull ?? '?'),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    sectionTitle(member.name, size: 14),
                    sectionNote(member.role, size: 12),
                  ],
                ),
              ),
              if (member.saved) const FigmaTagPill(label: '제출 완료'),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              for (var score = 1; score <= 5; score++)
                IconButton(
                  tooltip: '$score점',
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(
                    minWidth: 33,
                    minHeight: 38,
                  ),
                  onPressed: _busy || _loading || member.saved
                      ? null
                      : () => setState(() => member.score = score),
                  icon: Icon(
                    member.score >= score ? Icons.star : Icons.star_border,
                    size: 23,
                  ),
                ),
              const SizedBox(width: 6),
              sectionTitle(member.score.toStringAsFixed(1), size: 13),
            ],
          ),
          const SizedBox(height: 7),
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
            const SizedBox(height: 9),
            sectionNote('코멘트 (선택)', size: 12),
            const SizedBox(height: 7),
            TextFormField(
              initialValue: member.comment,
              enabled: !_busy && !_loading,
              maxLength: 400,
              minLines: 2,
              maxLines: 4,
              onChanged: (value) => member.comment = value,
              decoration: const InputDecoration(
                filled: true,
                fillColor: AppColors.surfaceMuted,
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
      child: SectionPage(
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
          sectionTitle(
            widget.project?.title ?? teamDisplayTitle(widget.team!),
            size: 16,
          ),
          const SizedBox(height: 10),
          sectionNote('평가는 경험치에 반영돼요. 팀원마다 별점과 피드백을 남길 수 있어요.', size: 12),
          const SizedBox(height: 12),
          if (_error case final error?) ...[
            ErrorBanner(message: error, onRetry: _load),
            const SizedBox(height: 10),
          ],
          if (_loading) const LinearProgressIndicator(),
          if (!_loading && _members.isEmpty) sectionNote('평가할 팀원이 없어요.'),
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
      return SectionPage(
        title: '검수자 학교 인증 심사',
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
                    onTap: _loading
                        ? null
                        : () {
                            setState(() => _filter = status);
                            _load();
                          },
                  ),
              ],
            ),
            const SizedBox(height: 12),
            if (_loading) const LinearProgressIndicator(),
            if (_error case final error?)
              ErrorBanner(message: error, onRetry: _load),
            if (!_loading && _error == null && items.isEmpty)
              sectionNote('해당 상태의 학교 인증 신청이 없어요.'),
            for (final item in items)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: FigmaCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: sectionTitle(_schoolLabel(item.school)),
                          ),
                          StatusPill.fromStatus(item.status),
                        ],
                      ),
                      const SizedBox(height: 6),
                      sectionNote('신청자 · ${item.userId}'),
                      sectionNote('신청일 · ${formatDateTime(item.requestedAt)}'),
                      if (item.reviewNote case final note?)
                        sectionNote('심사 메모 · $note'),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 6,
                        children: [
                          OutlinedButton(
                            onPressed: () => _download(item),
                            child: const Text('증빙 보기'),
                          ),
                          if (item.status == 'PENDING') ...[
                            OutlinedButton(
                              onPressed: _loading
                                  ? null
                                  : () => _review(item, 'REJECTED'),
                              child: const Text('반려'),
                            ),
                            FilledButton(
                              onPressed: _loading
                                  ? null
                                  : () => _review(item, 'APPROVED'),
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
