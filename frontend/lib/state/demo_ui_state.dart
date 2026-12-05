import 'package:flutter/foundation.dart';

import '../models/demo_models.dart';
import '../services/csv_loader.dart';

/// Purely local UI state for UI-only features:
/// 1. Community & team recruitment board
/// 2. Contests & monthly calendar (loaded from local CSV assets)
/// 3. New user signup demo flow (loaded from local univs.csv)
/// 4. Certification catalog preview (loaded from local nationalCerti.csv)
///
/// IMPORTANT: This class intentionally has ZERO imports of `http` or `ApiClient`
/// so UI-only actions can never trigger any backend network requests.
class DemoUiState extends ChangeNotifier {
  DemoUiState() {
    _posts = _seedCommunityPosts();
    _events = _seedCalendarEvents();
  }

  bool _assetsLoaded = false;
  bool _assetsLoading = false;

  List<UniversityCampus> _universities = const [];
  List<ContestItem> _contests = const [];
  List<CertificationCatalogItem> _certifications = const [];

  late List<CommunityPost> _posts;
  late List<LocalCalendarEvent> _events;

  bool get assetsLoaded => _assetsLoaded;
  bool get assetsLoading => _assetsLoading;
  List<UniversityCampus> get universities => _universities;
  List<ContestItem> get contests => _contests;
  List<CertificationCatalogItem> get certifications => _certifications;
  List<CommunityPost> get posts => List.unmodifiable(_posts);
  List<LocalCalendarEvent> get events => List.unmodifiable(_events);

  Future<void> ensureAssetsLoaded() async {
    if (_assetsLoaded || _assetsLoading) return;
    _assetsLoading = true;
    notifyListeners();
    try {
      final results = await Future.wait<dynamic>([
        CsvDatasetLoader.loadUniversitiesAsset(),
        CsvDatasetLoader.loadContestsAsset(),
        CsvDatasetLoader.loadCertificationsAsset(),
      ]);
      _universities = results[0] as List<UniversityCampus>;
      _contests = results[1] as List<ContestItem>;
      _certifications = results[2] as List<CertificationCatalogItem>;
      _assetsLoaded = true;
    } finally {
      _assetsLoading = false;
      notifyListeners();
    }
  }

  /// Helper for tests to inject parsed CSV records directly.
  void loadFromParsed({
    List<UniversityCampus>? universities,
    List<ContestItem>? contests,
    List<CertificationCatalogItem>? certifications,
  }) {
    if (universities != null) _universities = universities;
    if (contests != null) _contests = contests;
    if (certifications != null) _certifications = certifications;
    _assetsLoaded = true;
    notifyListeners();
  }

  // Community CRUD (local only)
  CommunityPost? getPostById(String id) {
    for (final p in _posts) {
      if (p.id == id) return p;
    }
    return null;
  }

  void createPost({
    required String scope,
    required String title,
    required String summary,
    required String description,
    required String category,
    required String authorName,
    required String authorSchool,
    required String authorDepartment,
    required List<String> recruitingRoles,
    required List<String> keywords,
    required int maxMembers,
    required DateTime deadline,
  }) {
    final post = CommunityPost(
      id: 'demo-post-${DateTime.now().microsecondsSinceEpoch}',
      scope: scope,
      title: title,
      summary: summary,
      description: description,
      category: category,
      authorName: authorName,
      authorSchool: authorSchool,
      authorDepartment: authorDepartment,
      region: '서울',
      recruitingRoles: recruitingRoles,
      keywords: keywords,
      currentMembers: 1,
      maxMembers: maxMembers,
      deadline: deadline,
      createdAt: DateTime.now(),
      likes: 0,
      isClosed: false,
      isApplied: false,
      isMine: true,
      comments: const [],
    );
    _posts = [post, ..._posts];
    notifyListeners();
  }

  void updatePost(
    String postId, {
    required String title,
    required String summary,
    required String description,
    required String category,
    required List<String> recruitingRoles,
    required List<String> keywords,
    required int maxMembers,
  }) {
    _posts = _posts.map((p) {
      if (p.id != postId) return p;
      return p.copyWith(
        title: title,
        summary: summary,
        description: description,
        category: category,
        recruitingRoles: recruitingRoles,
        keywords: keywords,
        maxMembers: maxMembers,
      );
    }).toList();
    notifyListeners();
  }

  void togglePostClosed(String postId) {
    _posts = _posts.map((p) {
      if (p.id != postId) return p;
      return p.copyWith(isClosed: !p.isClosed);
    }).toList();
    notifyListeners();
  }

  void toggleApplyPost(String postId) {
    _posts = _posts.map((p) {
      if (p.id != postId || p.isClosed) return p;
      final nextApplied = !p.isApplied;
      final nextMembers = nextApplied
          ? (p.currentMembers < p.maxMembers ? p.currentMembers + 1 : p.currentMembers)
          : (p.currentMembers > 1 ? p.currentMembers - 1 : 1);
      return p.copyWith(isApplied: nextApplied, currentMembers: nextMembers);
    }).toList();
    notifyListeners();
  }

  void toggleLikePost(String postId) {
    _posts = _posts.map((p) {
      if (p.id != postId) return p;
      return p.copyWith(likes: p.likes + 1);
    }).toList();
    notifyListeners();
  }

  void addComment({
    required String postId,
    required String authorName,
    required String authorSchool,
    required String content,
  }) {
    final comment = CommunityComment(
      id: 'c-${DateTime.now().microsecondsSinceEpoch}',
      authorName: authorName,
      authorSchool: authorSchool,
      content: content,
      createdAt: DateTime.now(),
    );
    _posts = _posts.map((p) {
      if (p.id != postId) return p;
      return p.copyWith(comments: [...p.comments, comment]);
    }).toList();
    notifyListeners();
  }

  // Calendar events CRUD (local only)
  void addCalendarEvent({
    required String title,
    required DateTime date,
    required String memo,
    required bool isTodo,
    required ScheduleVisibility visibility,
    String? sharedTeamName,
  }) {
    final ev = LocalCalendarEvent(
      id: 'ev-${DateTime.now().microsecondsSinceEpoch}',
      title: title,
      date: DateTime(date.year, date.month, date.day),
      memo: memo,
      isTodo: isTodo,
      isDone: false,
      visibility: visibility,
      sharedTeamName: visibility == ScheduleVisibility.teamShared
          ? sharedTeamName
          : null,
    );
    _events = [..._events, ev];
    notifyListeners();
  }

  void updateCalendarEvent(
    String eventId, {
    required String title,
    required DateTime date,
    required String memo,
    required bool isTodo,
    required ScheduleVisibility visibility,
    String? sharedTeamName,
  }) {
    _events = _events.map((e) {
      if (e.id != eventId) return e;
      return e.copyWith(
        title: title,
        date: DateTime(date.year, date.month, date.day),
        memo: memo,
        isTodo: isTodo,
        visibility: visibility,
        sharedTeamName: visibility == ScheduleVisibility.teamShared
            ? sharedTeamName
            : null,
      );
    }).toList();
    notifyListeners();
  }

  void toggleEventDone(String eventId) {
    _events = _events.map((e) {
      if (e.id != eventId) return e;
      return e.copyWith(isDone: !e.isDone);
    }).toList();
    notifyListeners();
  }

  void deleteCalendarEvent(String eventId) {
    _events = _events.where((e) => e.id != eventId).toList();
    notifyListeners();
  }

  static List<CommunityPost> _seedCommunityPosts() {
    return [
      CommunityPost(
        id: 'post-1',
        scope: 'REGION',
        title: '2026 국가시범도시 AI 아이디어 공모전 팀원 모집',
        summary: '캠퍼스·도시 이동 편의 AI 서비스 기획 및 웹 프로토타입 제작',
        description:
            '국토교통부 주관 국가시범도시 AI 공모전을 목표로 기획자 1명, 프론트엔드 1명, AI/데이터 1명을 찾고 있습니다. 주 2회 온라인/서울권 오프라인 미팅을 진행합니다.',
        category: 'IT/AI',
        authorName: '민준',
        authorSchool: 'hanbit',
        authorDepartment: '소프트웨어학부',
        region: '서울',
        recruitingRoles: ['프론트엔드', 'AI/데이터', 'UX 디자인'],
        keywords: ['campus-map', 'ai-assistant', 'web-service'],
        currentMembers: 2,
        maxMembers: 4,
        deadline: DateTime(2026, 12, 10),
        createdAt: DateTime(2026, 11, 28, 14, 20),
        likes: 18,
        isClosed: false,
        isApplied: false,
        isMine: true,
        comments: [
          CommunityComment(
            id: 'c-1',
            authorName: '서연',
            authorSchool: 'saebom',
            content: 'Flutter Web과 지도 API 경험이 있습니다! 미팅 요일이 정해져 있나요?',
            createdAt: DateTime(2026, 11, 29, 10, 15),
          ),
        ],
      ),
      CommunityPost(
        id: 'post-2',
        scope: 'CAMPUS',
        title: '캠퍼스 배리어프리 지도 앱 사이드 프로젝트',
        summary: '교내 휠체어·유모차 경사로 및 엘리베이터 경로 안내 앱',
        description:
            '우리 캠퍼스 내부 건물 경사로와 엘리베이터 위치를 정리해 길찾기를 돕는 프로젝트입니다. 실제 학생회와 협업해 배포까지 목표로 하고 있습니다.',
        category: '앱/웹 개발',
        authorName: '지우',
        authorSchool: 'hanbit',
        authorDepartment: '컴퓨터공학',
        region: '서울',
        recruitingRoles: ['백엔드', '디자인'],
        keywords: ['campus-map', 'mobile-app'],
        currentMembers: 2,
        maxMembers: 4,
        deadline: DateTime(2026, 12, 5),
        createdAt: DateTime(2026, 11, 29, 9, 0),
        likes: 12,
        isClosed: false,
        isApplied: false,
        isMine: false,
        comments: const [],
      ),
      CommunityPost(
        id: 'post-3',
        scope: 'REGION',
        title: '현대모비스 로보틱스 경진대회 자율주행 트랙 팀원 구합니다',
        summary: 'ROS2 기반 경로 계획 및 비전 인식 모듈 공동 개발',
        description:
            '2027 MRC 대회 준비 팀입니다. 임베디드/로보틱스 경험이 있거나 컴퓨터비전 모델 경량화에 관심 있는 대학(원)생 환영합니다.',
        category: '과학/공학',
        authorName: '도윤',
        authorSchool: 'saebom',
        authorDepartment: '기계로봇공학',
        region: '서울',
        recruitingRoles: ['로보틱스', '컴퓨터비전'],
        keywords: ['robotics', 'ai-vision'],
        currentMembers: 3,
        maxMembers: 5,
        deadline: DateTime(2026, 12, 3),
        createdAt: DateTime(2026, 11, 27, 19, 45),
        likes: 24,
        isClosed: false,
        isApplied: false,
        isMine: false,
        comments: const [],
      ),
      CommunityPost(
        id: 'post-4',
        scope: 'CAMPUS',
        title: '서울 로컬브랜드 AI 콘텐츠 마케팅 공모전 (모집 마감)',
        summary: '소상공인 브랜딩 숏폼·카피라이팅 자동화 기획안 제출',
        description:
            '마케팅 전략과 생성형 AI 영상 툴을 활용한 로컬브랜드 캠페인 기획 팀입니다. 모집이 완료되었습니다.',
        category: '마케팅/기획',
        authorName: '하은',
        authorSchool: 'hanbit',
        authorDepartment: '미디어커뮤니케이션',
        region: '서울',
        recruitingRoles: ['기획', '영상편집'],
        keywords: ['marketing', 'shortform'],
        currentMembers: 4,
        maxMembers: 4,
        deadline: DateTime(2026, 12, 1),
        createdAt: DateTime(2026, 11, 25, 11, 30),
        likes: 9,
        isClosed: true,
        isApplied: false,
        isMine: false,
        comments: const [],
      ),
    ];
  }

  static List<LocalCalendarEvent> _seedCalendarEvents() {
    return [
      LocalCalendarEvent(
        id: 'ev-1',
        title: '캠퍼스 지도 팀 킥오프 회의',
        date: DateTime(2026, 11, 30),
        memo: '역할 분담 및 API 명세 확인 (Zoom)',
        isTodo: false,
        isDone: false,
        visibility: ScheduleVisibility.teamShared,
        sharedTeamName: '캠퍼스 지도 4인 팀 (시연)',
      ),
      LocalCalendarEvent(
        id: 'ev-2',
        title: '공모전 기획서 1차 초안 업로드',
        date: DateTime(2026, 12, 2),
        memo: '문제 정의 및 타깃 사용자 조사 정리',
        isTodo: true,
        isDone: false,
        visibility: ScheduleVisibility.teamShared,
        sharedTeamName: '캠퍼스 지도 4인 팀 (시연)',
      ),
      LocalCalendarEvent(
        id: 'ev-3',
        title: '개인 포트폴리오 프로젝트 경험 업데이트',
        date: DateTime(2026, 12, 4),
        memo: '역할·기여·결과 중심으로 800자 이내 정리',
        isTodo: true,
        isDone: true,
        visibility: ScheduleVisibility.privateOnly,
      ),
    ];
  }
}
