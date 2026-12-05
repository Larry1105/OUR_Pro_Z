import 'package:material_ui/material_ui.dart';

import '../core/config.dart';
import '../core/file_helper.dart';
import '../core/formatters.dart';
import '../models/demo_models.dart';
import '../state/demo_ui_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common_widgets.dart';

class SectionPage extends StatelessWidget {
  const SectionPage({
    super.key,
    required this.title,
    required this.children,
    this.trailing,
    this.bottom,
    this.backLabel,
    this.topSpacing = 76,
  });
  final String title;
  final List<Widget> children;
  final Widget? trailing;
  final Widget? bottom;
  final String? backLabel;
  final double topSpacing;
  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 17, 0),
            child: Row(
              children: [
                TextButton(
                  onPressed: () => Navigator.maybePop(context),
                  style: TextButton.styleFrom(
                    minimumSize: const Size(44, 40),
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.arrow_back,
                        size: 15,
                        semanticLabel: '뒤로',
                      ),
                      if (backLabel case final label?) ...[
                        const SizedBox(width: 7),
                        Text(label, style: const TextStyle(fontSize: 12)),
                      ],
                    ],
                  ),
                ),
                const Spacer(),
                ?trailing,
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 4, 24, 0),
            child: sectionTitle(title, size: 26),
          ),
          Expanded(
            child: ListView(
              key: ValueKey(title),
              padding: EdgeInsets.fromLTRB(24, topSpacing, 24, 24),
              children: children,
            ),
          ),
          if (bottom case final action?)
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 18),
              child: action,
            ),
        ],
      ),
    ),
  );
}

Future<T?> openSection<T>(BuildContext context, Widget page) =>
    Navigator.of(context).push<T>(MaterialPageRoute(builder: (_) => page));

Text sectionTitle(String text, {double size = 15}) => Text(
  text,
  style: TextStyle(fontSize: size, fontWeight: FontWeight.w700),
);

Text sectionNote(String text, {double size = 13}) => Text(
  text,
  style: TextStyle(fontSize: size, color: AppColors.textSecondary),
);

Widget sectionBlock(String title, String body) => FigmaMutedBox(
  bordered: false,
  padding: const EdgeInsets.all(14),
  child: Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [sectionTitle(title), const SizedBox(height: 8), Text(body)],
  ),
);

ButtonStyle get sectionSecondaryButton => FilledButton.styleFrom(
  backgroundColor: AppColors.surfaceMuted,
  foregroundColor: AppColors.textPrimary,
);

const _boards = {'ALL': '팀원 모집', 'REGION': '지역', 'CAMPUS': '캠퍼스'};
const _boardTitles = {
  'ALL': '팀원 모집 게시판',
  'REGION': '지역 구인글',
  'CAMPUS': '캠퍼스 구인글',
};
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
        '여러 전공 분야를 선택할 수 있어요.',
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

  Widget _writeButton() => Padding(
    padding: const EdgeInsets.symmetric(vertical: 12),
    child: FilledButton(
      key: const Key('community-create-button'),
      onPressed: () => openSection<void>(
        context,
        _PostEditor(
          demoState: widget.demoState,
          name: widget.currentUserName,
          school: widget.currentUserSchool,
          department: widget.currentUserDepartment,
          initialScope: _tab,
        ),
      ),
      style: FilledButton.styleFrom(
        minimumSize: const Size(0, 43),
        alignment: Alignment.centerLeft,
        padding: const EdgeInsets.symmetric(horizontal: 13),
        textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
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
      return Column(
        children: [
          const FigmaTabHeader(title: '커뮤니티'),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(20, 42, 20, 26),
              children: [
                Row(
                  children: [
                    for (final entry in _boards.entries)
                      Expanded(
                        child: Padding(
                          padding: EdgeInsets.only(
                            right: entry.key == 'CAMPUS' ? 0 : 7,
                          ),
                          child: _control(
                            entry.value,
                            () => setState(() => _tab = entry.key),
                            height: 44,
                            selected: _tab == entry.key,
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
                        child: sectionNote(
                          _tab == 'REGION'
                              ? '지역별로 구인글을 모아봐요.'
                              : '우리 학교(${widget.currentUserSchool}) 학생이 올린 구인글을 모아봐요.',
                        ),
                      ),
                      _control(
                        _tab == 'REGION' ? '지역 선택 ▾' : '분야 선택 ▾',
                        () => _select(_tab == 'REGION' ? 'regions' : 'field'),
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
                ],
                const SizedBox(height: 12),
                TextField(
                  key: const Key('community-search-field'),
                  style: const TextStyle(fontSize: 13),
                  decoration: const InputDecoration(
                    hintText: '제목·프로젝트 키워드 검색',
                    fillColor: AppColors.surfaceMuted,
                    isDense: true,
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 12,
                    ),
                    hintStyle: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 13,
                    ),
                  ),
                  onChanged: (value) => setState(() => _search = value),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(child: sectionTitle(_boardTitles[_tab]!)),
                    SizedBox(
                      width: 80,
                      child: _control(_sort, () => _select('sort')),
                    ),
                    const SizedBox(width: 5),
                    SizedBox(
                      width: 84,
                      child: _control('분야 ▾', () => _select('field')),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                _control(
                  _tab == 'CAMPUS'
                      ? (_majors.isEmpty ? '전체 분야' : _majors.join(' · '))
                      : _field,
                  () => _select('field'),
                  height: 30,
                ),
                const SizedBox(height: 12),
                if (posts.isEmpty)
                  const FigmaMutedBox(child: Text('선택한 조건에 맞는 모집글이 없어요.')),
                for (final (index, post) in posts.indexed) ...[
                  if (index > 0) const SizedBox(height: 12),
                  CommunityPostCard(
                    demoState: widget.demoState,
                    post: post,
                    onTap: () => openSection<void>(
                      context,
                      ProjectDetailDemoScreen(
                        demoState: widget.demoState,
                        postId: post.id,
                        currentUserName: widget.currentUserName,
                        currentUserSchool: widget.currentUserSchool,
                        currentUserDepartment: widget.currentUserDepartment,
                      ),
                    ),
                  ),
                  if (index == 2) _writeButton(),
                ],
                if (posts.length < 3) _writeButton(),
              ],
            ),
          ),
        ],
      );
    },
  );
}

Widget _control(
  String label,
  VoidCallback onTap, {
  double height = 32,
  bool selected = false,
}) => Semantics(
  selected: selected,
  child: FigmaCard(
    padding: EdgeInsets.zero,
    color: selected ? AppColors.primary : AppColors.surfaceMuted,
    onTap: onTap,
    child: Container(
      height: height,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      alignment: Alignment.centerLeft,
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 13,
          fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
          color: selected ? Colors.white : AppColors.textPrimary,
        ),
      ),
    ),
  ),
);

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
  @override
  Widget build(BuildContext context) => FigmaCard(
    onTap: onTap,
    padding: const EdgeInsets.fromLTRB(14, 14, 8, 6),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        sectionTitle(post.title),
        const SizedBox(height: 5),
        Text(
          post.summary,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 13, color: AppColors.textSecondary),
        ),
        Row(
          children: [
            Expanded(child: sectionNote(communityPostMeta(post), size: 11)),
            _bookmark(demoState, post.id, compact: true),
          ],
        ),
      ],
    ),
  );
}

Widget _bookmark(DemoUiState demo, String id, {bool compact = false}) {
  final saved = demo.scrappedPostIds.contains(id);
  return IconButton(
    tooltip: saved ? '스크랩 취소' : '스크랩',
    onPressed: () => demo.togglePostScrap(id),
    iconSize: compact ? 17 : 21,
    visualDensity: compact ? VisualDensity.compact : null,
    icon: Icon(saved ? Icons.bookmark : Icons.bookmark_border),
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
  return showFigmaBottomSheet<Set<String>>(
    context: context,
    title: title,
    subtitle: note,
    builder: (_) => StatefulBuilder(
      builder: (context, setSheetState) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final option in options)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(option),
              trailing: Icon(
                selection.contains(option)
                    ? (multiple ? Icons.check_box : Icons.radio_button_checked)
                    : (multiple
                          ? Icons.check_box_outline_blank
                          : Icons.radio_button_off),
                size: 20,
              ),
              onTap: () => setSheetState(() {
                if (!multiple) {
                  selection
                    ..clear()
                    ..add(option);
                } else if (!selection.remove(option)) {
                  selection.add(option);
                }
              }),
            ),
          if (multiple)
            TextButton(
              onPressed: () => setSheetState(selection.clear),
              child: const Text('선택 초기화'),
            ),
          const SizedBox(height: 8),
          FilledButton(
            onPressed: () => Navigator.pop(context, selection),
            child: const Text('적용하기'),
          ),
        ],
      ),
    ),
  );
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
  late String _school = _previous?.$1 ?? '같은 대학';
  late String _grade = _previous?.$2 ?? '학년 무관';
  late String _major = _previous?.$3 ?? '전공 무관';
  late int _maximum = _existing?.maxMembers ?? 3;
  late int _minimum = _previous?.$4 ?? 2;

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
    (_conditions[demo] ??= {})[post.id] = (_school, _grade, _major, _minimum);
    if (existing != null) {
      Navigator.pop(context);
      return;
    }
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (context) => SectionPage(
          title: '모집글 게시 완료',
          backLabel: '커뮤니티',
          bottom: FilledButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('커뮤니티로 돌아가기'),
          ),
          children: _postContent(
            demo,
            post,
            label: '내가 작성한 모집글',
            helper: '선택한 모집 조건으로 게시했어요.',
          ),
        ),
      ),
    );
  }

  Widget _select(
    String label,
    String current,
    List<String> options,
    ValueChanged<String> onSelect,
  ) => Padding(
    padding: const EdgeInsets.only(top: 12),
    child: DropdownButtonFormField<String>(
      key: ValueKey((label, current)),
      isExpanded: true,
      initialValue: current,
      decoration: InputDecoration(labelText: label),
      items: {...options, current}
          .map((value) => DropdownMenuItem(value: value, child: Text(value)))
          .toList(),
      onChanged: (value) {
        if (value != null) setState(() => onSelect(value));
      },
    ),
  );

  @override
  Widget build(BuildContext context) => Form(
    key: _form,
    child: SectionPage(
      title: _existing == null ? '팀원 모집 글쓰기' : '모집글 수정',
      backLabel: '커뮤니티',
      topSpacing: 30,
      bottom: FilledButton(
        key: const Key('community-form-submit'),
        onPressed: _save,
        child: Text(_existing == null ? '게시하기' : '저장하기'),
      ),
      children: [
        TextFormField(
          key: const Key('community-form-title'),
          controller: _title,
          decoration: const InputDecoration(labelText: '제목'),
          validator: (text) => text!.trim().isEmpty ? '제목을 입력해 주세요.' : null,
        ),
        const SizedBox(height: 14),
        TextFormField(
          controller: _description,
          minLines: 3,
          maxLines: 6,
          decoration: const InputDecoration(
            labelText: '프로젝트 설명',
            alignLabelWithHint: true,
          ),
          validator: (text) =>
              text!.trim().isEmpty ? '프로젝트 설명을 입력해 주세요.' : null,
        ),
        if (_existing == null)
          _select(
            '게시판 구분',
            _boards[_scope] ?? _boards.values.first,
            _boards.values.toList(),
            (value) => _scope = _boards.entries
                .firstWhere((entry) => entry.value == value)
                .key,
          ),
        _select(
          '분야',
          _field,
          AppConfig.communityFields.skip(1).toList(),
          (value) => _field = value,
        ),
        const SizedBox(height: 20),
        sectionTitle('필요한 역할 · 팀 구성 조건'),
        const SizedBox(height: 8),
        sectionNote('추천 역할을 누르면 필요한 역할에 추가돼요.'),
        const SizedBox(height: 6),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            FigmaTagPill(
              label: _suggestedRole,
              selected: _roles.contains(_suggestedRole),
              onTap: () => setState(() {
                if (!_roles.remove(_suggestedRole)) _roles.add(_suggestedRole);
              }),
            ),
            for (final role in _roles.where((role) => role != _suggestedRole))
              FigmaTagPill(
                label: role,
                selected: true,
                onRemove: () => setState(() => _roles.remove(role)),
              ),
          ],
        ),
        TextButton(
          onPressed: _selectRoles,
          child: const Text('11개 분류에서 역할 선택 ›'),
        ),
        _select('대학', _school, [
          '같은 대학',
          '같은 지역',
          '지역 무관',
        ], (value) => _school = value),
        _select('학년', _grade, [
          '학년 무관',
          '1학년',
          '2학년',
          '3학년',
          '4학년 이상',
        ], (value) => _grade = value),
        _select('전공', _major, [
          '전공 무관',
          if (widget.department.isNotEmpty) widget.department,
          ..._campusFields,
        ], (value) => _major = value),
        _select('최소 인원', '$_minimum명', [
          for (var i = 1; i <= _maximum; i++) '$i명',
        ], (value) => _minimum = int.parse(value.replaceAll('명', ''))),
        _select('최대 인원', '$_maximum명', [
          for (var i = _minimum; i <= 12; i++) '$i명',
        ], (value) => _maximum = int.parse(value.replaceAll('명', ''))),
        const SizedBox(height: 14),
        TextFormField(
          controller: _keywords,
          decoration: const InputDecoration(
            labelText: '키워드',
            hintText: '쉼표로 구분',
          ),
        ),
      ],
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
    Text(label ?? '팀원 모집 게시판', style: const TextStyle(fontSize: 12)),
    const SizedBox(height: 14),
    sectionTitle(post.title, size: 20),
    const SizedBox(height: 15),
    Text(communityPostMeta(post), style: const TextStyle(fontSize: 12)),
    const SizedBox(height: 13),
    sectionBlock('프로젝트 설명', description),
    const SizedBox(height: 14),
    sectionBlock(
      '필요한 역할 · 팀 구성 조건',
      '$roles · $school · ${conditions?.$2 ?? '학년 무관'}\n인원 $size · ${conditions?.$3 ?? '전공 무관'}',
    ),
    if (helper != null) ...[
      const SizedBox(height: 14),
      Text(helper, style: const TextStyle(fontSize: 12)),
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
          onPressed: mine
              ? () => openSection<void>(
                  context,
                  ReceivedApplicationsScreen(demoState: demo, postId: post.id),
                )
              : post.isClosed || post.isApplied
              ? null
              : () => openSection<void>(
                  context,
                  ApplyPostScreen(
                    demoState: demo,
                    post: post,
                    name: widget.currentUserName,
                    school: widget.currentUserSchool,
                    department: widget.currentUserDepartment,
                  ),
                ),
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
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              children: [
                OutlinedButton(
                  onPressed:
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
                  child: const Text('수정'),
                ),
                OutlinedButton(
                  onPressed: () => demo.togglePostClosed(post.id),
                  child: Text(post.isClosed ? '모집 다시 열기' : '모집 마감'),
                ),
              ],
            ),
          ],
          const SizedBox(height: 20),
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            title: sectionTitle('댓글 ${post.comments.length}', size: 13),
            children: [
              for (final comment in post.comments)
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(comment.content),
                  subtitle: sectionNote(
                    '${comment.authorName} · ${formatDateTime(comment.createdAt)}',
                    size: 11,
                  ),
                ),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      key: const Key('community-comment-input'),
                      controller: _comment,
                      decoration: const InputDecoration(
                        hintText: '댓글을 남겨 주세요.',
                      ),
                    ),
                  ),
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
            ],
          ),
          if (sent?.status == 'PENDING' && !post.isClosed)
            TextButton(
              onPressed: () => demo.toggleApplyPost(post.id),
              child: const Text('지원 취소'),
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
  bool _attach = false;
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
    final application = widget.demoState.submitApplication(
      postId: widget.post.id,
      applicantName: widget.name,
      applicantRole: _role,
      applicantSchool: widget.school,
      applicantDepartment: widget.department,
      motivation: _motivation.text.trim(),
      portfolioSummary: _attach
          ? [
              '활동 이력·포트폴리오 첨부',
              if (link.isNotEmpty) link,
              ?_fileName,
            ].join(' · ')
          : '',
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
          bottom: FilledButton(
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
      topSpacing: 38,
      bottom: FilledButton(onPressed: _submit, child: const Text('지원서 보내기')),
      children: [
        sectionBlock(
          '지원할 모집글',
          '${widget.post.title}\n${communityPostMeta(widget.post)}',
        ),
        const SizedBox(height: 16),
        sectionTitle('지원 역할'),
        const SizedBox(height: 8),
        Wrap(
          spacing: 7,
          runSpacing: 7,
          children: [
            for (final role in _roles)
              FigmaTagPill(
                label: role,
                selected: role == _role,
                onTap: () => setState(() => _role = role),
              ),
          ],
        ),
        const SizedBox(height: 16),
        sectionTitle('지원 동기 / 한 줄 소개'),
        const SizedBox(height: 8),
        TextFormField(
          controller: _motivation,
          minLines: 3,
          maxLines: 6,
          decoration: const InputDecoration(
            hintText: '이 팀에 함께하고 싶은 이유와 내 강점을 적어 주세요.',
          ),
          validator: (text) => text!.trim().isEmpty ? '지원 동기를 입력해 주세요.' : null,
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('활동 이력·포트폴리오 함께 첨부'),
          value: _attach,
          onChanged: (value) => setState(() => _attach = value),
        ),
        if (_attach) ...[
          TextField(
            controller: _portfolio,
            keyboardType: TextInputType.url,
            decoration: const InputDecoration(labelText: '포트폴리오 링크 (선택)'),
          ),
          TextButton(
            onPressed: () async {
              final file = await pickLocalFile();
              if (mounted && file != null) {
                setState(() => _fileName = file.name);
              }
            },
            child: Text(_fileName ?? '파일 첨부'),
          ),
        ],
        const SizedBox(height: 12),
        sectionBlock('지원서 안내', '지원서는 모집글을 작성한 사람에게 전달돼요.'),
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
      return SectionPage(
        title: '받은 지원서',
        bottom: OutlinedButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('돌아가기'),
        ),
        children: [
          if (post != null || applications.isNotEmpty)
            sectionBlock(
              '내 모집글',
              post?.title ??
                  applications.map((app) => app.postTitle).toSet().join('\n'),
            ),
          const SizedBox(height: 14),
          sectionTitle('지원 ${applications.length}명'),
          if (applications.isEmpty) sectionNote('아직 받은 지원서가 없어요.'),
          for (final app in applications)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: FigmaCard(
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
                          child: sectionTitle(
                            '${app.applicantName} · ${app.applicantRole}',
                          ),
                        ),
                        FigmaTagPill(label: statusLabel(app.status)),
                      ],
                    ),
                    const SizedBox(height: 7),
                    sectionNote(_applicantMeta(app)),
                    if (app.insightSummary.isNotEmpty) ...[
                      const SizedBox(height: 7),
                      Text(app.insightSummary),
                    ],
                    const SizedBox(height: 6),
                    sectionTitle('지원서 보기 ›', size: 13),
                  ],
                ),
              ),
            ),
        ],
      );
    },
  );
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
                      style: sectionSecondaryButton,
                      onPressed: () => decide('REJECTED'),
                      child: const Text('거절'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: FilledButton(
                      onPressed: () => decide('ACCEPTED'),
                      child: const Text('수락하기'),
                    ),
                  ),
                ],
              )
            : null,
        children: [
          sectionNote('${app.postTitle} · 지원서'),
          const SizedBox(height: 10),
          sectionTitle('${app.applicantName} · ${app.applicantRole}', size: 19),
          const SizedBox(height: 5),
          sectionNote(_applicantMeta(app)),
          const SizedBox(height: 16),
          sectionBlock(
            '핵심 인사이트',
            app.insightSummary.isEmpty
                ? '아직 등록된 인사이트가 없어요.'
                : app.insightSummary,
          ),
          const SizedBox(height: 16),
          sectionTitle('지원 동기'),
          const SizedBox(height: 6),
          Text(app.motivation),
          if (app.portfolioSummary.isNotEmpty) ...[
            const SizedBox(height: 16),
            sectionTitle('관련 경험 · 포트폴리오'),
            const SizedBox(height: 6),
            Text(app.portfolioSummary),
          ],
          const SizedBox(height: 16),
          sectionNote(
            app.status == 'PENDING'
                ? '수락하면 지원자와 24시간 안에 함께할지 정하는 대화가 열려요.'
                : statusLabel(app.status),
          ),
        ],
      );
    },
  );
}
