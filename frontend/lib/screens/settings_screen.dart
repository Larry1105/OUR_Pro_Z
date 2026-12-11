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

/// iOS grouped white `rounded-[13px]` card container with `#EBEBEF` 16px inset
/// hairline dividers between rows, matching Figma `16-S` (`452:4901`).
class _SettingsGroupCard extends StatelessWidget {
  const _SettingsGroupCard({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(AppRadii.settingsGroup),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (index, child) in children.indexed) ...[
            if (index > 0)
              const Divider(
                height: 1,
                thickness: 1,
                indent: 16,
                color: AppColors.iosDivider,
              ),
            child,
          ],
        ],
      ),
    );
  }
}

/// iOS `#F2F2F7` settings subpage scaffold matching Figma `16-S1`..`16-S27`:
/// seamless `#F2F2F7` header covering the 62px status bar (`‹` + centered title)
/// and `SafeArea(top: false)` bottom CTA.
class _SettingsSubPage extends StatelessWidget {
  const _SettingsSubPage({
    required this.title,
    required this.children,
    this.bottom,
  });

  final String title;
  final List<Widget> children;
  final Widget? bottom;

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;
    return Scaffold(
      backgroundColor: AppColors.settingsBackground,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ColoredBox(
            color: AppColors.settingsBackground,
            child: Padding(
              padding: EdgeInsets.fromLTRB(12, topInset + 4, 12, 8),
              child: SizedBox(
                height: 44,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: InkWell(
                        onTap: () => Navigator.maybePop(context),
                        borderRadius: BorderRadius.circular(8),
                        child: const SizedBox(
                          width: 44,
                          height: 40,
                          child: Center(
                            child: Text(
                              '‹',
                              style: TextStyle(
                                fontSize: 28,
                                height: 1.1,
                                color: AppColors.textIosPrimary,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 48),
                      child: Text(
                        title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textIosPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          Expanded(
            child: ListView(
              key: ValueKey(title),
              padding: const EdgeInsets.fromLTRB(18, 12, 18, 28),
              children: children,
            ),
          ),
          if (bottom case final action?)
            SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(18, 12, 18, 16),
                child: action,
              ),
            ),
        ],
      ),
    );
  }
}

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
    '앱 설정': ['화면 모드', '알림 설정', '화면 잠금', '캐시 데이터 삭제', '온보딩 튜토리얼 다시 보기'],
    '지원': [
      '앱 버전',
      '자주 묻는 질문',
      '공지사항',
      '서비스 이용약관',
      '개인정보 처리방침',
      '청소년 보호정책',
      '오픈소스 라이선스',
    ],
    '기타': ['동의 설정', '회원 탈퇴', '로그아웃'],
  };

  static const _sectionIcons = <String, (String, Color)>{
    '계정': ('assets/icons/tile_user.svg', AppColors.tileBlueBg),
    '커뮤니티': ('assets/icons/tile_mega_coral.svg', AppColors.tileCoralBg),
    '앱 설정': ('assets/icons/tile_gear.svg', AppColors.tileLavenderBg),
    '지원': ('assets/icons/tile_info.svg', AppColors.tileMintBg),
    '기타': ('assets/icons/tile_doc_amber.svg', AppColors.tileAmberBg),
  };

  Widget _sectionTitle(String title, {required bool isFirst}) {
    final icon = _sectionIcons[title];
    return Padding(
      padding: EdgeInsets.fromLTRB(16, isFirst ? 8 : 20, 16, 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (icon case (final assetPath, final bgColor)) ...[
            FigmaIconTile(
              assetPath: assetPath,
              backgroundColor: bgColor,
              size: 26,
            ),
            const SizedBox(width: 8),
          ],
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w700,
                height: 1.35,
                letterSpacing: -0.45,
                color: AppColors.textSettingsHeader,
              ),
            ),
          ),
        ],
      ),
    );
  }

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
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;
    return ListenableBuilder(
      listenable: Listenable.merge([appState, demoState]),
      builder: (context, _) => Scaffold(
        backgroundColor: AppColors.settingsBackground,
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ColoredBox(
              color: AppColors.settingsBackground,
              child: Padding(
                padding: EdgeInsets.fromLTRB(16, topInset + 2, 18, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    InkWell(
                      onTap: () => Navigator.maybePop(context),
                      borderRadius: BorderRadius.circular(8),
                      child: const SizedBox(
                        width: 44,
                        height: 36,
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: Text(
                            '‹',
                            style: TextStyle(
                              fontSize: 28,
                              height: 1.15,
                              color: AppColors.textIosPrimary,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    const Padding(
                      padding: EdgeInsets.only(left: 4),
                      child: Text(
                        '설정',
                        style: TextStyle(
                          fontSize: 32,
                          fontWeight: FontWeight.w700,
                          height: 1.3,
                          color: AppColors.textIosPrimary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: ListView(
                key: const ValueKey('설정'),
                padding: const EdgeInsets.fromLTRB(18, 4, 18, 36),
                children: [
                  for (final (index, entry) in _groups.entries.indexed) ...[
                    _sectionTitle(entry.key, isFirst: index == 0),
                    _SettingsGroupCard(
                      children: [
                        for (final title in entry.value)
                          _row(
                            title,
                            () => _open(context, title),
                            value: switch (title) {
                              '아이디' => appState.me?.friendCode,
                              '이메일 인증' =>
                                demoState.emailVerified ? '인증 완료' : '인증 대기',
                              '기본 게시판' => demoState.defaultBoard,
                              '화면 모드' => demoState.displayMode,
                              '앱 버전' => '1.0.0',
                              _ => null,
                            },
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Widget _row(
  String title,
  VoidCallback onTap, {
  String? value,
  String? description,
  Key? key,
}) => InkWell(
  key: key,
  onTap: onTap,
  child: Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 16,
                  height: 1.5,
                  color: AppColors.textIosPrimary,
                ),
              ),
              if (description != null) ...[
                const SizedBox(height: 2),
                Text(
                  description,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textSubtle,
                  ),
                ),
              ],
            ],
          ),
        ),
        if (value != null) ...[
          const SizedBox(width: 8),
          Text(
            value,
            style: const TextStyle(
              fontSize: 14,
              height: 1.5,
              color: AppColors.textSubtle,
            ),
          ),
        ],
        const SizedBox(width: 8),
        const Text(
          '›',
          style: TextStyle(
            fontSize: 20,
            height: 1.1,
            color: AppColors.chevronMuted,
          ),
        ),
      ],
    ),
  ),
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
  }) => InkWell(
    onTap: () => update(title),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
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
                    color: AppColors.textIosPrimary,
                  ),
                ),
                if (note != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    note,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppColors.textSubtle,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (title == selected)
            const Text(
              '✓',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w700,
                color: AppColors.primary,
              ),
            ),
        ],
      ),
    ),
  );

  Widget _toggle(
    String title,
    bool value,
    ValueChanged<bool>? change, {
    String? note,
  }) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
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
                  color: AppColors.textIosPrimary,
                ),
              ),
              if (note != null) ...[
                const SizedBox(height: 2),
                Text(
                  note,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.textSubtle,
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(width: 8),
        Switch(
          value: value,
          activeTrackColor: AppColors.primaryDark,
          inactiveTrackColor: const Color(0xFFDDDDDD),
          onChanged: change,
        ),
      ],
    ),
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

  Widget _infoCard(String title, String body) => Material(
    color: AppColors.surface,
    borderRadius: BorderRadius.circular(AppRadii.settingsGroup),
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: AppColors.textIosPrimary,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            body,
            style: const TextStyle(
              fontSize: 13,
              height: 1.5,
              color: AppColors.textSubtle,
            ),
          ),
        ],
      ),
    ),
  );

  String? _emailError(String? text) =>
      RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(text?.trim() ?? '')
      ? null
      : '이메일 주소를 확인해 주세요.';

  Widget _action(String label, VoidCallback? click) =>
      FilledButton(onPressed: click, child: Text(label));

  List<Widget> _articles(Map<String, String> articles) => [
    _SettingsGroupCard(
      children: [
        for (final entry in articles.entries)
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entry.key,
                  style: const TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textIosPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  entry.value,
                  style: const TextStyle(
                    fontSize: 13,
                    height: 1.5,
                    color: AppColors.textSubtle,
                  ),
                ),
              ],
            ),
          ),
      ],
    ),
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
            _SettingsGroupCard(
              children: [
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        '아이디',
                        style: TextStyle(
                          fontSize: 13,
                          color: AppColors.textSubtle,
                        ),
                      ),
                      const SizedBox(height: 6),
                      SelectableText(
                        _me?.friendCode ?? '—',
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textIosPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 6),
              child: Text(
                '아이디는 가입 후 바꿀 수 없어요.',
                style: TextStyle(fontSize: 12, color: AppColors.textSubtle),
              ),
            ),
          ]);
        case '이메일 인증':
          children.addAll([
            _SettingsGroupCard(
              children: [
                Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        '가입 이메일',
                        style: TextStyle(
                          fontSize: 13,
                          color: AppColors.textSubtle,
                        ),
                      ),
                      const SizedBox(height: 6),
                      SelectableText(
                        _me?.email ?? '—',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textIosPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            _infoCard(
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
            _infoCard('현재 이메일', _me?.email ?? '—'),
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
          children.addAll([
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 0, 6, 8),
              child: Text(
                '로그인된 기기 ${_demo.loggedInDevices.length}대',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textSubtle,
                ),
              ),
            ),
            _SettingsGroupCard(
              children: [
                for (final device in _demo.loggedInDevices)
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${device['name']}${device['isCurrent'] == 'true' ? ' · 이 기기' : ''}',
                                style: const TextStyle(
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.textIosPrimary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                [
                                  '마지막 접속',
                                  ?device['lastActive'],
                                  ?device['location'],
                                ].join(' · '),
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textSubtle,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (device['isCurrent'] != 'true')
                          TextButton(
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
                      ],
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 6),
              child: Text(
                '모르는 기기가 있다면 비밀번호를 확인해 주세요.',
                style: TextStyle(fontSize: 12, color: AppColors.textSubtle),
              ),
            ),
          ]);
        case '로그인 기록':
          children.addAll(
            _articles({
              for (final item in _demo.loginHistory)
                item['time']!: '${item['device']} · ${item['location']}',
            }),
          );
        case '내가 쓴 글':
          final posts = _demo.posts.where((post) => post.isMine).toList();
          if (posts.isEmpty) {
            children.add(_infoCard('작성한 글이 없어요.', '커뮤니티에서 모집글을 작성해 보세요.'));
          } else {
            children.add(
              _SettingsGroupCard(
                children: [
                  for (final post in posts)
                    _row(
                      post.title,
                      () => _openPost(post),
                      description: communityPostMeta(post),
                    ),
                ],
              ),
            );
          }
        case '내가 쓴 댓글':
          final me = _me;
          final rows = <Widget>[];
          for (final post in _demo.posts) {
            for (final comment in post.comments.where(
              (comment) =>
                  me != null &&
                  comment.authorName == me.name &&
                  comment.authorSchool == (me.school ?? 'hanbit'),
            )) {
              rows.add(
                _row(
                  comment.content,
                  () => _openPost(post),
                  description:
                      '${post.title} · ${contestDate(comment.createdAt)}',
                ),
              );
            }
          }
          if (rows.isEmpty) {
            children.add(_infoCard('작성한 댓글이 없어요.', '관심 있는 글에 댓글을 남겨 보세요.'));
          } else {
            children.add(_SettingsGroupCard(children: rows));
          }
        case '스크랩':
          children.add(
            Container(
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                color: const Color(0xFFE5E5EA),
                borderRadius: BorderRadius.circular(11),
              ),
              child: Row(
                children: [
                  for (final (index, title) in ['글 스크랩', '공모전 스크랩'].indexed)
                    Expanded(
                      child: Material(
                        color: (_contestScraps == (index == 1))
                            ? AppColors.surface
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(9),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(9),
                          onTap: () =>
                              setState(() => _contestScraps = index == 1),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 9),
                            child: Text(
                              title,
                              textAlign: TextAlign.center,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: (_contestScraps == (index == 1))
                                    ? FontWeight.w700
                                    : FontWeight.w400,
                                color: AppColors.textIosPrimary,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          );
          children.add(const SizedBox(height: 12));
          if (_contestScraps) {
            final items = calendarContests(_demo)
                .where(
                  (contest) =>
                      _demo.scrappedContestNumbers.contains(contest.number),
                )
                .toList();
            if (items.isEmpty) {
              children.add(_infoCard('스크랩한 공모전이 없어요.', '캘린더에서 공모전을 스크랩해 보세요.'));
            } else {
              children.add(
                _SettingsGroupCard(
                  children: [
                    for (final contest in items)
                      _row(
                        contest.title,
                        () => _openContest(contest),
                        description:
                            '${contest.category}${contest.endDate == null ? '' : ' · 마감 ${contestDate(contest.endDate!)}'}',
                      ),
                  ],
                ),
              );
            }
          } else {
            final items = _demo.posts
                .where((post) => _demo.scrappedPostIds.contains(post.id))
                .toList();
            if (items.isEmpty) {
              children.add(_infoCard('스크랩한 글이 없어요.', '커뮤니티에서 모집글을 스크랩해 보세요.'));
            } else {
              children.add(
                _SettingsGroupCard(
                  children: [
                    for (final post in items)
                      _row(
                        post.title,
                        () => _openPost(post),
                        description: communityPostMeta(post),
                      ),
                  ],
                ),
              );
            }
          }
        case '이용 제한 내역':
          children.add(
            _infoCard('이용 제한 내역이 없어요.', '커뮤니티 이용규칙을 지켜 주셔서 고마워요.'),
          );
        case '관심 키워드 설정':
          children.addAll([
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 4),
              child: Text(
                '키워드가 들어간 구인글이 올라오면 알려 드려요.',
                style: TextStyle(fontSize: 13, color: AppColors.textSubtle),
              ),
            ),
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
                  icon: const Icon(Icons.add, color: AppColors.accent),
                ),
              ),
            ),
            const SizedBox(height: 8),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4),
              child: Text(
                '등록한 키워드 ${_keywords.length}/10',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textIosPrimary,
                ),
              ),
            ),
            const SizedBox(height: 10),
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
          children.addAll([
            const Padding(
              padding: EdgeInsets.fromLTRB(6, 0, 6, 10),
              child: Text(
                '커뮤니티 탭을 열면 처음 보이는 게시판이에요.',
                style: TextStyle(fontSize: 13, color: AppColors.textSubtle),
              ),
            ),
            _SettingsGroupCard(
              children: [
                for (final value in ['팀원 모집', '지역', '캠퍼스'])
                  _choice(value, _demo.defaultBoard, _demo.setDefaultBoard),
              ],
            ),
          ]);
        case '화면 모드':
          children.add(
            _SettingsGroupCard(
              children: [
                for (final value in ['시스템 설정', '라이트 모드', '다크 모드'])
                  _choice(
                    value,
                    _demo.displayMode,
                    _demo.setDisplayMode,
                    note: value == '시스템 설정' ? '기기 설정을 따라가도록 선택해요.' : null,
                  ),
              ],
            ),
          );
        case '알림 설정':
          children.add(
            _SettingsGroupCard(
              children: [
                _toggle(
                  '매칭 결과',
                  _demo.notifyMatchResult,
                  (value) => _demo.updateNotificationSettings(
                    notifyMatchResult: value,
                  ),
                ),
                _toggle(
                  '수락 기한 알림',
                  _demo.notifyDeadline24h,
                  (value) => _demo.updateNotificationSettings(
                    notifyDeadline24h: value,
                  ),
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
              ],
            ),
          );
        case '화면 잠금':
          children.add(
            _SettingsGroupCard(
              children: [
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
              ],
            ),
          );
        case '캐시 데이터 삭제':
          children.add(
            _infoCard(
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
          children.add(
            _SettingsGroupCard(
              children: [
                const Padding(
                  padding: EdgeInsets.all(20),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '1.0.0',
                        style: TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textIosPrimary,
                        ),
                      ),
                      SizedBox(height: 6),
                      Text(
                        'PRO Z 1.0.0 · 최신 버전이에요.',
                        style: TextStyle(
                          fontSize: 13,
                          color: AppColors.textSubtle,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          );
        case '자주 묻는 질문':
          const questions = {
            '학교 인증은 얼마나 걸리나요?':
                '인증 자료를 등록하면 운영자가 확인해요. 마이페이지에서 심사 상태를 확인할 수 있어요.',
            '매칭 수락 기한이 지나면?':
                '수락하지 않은 자리가 있으면 매칭 화면에서 빈 역할의 진행 방법을 선택할 수 있어요.',
            '경험치는 어떻게 오르나요?': '마이페이지 › 나의 경험치에서 채울 항목을 확인할 수 있어요.',
          };
          children.add(
            _SettingsGroupCard(
              children: [
                for (final entry in questions.entries)
                  Theme(
                    data: Theme.of(
                      context,
                    ).copyWith(dividerColor: Colors.transparent),
                    child: ExpansionTile(
                      tilePadding: const EdgeInsets.symmetric(horizontal: 16),
                      childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 14),
                      title: Text(
                        'Q. ${entry.key}',
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textIosPrimary,
                        ),
                      ),
                      expandedAlignment: Alignment.centerLeft,
                      children: [
                        Text(
                          entry.value,
                          style: const TextStyle(
                            fontSize: 13,
                            height: 1.5,
                            color: AppColors.textSubtle,
                          ),
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          );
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
          children.add(
            _SettingsGroupCard(
              children: [
                for (final entry in notices.entries)
                  _row(
                    entry.key,
                    () => openSection<void>(
                      context,
                      _SettingsSubPage(
                        title: '공지사항',
                        children: [
                          _infoCard(
                            entry.key,
                            '${entry.value.$1}\n\n${entry.value.$2}',
                          ),
                        ],
                      ),
                    ),
                    description: entry.value.$1,
                  ),
              ],
            ),
          );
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
          children.add(
            _SettingsGroupCard(
              children: [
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
              ],
            ),
          );
        case '회원 탈퇴':
          children.addAll([
            _infoCard(
              '탈퇴하기 전에 확인해 주세요',
              '프로필, 활동 이력, 경험치가 모두 삭제되고 되돌릴 수 없어요. 진행 중인 팀에서는 자동으로 나가게 돼요.',
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(6, 16, 6, 8),
              child: Text(
                '탈퇴 이유 (선택)',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textSubtle,
                ),
              ),
            ),
            _SettingsGroupCard(
              children: [
                for (final reason in ['원하는 팀원을 찾기 어려워요', '사용 빈도가 낮아요', '기타'])
                  _choice(
                    reason,
                    _reason ?? '',
                    (value) => setState(
                      () => _reason = _reason == value ? null : value,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            _SettingsGroupCard(
              children: [
                CheckboxListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 14,
                    vertical: 4,
                  ),
                  title: const Text(
                    '안내를 모두 확인했어요',
                    style: TextStyle(
                      fontSize: 15,
                      color: AppColors.textIosPrimary,
                    ),
                  ),
                  value: _withdrawConfirmed,
                  onChanged: (value) =>
                      setState(() => _withdrawConfirmed = value == true),
                ),
              ],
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
          children.addAll([
            const SizedBox(height: 48),
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 312),
                child: Material(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(AppRadii.card),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(21, 23, 21, 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text(
                          '로그아웃할까요?',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textIosPrimary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          '다시 로그인하면 이어서 사용할 수 있어요.',
                          style: TextStyle(
                            fontSize: 13,
                            color: AppColors.textSubtle,
                          ),
                        ),
                        const SizedBox(height: 20),
                        Row(
                          children: [
                            Expanded(
                              child: FilledButton(
                                style: FilledButton.styleFrom(
                                  backgroundColor: AppColors.lavenderTag,
                                  foregroundColor: AppColors.textPrimary,
                                  minimumSize: const Size(0, 45),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                                onPressed: () => Navigator.pop(context),
                                child: const Text('취소'),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: FilledButton(
                                style: FilledButton.styleFrom(
                                  minimumSize: const Size(0, 45),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(14),
                                  ),
                                ),
                                onPressed: _logout,
                                child: const Text('로그아웃'),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ]);
      }
      if (_feedback case final feedback?) {
        children.addAll([
          const SizedBox(height: 12),
          ErrorBanner(message: feedback),
        ]);
      }
      return Form(
        key: _form,
        child: _SettingsSubPage(
          title: widget.title,
          bottom: bottom,
          children: children,
        ),
      );
    },
  );
}
