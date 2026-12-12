import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../core/config.dart';
import '../core/file_helper.dart';
import '../core/formatters.dart';
import '../models/demo_models.dart';
import '../state/demo_ui_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common_widgets.dart';
import 'login_screen.dart';
import 'matching_screen.dart' show ensureBioForAction, ensureSchoolApproved;
import 'onboarding_screen.dart';

class SectionPage extends StatelessWidget {
  const SectionPage({
    super.key,
    required this.title,
    required this.children,
    this.trailing,
    this.bottom,
    this.backLabel,
    this.topSpacing = 12,
  });

  final String title;
  final List<Widget> children;
  final Widget? trailing;
  final Widget? bottom;
  final String? backLabel;
  final double topSpacing;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: AppColors.background,
    body: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        FigmaSubPageHeader(
          title: title,
          backLabel: backLabel,
          trailing: trailing,
        ),
        Expanded(
          child: ListView(
            key: ValueKey(title),
            padding: EdgeInsets.fromLTRB(24, topSpacing, 24, 24),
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

Future<T?> openSection<T>(BuildContext context, Widget page) =>
    Navigator.of(context).push<T>(MaterialPageRoute(builder: (_) => page));

Text sectionTitle(String text, {double size = 15}) => Text(
  text,
  style: TextStyle(
    fontSize: size,
    fontWeight: FontWeight.w700,
    height: 1.45,
    color: AppColors.textPrimary,
  ),
);

Text sectionNote(String text, {double size = 13}) => Text(
  text,
  style: TextStyle(
    fontSize: size,
    height: 1.45,
    color: AppColors.textSecondary,
  ),
);

// 프로젝트 설명 block (45:2729): #F7F7FA, r20, p14, gap 8.
Widget sectionBlock(String title, String body) => Container(
  width: double.infinity,
  padding: const EdgeInsets.all(14),
  decoration: BoxDecoration(
    color: AppColors.p1Fill,
    borderRadius: BorderRadius.circular(20),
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
          color: AppColors.textPrimary,
        ),
      ),
      const SizedBox(height: 8),
      Text(
        body,
        style: const TextStyle(
          fontSize: 13,
          height: 1.5,
          color: AppColors.textPrimary,
        ),
      ),
    ],
  ),
);

ButtonStyle get sectionSecondaryButton => FilledButton.styleFrom(
  backgroundColor: AppColors.surface,
  foregroundColor: AppColors.textPrimary,
  side: const BorderSide(color: AppColors.border),
  shape: RoundedRectangleBorder(
    borderRadius: BorderRadius.circular(AppRadii.control),
  ),
);

/// 거절 label color (405:2876 `#5a3eae`); not in AppColors.
const _rejectText = Color(0xFF5A3EAE);

/// Placeholder color in 14-F inputs (388:796 `#8e92a0`); not in AppColors.
const _hintText = Color(0xFF8E92A0);

const _boards = {'ALL': '팀원 모집', 'REGION': '지역', 'CAMPUS': '캠퍼스'};
const _campusFields = [
  '인문·사회',
  '경영·경제',
  '공학·IT',
  '자연과학',
  '의약·보건',
  '예술·체육',
  '교육',
  '농림·해양',
];
const _examples = {
  'post-app-planner': '10분 전',
  'post-contest-designer': '32분 전',
  'post-semester-side-project': '1시간 전',
};
final _conditions = Expando<Map<String, (String, String, String, int)>>();

String communityPostMeta(CommunityPost post) {
  final age = DateTime.now().difference(post.createdAt);
  final time =
      _examples[post.id] ??
      (age.inMinutes < 1
          ? '방금 전'
          : age.inHours < 1
          ? '${age.inMinutes}분 전'
          : age.inDays < 1
          ? '${age.inHours}시간 전'
          : '${age.inDays}일 전');
  final place = post.scope == 'REGION' ? post.region : post.authorSchool;
  return '$place · $time · 댓글 ${post.comments.length}';
}

String _schoolKey(String name) =>
    name.replaceAll(RegExp(r'학교|서울캠퍼스|[ ·()]'), '').toLowerCase();

String _majorField(String major) {
  const terms = {
    '의약·보건': '의학|약학|간호|보건',
    '농림·해양': '농|산림|해양|수산',
    '교육': '교육|사범',
    '예술·체육': '디자인|예술|미술|체육|음악|공연',
    '경영·경제': '경영|경제|회계|무역|금융',
    '공학·IT': '공학|컴퓨터|소프트웨어|정보|전자|AI|전기',
    '자연과학': '과학|수학|물리|화학|생명|통계',
  };
  for (final entry in terms.entries) {
    if (RegExp(entry.value, caseSensitive: false).hasMatch(major)) {
      return entry.key;
    }
  }
  return '인문·사회';
}

class CommunityScreen extends StatefulWidget {
  const CommunityScreen({
    super.key,
    required this.demoState,
    required this.currentUserName,
    required this.currentUserSchool,
    required this.currentUserDepartment,
  });

  final DemoUiState demoState;
  final String currentUserName;
  final String currentUserSchool;
  final String currentUserDepartment;

  @override
  State<CommunityScreen> createState() => _CommunityScreenState();
}

class _CommunityScreenState extends State<CommunityScreen> {
  late String _tab = _boards.entries
      .firstWhere(
        (entry) => entry.value == widget.demoState.defaultBoard,
        orElse: () => _boards.entries.first,
      )
      .key;
  String _search = '';
  String _sort = '최신순';
  String _field = '전체 분야';
  Set<String> _regions = {};
  Set<String> _majors = {};

  Future<void> _select(String type) async {
    final (title, note, options, selected, multiple) = switch (type) {
      'sort' => (
        '게시판 정렬',
        '원하는 기준으로 모집글을 정렬해요.',
        ['최신순', '인기순'],
        {_sort},
        false,
      ),
      'regions' => (
        '지역 선택',
        '모집글을 확인할 지역을 선택해 주세요.',
        AppConfig.koreanRegions,
        _regions,
        true,
      ),
      _ when _tab == 'CAMPUS' => (
        '캠퍼스 전공 분야 선택',
        '여러 전공 분야를 선택할 수 있어요. 선택한 분야의 공고를 모아봐요.',
        _campusFields,
        _majors,
        true,
      ),
      _ => (
        '관련 분야 설정',
        '전체 분야 또는 관심 있는 분야의 모집글을 확인해요.',
        {
          ...AppConfig.communityFields,
          ...widget.demoState.posts.map((post) => post.category),
        }.toList(),
        {_field},
        false,
      ),
    };
    final selection = await _options(
      context,
      title,
      note,
      options,
      selected,
      multiple: multiple,
    );
    if (!mounted || selection == null) return;
    setState(() {
      if (type == 'sort') {
        _sort = selection.first;
      } else if (type == 'regions') {
        _regions = selection;
      } else if (multiple) {
        _majors = selection;
      } else {
        _field = selection.first;
      }
    });
  }

  List<CommunityPost> _visiblePosts() {
    final query = _search.trim().toLowerCase();
    final posts = widget.demoState.posts.where((post) {
      if (_tab == 'REGION' &&
          _regions.isNotEmpty &&
          !_regions.contains(post.region)) {
        return false;
      }
      if (_tab == 'CAMPUS') {
        if (_schoolKey(post.authorSchool) !=
            _schoolKey(widget.currentUserSchool)) {
          return false;
        }
        if (_majors.isNotEmpty &&
            !_majors.contains(_majorField(post.authorDepartment))) {
          return false;
        }
      } else if (_field != '전체 분야' && post.category != _field) {
        return false;
      }
      return query.isEmpty ||
          [
            post.title,
            post.summary,
            post.category,
            ...post.keywords,
            ...post.recruitingRoles,
          ].any((text) => text.toLowerCase().contains(query));
    }).toList();
    posts.sort((a, b) {
      if (_tab == 'ALL' && query.isEmpty && _field == '전체 분야') {
        int priority(CommunityPost post) => post.id.startsWith('demo-post-')
            ? 0
            : (_examples.containsKey(post.id) ? 1 : 2);
        final order = priority(a).compareTo(priority(b));
        if (order != 0) return order;
      }
      if (_sort == '인기순') {
        final order = (b.likes + b.comments.length).compareTo(
          a.likes + a.comments.length,
        );
        if (order != 0) return order;
      }
      return b.createdAt.compareTo(a.createdAt);
    });
    return posts;
  }

  void _openPostDetail(CommunityPost post) => openSection<void>(
    context,
    // 14-L 모집 정원 마감 (650:6742): closed posts of others open this page.
    post.isClosed && !post.isMine
        ? ClosedPostScreen(post: post)
        : ProjectDetailDemoScreen(
            demoState: widget.demoState,
            postId: post.id,
            currentUserName: widget.currentUserName,
            currentUserSchool: widget.currentUserSchool,
            currentUserDepartment: widget.currentUserDepartment,
          ),
  );

  // + 팀원 모집 글쓰기 (161:1420): h53, #6C4DC4, r14, 13pt bold, centered.
  Widget _writeButton() => SizedBox(
    height: 53,
    width: double.infinity,
    child: FilledButton(
      key: const Key('community-create-button'),
      onPressed: () async {
        // 05-WD 승인 전 이용 제한 (650:5993).
        final app = OnboardingScreen.appStateFor(widget.demoState);
        if (!await ensureSchoolApproved(context, app)) return;
        if (!mounted) return;
        await openSection<void>(
          context,
          _PostEditor(
            demoState: widget.demoState,
            name: widget.currentUserName,
            school: widget.currentUserSchool,
            department: widget.currentUserDepartment,
            initialScope: _tab,
          ),
        );
      },
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.p1Purple,
        foregroundColor: Colors.white,
        minimumSize: const Size(double.infinity, 53),
        padding: const EdgeInsets.symmetric(horizontal: 12),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        textStyle: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w700,
          height: 1.5,
        ),
      ),
      child: const Text('+ 팀원 모집 글쓰기'),
    ),
  );

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.demoState,
    builder: (context, _) {
      final posts = _visiblePosts();
      final filters = _tab == 'CAMPUS' ? _majors : _regions;
      return ColoredBox(
        color: AppColors.background,
        child: Column(
          children: [
            const FigmaTabHeader(title: '커뮤니티'),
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
                  // 커뮤니티 상단 탭 (161:1372): 112×44 tabs, 6pt gap.
                  Row(
                    children: [
                      for (final entry in _boards.entries)
                        Padding(
                          padding: EdgeInsets.only(
                            right: entry.key == 'CAMPUS' ? 0 : 6,
                          ),
                          child: SizedBox(
                            width: 112,
                            child: _boardTab(
                              entry.value,
                              selected: _tab == entry.key,
                              onTap: () => setState(() => _tab = entry.key),
                            ),
                          ),
                        ),
                    ],
                  ),
                  if (_tab != 'ALL') ...[
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            _tab == 'REGION' ? '지역 구인글' : '캠퍼스 구인글',
                            style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                              height: 1.5,
                              color: AppColors.p1Text,
                            ),
                          ),
                        ),
                        SizedBox(
                          width: 110,
                          child: _filterControl(
                            _tab == 'REGION' ? '지역 선택 ▾' : '분야 선택 ▾',
                            () =>
                                _select(_tab == 'REGION' ? 'regions' : 'field'),
                          ),
                        ),
                      ],
                    ),
                    if (filters.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Wrap(
                          spacing: 6,
                          runSpacing: 6,
                          children: [
                            for (final filter in filters)
                              FigmaTagPill(
                                label: filter,
                                onRemove: () =>
                                    setState(() => filters.remove(filter)),
                              ),
                          ],
                        ),
                      ),
                    const SizedBox(height: 10),
                    Text(
                      _tab == 'REGION'
                          ? '다른 대학교 구인글까지 지역별로 모아봐요. (예시: 서울)'
                          : '우리 학교(${widget.currentUserSchool}) 학생이 올린 구인글만 모아봐요.',
                      style: const TextStyle(
                        fontSize: 12,
                        height: 1.5,
                        color: AppColors.p1TextSub,
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 42,
                    child: TextField(
                      key: const Key('community-search-field'),
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppColors.textPrimary,
                      ),
                      decoration: InputDecoration(
                        // 제목·프로젝트 키워드 검색 (161:1381): #F7F7FA, r12.
                        hintText: '제목·프로젝트 키워드 검색',
                        filled: true,
                        fillColor: AppColors.p1Fill,
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 11,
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
                        hintStyle: const TextStyle(
                          color: AppColors.p1Text,
                          fontSize: 13,
                          height: 1.5,
                        ),
                      ),
                      onChanged: (value) => setState(() => _search = value),
                    ),
                  ),
                  const SizedBox(height: 12),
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
                            height: 1.5,
                            color: AppColors.p1Text,
                          ),
                        ),
                      ),
                      SizedBox(
                        width: 80,
                        child: _filterControl(_sort, () => _select('sort')),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        width: 84,
                        child: _filterControl('분야 ▾', () => _select('field')),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _fieldSummaryBar(
                    _tab == 'CAMPUS'
                        ? (_majors.isEmpty ? '전체 분야' : _majors.join(' · '))
                        : _field,
                    () => _select('field'),
                  ),
                  const SizedBox(height: 12),
                  if (posts.isEmpty)
                    const FigmaMutedBox(
                      color: AppColors.surface,
                      child: Text(
                        '선택한 조건에 맞는 모집글이 없어요.',
                        style: TextStyle(
                          fontSize: 13,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    )
                  else ...[
                    for (final (index, post) in posts.indexed) ...[
                      if (index > 0) const SizedBox(height: 12),
                      CommunityPostCard(
                        demoState: widget.demoState,
                        post: post,
                        onTap: () => _openPostDetail(post),
                      ),
                      if (index == 2) ...[
                        const SizedBox(height: 12),
                        _writeButton(),
                      ],
                    ],
                    if (posts.length < 3) ...[
                      const SizedBox(height: 12),
                      _writeButton(),
                    ],
                  ],
                  if (posts.isEmpty) ...[
                    const SizedBox(height: 12),
                    _writeButton(),
                  ],
                ],
              ),
            ),
          ],
        ),
      );
    },
  );
}

// 팀원 모집 tab (161:1373): selected #6C4DC4 / #F7F7FA, r12, h44, 13pt.
Widget _boardTab(
  String label, {
  required bool selected,
  required VoidCallback onTap,
}) {
  final radius = BorderRadius.circular(12);
  return Semantics(
    button: true,
    selected: selected,
    child: Material(
      color: selected ? AppColors.p1Purple : AppColors.p1Fill,
      borderRadius: radius,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        borderRadius: radius,
        child: SizedBox(
          height: 44,
          child: Center(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 13,
                height: 1.5,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
                color: selected ? Colors.white : AppColors.p1Text,
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

// 최신순 / 분야 ▾ (161:1385): #F7F7FA, r12, h32, px12, 13pt.
Widget _filterControl(String label, VoidCallback onTap) =>
    _fillButton(label, onTap, height: 32);

// 전체 분야 (161:1391): #F7F7FA, r12, h30, px12, 13pt.
Widget _fieldSummaryBar(String label, VoidCallback onTap) =>
    _fillButton(label, onTap, height: 30);

Widget _fillButton(String label, VoidCallback onTap, {required double height}) {
  final radius = BorderRadius.circular(12);
  return Material(
    color: AppColors.p1Fill,
    borderRadius: radius,
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      borderRadius: radius,
      child: Container(
        height: height,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        alignment: Alignment.centerLeft,
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            fontSize: 13,
            height: 1.5,
            color: AppColors.p1Text,
          ),
        ),
      ),
    ),
  );
}

class CommunityPostCard extends StatelessWidget {
  const CommunityPostCard({
    super.key,
    required this.demoState,
    required this.post,
    required this.onTap,
  });

  final DemoUiState demoState;
  final CommunityPost post;
  final VoidCallback onTap;

  // 게시글 카드 (161:1395): #ECECF1 border, r20, p14, gap 6.
  @override
  Widget build(BuildContext context) => Material(
    color: AppColors.surface,
    shape: RoundedRectangleBorder(
      side: const BorderSide(color: AppColors.p1CardBorder),
      borderRadius: BorderRadius.circular(20),
    ),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              post.title,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                height: 23 / 15,
                color: AppColors.p1Text,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              post.summary,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontSize: 12,
                height: 18 / 12,
                color: AppColors.p1TextSub,
              ),
            ),
            const SizedBox(height: 6),
            Row(
              children: [
                Expanded(
                  child: Text(
                    communityPostMeta(post),
                    style: const TextStyle(
                      fontSize: 11,
                      height: 17 / 11,
                      color: AppColors.p1TextSub,
                    ),
                  ),
                ),
                // App-only: scrap toggle, kept at the meta line height.
                SizedBox(
                  height: 17,
                  width: 32,
                  child: OverflowBox(
                    maxHeight: 40,
                    maxWidth: 40,
                    child: _bookmark(demoState, post.id, compact: true),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

Widget _bookmark(DemoUiState demo, String id, {bool compact = false}) {
  final saved = demo.scrappedPostIds.contains(id);
  final iconSize = compact ? 18.0 : 24.0;
  return IconButton(
    tooltip: saved ? '스크랩 취소' : '스크랩',
    onPressed: () => demo.togglePostScrap(id),
    visualDensity: compact ? VisualDensity.compact : null,
    icon: SvgPicture.asset(
      saved
          ? 'assets/icons/bookmark_filled.svg'
          : 'assets/icons/bookmark_outline.svg',
      width: iconSize,
      height: iconSize,
    ),
  );
}

Future<Set<String>?> _options(
  BuildContext context,
  String title,
  String note,
  List<String> options,
  Set<String> selected, {
  bool multiple = false,
}) {
  final selection = {...selected};
  return openSection<Set<String>>(
    context,
    _FigmaOptionPickerScreen(
      title: title,
      note: note,
      options: options,
      initialSelection: selection,
      multiple: multiple,
    ),
  );
}

class _FigmaOptionPickerScreen extends StatefulWidget {
  const _FigmaOptionPickerScreen({
    required this.title,
    required this.note,
    required this.options,
    required this.initialSelection,
    required this.multiple,
  });

  final String title;
  final String note;
  final List<String> options;
  final Set<String> initialSelection;
  final bool multiple;

  @override
  State<_FigmaOptionPickerScreen> createState() =>
      _FigmaOptionPickerScreenState();
}

class _FigmaOptionPickerScreenState extends State<_FigmaOptionPickerScreen> {
  late final Set<String> _selection = {...widget.initialSelection};

  void _toggle(String option) => setState(() {
    if (!widget.multiple) {
      _selection
        ..clear()
        ..add(option);
    } else if (!_selection.remove(option)) {
      _selection.add(option);
    }
  });

  @override
  Widget build(BuildContext context) {
    final topInset = MediaQuery.paddingOf(context).top;
    return Scaffold(
      backgroundColor: AppColors.background,
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(height: topInset, color: AppColors.surface),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    widget.title,
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                      height: 1.5,
                      color: AppColors.textPrimary,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                // 닫기 (161:1210): #F7F7FA, r12, 56×44.
                Material(
                  color: AppColors.p1Fill,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: InkWell(
                    onTap: () => Navigator.pop(context),
                    child: const SizedBox(
                      width: 56,
                      height: 44,
                      child: Center(
                        child: Text(
                          '닫기',
                          style: TextStyle(
                            fontSize: 13,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
            child: Text(
              widget.note,
              style: const TextStyle(
                fontSize: 12,
                height: 1.5,
                color: AppColors.textPrimary,
              ),
            ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
              children: [
                if (widget.multiple) ...[
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final tileWidth = (constraints.maxWidth - 16) / 3;
                      return Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          for (final option in widget.options)
                            _optionButton(
                              option,
                              selected: _selection.contains(option),
                              width: tileWidth,
                              onTap: () => _toggle(option),
                            ),
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: 12),
                  _optionButton(
                    '선택 초기화',
                    selected: false,
                    width: double.infinity,
                    onTap: () => setState(_selection.clear),
                  ),
                ] else
                  for (final option in widget.options)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _optionButton(
                        option,
                        selected: _selection.contains(option),
                        width: double.infinity,
                        onTap: () => _toggle(option),
                      ),
                    ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 16),
              child: SizedBox(
                height: 44,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    foregroundColor: Colors.white,
                    alignment: Alignment.centerLeft,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    // 적용하기 (161:1215): #6C4DC4, r14, h44.
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    textStyle: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      height: 1.5,
                    ),
                  ),
                  onPressed: () => Navigator.pop(context, _selection),
                  child: const Text('적용하기'),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _optionButton(
    String label, {
    required bool selected,
    required double width,
    required VoidCallback onTap,
  }) {
    // 선택 목록 item (161:1218): #F7F7FA, r12, h44, px12.
    final radius = BorderRadius.circular(12);
    return Material(
      color: selected ? AppColors.p1Purple : AppColors.p1Fill,
      shape: RoundedRectangleBorder(borderRadius: radius),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        borderRadius: radius,
        child: Container(
          width: width,
          height: 44,
          padding: const EdgeInsets.symmetric(horizontal: 12),
          alignment: Alignment.centerLeft,
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 13,
              height: 1.5,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
              color: selected ? Colors.white : AppColors.textPrimary,
            ),
          ),
        ),
      ),
    );
  }
}

class _PostEditor extends StatefulWidget {
  const _PostEditor({
    required this.demoState,
    required this.name,
    required this.school,
    required this.department,
    this.initialScope = 'ALL',
    this.existing,
  });

  final DemoUiState demoState;
  final String name;
  final String school;
  final String department;
  final String initialScope;
  final CommunityPost? existing;

  @override
  State<_PostEditor> createState() => _PostEditorState();
}

class _PostEditorState extends State<_PostEditor> {
  final _form = GlobalKey<FormState>();
  static const _suggestedRole = '서비스 / 비즈니스 기획자';
  late final _existing = widget.existing;
  late final _title = TextEditingController(text: _existing?.title);
  late final _description = TextEditingController(text: _existing?.description);
  late final _keywords = TextEditingController(
    text: _existing?.keywords.join(', '),
  );
  late final _roles = <String>{...?_existing?.recruitingRoles};
  late final _previous = _conditions[widget.demoState]?[_existing?.id];
  late String _scope = _existing?.scope ?? widget.initialScope;
  late String _field = _existing?.category ?? '서비스 기획';
  late String _region = '지역 무관';
  late bool _sameSchoolOnly = (_previous?.$1 ?? '같은 대학') == '같은 대학';
  late String _grade = _previous?.$2 ?? '무관';
  late bool _scoreCustomRange = false;
  late String _major = _previous?.$3 ?? '전공 무관';
  late int _maximum = (_existing?.maxMembers ?? 5).clamp(2, 10);
  late int _minimum = (_previous?.$4 ?? 3).clamp(2, _maximum);

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _keywords.dispose();
    super.dispose();
  }

  Future<void> _selectRoles() async {
    final result = await _options(
      context,
      '모집 역할 선택',
      '11개 분류에서 필요한 역할을 선택해 주세요.',
      {
        ...AppConfig.roleCategories.values.expand((roles) => roles),
        ..._roles,
      }.toList(),
      _roles,
      multiple: true,
    );
    if (mounted && result != null) {
      setState(
        () => _roles
          ..clear()
          ..addAll(result),
      );
    }
  }

  Future<void> _pickSingleOption({
    required String title,
    required String note,
    required List<String> options,
    required String current,
    required ValueChanged<String> onSelected,
  }) async {
    final result = await _options(context, title, note, options, {current});
    if (mounted && result != null && result.isNotEmpty) {
      setState(() => onSelected(result.first));
    }
  }

  void _save() {
    if (!_form.currentState!.validate()) return;
    final demo = widget.demoState;
    final title = _title.text.trim();
    final description = _description.text.trim();
    if (title.isEmpty || description.isEmpty) {
      showAppSnackBar(context, '제목과 프로젝트 설명을 입력해 주세요.', isError: true);
      return;
    }
    final summary = description.split(RegExp(r'(?<=\.)\s+|\n')).first;
    final keywords = _keywords.text
        .split(',')
        .map((word) => word.trim())
        .where((word) => word.isNotEmpty)
        .toSet()
        .toList();
    final roles = _roles.isEmpty ? ['역할 협의'] : _roles.toList();
    final schoolCondition = _sameSchoolOnly ? '같은 대학' : _region;
    final existing = _existing;
    if (existing == null) {
      demo.createPost(
        scope: _scope,
        title: title,
        summary: summary,
        description: description,
        category: _field,
        authorName: widget.name,
        authorSchool: widget.school,
        authorDepartment: widget.department,
        recruitingRoles: roles,
        keywords: keywords,
        maxMembers: _maximum,
        deadline: DateTime.now().add(const Duration(days: 14)),
      );
    } else {
      demo.updatePost(
        existing.id,
        title: title,
        summary: summary,
        description: description,
        category: _field,
        recruitingRoles: roles,
        keywords: keywords,
        maxMembers: _maximum,
      );
    }
    final post = existing == null
        ? demo.posts.first
        : demo.getPostById(existing.id)!;
    (_conditions[demo] ??= {})[post.id] = (
      schoolCondition,
      _grade,
      _major,
      _minimum,
    );
    if (existing != null) {
      Navigator.pop(context);
      return;
    }
    final extraRoles = roles.where((role) => role != _suggestedRole).toList();
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (context) => SectionPage(
          title: '모집글 게시 완료',
          backLabel: '커뮤니티',
          bottom: FilledButton(
            style: p1PrimaryButtonStyle,
            onPressed: () => Navigator.pop(context),
            child: const Text('돌아가기'),
          ),
          children: [
            const Text(
              '내가 작성한 모집글',
              style: TextStyle(fontSize: 12, color: AppColors.textPrimary),
            ),
            const SizedBox(height: 14),
            sectionTitle(post.title, size: 21),
            const SizedBox(height: 14),
            Text(
              communityPostMeta(post),
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 14),
            sectionBlock('프로젝트 설명', post.description),
            const SizedBox(height: 14),
            FigmaCard(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    '필요한 역할 · 팀 구성 조건',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      height: 1.5,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  _conditionSummaryRow(
                    '가입 분야 추천',
                    _roles.contains(_suggestedRole) ? _suggestedRole : '선택 안 함',
                  ),
                  _conditionSummaryRow(
                    '추가 모집 역할',
                    extraRoles.isEmpty ? '추가 역할 없음' : extraRoles.join(' · '),
                  ),
                  _conditionSummaryRow(
                    '대학',
                    _sameSchoolOnly
                        ? '같은 대학 · ${widget.school}'
                        : schoolCondition,
                  ),
                  _conditionSummaryRow('학년', _grade),
                  _conditionSummaryRow('전공', _major),
                  _conditionSummaryRow('인원', '$_minimum명 ~ $_maximum명'),
                ],
              ),
            ),
            const SizedBox(height: 14),
            const Text(
              '선택한 모집 조건으로 게시했어요.',
              style: TextStyle(fontSize: 12, color: AppColors.textPrimary),
            ),
          ],
        ),
      ),
    );
  }

  Widget _conditionSummaryRow(String label, String value) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 92,
          child: Text(
            label,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w700,
              height: 1.5,
              color: AppColors.textPrimary,
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(
              fontSize: 12,
              height: 1.5,
              color: AppColors.textPrimary,
            ),
          ),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final extraRoles = _roles.where((role) => role != _suggestedRole).toList();
    final suggestedSelected = _roles.contains(_suggestedRole);
    return Form(
      key: _form,
      child: SectionPage(
        title: _existing == null ? '팀원 모집 글쓰기' : '모집글 수정',
        backLabel: '커뮤니티',
        topSpacing: 12,
        bottom: FilledButton(
          key: const Key('community-form-submit'),
          style: p1PrimaryButtonStyle,
          onPressed: _save,
          child: Text(_existing == null ? '게시하기' : '저장하기'),
        ),
        children: [
          const Text(
            '제목',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 14),
          TextFormField(
            key: const Key('community-form-title'),
            controller: _title,
            style: const TextStyle(fontSize: 16, color: AppColors.textPrimary),
            // 제목 입력 (45:2658): #F7F7FA, r12, p14, 16pt.
            decoration: InputDecoration(
              hintText: '앱 서비스 기획자 한 분 구해요',
              contentPadding: const EdgeInsets.all(14),
              filled: true,
              fillColor: AppColors.p1Fill,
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
            validator: (text) => text!.trim().isEmpty ? '제목을 입력해 주세요.' : null,
          ),
          const SizedBox(height: 14),
          const Text(
            '프로젝트 설명',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 14),
          // 프로젝트 설명 입력 (45:2661): #F7F7FA, r20, p14, 16pt.
          TextFormField(
            controller: _description,
            minLines: 3,
            maxLines: 6,
            style: const TextStyle(
              fontSize: 16,
              height: 1.5,
              color: AppColors.textPrimary,
            ),
            decoration: InputDecoration(
              hintText: '캠퍼스 생활 앱을 같이 만들고 있어요.\n서비스 기획과 사용자 조사를 함께할 분을 찾아요.',
              contentPadding: const EdgeInsets.all(14),
              filled: true,
              fillColor: AppColors.p1Fill,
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
                  color: AppColors.primary,
                  width: 1.5,
                ),
              ),
            ),
            validator: (text) =>
                text!.trim().isEmpty ? '프로젝트 설명을 입력해 주세요.' : null,
          ),
          const SizedBox(height: 14),
          const Text(
            '필요한 역할 · 팀 구성 조건',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            '필요한 역할 추가',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            '회원가입 시 설정한 분야를 자동 추천했어요.',
            style: TextStyle(fontSize: 12, color: AppColors.p1TextSub),
          ),
          const SizedBox(height: 8),
          Material(
            color: suggestedSelected ? AppColors.primary : AppColors.p1Fill,
            // 가입 분야 추천 (161:1728): #F7F7FA, r12, h48.
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => setState(() {
                if (!_roles.remove(_suggestedRole)) {
                  _roles.add(_suggestedRole);
                }
              }),
              child: Container(
                height: 48,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                alignment: Alignment.centerLeft,
                child: Text(
                  _suggestedRole,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: suggestedSelected
                        ? FontWeight.w700
                        : FontWeight.w400,
                    color: suggestedSelected
                        ? Colors.white
                        : AppColors.textPrimary,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            '추천 분야를 누르면 필요한 역할에 추가돼요.',
            style: TextStyle(fontSize: 11, color: AppColors.p1TextSub),
          ),
          const SizedBox(height: 8),
          // 역할 검색하여 추가하기 (161:1732): #F7F7FA, r12, h48.
          Material(
            color: AppColors.p1Fill,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: _selectRoles,
              child: Container(
                height: 48,
                padding: const EdgeInsets.symmetric(horizontal: 12),
                alignment: Alignment.centerLeft,
                child: Text(
                  extraRoles.isEmpty ? '추가 역할 없음' : extraRoles.join(', '),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 14,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Align(
            alignment: Alignment.centerLeft,
            child: InkWell(
              onTap: _selectRoles,
              child: const Padding(
                padding: EdgeInsets.symmetric(vertical: 4),
                child: Text(
                  '11개 분류에서 역할 선택  ›',
                  style: TextStyle(fontSize: 12, color: AppColors.textPrimary),
                ),
              ),
            ),
          ),
          if (_existing == null) ...[
            const SizedBox(height: 14),
            const Text(
              '게시판 구분',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                height: 1.5,
                color: AppColors.p1Ink,
              ),
            ),
            const SizedBox(height: 8),
            FigmaDropdownField(
              value: _boards[_scope] ?? _boards.values.first,
              onTap: () => _pickSingleOption(
                title: '게시판 구분',
                note: '모집글을 올릴 게시판을 선택해 주세요.',
                options: _boards.values.toList(),
                current: _boards[_scope] ?? _boards.values.first,
                onSelected: (value) => _scope = _boards.entries
                    .firstWhere((entry) => entry.value == value)
                    .key,
              ),
            ),
          ],
          const SizedBox(height: 14),
          const Text(
            '분야',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              height: 1.5,
              color: AppColors.p1Ink,
            ),
          ),
          const SizedBox(height: 8),
          FigmaDropdownField(
            value: _field,
            onTap: () => _pickSingleOption(
              title: '관련 분야 설정',
              note: '모집글의 프로젝트 분야를 선택해 주세요.',
              options: AppConfig.communityFields.skip(1).toList(),
              current: _field,
              onSelected: (value) => _field = value,
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            '지역',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              height: 1.5,
              color: AppColors.p1Ink,
            ),
          ),
          const SizedBox(height: 8),
          FigmaDropdownField(
            value: _region,
            onTap: () => _pickSingleOption(
              title: '지역 선택',
              note: '함께 활동할 지역을 선택해 주세요.',
              options: ['지역 무관', ...AppConfig.koreanRegions],
              current: _region,
              onSelected: (value) => _region = value,
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            '대학 범위',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              height: 1.5,
              color: AppColors.p1Ink,
            ),
          ),
          const SizedBox(height: 8),
          InkWell(
            onTap: () => setState(() => _sameSchoolOnly = !_sameSchoolOnly),
            borderRadius: BorderRadius.circular(6),
            child: Row(
              children: [
                if (_sameSchoolOnly)
                  SvgPicture.asset(
                    'assets/icons/checkbox_checked.svg',
                    width: 20,
                    height: 20,
                  )
                else
                  Container(
                    width: 20,
                    height: 20,
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(4),
                      border: Border.all(
                        color: AppColors.borderDark,
                        width: 1.5,
                      ),
                    ),
                  ),
                const SizedBox(width: 8),
                const Expanded(
                  child: Text(
                    '같은 대학만',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.p1Ink,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            '같은 대학 학생만 추천받아요.',
            style: TextStyle(
              fontSize: 12,
              height: 1.5,
              color: AppColors.p1Gray,
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            '학년',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              height: 1.5,
              color: AppColors.p1Ink,
            ),
          ),
          const SizedBox(height: 8),
          FigmaDropdownField(
            value: _grade,
            onTap: () => _pickSingleOption(
              title: '학년 선택',
              note: '선호하는 학년을 선택해 주세요.',
              options: const ['무관', '1학년', '2학년', '3학년', '4학년 이상'],
              current: _grade,
              onSelected: (value) => _grade = value,
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            '개인 점수',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              height: 1.5,
              color: AppColors.p1Ink,
            ),
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: _radioBox(
                  label: '● 무관',
                  inactiveLabel: '○ 무관',
                  selected: !_scoreCustomRange,
                  onTap: () => setState(() => _scoreCustomRange = false),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: _radioBox(
                  label: '● 범위 지정',
                  inactiveLabel: '○ 범위 지정',
                  selected: _scoreCustomRange,
                  onTap: () => setState(() => _scoreCustomRange = true),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          const Text(
            '전공',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              height: 1.5,
              color: AppColors.p1Ink,
            ),
          ),
          const SizedBox(height: 8),
          FigmaDropdownField(
            value: _major,
            onTap: () => _pickSingleOption(
              title: '전공 선택',
              note: '선호하는 전공 분야를 선택해 주세요.',
              options: [
                '전공 무관',
                if (widget.department.isNotEmpty) widget.department,
                ..._campusFields,
              ],
              current: _major,
              onSelected: (value) => _major = value,
            ),
          ),
          const SizedBox(height: 14),
          Row(
            children: [
              const Expanded(
                child: Text(
                  '인원 범위',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppColors.borderDark,
                  ),
                ),
              ),
              Text(
                '$_minimum명 ~ $_maximum명',
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w700,
                  color: AppColors.borderDark,
                ),
              ),
            ],
          ),
          SliderTheme(
            data: SliderTheme.of(context).copyWith(
              activeTrackColor: AppColors.borderDark,
              inactiveTrackColor: const Color(0xFFDDDDDD),
              thumbColor: AppColors.borderDark,
              trackHeight: 4,
            ),
            child: RangeSlider(
              values: RangeValues(_minimum.toDouble(), _maximum.toDouble()),
              min: 2,
              max: 10,
              divisions: 8,
              onChanged: (values) => setState(() {
                _minimum = values.start.round();
                _maximum = values.end.round();
              }),
            ),
          ),
          const Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '최소 2명',
                style: TextStyle(fontSize: 11, color: AppColors.textMuted),
              ),
              Text(
                '최대 10명',
                style: TextStyle(fontSize: 11, color: AppColors.textMuted),
              ),
            ],
          ),
          const SizedBox(height: 14),
          const Text(
            '키워드',
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          TextFormField(
            controller: _keywords,
            decoration: const InputDecoration(
              hintText: '쉼표로 구분 (예: 모바일 앱, 서비스 기획)',
              contentPadding: EdgeInsets.all(14),
            ),
          ),
        ],
      ),
    );
  }

  Widget _radioBox({
    required String label,
    required String inactiveLabel,
    required bool selected,
    required VoidCallback onTap,
  }) => Material(
    color: selected ? AppColors.chatSent : AppColors.surface,
    shape: RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(selected ? 6 : AppRadii.control),
      side: BorderSide(
        color: selected ? const Color(0xFF696969) : AppColors.border,
      ),
    ),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 12),
        child: Text(
          selected ? label : inactiveLabel,
          style: TextStyle(
            fontSize: 12,
            fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
            color: AppColors.textPrimary,
          ),
        ),
      ),
    ),
  );
}

List<Widget> _postContent(
  DemoUiState demo,
  CommunityPost post, {
  String? label,
  String? helper,
}) {
  final conditions = _conditions[demo]?[post.id];
  final school = conditions?.$1 ?? (post.scope == 'CAMPUS' ? '같은 대학' : '지역 무관');
  final minimum = conditions?.$4;
  final (description, roles, size) = switch (post.id) {
    'post-app-planner' when conditions == null => (
      '캠퍼스 생활 앱을 같이 만들고 있어요.\n서비스 기획과 사용자 조사를 함께할 분을 찾아요.',
      '기획',
      '2–3명',
    ),
    'post-contest-designer' when conditions == null => (
      '기획 1명, 개발 1명이 함께하고 있어요.\n아이디어를 함께 구체화할 디자이너를 찾고 있어요.',
      '디자인',
      '3–4명',
    ),
    'post-semester-side-project' when conditions == null => (
      '작은 프로젝트부터 완성해 보고 싶어요.\n이번 학기 사이드 프로젝트를 함께할 분을 찾아요.',
      '역할 협의',
      '2–3명',
    ),
    _ => (
      post.description,
      post.recruitingRoles.join(' · '),
      minimum == null || minimum == post.maxMembers
          ? '${post.maxMembers}명'
          : '$minimum–${post.maxMembers}명',
    ),
  };
  return [
    Row(
      children: [
        const FigmaIconTile(
          assetPath: 'assets/icons/tile_mega_coral.svg',
          backgroundColor: AppColors.tileCoralBg,
          size: 26,
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            label ?? '팀원 모집 게시판',
            style: const TextStyle(
              fontSize: 12,
              height: 1.5,
              color: AppColors.p1Text,
            ),
          ),
        ),
      ],
    ),
    const SizedBox(height: 14),
    sectionTitle(post.title, size: 21),
    const SizedBox(height: 14),
    Text(
      communityPostMeta(post),
      style: const TextStyle(
        fontSize: 12,
        height: 1.5,
        color: AppColors.p1Text,
      ),
    ),
    const SizedBox(height: 14),
    sectionBlock('프로젝트 설명', description),
    const SizedBox(height: 14),
    sectionBlock(
      '필요한 역할 · 팀 구성 조건',
      '$roles · $school · ${conditions?.$2 ?? '학년 무관'}\n인원 $size · ${conditions?.$3 ?? '전공 무관'}',
    ),
    if (helper != null) ...[
      const SizedBox(height: 14),
      Text(
        helper,
        style: const TextStyle(
          fontSize: 12,
          height: 1.5,
          color: AppColors.p1Text,
        ),
      ),
    ],
  ];
}

class ProjectDetailDemoScreen extends StatefulWidget {
  const ProjectDetailDemoScreen({
    super.key,
    required this.demoState,
    required this.postId,
    required this.currentUserName,
    required this.currentUserSchool,
    this.currentUserDepartment = '',
    this.onEdit,
  });

  final DemoUiState demoState;
  final String postId;
  final String currentUserName;
  final String currentUserSchool;
  final String currentUserDepartment;
  final VoidCallback? onEdit;

  @override
  State<ProjectDetailDemoScreen> createState() =>
      _ProjectDetailDemoScreenState();
}

class _ProjectDetailDemoScreenState extends State<ProjectDetailDemoScreen> {
  final _comment = TextEditingController();

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.demoState,
    builder: (context, _) {
      final demo = widget.demoState;
      final post = demo.getPostById(widget.postId);
      if (post == null) {
        return const SectionPage(
          title: '게시글 상세',
          children: [Text('게시글을 찾을 수 없어요.')],
        );
      }
      final mine = post.isMine;
      final sent = demo.sentApplications
          .where((item) => item.postId == post.id)
          .firstOrNull;
      return SectionPage(
        title: '게시글 상세',
        trailing: _bookmark(demo, post.id),
        bottom: FilledButton(
          key: const Key('community-apply-button'),
          style: p1PrimaryButtonStyle,
          onPressed: mine
              ? () => openSection<void>(
                  context,
                  ReceivedApplicationsScreen(demoState: demo, postId: post.id),
                )
              : post.isClosed || post.isApplied
              ? null
              : () async {
                  // 14-B2 구인글 지원 · 자기소개 제한 (650:5857).
                  if (!await ensureBioForAction(context, demo)) return;
                  if (!context.mounted) return;
                  await openSection<void>(
                    context,
                    ApplyPostScreen(
                      demoState: demo,
                      post: post,
                      name: widget.currentUserName,
                      school: widget.currentUserSchool,
                      department: widget.currentUserDepartment,
                    ),
                  );
                },
          child: Text(
            mine
                ? '받은 지원서 보기'
                : post.isClosed
                ? '모집 마감'
                : post.isApplied
                ? '지원서 보냄'
                : '참여 문의하기',
          ),
        ),
        children: [
          ..._postContent(
            demo,
            post,
            helper: !mine && !post.isClosed && !post.isApplied
                ? '지원서를 보내 참여 의사를 전할 수 있어요.'
                : null,
          ),
          if (mine) ...[
            const SizedBox(height: 14),
            // Entry to 14-K 내 모집글 관리 (650:6694); 수정 · 마감 live there.
            OutlinedButton(
              key: const Key('community-manage-post-button'),
              style: p1OutlinedButtonStyle,
              onPressed: () => openSection<void>(
                context,
                ManagePostScreen(
                  demoState: demo,
                  postId: post.id,
                  onEdit:
                      widget.onEdit ??
                      () => openSection<void>(
                        context,
                        _PostEditor(
                          demoState: demo,
                          name: widget.currentUserName,
                          school: widget.currentUserSchool,
                          department: widget.currentUserDepartment,
                          existing: post,
                        ),
                      ),
                ),
              ),
              child: const Text('내 모집글 관리'),
            ),
          ],
          const SizedBox(height: 18),
          FigmaCard(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            child: Theme(
              data: Theme.of(context)
                  .copyWith(dividerColor: Colors.transparent),
              child: ExpansionTile(
                tilePadding: EdgeInsets.zero,
                title: sectionTitle('댓글 ${post.comments.length}', size: 13),
                children: [
                  for (final comment in post.comments)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(
                        comment.content,
                        style: const TextStyle(
                          fontSize: 13,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      subtitle: sectionNote(
                        '${comment.authorName} · ${formatDateTime(comment.createdAt)}',
                        size: 11,
                      ),
                    ),
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(
                      children: [
                        Expanded(
                          child: TextField(
                            key: const Key('community-comment-input'),
                            controller: _comment,
                            decoration: const InputDecoration(
                              hintText: '댓글을 남겨 주세요.',
                              isDense: true,
                              contentPadding: EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 10,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        TextButton(
                          key: const Key('community-comment-submit'),
                          onPressed: () {
                            final content = _comment.text.trim();
                            if (content.isEmpty) return;
                            demo.addComment(
                              postId: post.id,
                              authorName: widget.currentUserName,
                              authorSchool: widget.currentUserSchool,
                              content: content,
                            );
                            _comment.clear();
                          },
                          child: const Text('등록'),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (sent?.status == 'PENDING' && !post.isClosed)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: TextButton(
                // 14-I 지원 철회 (650:6477) confirmation sheet.
                onPressed: () async {
                  final picked = await showP1Sheet(
                    context,
                    title: '지원을 철회할까요?',
                    subtitle: post.title,
                    subtitleSize: 16,
                    body: '철회하면 모집자가 더 이상 내 지원서를 볼 수 없어요.',
                    bodyColor: AppColors.p1Text,
                    primary: '지원 철회하기',
                    secondary: '취소',
                    primaryDestructive: true,
                  );
                  if (picked == '지원 철회하기') demo.toggleApplyPost(post.id);
                },
                child: const Text('지원 취소'),
              ),
            ),
        ],
      );
    },
  );
}

class ApplyPostScreen extends StatefulWidget {
  const ApplyPostScreen({
    super.key,
    required this.demoState,
    required this.post,
    required this.name,
    required this.school,
    required this.department,
  });

  final DemoUiState demoState;
  final CommunityPost post;
  final String name;
  final String school;
  final String department;

  @override
  State<ApplyPostScreen> createState() => _ApplyPostScreenState();
}

class _ApplyPostScreenState extends State<ApplyPostScreen> {
  final _form = GlobalKey<FormState>();
  final _motivation = TextEditingController();
  final _portfolio = TextEditingController();
  late final _roles = widget.post.recruitingRoles.isEmpty
      ? ['역할 협의']
      : widget.post.recruitingRoles;
  late String _role = _roles.first;
  String? _fileName;

  @override
  void dispose() {
    _motivation.dispose();
    _portfolio.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_form.currentState!.validate()) return;
    final link = _portfolio.text.trim();
    final portfolioParts = [if (link.isNotEmpty) link, ?_fileName];
    final application = widget.demoState.submitApplication(
      postId: widget.post.id,
      applicantName: widget.name,
      applicantRole: _role,
      applicantSchool: widget.school,
      applicantDepartment: widget.department,
      motivation: _motivation.text.trim(),
      portfolioSummary: portfolioParts.join(' · '),
    );
    if (application == null) {
      showAppSnackBar(context, '이 모집글에는 지금 지원할 수 없어요.');
      return;
    }
    final title = widget.post.title;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (context) => SectionPage(
          title: '지원서를 보냈어요',
          backLabel: '게시글',
          bottom: FilledButton(
            style: p1PrimaryButtonStyle,
            onPressed: () => Navigator.pop(context),
            child: const Text('게시글로 돌아가기'),
          ),
          children: [
            sectionBlock('지원한 모집글', title),
            const SizedBox(height: 12),
            sectionNote('지원 결과는 알림에서 확인할 수 있어요.'),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Form(
    key: _form,
    child: SectionPage(
      title: '지원서 작성',
      backLabel: '게시글',
      topSpacing: 12,
      bottom: FilledButton(
        style: p1PrimaryButtonStyle,
        onPressed: _submit,
        child: const Text('지원서 보내기'),
      ),
      children: [
        const Text(
          '지원할 모집글',
          style: TextStyle(fontSize: 12, color: AppColors.textPrimary),
        ),
        const SizedBox(height: 14),
        sectionTitle(widget.post.title, size: 21),
        const SizedBox(height: 14),
        Text(
          communityPostMeta(widget.post),
          style: const TextStyle(fontSize: 12, color: AppColors.textPrimary),
        ),
        const SizedBox(height: 14),
        const Text(
          '지원 역할',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 14),
        // 지원 역할 입력 (388:792): #F7F7FA, r12, p14, 16pt.
        FigmaCard(
          elevated: false,
          radius: 12,
          color: AppColors.p1Fill,
          borderColor: Colors.transparent,
          padding: const EdgeInsets.all(14),
          onTap: _roles.length > 1
              ? () async {
                  final picked = await _options(
                    context,
                    '지원 역할',
                    '이 모집글에서 맡고 싶은 역할을 선택해 주세요.',
                    _roles,
                    {_role},
                  );
                  if (mounted && picked != null && picked.isNotEmpty) {
                    setState(() => _role = picked.first);
                  }
                }
              : null,
          child: Row(
            children: [
              Expanded(
                child: Text(
                  _role,
                  style: const TextStyle(
                    fontSize: 16,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              if (_roles.length > 1)
                SvgPicture.asset(
                  'assets/icons/dropdown_chevron.svg',
                  width: 16,
                  height: 16,
                ),
            ],
          ),
        ),
        if (_roles.length > 1) ...[
          const SizedBox(height: 8),
          Wrap(
            spacing: 7,
            runSpacing: 7,
            children: [
              for (final role in _roles)
                FigmaTagPill(
                  label: role,
                  selected: role == _role,
                  filledPrimary: true,
                  onTap: () => setState(() => _role = role),
                ),
            ],
          ),
        ],
        const SizedBox(height: 14),
        const Text(
          '자기소개 · 나를 어필해 주세요',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 14),
        // 자기소개 입력 (388:795): #F7F7FA, r20, p14, hint #8E92A0.
        TextFormField(
          controller: _motivation,
          minLines: 4,
          maxLines: 6,
          style: const TextStyle(
            fontSize: 16,
            height: 1.5,
            color: AppColors.textPrimary,
          ),
          decoration: InputDecoration(
            hintText:
                '이 팀에 함께하고 싶은 이유와 내 강점을 적어 주세요.\n예) 사용자 인터뷰를 10회 이상 진행해 봤어요.',
            hintStyle: const TextStyle(
              fontSize: 16,
              height: 1.5,
              color: _hintText,
            ),
            contentPadding: const EdgeInsets.all(14),
            filled: true,
            fillColor: AppColors.p1Fill,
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
                color: AppColors.primary,
                width: 1.5,
              ),
            ),
          ),
          validator: (text) => text!.trim().isEmpty ? '지원 동기를 입력해 주세요.' : null,
        ),
        const SizedBox(height: 14),
        const Text(
          '관련 경험 · 포트폴리오 (선택)',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w700,
            color: AppColors.textPrimary,
          ),
        ),
        const SizedBox(height: 14),
        // 포트폴리오 입력 (388:798): #F7F7FA, r12, p14, hint #8E92A0.
        TextField(
          controller: _portfolio,
          keyboardType: TextInputType.url,
          style: const TextStyle(fontSize: 16, color: AppColors.textPrimary),
          decoration: InputDecoration(
            hintText: '링크 입력 또는 파일 첨부',
            hintStyle: const TextStyle(
              fontSize: 16,
              height: 1.5,
              color: _hintText,
            ),
            contentPadding: const EdgeInsets.all(14),
            filled: true,
            fillColor: AppColors.p1Fill,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide.none,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide.none,
            ),
            // App-only attach button (no icon in 388:798); Figma 첨부 asset.
            suffixIcon: IconButton(
              tooltip: '파일 첨부',
              icon: SvgPicture.asset(
                'assets/icons/attach_file.svg',
                width: 20,
                height: 20,
              ),
              onPressed: () async {
                final file = await pickLocalFile();
                if (mounted && file != null) {
                  setState(() => _fileName = file.name);
                }
              },
            ),
          ),
        ),
        if (_fileName != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Align(
              alignment: Alignment.centerLeft,
              child: FigmaTagPill(
                label: _fileName!,
                onRemove: () => setState(() => _fileName = null),
              ),
            ),
          ),
        const SizedBox(height: 14),
        const Text(
          '보낸 지원서는 모집자만 볼 수 있어요.',
          style: TextStyle(fontSize: 12, color: AppColors.textPrimary),
        ),
      ],
    ),
  );
}

class ReceivedApplicationsScreen extends StatelessWidget {
  const ReceivedApplicationsScreen({
    super.key,
    required this.demoState,
    this.postId,
  });

  final DemoUiState demoState;
  final String? postId;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: demoState,
    builder: (context, _) {
      final applications = demoState.receivedApplications
          .where((app) => postId == null || app.postId == postId)
          .toList();
      final post = postId == null ? null : demoState.getPostById(postId!);
      final headingTitle =
          post?.title ??
          applications.map((app) => app.postTitle).toSet().join('\n');
      return SectionPage(
        title: '받은 지원서',
        backLabel: '알림',
        bottom: FilledButton(
          style: p1PrimaryButtonStyle,
          onPressed: () => Navigator.pop(context),
          child: const Text('커뮤니티로 돌아가기'),
        ),
        children: [
          if (headingTitle.isNotEmpty) ...[
            const Text(
              '내 모집글',
              style: TextStyle(fontSize: 12, color: AppColors.textPrimary),
            ),
            const SizedBox(height: 10),
            sectionTitle(headingTitle, size: 21),
            const SizedBox(height: 10),
          ],
          Text(
            '지원 ${applications.length}명 · 지원서는 팀장만 볼 수 있어요',
            style: const TextStyle(fontSize: 12, color: AppColors.textPrimary),
          ),
          if (applications.isEmpty) ...[
            const SizedBox(height: 12),
            sectionNote('아직 받은 지원서가 없어요.'),
          ],
          for (final (index, app) in applications.indexed)
            Padding(
              padding: const EdgeInsets.only(top: 14),
              child: FigmaCard(
                radius: 8,
                padding: const EdgeInsets.all(14),
                onTap: () => openSection<void>(
                  context,
                  ApplicationDetailScreen(
                    demoState: demoState,
                    application: app,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${app.applicantName} · ${app.applicantRole}',
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        _applicationBadge(app, index),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      _applicantMeta(app),
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    if (app.insightSummary.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      for (final line in app.insightSummary.split('\n'))
                        Padding(
                          padding: const EdgeInsets.only(bottom: 4),
                          child: Text(
                            line.startsWith('✓') ? line : '✓ $line',
                            style: const TextStyle(
                              fontSize: 13,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),
                    ],
                    const SizedBox(height: 4),
                    const Text(
                      '지원서 보기 ›',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      );
    },
  );

  Widget _applicationBadge(CommunityApplication app, int index) {
    final isStrong =
        app.status == 'ACCEPTED' || (app.status == 'PENDING' && index == 0);
    final label = app.status == 'PENDING'
        ? (index == 0
              ? '역할 적합 높음'
              : index == 1
              ? '역할 적합 보통'
              : '다른 역할 지원')
        : statusLabel(app.status);
    // Figma 405:2840 (#E3F7F2 / #12876F) & 405:2850 (#F1F1F5 / #5F6372), r10.
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: isStrong ? const Color(0xFFE3F7F2) : _statusClosedBg,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: isStrong ? const Color(0xFF12876F) : AppColors.p1TextSub,
        ),
      ),
    );
  }
}

String _applicantMeta(CommunityApplication app) => [
  app.applicantSchool,
  if (app.applicantGrade case final grade?) '$grade학년',
  app.applicantDepartment,
  if (app.peerRating case final rating?) '팀원 평가 ${rating.toStringAsFixed(1)}',
].where((text) => text.isNotEmpty).join(' · ');

class ApplicationDetailScreen extends StatelessWidget {
  const ApplicationDetailScreen({
    super.key,
    required this.demoState,
    required this.application,
  });

  final DemoUiState demoState;
  final CommunityApplication application;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: demoState,
    builder: (context, _) {
      final app =
          demoState.receivedApplications
              .where((item) => item.id == application.id)
              .firstOrNull ??
          application;
      void decide(String decision) {
        demoState.respondToApplication(app.id, decision);
        showAppSnackBar(
          context,
          decision == 'ACCEPTED' ? '지원서를 수락했어요.' : '지원서를 거절했어요.',
        );
      }

      return SectionPage(
        title: '지원서 상세',
        backLabel: '받은 지원서',
        bottom: app.status == 'PENDING'
            ? Row(
                children: [
                  Expanded(
                    child: FilledButton(
                      // 거절 (405:2875): white, #6C4DC4 border, #5A3EAE text.
                      style: p1PrimaryButtonStyle.copyWith(
                        backgroundColor: const WidgetStatePropertyAll(
                          AppColors.surface,
                        ),
                        foregroundColor: const WidgetStatePropertyAll(
                          _rejectText,
                        ),
                        side: const WidgetStatePropertyAll(
                          BorderSide(color: AppColors.p1Purple),
                        ),
                      ),
                      onPressed: () => decide('REJECTED'),
                      child: const Text('거절'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton(
                      style: p1PrimaryButtonStyle,
                      onPressed: () => decide('ACCEPTED'),
                      child: const Text('수락하기'),
                    ),
                  ),
                ],
              )
            : null,
        children: [
          Text(
            '${app.postTitle} · 지원서',
            style: const TextStyle(fontSize: 12, color: AppColors.textPrimary),
          ),
          const SizedBox(height: 12),
          sectionTitle('${app.applicantName} · ${app.applicantRole}', size: 21),
          const SizedBox(height: 10),
          Text(
            _applicantMeta(app),
            style: const TextStyle(fontSize: 12, color: AppColors.textPrimary),
          ),
          const SizedBox(height: 14),
          sectionBlock(
            '핵심 인사이트',
            app.insightSummary.isEmpty
                ? '아직 등록된 인사이트가 없어요.'
                : app.insightSummary,
          ),
          const SizedBox(height: 14),
          const Text(
            '자기소개 · 어필',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            app.motivation,
            style: const TextStyle(
              fontSize: 13,
              height: 1.5,
              color: AppColors.textPrimary,
            ),
          ),
          if (app.portfolioSummary.isNotEmpty) ...[
            const SizedBox(height: 14),
            const Text(
              '관련 경험 · 포트폴리오',
              style: TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: AppColors.textPrimary,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              app.portfolioSummary,
              style: const TextStyle(
                fontSize: 13,
                height: 1.5,
                color: AppColors.textPrimary,
              ),
            ),
          ],
          const SizedBox(height: 14),
          InkWell(
            onTap: () => showAppSnackBar(
              context,
              '${app.applicantName}님의 경험치·자격증 프로필을 확인했어요.',
            ),
            child: const Padding(
              padding: EdgeInsets.symmetric(vertical: 4),
              child: Text(
                '프로필(경험치 · 자격증) 보기 ›',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            app.status == 'PENDING'
                ? '수락하면 지원자와 24시간 안에 함께할지 정하는 대화가 열려요.'
                : statusLabel(app.status),
            style: const TextStyle(
              fontSize: 12,
              height: 1.5,
              color: AppColors.textSecondary,
            ),
          ),
        ],
      );
    },
  );
}

/// `14-K 모집글 수정·마감` (650:6694, section 15) — 내 모집글 관리.
/// Values read from the frame screenshot; see the A checklist.
class ManagePostScreen extends StatelessWidget {
  const ManagePostScreen({
    super.key,
    required this.demoState,
    required this.postId,
    required this.onEdit,
  });

  final DemoUiState demoState;
  final String postId;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: demoState,
    builder: (context, _) {
      final post = demoState.getPostById(postId);
      if (post == null) {
        return const SectionPage(
          title: '내 모집글 관리',
          children: [Text('게시글을 찾을 수 없어요.')],
        );
      }
      final applications = demoState.receivedApplications
          .where((item) => item.postId == post.id)
          .length;
      return SectionPage(
        title: '내 모집글 관리',
        bottom: FilledButton(
          style: p1PrimaryButtonStyle,
          onPressed: onEdit,
          child: const Text('모집글 수정하기'),
        ),
        children: [
          _PostStatusCard(
            title: post.title,
            meta:
                '커뮤니티 · ${post.category} · 모집 ${post.currentMembers} / '
                '${post.maxMembers}명 · 지원 $applications명',
            closed: post.isClosed,
          ),
          const SizedBox(height: 14),
          _ManageRow(
            title: '모집글 수정하기',
            body: '제목, 내용, 모집 역할과 인원을 고칠 수 있어요.',
            onTap: onEdit,
          ),
          const SizedBox(height: 14),
          _ManageRow(
            title: '받은 지원서 보기',
            body: '지원서는 모집글을 쓴 팀장만 볼 수 있어요.',
            onTap: () => openSection<void>(
              context,
              ReceivedApplicationsScreen(demoState: demoState, postId: post.id),
            ),
          ),
          const SizedBox(height: 14),
          _ManageRow(
            // App keeps the reopen toggle (Figma only draws 모집 마감하기).
            title: post.isClosed ? '모집 다시 열기' : '모집 마감하기',
            body: post.isClosed
                ? '다시 열면 지원을 받을 수 있어요.'
                : '마감하면 더 이상 지원을 받지 않아요.',
            onTap: () => demoState.togglePostClosed(post.id),
          ),
          const SizedBox(height: 14),
          const Text(
            '모집 인원이 다 차면 자동으로 마감돼요.',
            style: TextStyle(
              fontSize: 12,
              height: 1.5,
              color: AppColors.p1TextSub,
            ),
          ),
        ],
      );
    },
  );
}

/// `14-L 모집 정원 마감` (650:6742, section 15). Values read from the frame
/// screenshot; see the A checklist.
class ClosedPostScreen extends StatelessWidget {
  const ClosedPostScreen({super.key, required this.post});

  final CommunityPost post;

  @override
  Widget build(BuildContext context) => SectionPage(
    title: '모집이 마감됐어요',
    bottom: FilledButton(
      style: p1PrimaryButtonStyle,
      onPressed: () => Navigator.pop(context),
      child: const Text('다른 모집글 보기'),
    ),
    children: [
      _PostStatusCard(
        title: post.title,
        meta: '모집 ${post.currentMembers} / ${post.maxMembers}명 · 정원이 모두 찼어요.',
        closed: true,
      ),
      const SizedBox(height: 14),
      sectionBlock('더 이상 지원할 수 없어요', '정원이 채워진 모집글이에요.\n관심 분야의 다른 모집글을 찾아보세요.'),
    ],
  );
}

class _PostStatusCard extends StatelessWidget {
  const _PostStatusCard({
    required this.title,
    required this.meta,
    required this.closed,
  });

  final String title;
  final String meta;
  final bool closed;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: AppColors.p1Fill,
      borderRadius: BorderRadius.circular(20),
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
        const SizedBox(height: 8),
        Text(
          meta,
          style: const TextStyle(
            fontSize: 13,
            height: 1.5,
            color: AppColors.p1Text,
          ),
        ),
        const SizedBox(height: 8),
        // 상태 chip: same box as 15-T2 상태 · □ (650:7483) — r10, px8 py3.
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
          decoration: BoxDecoration(
            color: closed ? _statusClosedBg : AppColors.p1ModePillBg,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Text(
            closed ? '모집 마감' : '모집 중',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              height: 1.5,
              color: closed ? AppColors.p1TextSub : _rejectText,
            ),
          ),
        ),
      ],
    ),
  );
}

class _ManageRow extends StatelessWidget {
  const _ManageRow({
    required this.title,
    required this.body,
    required this.onTap,
  });

  final String title;
  final String body;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: AppColors.surface,
    shape: RoundedRectangleBorder(
      side: const BorderSide(color: AppColors.p1CardBorder),
      borderRadius: BorderRadius.circular(16),
    ),
    clipBehavior: Clip.antiAlias,
    child: InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.all(14),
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
            const SizedBox(height: 2),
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
    ),
  );
}

/// 모집 마감 chip fill — 15-T2 상태 chip `#f1f1f5` (650:7483); not in AppColors.
const _statusClosedBg = Color(0xFFF1F1F5);
