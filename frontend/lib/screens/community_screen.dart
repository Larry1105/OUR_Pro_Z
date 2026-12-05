import 'package:material_ui/material_ui.dart';

import '../core/formatters.dart';
import '../models/demo_models.dart';
import '../state/demo_ui_state.dart';
import '../theme/app_theme.dart';
import '../widgets/common_widgets.dart';

/// Figma 14 커뮤니티 & 17 프로젝트 상세 — 흑·백 와이어프레임 기준, STRICTLY UI-ONLY (ZERO HTTP!)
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
  String _tab = 'ALL'; // ALL(팀원 모집), REGION(지역 공고), CAMPUS(학교 공고)
  String _searchQuery = '';
  String _selectedCategory = '전체';
  String _sortBy = '최신순';
  bool _onlyOpen = false;

  static const _categories = ['전체', 'IT/AI', '앱/웹 개발', '과학/공학', '마케팅/기획', '디자인'];

  Future<void> _openPostForm({CommunityPost? existing}) async {
    final titleCtrl = TextEditingController(text: existing?.title ?? '');
    final summaryCtrl = TextEditingController(text: existing?.summary ?? '');
    final descCtrl = TextEditingController(text: existing?.description ?? '');
    final rolesCtrl = TextEditingController(
      text: existing?.recruitingRoles.join(', ') ?? '프론트엔드, 디자인',
    );
    final keywordsCtrl = TextEditingController(
      text: existing?.keywords.join(', ') ?? 'campus-map, web-service',
    );
    String scope = existing?.scope ?? (_tab == 'CAMPUS' ? 'CAMPUS' : 'REGION');
    String category = existing?.category ?? 'IT/AI';
    int maxMembers = existing?.maxMembers ?? 4;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => Padding(
          padding: EdgeInsets.only(
            left: 18,
            right: 18,
            top: 18,
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
          ),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  existing == null ? '팀 모집 글쓰기' : '모집글 수정',
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 12),
                SegmentedButton<String>(
                  segments: const [
                    ButtonSegment(value: 'REGION', label: Text('지역 공고')),
                    ButtonSegment(value: 'CAMPUS', label: Text('학교 공고')),
                  ],
                  selected: {scope},
                  onSelectionChanged: (s) => setModalState(() => scope = s.first),
                ),
                const SizedBox(height: 10),
                TextField(
                  key: const Key('community-form-title'),
                  controller: titleCtrl,
                  decoration: const InputDecoration(labelText: '제목'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: summaryCtrl,
                  decoration: const InputDecoration(labelText: '한 줄 요약'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: descCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(labelText: '상세 소개'),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  initialValue: category,
                  decoration: const InputDecoration(labelText: '분야'),
                  items: _categories
                      .where((c) => c != '전체')
                      .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setModalState(() => category = v);
                  },
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: rolesCtrl,
                  decoration: const InputDecoration(labelText: '모집 역할 (쉼표 구분)'),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: keywordsCtrl,
                  decoration: const InputDecoration(labelText: '키워드 (쉼표 구분)'),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<int>(
                  initialValue: maxMembers,
                  decoration: const InputDecoration(labelText: '모집 정원'),
                  items: [2, 3, 4, 5, 6]
                      .map((n) => DropdownMenuItem(value: n, child: Text('$n명')))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setModalState(() => maxMembers = v);
                  },
                ),
                const SizedBox(height: 14),
                FilledButton(
                  key: const Key('community-form-submit'),
                  onPressed: () {
                    final title = titleCtrl.text.trim();
                    if (title.isEmpty) return;
                    final roles = rolesCtrl.text
                        .split(',')
                        .map((e) => e.trim())
                        .where((e) => e.isNotEmpty)
                        .toList();
                    final keywords = keywordsCtrl.text
                        .split(',')
                        .map((e) => e.trim())
                        .where((e) => e.isNotEmpty)
                        .toList();
                    if (existing == null) {
                      widget.demoState.createPost(
                        scope: scope,
                        title: title,
                        summary: summaryCtrl.text.trim().isEmpty
                            ? title
                            : summaryCtrl.text.trim(),
                        description: descCtrl.text.trim().isEmpty
                            ? title
                            : descCtrl.text.trim(),
                        category: category,
                        authorName: widget.currentUserName,
                        authorSchool: widget.currentUserSchool,
                        authorDepartment: widget.currentUserDepartment,
                        recruitingRoles: roles.isEmpty ? ['팀원'] : roles,
                        keywords: keywords,
                        maxMembers: maxMembers,
                        deadline: DateTime.now().add(const Duration(days: 14)),
                      );
                    } else {
                      widget.demoState.updatePost(
                        existing.id,
                        title: title,
                        summary: summaryCtrl.text.trim(),
                        description: descCtrl.text.trim(),
                        category: category,
                        recruitingRoles: roles,
                        keywords: keywords,
                        maxMembers: maxMembers,
                      );
                    }
                    Navigator.of(ctx).pop();
                    showAppSnackBar(
                      context,
                      existing == null
                          ? '모집글이 로컬 목록에 등록되었습니다 (서버 요청 없음).'
                          : '모집글이 수정되었습니다 (서버 요청 없음).',
                    );
                  },
                  child: Text(existing == null ? '게시하기' : '수정 완료'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.demoState,
      builder: (context, _) {
        var filtered = widget.demoState.posts.where((p) {
          if (_tab != 'ALL' && p.scope != _tab) return false;
          if (_selectedCategory != '전체' && p.category != _selectedCategory) {
            return false;
          }
          if (_onlyOpen && p.isClosed) return false;
          if (_searchQuery.trim().isNotEmpty) {
            final q = _searchQuery.toLowerCase();
            final hit = p.title.toLowerCase().contains(q) ||
                p.summary.toLowerCase().contains(q) ||
                p.keywords.any((k) => k.toLowerCase().contains(q));
            if (!hit) return false;
          }
          return true;
        }).toList();

        if (_sortBy == '인기순') {
          filtered.sort((a, b) => b.likes.compareTo(a.likes));
        } else if (_sortBy == '마감임박') {
          filtered.sort((a, b) => a.deadline.compareTo(b.deadline));
        } else {
          filtered.sort((a, b) => b.createdAt.compareTo(a.createdAt));
        }

        return Column(
          children: [
            const WireframeTabHeader(
              title: '커뮤니티',
              subtitle: '학교 안팎의 팀원 모집 소식',
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(18),
                children: [
                  SegmentedButton<String>(
                    segments: const [
                      ButtonSegment(value: 'ALL', label: Text('팀원 모집')),
                      ButtonSegment(value: 'REGION', label: Text('지역 공고')),
                      ButtonSegment(value: 'CAMPUS', label: Text('학교 공고')),
                    ],
                    selected: {_tab},
                    onSelectionChanged: (s) => setState(() => _tab = s.first),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    key: const Key('community-search-field'),
                    decoration: const InputDecoration(
                      hintText: '제목·프로젝트 키워드 검색',
                      prefixIcon: Icon(Icons.search, size: 18),
                      isDense: true,
                    ),
                    onChanged: (v) => setState(() => _searchQuery = v),
                  ),
                  const SizedBox(height: 10),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: _categories.map((cat) {
                        return Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: ChoiceChip(
                            label: Text(cat),
                            selected: _selectedCategory == cat,
                            onSelected: (_) =>
                                setState(() => _selectedCategory = cat),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Text(
                        '팀원 모집 게시판',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const Spacer(),
                      DropdownButton<String>(
                        value: _sortBy,
                        underline: const SizedBox.shrink(),
                        items: const ['최신순', '인기순', '마감임박']
                            .map((s) =>
                                DropdownMenuItem(value: s, child: Text(s)))
                            .toList(),
                        onChanged: (v) {
                          if (v != null) setState(() => _sortBy = v);
                        },
                      ),
                      const SizedBox(width: 6),
                      FilterChip(
                        label: const Text('모집중만'),
                        selected: _onlyOpen,
                        onSelected: (v) => setState(() => _onlyOpen = v),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (filtered.isEmpty)
                    const Card(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: Text(
                          '조건에 맞는 모집글이 없습니다.',
                          textAlign: TextAlign.center,
                          style: TextStyle(color: AppColors.textSecondary),
                        ),
                      ),
                    ),
                  for (final post in filtered) ...[
                    Card(
                      child: InkWell(
                        borderRadius: BorderRadius.circular(10),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => ProjectDetailDemoScreen(
                              demoState: widget.demoState,
                              postId: post.id,
                              currentUserName: widget.currentUserName,
                              currentUserSchool: widget.currentUserSchool,
                              onEdit: () => _openPostForm(existing: post),
                            ),
                          ),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  StatusPill(
                                    label: post.isClosed ? '모집 마감' : '모집 중',
                                    filled: !post.isClosed,
                                  ),
                                  const SizedBox(width: 6),
                                  StatusPill(label: post.category),
                                  const Spacer(),
                                  Text(
                                    '${post.currentMembers}/${post.maxMembers}명',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Text(
                                post.title,
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                post.summary,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                '${post.authorName} · 댓글 ${post.comments.length} · 관심 ${post.likes}',
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: AppColors.textMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                  const SizedBox(height: 8),
                  const DemoOnlyBanner(
                    title: '커뮤니티 · 팀원 모집 게시판',
                    description:
                        '로컬 샘플 데이터로 동작합니다. 작성·수정·마감·댓글·지원은 서버 API나 실제 매칭을 호출하지 않습니다.',
                  ),
                ],
              ),
            ),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(18, 10, 18, 12),
              decoration: const BoxDecoration(
                color: AppColors.surface,
                border: Border(top: BorderSide(color: AppColors.borderLight)),
              ),
              child: FilledButton(
                key: const Key('community-create-button'),
                onPressed: () => _openPostForm(),
                child: const Text('+ 팀원 모집 글쓰기'),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Figma 17 프로젝트 상세 (흑·백 와이어프레임 기준, UI 전용)
class ProjectDetailDemoScreen extends StatefulWidget {
  const ProjectDetailDemoScreen({
    super.key,
    required this.demoState,
    required this.postId,
    required this.currentUserName,
    required this.currentUserSchool,
    required this.onEdit,
  });

  final DemoUiState demoState;
  final String postId;
  final String currentUserName;
  final String currentUserSchool;
  final VoidCallback onEdit;

  @override
  State<ProjectDetailDemoScreen> createState() =>
      _ProjectDetailDemoScreenState();
}

class _ProjectDetailDemoScreenState extends State<ProjectDetailDemoScreen> {
  final _commentCtrl = TextEditingController();

  @override
  void dispose() {
    _commentCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.demoState,
      builder: (context, _) {
        final post = widget.demoState.getPostById(widget.postId);
        if (post == null) {
          return Scaffold(
            appBar: AppBar(title: const Text('프로젝트 상세')),
            body: const Center(child: Text('게시글을 찾을 수 없습니다.')),
          );
        }

        return Scaffold(
          appBar: AppBar(
            title: const Text('프로젝트 상세'),
            actions: [
              if (post.isMine) ...[
                IconButton(
                  icon: const Icon(Icons.edit_outlined, size: 20),
                  onPressed: widget.onEdit,
                ),
                TextButton(
                  onPressed: () {
                    widget.demoState.togglePostClosed(post.id);
                    showAppSnackBar(
                      context,
                      post.isClosed
                          ? '모집을 다시 열었습니다 (로컬 상태).'
                          : '모집을 마감했습니다 (로컬 상태).',
                    );
                  },
                  child: Text(post.isClosed ? '재개' : '마감'),
                ),
              ],
            ],
          ),
          body: Column(
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.all(18),
                  children: [
                    Row(
                      children: [
                        StatusPill(
                          label: post.isClosed ? '모집 마감' : '모집 중',
                          filled: !post.isClosed,
                        ),
                        const SizedBox(width: 6),
                        StatusPill(label: post.category),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      post.title,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      '개설자 ${post.authorName} (${post.authorSchool} · ${post.authorDepartment})',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(
                      post.description,
                      style: const TextStyle(fontSize: 14, height: 1.5),
                    ),
                    const SizedBox(height: 16),
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              '팀 구성 · 활동 정보',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 8),
                            InfoKeyValueRow(
                              label: '모집 인원',
                              value: '현재 ${post.currentMembers} / ${post.maxMembers}명',
                            ),
                            InfoKeyValueRow(
                              label: '모집 역할',
                              value: post.recruitingRoles.join(', '),
                            ),
                            InfoKeyValueRow(
                              label: '키워드',
                              value: post.keywords.map((k) => '#$k').join(' '),
                            ),
                            InfoKeyValueRow(
                              label: '마감일',
                              value:
                                  formatDateTime(post.deadline).split(' ').first,
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        OutlinedButton(
                          onPressed: () =>
                              widget.demoState.toggleLikePost(post.id),
                          child: Text('관심 ${post.likes}'),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '댓글 ${post.comments.length}개',
                            textAlign: TextAlign.right,
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            key: const Key('community-comment-input'),
                            controller: _commentCtrl,
                            decoration: const InputDecoration(
                              hintText: '댓글 입력',
                              isDense: true,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        OutlinedButton(
                          key: const Key('community-comment-submit'),
                          onPressed: () {
                            final text = _commentCtrl.text.trim();
                            if (text.isEmpty) return;
                            widget.demoState.addComment(
                              postId: post.id,
                              authorName: widget.currentUserName,
                              authorSchool: widget.currentUserSchool,
                              content: text,
                            );
                            _commentCtrl.clear();
                          },
                          child: const Text('등록'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    for (final c in post.comments) ...[
                      Card(
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Text(
                                    '${c.authorName} (${c.authorSchool})',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const Spacer(),
                                  Text(
                                    formatDateTime(c.createdAt),
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: AppColors.textMuted,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(c.content,
                                  style: const TextStyle(fontSize: 13)),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 6),
                    ],
                    const SizedBox(height: 10),
                    const DemoOnlyBanner(
                      title: '프로젝트 상세 (시연용)',
                      description:
                          '이 화면의 지원·댓글·마감은 로컬 상태로만 변경되며 실제 매칭 신청·팀 생성 API를 호출하지 않습니다.',
                    ),
                  ],
                ),
              ),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.fromLTRB(18, 10, 18, 14),
                decoration: const BoxDecoration(
                  color: AppColors.surface,
                  border: Border(top: BorderSide(color: AppColors.borderLight)),
                ),
                child: FilledButton(
                  key: const Key('community-apply-button'),
                  onPressed: post.isClosed
                      ? null
                      : () {
                          widget.demoState.toggleApplyPost(post.id);
                          showAppSnackBar(
                            context,
                            post.isApplied
                                ? '로컬 시연 지원을 취소했습니다.'
                                : '로컬 시연 지원이 완료되었습니다 (서버 요청 없음).',
                          );
                        },
                  child: Text(
                    post.isClosed
                        ? '모집 마감됨'
                        : (post.isApplied
                            ? '지원 완료 (취소하기)'
                            : '이 프로젝트로 지원하기'),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
