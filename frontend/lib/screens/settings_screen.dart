import 'package:material_ui/material_ui.dart';

import '../core/api_exception.dart';
import '../models/api_models.dart';
import '../models/demo_models.dart';
import '../state/app_state.dart';
import '../state/demo_ui_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common_widgets.dart';
import 'calendar_screen.dart';
import 'community_screen.dart';
import 'home_screen.dart';
import 'onboarding_screen.dart';

final _extraSettings = Expando<Map<String, bool>>();

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({
    super.key,
    required this.appState,
    required this.demoState,
    this.onReplayOnboarding,
  });
  final AppState appState;
  final DemoUiState demoState;
  final VoidCallback? onReplayOnboarding;

  static const _groups = {
    '계정': ['아이디', '이메일 인증', '비밀번호 변경', '이메일 변경', '기기 관리', '로그인 기록'],
    '커뮤니티': [
      '내가 쓴 글',
      '내가 쓴 댓글',
      '스크랩',
      '이용 제한 내역',
      '관심 키워드 설정',
      '커뮤니티 이용규칙',
      '기본 게시판',
    ],
    '앱 설정': ['화면 모드', '알림 설정', '화면 잠금', '캐시 데이터 삭제', '앱 버전', '온보딩 튜토리얼 다시 보기'],
    '지원 및 약관': [
      '자주 묻는 질문',
      '공지사항',
      '서비스 이용약관',
      '개인정보 처리방침',
      '청소년 보호정책',
      '오픈소스 라이선스',
      '동의 설정',
    ],
    '계정 종료': ['회원 탈퇴', '로그아웃'],
  };

  void _open(BuildContext context, String title) {
    if (title == '온보딩 튜토리얼 다시 보기') {
      Navigator.pop(context);
      (onReplayOnboarding ?? demoState.startOnboardingReplay).call();
      return;
    }
    openSection<void>(
      context,
      SettingsDetailScreen(
        title: title,
        appState: appState,
        demoState: demoState,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([appState, demoState]),
    builder: (context, _) => SectionPage(
      title: '설정',
      children: [
        for (final (index, entry) in _groups.entries.indexed) ...[
          if (index != 0) ...[
            const Divider(height: 20),
            const SizedBox(height: 6),
          ],
          sectionTitle(entry.key, size: 16),
          const SizedBox(height: 8),
          for (final title in entry.value)
            _row(
              title,
              () => _open(context, title),
              value: switch (title) {
                '아이디' => appState.me?.friendCode,
                '이메일 인증' => demoState.emailVerified ? '인증 완료' : '인증 대기',
                _ => null,
              },
            ),
        ],
      ],
    ),
  );
}

Widget _row(
  String title,
  VoidCallback onTap, {
  String? value,
  String? description,
  Key? key,
}) => ListTile(
  key: key,
  contentPadding: EdgeInsets.zero,
  visualDensity: VisualDensity.compact,
  minTileHeight: 50,
  title: Text(title, style: const TextStyle(fontSize: 14)),
  subtitle: description == null ? null : sectionNote(description, size: 12),
  trailing: Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      if (value != null) ...[
        sectionNote(value, size: 13),
        const SizedBox(width: 4),
      ],
      const Icon(Icons.chevron_right, size: 15, color: AppColors.textMuted),
    ],
  ),
  onTap: onTap,
);

class SettingsDetailScreen extends StatefulWidget {
  const SettingsDetailScreen({
    super.key,
    required this.title,
    required this.appState,
    required this.demoState,
  });
  final String title;
  final AppState appState;
  final DemoUiState demoState;

  @override
  State<SettingsDetailScreen> createState() => _SettingsDetailScreenState();
}

class _SettingsDetailScreenState extends State<SettingsDetailScreen> {
  final _form = GlobalKey<FormState>();
  final _mainField = TextEditingController();
  final _secondaryField = TextEditingController();
  final _confirmField = TextEditingController();
  late final _keywords = [...widget.demoState.interestKeywords];
  bool _contestScraps = false;
  bool _withdrawConfirmed = false;
  bool _savingConsent = false;
  String? _reason;
  String? _feedback;
  late final _extras = _extraSettings[widget.demoState] ??= {};
  DemoUiState get _demo => widget.demoState;
  UserProfile? get _me => widget.appState.me;

  @override
  void initState() {
    super.initState();
    if (widget.title == '스크랩') {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _demo.ensureAssetsLoaded();
      });
    }
  }

  @override
  void dispose() {
    _mainField.dispose();
    _secondaryField.dispose();
    _confirmField.dispose();
    super.dispose();
  }

  void _openPost(CommunityPost post) {
    final me = _me;
    if (me == null) return;
    openSection<void>(
      context,
      ProjectDetailDemoScreen(
        demoState: _demo,
        postId: post.id,
        currentUserName: me.name,
        currentUserSchool: me.school ?? 'hanbit',
        currentUserDepartment: me.department ?? '',
      ),
    );
  }

  Future<void> _openContest(ContestItem contest) async {
    final app = widget.appState;
    final date = await openSection<DateTime>(
      context,
      ContestDetailScreen(
        demoState: _demo,
        contest: contest,
        onJoinProjectWithContest: (selected) {
          OnboardingScreen.bindDemoState(app, _demo);
          prepareContestMatching(_demo, selected);
          Navigator.popUntil(context, (route) => route.isFirst);
          HomeScreen.tabSelectorFor(app)?.call(1);
        },
      ),
    );
    if (date != null && mounted) {
      focusCalendarDate(_demo, date);
      Navigator.popUntil(context, (route) => route.isFirst);
      HomeScreen.tabSelectorFor(app)?.call(3);
    }
  }

  bool _hasConsent(String policy, bool fallback) =>
      _me?.consents
          .where(
            (record) =>
                record.key == policy || record.key.startsWith('$policy/'),
          )
          .firstOrNull
          ?.accepted ??
      fallback;

  Future<void> _updateConsent(
    String policy,
    bool value,
    ValueChanged<bool> apply,
  ) async {
    if (_savingConsent) return;
    setState(() {
      _savingConsent = true;
      _feedback = null;
    });
    try {
      await widget.appState.updateProfile({
        'consent': {'policy_version': policy, 'accepted': value},
      });
      if (mounted) apply(value);
    } on ApiException catch (error) {
      if (mounted) setState(() => _feedback = error.message);
    } finally {
      if (mounted) setState(() => _savingConsent = false);
    }
  }

  void _addKeyword() {
    final value = _mainField.text.trim();
    if (value.isEmpty) return;
    if (_keywords.contains(value)) {
      showAppSnackBar(context, '이미 등록한 키워드예요.');
      return;
    }
    if (_keywords.length >= 10) {
      showAppSnackBar(context, '키워드는 최대 10개까지 등록할 수 있어요.');
      return;
    }
    setState(() {
      _keywords.add(value);
      _mainField.clear();
    });
  }

  void _saveKeywords() {
    if (_mainField.text.trim().isNotEmpty) _addKeyword();
    for (final item
        in _demo.interestKeywords
            .where((item) => !_keywords.contains(item))
            .toList()) {
      _demo.removeInterestKeyword(item);
    }
    for (final item in _keywords) {
      _demo.addInterestKeyword(item);
    }
    Navigator.pop(context);
  }

  void _unavailable(String message, {bool validate = false}) {
    if (validate && !_form.currentState!.validate()) return;
    setState(() => _feedback = message);
  }

  Future<bool?> _confirm(String title, String detail, String action) =>
      showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(title),
          content: Text(detail),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('취소'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(action),
            ),
          ],
        ),
      );

  void _logout() {
    final app = widget.appState;
    Navigator.popUntil(context, (route) => route.isFirst);
    app.logout();
  }

  Widget _choice(
    String title,
    String selected,
    ValueChanged<String> update, {
    String? note,
  }) => ListTile(
    contentPadding: EdgeInsets.zero,
    title: Text(title),
    subtitle: note == null ? null : sectionNote(note),
    trailing: Icon(
      title == selected ? Icons.radio_button_checked : Icons.radio_button_off,
    ),
    onTap: () => update(title),
  );

  Widget _toggle(
    String title,
    bool value,
    ValueChanged<bool>? change, {
    String? note,
  }) => SwitchListTile(
    contentPadding: EdgeInsets.zero,
    title: Text(title),
    value: value,
    onChanged: change,
    subtitle: note == null ? null : sectionNote(note),
  );

  Widget _extraToggle(String title, {bool initial = true, String? note}) =>
      _toggle(
        title,
        _extras[title] ?? initial,
        (value) => setState(() => _extras[title] = value),
        note: note,
      );

  Widget _input(
    String label,
    TextEditingController controller, {
    String? hint,
    bool obscure = false,
    TextInputType? keyboard,
    String? Function(String?)? validate,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 12),
    child: TextFormField(
      controller: controller,
      obscureText: obscure,
      keyboardType: keyboard,
      validator: validate,
      decoration: InputDecoration(labelText: label, hintText: hint),
    ),
  );

  String? _emailError(String? text) =>
      RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(text?.trim() ?? '')
      ? null
      : '이메일 주소를 확인해 주세요.';

  Widget _action(String label, VoidCallback? click) =>
      FilledButton(onPressed: click, child: Text(label));

  List<Widget> _articles(Map<String, String> articles) => [
    for (final entry in articles.entries) ...[
      sectionTitle(entry.key),
      const SizedBox(height: 6),
      Text(entry.value),
      const SizedBox(height: 14),
    ],
  ];

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([widget.appState, _demo]),
    builder: (context, _) {
      final children = <Widget>[];
      Widget? bottom;
      switch (widget.title) {
        case '아이디':
          children.addAll([
            sectionTitle('아이디'),
            const SizedBox(height: 8),
            FigmaMutedBox(child: SelectableText(_me?.friendCode ?? '—')),
            const SizedBox(height: 10),
            sectionNote('아이디는 가입 후 바꿀 수 없어요.'),
          ]);
        case '이메일 인증':
          children.addAll([
            sectionTitle('가입 이메일'),
            const SizedBox(height: 8),
            FigmaMutedBox(child: SelectableText(_me?.email ?? '—')),
            const SizedBox(height: 12),
            sectionBlock(
              _demo.emailVerified ? '인증 완료' : '인증 대기 중',
              _demo.emailVerified
                  ? '시연 인증 상태가 완료로 표시돼요.'
                  : '시연에서 이메일 인증 상태를 확인할 수 있어요.',
            ),
          ]);
          bottom = _action(
            _demo.emailVerified ? '인증 완료' : '인증 메일 다시 보내기',
            _demo.emailVerified
                ? null
                : () async {
                    final confirmed = await _confirm(
                      '이메일 인증 시연',
                      '인증 메일 발송 API가 연결되면 실제 이메일로 인증할 수 있어요.',
                      '인증 상태 확인',
                    );
                    if (mounted && confirmed == true) _demo.verifyEmailDemo();
                  },
          );
        case '비밀번호 변경':
          children.addAll([
            _input(
              '현재 비밀번호',
              _mainField,
              obscure: true,
              validate: (text) => text!.isEmpty ? '현재 비밀번호를 입력해 주세요.' : null,
            ),
            _input(
              '새 비밀번호',
              _secondaryField,
              obscure: true,
              hint: '영문, 숫자 포함 8자 이상',
              validate: (text) =>
                  text!.length >= 8 &&
                      RegExp(r'[A-Za-z]').hasMatch(text) &&
                      RegExp(r'[0-9]').hasMatch(text)
                  ? null
                  : '영문과 숫자를 포함해 8자 이상 입력해 주세요.',
            ),
            _input(
              '새 비밀번호 확인',
              _confirmField,
              obscure: true,
              validate: (text) =>
                  text == _secondaryField.text ? null : '새 비밀번호와 같아야 해요.',
            ),
          ]);
          bottom = _action(
            '변경하기',
            () => _unavailable('현재 서버에서 비밀번호 변경을 지원하지 않아요.', validate: true),
          );
        case '이메일 변경':
          children.addAll([
            sectionBlock('현재 이메일', _me?.email ?? '—'),
            const SizedBox(height: 12),
            _input(
              '새 이메일',
              _mainField,
              keyboard: TextInputType.emailAddress,
              validate: _emailError,
            ),
            OutlinedButton(
              onPressed: () {
                final error = _emailError(_mainField.text);
                _unavailable(error ?? '현재 서버에서 이메일 인증번호 발송을 지원하지 않아요.');
              },
              child: const Text('인증번호 받기'),
            ),
            const SizedBox(height: 12),
            _input(
              '인증번호',
              _secondaryField,
              hint: '6자리 숫자',
              keyboard: TextInputType.number,
              validate: (text) => RegExp(r'^\d{6}$').hasMatch(text ?? '')
                  ? null
                  : '6자리 숫자를 입력해 주세요.',
            ),
          ]);
          bottom = _action(
            '변경하기',
            () => _unavailable('현재 서버에서 이메일 변경을 지원하지 않아요.', validate: true),
          );
        case '기기 관리':
          children.add(
            sectionTitle('로그인된 기기 ${_demo.loggedInDevices.length}대'),
          );
          for (final device in _demo.loggedInDevices) {
            final current = device['isCurrent'] == 'true';
            children.add(
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: Text('${device['name']}${current ? ' · 이 기기' : ''}'),
                subtitle: sectionNote(
                  [
                    '마지막 접속',
                    ?device['lastActive'],
                    ?device['location'],
                  ].join(' · '),
                ),
                trailing: current
                    ? null
                    : TextButton(
                        onPressed: () async {
                          final confirmed = await _confirm(
                            '기기 로그아웃',
                            '${device['name']}의 시연 접속 기록을 지워요.',
                            '로그아웃',
                          );
                          if (mounted && confirmed == true) {
                            _demo.removeDevice(device['id']!);
                          }
                        },
                        child: const Text('로그아웃'),
                      ),
              ),
            );
          }
          children.add(sectionNote('모르는 기기가 있다면 비밀번호를 확인해 주세요.'));
        case '로그인 기록':
          children.addAll(
            _articles({
              for (final item in _demo.loginHistory)
                item['time']!: '${item['device']} · ${item['location']}',
            }),
          );
        case '내가 쓴 글':
          final posts = _demo.posts.where((post) => post.isMine).toList();
          if (posts.isEmpty) children.add(sectionNote('작성한 글이 없어요.'));
          for (final post in posts) {
            children.add(
              _row(
                post.title,
                () => _openPost(post),
                description: communityPostMeta(post),
              ),
            );
          }
        case '내가 쓴 댓글':
          final me = _me;
          for (final post in _demo.posts) {
            for (final comment in post.comments.where(
              (comment) =>
                  me != null &&
                  comment.authorName == me.name &&
                  comment.authorSchool == (me.school ?? 'hanbit'),
            )) {
              children.add(
                _row(
                  comment.content,
                  () => _openPost(post),
                  description:
                      '${post.title} · ${contestDate(comment.createdAt)}',
                ),
              );
            }
          }
          if (children.isEmpty) children.add(sectionNote('작성한 댓글이 없어요.'));
        case '스크랩':
          children.add(
            Row(
              children: [
                for (final (index, title) in ['글 스크랩', '공모전 스크랩'].indexed)
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(left: index == 0 ? 0 : 6),
                      child: FilledButton(
                        style: (_contestScraps == (index == 1))
                            ? null
                            : sectionSecondaryButton,
                        onPressed: () =>
                            setState(() => _contestScraps = index == 1),
                        child: Text(title),
                      ),
                    ),
                  ),
              ],
            ),
          );
          children.add(const SizedBox(height: 12));
          if (_contestScraps) {
            final items = calendarContests(_demo).where(
              (contest) =>
                  _demo.scrappedContestNumbers.contains(contest.number),
            );
            if (items.isEmpty) children.add(sectionNote('스크랩한 공모전이 없어요.'));
            for (final contest in items) {
              children.add(
                _row(
                  contest.title,
                  () => _openContest(contest),
                  description:
                      '${contest.category}${contest.endDate == null ? '' : ' · 마감 ${contestDate(contest.endDate!)}'}',
                ),
              );
            }
          } else {
            final items = _demo.posts.where(
              (post) => _demo.scrappedPostIds.contains(post.id),
            );
            if (items.isEmpty) children.add(sectionNote('스크랩한 글이 없어요.'));
            for (final post in items) {
              children.add(
                _row(
                  post.title,
                  () => _openPost(post),
                  description: communityPostMeta(post),
                ),
              );
            }
          }
        case '이용 제한 내역':
          children.add(
            sectionBlock('이용 제한 내역이 없어요.', '커뮤니티 이용규칙을 지켜 주셔서 고마워요.'),
          );
        case '관심 키워드 설정':
          children.addAll([
            sectionNote('키워드가 들어간 구인글이 올라오면 알려 드려요.'),
            const SizedBox(height: 12),
            TextField(
              controller: _mainField,
              maxLength: 40,
              onSubmitted: (_) => _addKeyword(),
              decoration: InputDecoration(
                hintText: '키워드 입력 (예: 공모전)',
                suffixIcon: IconButton(
                  tooltip: '키워드 추가',
                  onPressed: _addKeyword,
                  icon: const Icon(Icons.add),
                ),
              ),
            ),
            const SizedBox(height: 8),
            sectionTitle('등록한 키워드 ${_keywords.length}/10'),
            const SizedBox(height: 8),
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
          ]);
          bottom = _action('저장', _saveKeywords);
        case '커뮤니티 이용규칙':
          children.addAll(
            _articles(const {
              '1. 서로 존중해요': '욕설, 비방, 차별 표현은 경고 없이 삭제될 수 있어요.',
              '2. 구인글은 구체적으로': '프로젝트 내용, 모집 역할, 기간을 함께 적어 주세요.',
              '3. 개인정보를 지켜요': '연락처는 팀 확정 후 채팅에서만 주고받아요.',
              '4. 신고와 제한': '신고가 쌓이면 글쓰기가 일정 기간 제한돼요.',
            }),
          );
        case '기본 게시판':
          children.add(sectionNote('커뮤니티 탭을 열면 처음 보이는 게시판이에요.'));
          for (final value in ['팀원 모집', '지역', '캠퍼스']) {
            children.add(
              _choice(value, _demo.defaultBoard, _demo.setDefaultBoard),
            );
          }
        case '화면 모드':
          for (final value in ['시스템 설정', '라이트 모드', '다크 모드']) {
            children.add(
              _choice(
                value,
                _demo.displayMode,
                _demo.setDisplayMode,
                note: value == '시스템 설정' ? '기기 설정을 따라가도록 선택해요.' : null,
              ),
            );
          }
        case '알림 설정':
          children.addAll([
            _toggle(
              '매칭 결과',
              _demo.notifyMatchResult,
              (value) =>
                  _demo.updateNotificationSettings(notifyMatchResult: value),
            ),
            _toggle(
              '수락 기한 알림',
              _demo.notifyDeadline24h,
              (value) =>
                  _demo.updateNotificationSettings(notifyDeadline24h: value),
              note: '24시간 수락 기한 전에 알려 드려요',
            ),
            _toggle(
              '팀 채팅 메시지',
              _demo.notifyTeamChat,
              (value) =>
                  _demo.updateNotificationSettings(notifyTeamChat: value),
            ),
            _toggle(
              '관심 키워드 구인글',
              _demo.notifyCommunity,
              (value) =>
                  _demo.updateNotificationSettings(notifyCommunity: value),
            ),
            _extraToggle('공모전 마감 알림', note: '마감 3일 전, 1일 전'),
            _toggle(
              '이벤트·혜택 알림',
              _demo.marketingConsent,
              _demo.setMarketingConsent,
            ),
          ]);
        case '화면 잠금':
          children.addAll([
            _toggle(
              '화면 잠금 사용',
              _demo.screenLockEnabled,
              _demo.toggleScreenLock,
              note: '앱 화면 잠금 환경설정',
            ),
            _row(
              '잠금 비밀번호 변경',
              () => _unavailable('이 환경에서는 앱 잠금 비밀번호를 변경할 수 없어요.'),
            ),
            _toggle(
              'Face ID로 잠금 해제',
              false,
              null,
              note: '이 환경에서는 Face ID를 사용할 수 없어요.',
            ),
          ]);
        case '캐시 데이터 삭제':
          children.add(
            sectionBlock(
              '캐시 데이터 ${_demo.cacheSizeMb}MB',
              '이미지와 첨부 파일 미리보기가 저장된 공간이에요.',
            ),
          );
          bottom = _action(
            '캐시 삭제하기',
            _demo.cacheSizeMb == 0
                ? null
                : () async {
                    final approved = await _confirm(
                      '캐시 데이터를 삭제할까요?',
                      '이미지 미리보기 캐시를 비워요.',
                      '삭제',
                    );
                    if (!mounted || approved != true) return;
                    PaintingBinding.instance.imageCache
                      ..clear()
                      ..clearLiveImages();
                    _demo.clearCache();
                  },
          );
        case '앱 버전':
          children.addAll([
            sectionTitle('1.0.0', size: 25),
            const SizedBox(height: 12),
            sectionNote('PRO Z 1.0.0'),
          ]);
        case '자주 묻는 질문':
          const questions = {
            '학교 인증은 얼마나 걸리나요?':
                '인증 자료를 등록하면 운영자가 확인해요. 마이페이지에서 심사 상태를 확인할 수 있어요.',
            '매칭 수락 기한이 지나면?': '수락하지 않은 자리가 있으면 매칭 화면에서 빈 역할의 진행 방법을 선택할 수 있어요.',
            '경험치는 어떻게 오르나요?': '마이페이지 › 나의 경험치에서 채울 항목을 확인할 수 있어요.',
          };
          for (final entry in questions.entries) {
            children.add(
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                title: sectionTitle('Q. ${entry.key}'),
                expandedAlignment: Alignment.centerLeft,
                children: [
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text(entry.value),
                  ),
                ],
              ),
            );
          }
        case '공지사항':
          const notices = {
            '[안내] PRO Z 정식 서비스 시작': (
              '2026.11.30',
              'PRO Z에서 관심 있는 프로젝트를 찾고 팀원을 모집할 수 있어요.',
            ),
            '[점검] 12월 3일 새벽 서버 점검': (
              '2026.11.28',
              '서버 점검이 진행되는 동안 접속이 잠시 끊길 수 있어요.',
            ),
            '[이벤트] 첫 팀 매칭 완료 시 티켓 지급': (
              '2026.11.20',
              '이벤트 정보는 공지사항에서 확인해 주세요.',
            ),
          };
          for (final entry in notices.entries) {
            children.add(
              _row(
                entry.key,
                () => openSection<void>(
                  context,
                  SectionPage(
                    title: '공지사항',
                    children: [
                      sectionTitle(entry.key, size: 18),
                      const SizedBox(height: 8),
                      sectionNote(entry.value.$1),
                      const SizedBox(height: 12),
                      Text(entry.value.$2),
                    ],
                  ),
                ),
                description: entry.value.$1,
              ),
            );
          }
        case '서비스 이용약관':
          children.addAll(
            _articles(const {
              '제1조 (목적)': '이 약관은 PRO Z 서비스 이용 조건과 절차를 정해요.',
              '제2조 (회원 가입)': '학교 인증을 마친 대학생이 서비스에 참여할 수 있어요.',
              '제3조 (금지 행위)': '타인 사칭, 부적절한 게시물과 메시지는 제한돼요.',
            }),
          );
        case '개인정보 처리방침':
          children.addAll(
            _articles(const {
              '수집하는 정보': '이메일, 학교, 학과, 학년, 학적 상태, 프로필 정보',
              '이용 목적': '학교 인증, 팀원 매칭, 서비스 알림',
              '보유 기간': '회원 탈퇴 시까지 보관 후 지체 없이 파기해요.',
            }),
          );
        case '청소년 보호정책':
          children.addAll(
            _articles(const {
              '유해 정보 차단': '청소년에게 해로운 게시물은 삭제하고 작성자를 제한해요.',
              '보호 책임자': '청소년 보호 관련 문의는 고객센터로 접수해 주세요.',
            }),
          );
        case '오픈소스 라이선스':
          children.addAll(
            _articles(const {
              'Flutter': 'BSD 3-Clause',
              'Dart': 'BSD 3-Clause',
              'FastAPI': 'MIT License',
            }),
          );
        case '동의 설정':
          children.addAll([
            _toggle('[필수] 서비스 이용약관', true, null, note: '필수 항목은 끌 수 없어요'),
            _toggle('[필수] 개인정보 수집·이용', true, null),
            _toggle(
              '[선택] 매칭·프로젝트 알림',
              _hasConsent('match-notifications-v1', _demo.notifyMatchResult),
              _savingConsent
                  ? null
                  : (value) => _updateConsent(
                      'match-notifications-v1',
                      value,
                      (accepted) => _demo.updateNotificationSettings(
                        notifyMatchResult: accepted,
                      ),
                    ),
            ),
            _toggle(
              '[선택] 마케팅 정보 수신',
              _hasConsent('marketing-v1', _demo.marketingConsent),
              _savingConsent
                  ? null
                  : (value) => _updateConsent(
                      'marketing-v1',
                      value,
                      _demo.setMarketingConsent,
                    ),
              note: '이벤트·혜택 소식을 받아요',
            ),
          ]);
        case '회원 탈퇴':
          children.addAll([
            sectionBlock(
              '탈퇴하기 전에 확인해 주세요',
              '탈퇴하면 프로필, 활동 이력과 경험치가 삭제되며 복구할 수 없어요.',
            ),
            const SizedBox(height: 14),
            sectionTitle('탈퇴 이유 (선택)'),
            for (final reason in ['원하는 팀원을 찾기 어려워요', '사용 빈도가 낮아요', '기타'])
              _choice(
                reason,
                _reason ?? '',
                (value) =>
                    setState(() => _reason = _reason == value ? null : value),
              ),
            CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('안내를 모두 확인했어요'),
              value: _withdrawConfirmed,
              onChanged: (value) =>
                  setState(() => _withdrawConfirmed = value == true),
            ),
          ]);
          bottom = _action(
            '탈퇴하기',
            !_withdrawConfirmed
                ? null
                : () async {
                    final approved = await _confirm(
                      '회원 탈퇴를 진행할까요?',
                      '계정과 활동 이력 삭제를 요청해요.',
                      '탈퇴하기',
                    );
                    if (mounted && approved == true) {
                      _unavailable('현재 서버에서 회원 탈퇴를 지원하지 않아요.');
                    }
                  },
          );
        case '로그아웃':
          children.add(sectionBlock('로그아웃할까요?', '다시 로그인하면 이어서 사용할 수 있어요.'));
          bottom = Row(
            children: [
              Expanded(
                child: FilledButton(
                  style: sectionSecondaryButton,
                  onPressed: () => Navigator.pop(context),
                  child: const Text('취소'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(child: _action('로그아웃', _logout)),
            ],
          );
      }
      if (_feedback case final feedback?) {
        children.addAll([
          const SizedBox(height: 10),
          ErrorBanner(message: feedback),
        ]);
      }
      return Form(
        key: _form,
        child: SectionPage(
          title: widget.title,
          bottom: bottom,
          children: children,
        ),
      );
    },
  );
}
