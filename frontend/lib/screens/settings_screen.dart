import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../core/api_exception.dart';
import '../models/api_models.dart';
import '../models/demo_models.dart';
import '../state/app_state.dart';
import '../state/demo_ui_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common_widgets.dart';
import '../widgets/conversation.dart';
import 'calendar_screen.dart';
import 'community_screen.dart';
import 'home_screen.dart';
import 'onboarding_screen.dart';

final _extraSettings = Expando<Map<String, bool>>();
final _aiConsentRecords = Expando<(bool, String)>();

/// Figma section 11 subpage scaffold (16-S1–S27): white page, glass back
/// button + 27px bold title (pt8 pb12 px24, gap14), body px24 py12 with
/// gap12, bottom CTA pt12 pb16 px24.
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
    return Scaffold(
      backgroundColor: AppColors.surface,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FigmaSubPageHeader(title: title),
          Expanded(
            child: ListView(
              key: ValueKey(title),
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
              children: [
                for (final (index, child) in children.indexed) ...[
                  if (index > 0) const SizedBox(height: 12),
                  child,
                ],
              ],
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

  // Figma 16-S 285:566 / 285:588: first header pt4 pb6; later headers are
  // boxes with a 1px #ECECF1 border, pt18 pb6. 26px tile + 16px bold title.
  Widget _sectionTitle(String title, {required bool isFirst}) {
    final icon = _sectionIcons[title];
    final row = SizedBox(
      height: 24,
      child: Row(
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
                fontSize: 16,
                fontWeight: FontWeight.w700,
                height: 1.5,
                color: AppColors.p1Text,
              ),
            ),
          ),
        ],
      ),
    );
    if (isFirst) {
      return Padding(
        padding: const EdgeInsets.only(top: 4, bottom: 6),
        child: row,
      );
    }
    return Container(
      padding: const EdgeInsets.only(top: 18, bottom: 6),
      decoration: BoxDecoration(
        border: Border.all(color: AppColors.p1CardBorder),
      ),
      child: row,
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
    return ListenableBuilder(
      listenable: Listenable.merge([appState, demoState]),
      builder: (context, _) => Scaffold(
        backgroundColor: AppColors.surface,
        body: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const FigmaSubPageHeader(title: '설정'),
            Expanded(
              child: ListView(
                key: const ValueKey('설정'),
                padding: const EdgeInsets.symmetric(
                  horizontal: 24,
                  vertical: 12,
                ),
                children: [
                  for (final (index, entry) in _groups.entries.indexed) ...[
                    _sectionTitle(entry.key, isFirst: index == 0),
                    for (final title in entry.value)
                      _mainRow(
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
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Figma 16-S row (285:568): py13 gap8, 15px #191A23 title, 14px #8E92A0
/// value, 16px #B4B7C2 `›`, all lh1.5.
Widget _mainRow(String title, VoidCallback onTap, {String? value}) => InkWell(
  onTap: onTap,
  child: Padding(
    padding: const EdgeInsets.symmetric(vertical: 13),
    child: Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              fontSize: 15,
              height: 1.5,
              color: AppColors.p1Text,
            ),
          ),
        ),
        if (value != null) ...[
          Text(
            value,
            style: const TextStyle(
              fontSize: 14,
              height: 1.5,
              color: Color(0xFF8E92A0), // Figma 285:570
            ),
          ),
          const SizedBox(width: 8),
        ],
        const Text(
          '›',
          style: TextStyle(
            fontSize: 16,
            height: 1.5,
            color: Color(0xFFB4B7C2), // Figma 285:571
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

  // ── Figma section 11 (16-S1–S27, 16-S9b) building blocks ──────────────

  static const _label13 = TextStyle(
    fontSize: 13,
    fontWeight: FontWeight.w700,
    height: 1.5,
    color: AppColors.p1Text,
  );
  static const _note13 = TextStyle(
    fontSize: 13,
    height: 1.5,
    color: AppColors.p1TextSub,
  );
  static const _muted = Color(0xFF8E92A0);

  Widget _label(String text) => Text(text, style: _label13);

  Widget _note(String text, {double size = 13}) =>
      Text(text, style: _note13.copyWith(fontSize: size));

  /// Figma 285:688 read-only field: #F7F7FA r12 p14, 15px.
  Widget _field(Widget child) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: AppColors.p1Fill,
      borderRadius: BorderRadius.circular(12),
    ),
    child: DefaultTextStyle.merge(
      style: const TextStyle(
        fontSize: 15,
        height: 1.5,
        color: AppColors.p1Text,
      ),
      child: child,
    ),
  );

  /// Figma 285:751–753 label + input (#F7F7FA r12 p14, 15px, hint #8E92A0).
  List<Widget> _input(
    String label,
    TextEditingController controller, {
    String? hint,
    bool obscure = false,
    TextInputType? keyboard,
    String? Function(String?)? validate,
    Widget? suffix,
  }) => [
    _label(label),
    TextFormField(
      controller: controller,
      obscureText: obscure,
      keyboardType: keyboard,
      validator: validate,
      style: const TextStyle(
        fontSize: 15,
        height: 1.5,
        color: AppColors.p1Text,
      ),
      decoration: _inputDecoration(hint, suffix),
    ),
  ];

  InputDecoration _inputDecoration(String? hint, Widget? suffix) =>
      InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(fontSize: 15, height: 1.5, color: _muted),
        filled: true,
        fillColor: AppColors.p1Fill,
        isDense: true,
        contentPadding: const EdgeInsets.all(14),
        suffixIcon: suffix == null
            ? null
            : Padding(
                padding: const EdgeInsets.only(right: 14),
                child: Align(
                  alignment: Alignment.centerRight,
                  widthFactor: 1,
                  child: suffix,
                ),
              ),
        counterText: '',
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
      );

  /// Figma 285:793 small pill button (white, 1px #ECECF1, r12, px8 py4,
  /// 12px).
  Widget _pillButton(String label, VoidCallback? onTap) => Material(
    color: AppColors.surface,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
      side: const BorderSide(color: AppColors.p1CardBorder),
    ),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        child: Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            height: 1.5,
            color: AppColors.p1Text,
          ),
        ),
      ),
    ),
  );

  /// Figma 285:719 / 330:638 list card: white, 1px #ECECF1, r8, p14, 14px
  /// bold title + 12px #5F6372 detail (gap3).
  Widget _infoCard(
    String title,
    String body, {
    VoidCallback? onTap,
    Widget? trailing,
  }) => Material(
    color: AppColors.surface,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(8),
      side: const BorderSide(color: AppColors.p1CardBorder),
    ),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(15),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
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
                  const SizedBox(height: 3),
                  Text(
                    body,
                    style: const TextStyle(
                      fontSize: 12,
                      height: 1.5,
                      color: AppColors.p1TextSub,
                    ),
                  ),
                ],
              ),
            ),
            ?trailing,
          ],
        ),
      ),
    ),
  );

  /// Figma 285:1064 article: #F7F7FA r8 p14 gap6, 14px bold + 13px #3F4250.
  Widget _article(String title, String body) => Container(
    width: double.infinity,
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: AppColors.p1Fill,
      borderRadius: BorderRadius.circular(8),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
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
  );

  List<Widget> _articles(Map<String, String> articles) => [
    for (final entry in articles.entries) _article(entry.key, entry.value),
  ];

  /// Figma 285:1102 / 285:1110 choice: r8 p14 gap12; selected #F4F0FF +
  /// 1px #6C4DC4, bold title, ● #5A3EAE; else white + 1px #ECECF1, ○
  /// #8E92A0 (16px). Optional 12px #8E92A0 note (285:1118).
  Widget _choice(
    String title,
    String selected,
    ValueChanged<String>? update, {
    String? note,
  }) {
    final on = title == selected;
    return Opacity(
      opacity: update == null ? 0.4 : 1,
      child: Material(
        color: on ? AppColors.p1ModePillBg : AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8),
          side: BorderSide(
            color: on ? AppColors.p1Purple : AppColors.p1CardBorder,
          ),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: update == null ? null : () => update(title),
          child: Padding(
            padding: const EdgeInsets.all(15),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          fontSize: 15,
                          height: 1.5,
                          fontWeight: on ? FontWeight.w700 : FontWeight.w400,
                          color: AppColors.p1Text,
                        ),
                      ),
                      if (note != null) ...[
                        const SizedBox(height: 2),
                        Text(
                          note,
                          style: const TextStyle(
                            fontSize: 12,
                            height: 1.5,
                            color: _muted,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Text(
                  on ? '●' : '○',
                  style: TextStyle(
                    fontSize: 16,
                    height: 1.5,
                    color: on ? const Color(0xFF5A3EAE) : _muted,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// Figma 285:1238 toggle row: 1px #ECECF1 (no radius), py12, gap12; 15px
  /// title + 12px #8E92A0 note (gap2); 44×26 toggle.
  Widget _toggle(
    String title,
    bool value,
    ValueChanged<bool>? change, {
    String? note,
  }) => DecoratedBox(
    decoration: BoxDecoration(
      border: Border.all(color: AppColors.p1CardBorder),
    ),
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 12),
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
                if (note != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    note,
                    style: const TextStyle(
                      fontSize: 12,
                      height: 1.5,
                      color: _muted,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 12),
          Semantics(
            toggled: value,
            label: title,
            child: Opacity(
              opacity: change == null ? 0.4 : 1,
              child: GestureDetector(
                onTap: change == null ? null : () => change(!value),
                child: SvgPicture.asset(
                  value
                      ? 'assets/icons/toggle_on.svg'
                      : 'assets/icons/toggle_off.svg',
                  width: 44,
                  height: 26,
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );

  Widget _extraToggle(String title, {bool initial = true, String? note}) =>
      _toggle(
        title,
        _extras[title] ?? initial,
        (value) => setState(() => _extras[title] = value),
        note: note,
      );

  /// Figma 285:1244 link row: py14, 15px title + '›' 16px #B4B7C2.
  Widget _linkRow(String title, VoidCallback onTap) => InkWell(
    onTap: onTap,
    child: Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Row(
        children: [
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                fontSize: 15,
                height: 1.5,
                color: AppColors.p1Text,
              ),
            ),
          ),
          const Text(
            '›',
            style: TextStyle(
              fontSize: 16,
              height: 1.5,
              color: Color(0xFFB4B7C2),
            ),
          ),
        ],
      ),
    ),
  );

  /// Figma 285:998 empty state: py60, gap6, 15px bold + 12px #8E92A0.
  Widget _empty(String title, String body) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 60),
    child: Column(
      children: [
        Text(
          title,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w700,
            height: 1.5,
            color: AppColors.p1Text,
          ),
        ),
        const SizedBox(height: 6),
        Text(
          body,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 12, height: 1.5, color: _muted),
        ),
      ],
    ),
  );

  String? _emailError(String? text) =>
      RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(text?.trim() ?? '')
      ? null
      : '이메일 주소를 확인해 주세요.';

  Widget _action(String label, VoidCallback? click) =>
      P1PrimaryButton(label: label, onTap: click);

  /// Figma 330:633 segmented control: #F7F7FA r8 p4 gap4; active white r12
  /// py8 shadow, 13px bold; inactive 13px #8E92A0.
  Widget _segment() => Container(
    padding: const EdgeInsets.all(4),
    decoration: BoxDecoration(
      color: AppColors.p1Fill,
      borderRadius: BorderRadius.circular(8),
    ),
    child: Row(
      children: [
        for (final (index, title) in ['글 스크랩', '공모전 스크랩'].indexed) ...[
          if (index > 0) const SizedBox(width: 4),
          Expanded(
            child: GestureDetector(
              onTap: () => setState(() => _contestScraps = index == 1),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 8),
                decoration: BoxDecoration(
                  color: _contestScraps == (index == 1)
                      ? AppColors.surface
                      : AppColors.p1Fill,
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: _contestScraps == (index == 1)
                      ? const [
                          BoxShadow(
                            color: Color(0x14000000),
                            offset: Offset(0, 1),
                            blurRadius: 3,
                          ),
                        ]
                      : null,
                ),
                child: Text(
                  title,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.5,
                    fontWeight: _contestScraps == (index == 1)
                        ? FontWeight.w700
                        : FontWeight.w400,
                    color: _contestScraps == (index == 1)
                        ? AppColors.p1Text
                        : _muted,
                  ),
                ),
              ),
            ),
          ),
        ],
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([widget.appState, _demo]),
    builder: (context, _) {
      final children = <Widget>[];
      Widget? bottom;
      switch (widget.title) {
        case '아이디': // 16-S1 (285:662)
          children.addAll([
            _label('아이디'),
            _field(SelectableText(_me?.friendCode ?? '—')),
            _note('아이디는 가입 후 바꿀 수 없어요.'),
          ]);
        case '이메일 인증': // 16-S2 (285:691)
          children.addAll([
            _label('가입 이메일'),
            _field(SelectableText(_me?.email ?? '—')),
            _infoCard(
              _demo.emailVerified ? '인증 완료' : '인증 대기 중',
              _demo.emailVerified
                  ? '시연 인증 상태가 완료로 표시돼요.'
                  : '메일함에서 인증 링크를 눌러 주세요.',
            ),
            _note('메일이 오지 않았다면 스팸함도 확인해 주세요.'),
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
        case '비밀번호 변경': // 16-S3 (285:726)
          children.addAll([
            ..._input(
              '현재 비밀번호',
              _mainField,
              obscure: true,
              hint: '현재 비밀번호 입력',
              validate: (text) => text!.isEmpty ? '현재 비밀번호를 입력해 주세요.' : null,
            ),
            ..._input(
              '새 비밀번호',
              _secondaryField,
              obscure: true,
              hint: '영문·숫자·특수문자 포함 8자 이상',
              validate: (text) =>
                  text!.length >= 8 &&
                      RegExp(r'[A-Za-z]').hasMatch(text) &&
                      RegExp(r'[0-9]').hasMatch(text)
                  ? null
                  : '영문과 숫자를 포함해 8자 이상 입력해 주세요.',
            ),
            ..._input(
              '새 비밀번호 확인',
              _confirmField,
              obscure: true,
              hint: '한 번 더 입력',
              validate: (text) =>
                  text == _secondaryField.text ? null : '새 비밀번호와 같아야 해요.',
            ),
          ]);
          bottom = _action(
            '변경하기',
            () => _unavailable('현재 서버에서 비밀번호 변경을 지원하지 않아요.', validate: true),
          );
        case '이메일 변경': // 16-S4 (285:762)
          children.addAll([
            _label('현재 이메일'),
            _field(Text(_me?.email ?? '—')),
            ..._input(
              '새 이메일',
              _mainField,
              hint: '새 이메일 입력',
              keyboard: TextInputType.emailAddress,
              validate: _emailError,
              suffix: _pillButton('인증번호 받기', () {
                final error = _emailError(_mainField.text);
                _unavailable(error ?? '현재 서버에서 이메일 인증번호 발송을 지원하지 않아요.');
              }),
            ),
            ..._input(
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
        case '기기 관리': // 16-S5 (285:800)
          children.addAll([
            _label('로그인된 기기 ${_demo.loggedInDevices.length}대'),
            for (final device in _demo.loggedInDevices)
              _infoCard(
                '${device['name']}${device['isCurrent'] == 'true' ? ' · 이 기기' : ''}',
                [
                  '마지막 접속',
                  ?device['lastActive'],
                  ?device['location'],
                ].join(' · '),
                trailing: device['isCurrent'] == 'true'
                    ? null
                    : _pillButton('로그아웃', () async {
                        final confirmed = await _confirm(
                          '기기 로그아웃',
                          '${device['name']}의 시연 접속 기록을 지워요.',
                          '로그아웃',
                        );
                        if (mounted && confirmed == true) {
                          _demo.removeDevice(device['id']!);
                        }
                      }),
              ),
            _note('모르는 기기가 있다면 로그아웃하고 비밀번호를 바꿔 주세요.', size: 12),
          ]);
        case '로그인 기록': // 16-S6 (285:837)
          children.addAll([
            for (final item in _demo.loginHistory)
              _infoCard(
                item['time']!,
                '${item['device']} · ${item['location']}',
              ),
          ]);
        case '내가 쓴 글': // 16-S7 (285:874)
          final posts = _demo.posts.where((post) => post.isMine).toList();
          if (posts.isEmpty) {
            children.add(_empty('작성한 글이 없어요.', '커뮤니티에서 모집글을 작성해 보세요.'));
          } else {
            children.addAll([
              for (final post in posts)
                _infoCard(
                  post.title,
                  communityPostMeta(post),
                  onTap: () => _openPost(post),
                ),
            ]);
          }
        case '내가 쓴 댓글': // 16-S8 (285:907)
          final me = _me;
          for (final post in _demo.posts) {
            for (final comment in post.comments.where(
              (comment) =>
                  me != null &&
                  comment.authorName == me.name &&
                  comment.authorSchool == (me.school ?? 'hanbit'),
            )) {
              children.add(
                _infoCard(
                  comment.content,
                  '${post.title} · ${contestDate(comment.createdAt)}',
                  onTap: () => _openPost(post),
                ),
              );
            }
          }
          if (children.isEmpty) {
            children.add(_empty('작성한 댓글이 없어요.', '관심 있는 글에 댓글을 남겨 보세요.'));
          }
        case '스크랩': // 16-S9 (285:940) / 16-S9b (330:614)
          children.add(_segment());
          if (_contestScraps) {
            final items = calendarContests(_demo)
                .where(
                  (contest) =>
                      _demo.scrappedContestNumbers.contains(contest.number),
                )
                .toList();
            if (items.isEmpty) {
              children.add(_empty('스크랩한 공모전이 없어요.', '캘린더에서 공모전을 스크랩해 보세요.'));
            }
            for (final contest in items) {
              children.add(
                _infoCard(
                  contest.title,
                  '${contest.category}${contest.endDate == null ? '' : ' · 마감 ${contestDate(contest.endDate!)}'}',
                  onTap: () => _openContest(contest),
                ),
              );
            }
          } else {
            final items = _demo.posts
                .where((post) => _demo.scrappedPostIds.contains(post.id))
                .toList();
            if (items.isEmpty) {
              children.add(_empty('스크랩한 글이 없어요.', '커뮤니티에서 모집글을 스크랩해 보세요.'));
            }
            for (final post in items) {
              children.add(
                _infoCard(
                  post.title,
                  communityPostMeta(post),
                  onTap: () => _openPost(post),
                ),
              );
            }
          }
        case '이용 제한 내역': // 16-S10 (285:973)
          children.add(_empty('이용 제한 내역이 없어요.', '커뮤니티 이용규칙을 지켜 주셔서 고마워요.'));
        case '관심 키워드 설정': // 16-S11 (285:1001)
          children.addAll([
            _note('키워드가 들어간 구인글이 올라오면 알려 드려요.'),
            TextField(
              controller: _mainField,
              maxLength: 40,
              onSubmitted: (_) => _addKeyword(),
              style: const TextStyle(
                fontSize: 15,
                height: 1.5,
                color: AppColors.p1Text,
              ),
              // App-only '추가' pill (Figma adds on submit only).
              decoration: _inputDecoration(
                '키워드 입력 (예: 공모전)',
                _pillButton('추가', _addKeyword),
              ),
            ),
            _label('등록한 키워드 ${_keywords.length}/10'),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final keyword in _keywords)
                  Material(
                    color: AppColors.p1ModePillBg,
                    shape: const StadiumBorder(
                      side: BorderSide(color: AppColors.p1Purple),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: InkWell(
                      onTap: () => setState(() => _keywords.remove(keyword)),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 13,
                          vertical: 7,
                        ),
                        child: Text(
                          '$keyword  ✕',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            height: 1.5,
                            color: Color(0xFF5A3EAE),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ]);
          bottom = _action('저장', _saveKeywords);
        case '커뮤니티 이용규칙': // 16-S12 (285:1039)
          children.addAll(
            _articles(const {
              '1. 서로 존중해요': '욕설, 비방, 차별 표현은 경고 없이 삭제될 수 있어요.',
              '2. 구인글은 구체적으로': '프로젝트 내용, 모집 역할, 기간을 함께 적어 주세요.',
              '3. 개인정보를 지켜요': '연락처는 팀 확정 후 채팅에서만 주고받아요.',
              '4. 신고와 제한': '신고가 쌓이면 글쓰기가 일정 기간 제한돼요.',
            }),
          );
        case '기본 게시판': // 16-S13 (285:1076)
          children.addAll([
            _note('커뮤니티 탭을 열면 처음 보이는 게시판이에요.'),
            // Figma-only '공고' board: the app has no such board → disabled.
            _choice('공고', _demo.defaultBoard, null),
            for (final value in ['지역', '캠퍼스', '팀원 모집'])
              _choice(value, _demo.defaultBoard, _demo.setDefaultBoard),
          ]);
        case '화면 모드': // 16-S14 (285:1118)
          children.addAll([
            for (final value in ['시스템 설정', '라이트 모드', '다크 모드'])
              _choice(
                value,
                _demo.displayMode,
                _demo.setDisplayMode,
                note: value == '시스템 설정' ? '기기 설정을 따라가요' : null,
              ),
          ]);
        case '알림 설정': // 16-S15 (285:1156)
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
        case '화면 잠금': // 16-S16 (285:1213)
          children.addAll([
            _toggle(
              '화면 잠금 사용',
              _demo.screenLockEnabled,
              _demo.toggleScreenLock,
              note: '앱을 열 때 비밀번호를 입력해요',
            ),
            _linkRow(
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
        case '캐시 데이터 삭제': // 16-S17 (285:1252)
          children.addAll([
            _infoCard(
              '캐시 데이터 ${_demo.cacheSizeMb}MB',
              '이미지와 첨부 파일 미리보기가 저장된 공간이에요.',
            ),
            _note('삭제해도 채팅, 게시글, 프로필 정보는 지워지지 않아요.'),
          ]);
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
        case '앱 버전': // 16-S18 (285:1284)
          children.addAll([
            const Padding(
              padding: EdgeInsets.only(top: 40, bottom: 30),
              child: Column(
                children: [
                  Text(
                    '1.0.0',
                    style: TextStyle(
                      fontSize: 28,
                      fontWeight: FontWeight.w700,
                      height: 1.5,
                      color: AppColors.p1Text,
                    ),
                  ),
                  SizedBox(height: 6),
                  Text('최신 버전을 사용 중이에요.', style: _note13),
                ],
              ),
            ),
            _infoCard('최신 버전', '1.0.0 · 2026.11.30 업데이트'),
          ]);
        case '자주 묻는 질문': // 16-S19 (285:1316)
          children.addAll(
            _articles(const {
              'Q. 학교 인증은 얼마나 걸리나요?': '운영자가 확인 후 보통 1~2일 안에 승인돼요.',
              'Q. 매칭 수락 기한이 지나면?': '수락하지 않은 자리는 빈 역할에 맞는 팀원을 다시 추천해요.',
              'Q. 경험치는 어떻게 오르나요?': '마이페이지 › 나의 경험치에서 채울 항목을 확인할 수 있어요.',
            }),
          );
        case '공지사항': // 16-S20 (285:1350)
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
          children.addAll([
            for (final entry in notices.entries)
              _infoCard(
                entry.key,
                entry.value.$1,
                onTap: () => openSection<void>(
                  context,
                  _SettingsSubPage(
                    title: '공지사항',
                    children: [
                      _article(
                        entry.key,
                        '${entry.value.$1}\n\n${entry.value.$2}',
                      ),
                    ],
                  ),
                ),
              ),
          ]);
        case '서비스 이용약관': // 16-S21 (285:1387)
          children.addAll(
            _articles(const {
              '제1조 (목적)': '이 약관은 PRO Z 서비스 이용 조건과 절차를 정해요.',
              '제2조 (회원 가입)': '학교 인증을 마친 대학생이 가입할 수 있어요.',
              '제3조 (금지 행위)': '타인 사칭, 부적절한 게시물·메시지는 제한돼요.',
            }),
          );
        case '개인정보 처리방침': // 16-S22 (285:1422)
          children.addAll(
            _articles(const {
              '수집하는 정보': '이메일, 학교, 학과, 학년, 학적 상태, 프로필 정보',
              '이용 목적': '학교 인증, 팀원 매칭, 서비스 알림',
              '보유 기간': '회원 탈퇴 시까지 보관 후 지체 없이 파기해요.',
            }),
          );
        case '청소년 보호정책': // 16-S23 (285:1457)
          children.addAll(
            _articles(const {
              '유해 정보 차단': '청소년에게 해로운 게시물은 바로 삭제하고 작성자를 제한해요.',
              '보호 책임자': '청소년 보호 관련 문의는 고객센터로 접수해 주세요.',
            }),
          );
        case '오픈소스 라이선스': // 16-S24 (285:1489)
          children.addAll([
            for (final entry in const {
              'Flutter': 'BSD 3-Clause',
              'Dart': 'BSD 3-Clause',
              'FastAPI': 'MIT License',
            }.entries)
              _infoCard(entry.key, entry.value),
          ]);
        case '동의 설정': // 16-S25 (285:1530)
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
            // App-only entry to Figma 16-S25A / 16-S25B AI 분석 동의.
            _linkRow(
              'AI 분석 동의',
              () => openSection<void>(
                context,
                _AiConsentScreen(
                  appState: widget.appState,
                  demoState: _demo,
                ),
              ),
            ),
          ]);
        case '회원 탈퇴': // 16-S26 (285:1577)
          children.addAll([
            _article(
              '탈퇴하기 전에 확인해 주세요',
              '프로필, 활동 이력, 경험치가 모두 삭제되고 되돌릴 수 없어요.\n진행 중인 팀에서는 자동으로 나가게 돼요.',
            ),
            _label('탈퇴 이유 (선택)'),
            for (final reason in ['원하는 팀원을 찾기 어려워요', '사용 빈도가 낮아요', '기타'])
              _choice(
                reason,
                _reason ?? '',
                (value) =>
                    setState(() => _reason = _reason == value ? null : value),
              ),
            // Figma 285:1618: '☑' 16px + 13px text, gap8.
            Semantics(
              checked: _withdrawConfirmed,
              child: InkWell(
                onTap: () =>
                    setState(() => _withdrawConfirmed = !_withdrawConfirmed),
                child: Row(
                  children: [
                    Text(
                      _withdrawConfirmed ? '☑' : '☐',
                      style: const TextStyle(
                        fontSize: 16,
                        height: 1.5,
                        color: AppColors.p1Text,
                      ),
                    ),
                    const SizedBox(width: 8),
                    const Text(
                      '안내를 모두 확인했어요',
                      style: TextStyle(
                        fontSize: 13,
                        height: 1.5,
                        color: AppColors.p1Text,
                      ),
                    ),
                  ],
                ),
              ),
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
        case '로그아웃': // 16-S27 (285:1624)
          Widget dialogButton(String label, bool primary, VoidCallback onTap) =>
              Expanded(
                child: Material(
                  color: primary ? AppColors.p1Purple : AppColors.p1Fill,
                  borderRadius: BorderRadius.circular(12),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: onTap,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Text(
                        label,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          height: 1.5,
                          color: primary ? Colors.white : AppColors.p1Text,
                        ),
                      ),
                    ),
                  ),
                ),
              );
          children.add(
            Padding(
              padding: const EdgeInsets.only(top: 80),
              child: Center(
                child: Container(
                  width: 312,
                  padding: const EdgeInsets.fromLTRB(21, 23, 21, 19),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.p1CardBorder),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x1F000000),
                        offset: Offset(0, 6),
                        blurRadius: 20,
                      ),
                    ],
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        '로그아웃할까요?',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w700,
                          height: 1.5,
                          color: AppColors.p1Text,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        '다시 로그인하면 이어서 사용할 수 있어요.',
                        textAlign: TextAlign.center,
                        style: _note13,
                      ),
                      const SizedBox(height: 18),
                      Row(
                        children: [
                          dialogButton(
                            '취소',
                            false,
                            () => Navigator.pop(context),
                          ),
                          const SizedBox(width: 8),
                          dialogButton('로그아웃', true, _logout),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          );
      }
      if (_feedback case final feedback?) {
        children.add(ErrorBanner(message: feedback));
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

/// Figma 16-S25A AI 분석 동의 상세 (650:7266) and 16-S25B AI 동의 철회·재동의
/// (650:7312).
class _AiConsentScreen extends StatefulWidget {
  const _AiConsentScreen({required this.appState, required this.demoState});

  final AppState appState;
  final DemoUiState demoState;

  @override
  State<_AiConsentScreen> createState() => _AiConsentScreenState();
}

class _AiConsentScreenState extends State<_AiConsentScreen> {
  bool _busy = false;

  String _formatDate(DateTime dt) {
    final local = dt.toLocal();
    final m = local.month.toString().padLeft(2, '0');
    final d = local.day.toString().padLeft(2, '0');
    return '${local.year}.$m.$d';
  }

  (bool, String) get _record {
    final server = widget.appState.me?.latestAiAnalysisConsent;
    if (server != null) {
      final date = server.recordedAt != null
          ? _formatDate(server.recordedAt!)
          : _formatDate(DateTime.now());
      return (server.accepted, date);
    }
    return _aiConsentRecords[widget.demoState] ?? (true, '2026.11.30');
  }

  Future<void> _setAccepted(bool accepted) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await widget.appState.updateProfile({
        'consent': {'policy_version': 'ai-analysis-v1', 'accepted': accepted},
      });
    } on ApiException catch (e) {
      if (mounted) showAppSnackBar(context, e.message, isError: true);
    } finally {
      _aiConsentRecords[widget.demoState] = (
        accepted,
        _formatDate(DateTime.now()),
      );
      if (mounted) {
        setState(() => _busy = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final (accepted, date) = _record;
    if (accepted) {
      return P1FlowPage(
        title: 'AI 분석 동의',
        bottom: P1PrimaryButton(
          label: '확인',
          onTap: () => Navigator.pop(context),
        ),
        children: [
          P1InfoCard(
            title: '자기소개서 AI 분석',
            body: '$date 동의',
            child: const P1Tag(label: '동의함', tone: P1TagTone.green),
          ),
          const P1InfoCard(
            title: '수집 항목',
            body: '자기소개서 · 전문 분야 · 활동 이력',
          ),
          const P1InfoCard(
            title: '이용 목적',
            body: '추천 매칭과 역할 분석에 사용해요.',
          ),
          const P1InfoCard(
            title: '보관 기간',
            body: '동의를 철회하면 분석 결과를 더 이상 사용하지 않아요.',
          ),
          P1OutlineButton.danger(
            label: '동의 철회하기',
            onTap: _busy ? null : () => _setAccepted(false),
          ),
        ],
      );
    }
    return P1FlowPage(
      title: 'AI 분석 동의',
      bottom: P1PrimaryButton(
        label: '다시 동의하기',
        onTap: _busy ? null : () => _setAccepted(true),
      ),
      children: [
        P1InfoCard(
          title: 'AI 분석 동의를 철회했어요',
          body: '$date 철회',
          child: const P1Tag(label: '철회함', tone: P1TagTone.grey),
        ),
        const P1InfoCard(
          title: '철회 후에는',
          body: 'AI 분석 결과가 추천 매칭에 쓰이지 않아요.\n언제든 다시 동의할 수 있어요.',
        ),
        const P1Note('철회에 따른 매칭 영향은 운영 정책 확인이 필요해요.'),
      ],
    );
  }
}
