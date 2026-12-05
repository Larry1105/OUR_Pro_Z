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

  int _nextLocalId = 0;
  bool _onboardingCompleted = true;
  final List<ProjectIdea> projectIdeas = _seedProjectIdeas();
  ProjectIdea? _pendingMatchingIdea;
  final _localNotifications = _seedLocalNotifications();
  final _scrappedPostIds = <String>{};
  final _scrappedContestNumbers = <int>{};
  final _addedContestNumbers = <int>{};
  final _receivedApplications = _seedReceivedApplications();
  final _sentApplications = <CommunityApplication>[];
  final _starredTeamIds = <String>{};
  final _localAttachmentsByRoom = <String, List<LocalChatMessage>>{};
  String? _vacancyChoice;
  final _teamInviteCodes = <String, String>{};
  final _localPreChatRooms = [
    const LocalPreChatRoom(
      id: 'pre-chat-campus-maker',
      title: '캠퍼스메이커',
      subtitle: '캠퍼스 생활 서비스 만들기 참여 의사를 확인해 주세요.',
      status: 'PRE_CONFIRM',
    ),
    const LocalPreChatRoom(
      id: 'pre-chat-contest-team',
      title: '대학생 공모전 팀',
      subtitle: '대학생 서비스 아이디어 공모전 참여 의사를 확인해 주세요.',
      status: 'PRE_CONFIRM',
    ),
  ];
  List<String> _strengthRoles = const ['서비스 기획', '사용자 조사'];
  List<String> _interestProjects = const ['모바일 앱', '사회 문제 해결', 'UX/UI'];
  List<String> _collaborationStyles = const ['일정 관리', '문서 정리'];
  final _profilePrivacy = {
    'school': true,
    'department': true,
    'grade': true,
    'academicStatus': true,
    'bio': false,
    'activities': true,
    'certifications': true,
    'experienceScore': true,
  };
  final _activityRecords = _seedActivityRecords();
  final _localProjectProgress = _seedProjectProgress();
  final _certSubmissions = _seedCertSubmissions();

  bool _emailVerified = false;
  final _interestKeywords = ['서비스 기획', 'UI/UX', '공모전'];
  String _defaultBoard = '팀원 모집';
  String _displayMode = '라이트 모드';
  bool _notifyMatchResult = true;
  bool _notifyDeadline24h = true;
  bool _notifyTeamChat = true;
  bool _notifyCommunity = true;
  bool _screenLockEnabled = false;
  int _cacheSizeMb = 128;
  bool _marketingConsent = false;
  final _loggedInDevices = <Map<String, String>>[
    const {
      'id': 'current-device',
      'name': 'iPhone 15',
      'lastActive': '방금 전',
      'isCurrent': 'true',
    },
    const {
      'id': 'tablet',
      'name': 'Galaxy Tab S9',
      'lastActive': '3일 전',
      'location': '서울',
      'isCurrent': 'false',
    },
  ];
  static const _loginHistory = [
    {'time': '2026.11.30 09:12', 'device': 'iPhone 15', 'location': '서울 성동구'},
    {
      'time': '2026.11.27 21:40',
      'device': 'Galaxy Tab S9',
      'location': '서울 성동구',
    },
    {
      'time': '2026.11.25 13:05',
      'device': 'Chrome · Windows',
      'location': '서울',
    },
  ];

  bool get assetsLoaded => _assetsLoaded;
  bool get assetsLoading => _assetsLoading;
  List<UniversityCampus> get universities => _universities;
  List<ContestItem> get contests => _contests;
  List<CertificationCatalogItem> get certifications => _certifications;
  List<CommunityPost> get posts => List.unmodifiable(_posts);
  List<LocalCalendarEvent> get events => List.unmodifiable(_events);

  bool get onboardingCompleted => _onboardingCompleted;
  bool get needsOnboarding => !_onboardingCompleted;
  ProjectIdea? get pendingMatchingIdea => _pendingMatchingIdea;
  List<LocalNotificationItem> get localNotifications =>
      List.unmodifiable(_localNotifications);
  int get unreadLocalNotificationsCount =>
      _localNotifications.where((item) => !item.isRead).length;
  Set<String> get scrappedPostIds => Set.unmodifiable(_scrappedPostIds);
  Set<int> get scrappedContestNumbers =>
      Set.unmodifiable(_scrappedContestNumbers);
  Set<int> get addedContestNumbers => Set.unmodifiable(_addedContestNumbers);
  List<CommunityApplication> get receivedApplications =>
      List.unmodifiable(_receivedApplications);
  List<CommunityApplication> get sentApplications =>
      List.unmodifiable(_sentApplications);
  Set<String> get starredTeamIds => Set.unmodifiable(_starredTeamIds);
  Map<String, List<LocalChatMessage>> get localAttachmentsByRoom =>
      Map.unmodifiable(_localAttachmentsByRoom);
  String? get vacancyChoice => _vacancyChoice;
  Map<String, String> get teamInviteCodes => Map.unmodifiable(_teamInviteCodes);
  List<LocalPreChatRoom> get localPreChatRooms =>
      List.unmodifiable(_localPreChatRooms);
  List<String> get strengthRoles => _strengthRoles;
  List<String> get interestProjects => _interestProjects;
  List<String> get collaborationStyles => _collaborationStyles;
  Map<String, bool> get profilePrivacy => Map.unmodifiable(_profilePrivacy);
  List<ActivityRecord> get activityRecords =>
      List.unmodifiable(_activityRecords);
  List<LocalProjectProgress> get localProjectProgress =>
      List.unmodifiable(_localProjectProgress);
  List<LocalCertSubmission> get certSubmissions =>
      List.unmodifiable(_certSubmissions);
  bool get emailVerified => _emailVerified;
  List<String> get interestKeywords => List.unmodifiable(_interestKeywords);
  String get defaultBoard => _defaultBoard;
  String get displayMode => _displayMode;
  bool get notifyMatchResult => _notifyMatchResult;
  bool get notifyDeadline24h => _notifyDeadline24h;
  bool get notifyTeamChat => _notifyTeamChat;
  bool get notifyCommunity => _notifyCommunity;
  bool get screenLockEnabled => _screenLockEnabled;
  int get cacheSizeMb => _cacheSizeMb;
  bool get marketingConsent => _marketingConsent;
  List<Map<String, String>> get loggedInDevices =>
      List.unmodifiable(_loggedInDevices);
  List<Map<String, String>> get loginHistory => _loginHistory;

  set needsOnboarding(bool value) {
    if (value == needsOnboarding) return;
    _onboardingCompleted = !value;
    notifyListeners();
  }

  void completeOnboarding() => needsOnboarding = false;

  void startOnboardingReplay() => needsOnboarding = true;

  void setPendingMatchingIdea(ProjectIdea? idea) {
    if (_pendingMatchingIdea == idea) return;
    _pendingMatchingIdea = idea;
    notifyListeners();
  }

  void markLocalNotificationRead(String id) {
    final index = _localNotifications.indexWhere((item) => item.id == id);
    if (index < 0 || _localNotifications[index].isRead) return;
    _localNotifications[index] = _localNotifications[index].copyWith(
      isRead: true,
    );
    notifyListeners();
  }

  void markAllLocalNotificationsRead() {
    if (unreadLocalNotificationsCount == 0) return;
    for (var index = 0; index < _localNotifications.length; index++) {
      final item = _localNotifications[index];
      if (!item.isRead) {
        _localNotifications[index] = item.copyWith(isRead: true);
      }
    }
    notifyListeners();
  }

  void togglePostScrap(String postId) {
    if (!_scrappedPostIds.add(postId)) _scrappedPostIds.remove(postId);
    notifyListeners();
  }

  void toggleContestScrap(int number) {
    if (!_scrappedContestNumbers.add(number)) {
      _scrappedContestNumbers.remove(number);
    }
    notifyListeners();
  }

  void addContestToCalendar(ContestItem contest) {
    final date = contest.endDate ?? contest.startDate;
    if (date == null || !_addedContestNumbers.add(contest.number)) return;

    _events.add(
      LocalCalendarEvent(
        id: 'contest-${contest.number}',
        title: '[공모전 마감] ${contest.title}',
        date: DateTime(date.year, date.month, date.day),
        memo: '${contest.organizer} · ${contest.prize}',
        isTodo: true,
        isDone: false,
        visibility: ScheduleVisibility.privateOnly,
      ),
    );
    notifyListeners();
  }

  CommunityApplication? submitApplication({
    required String postId,
    required String applicantName,
    required String applicantRole,
    required String applicantSchool,
    int? applicantGrade,
    required String applicantDepartment,
    double? peerRating,
    String insightSummary = '',
    required String motivation,
    String portfolioSummary = '',
  }) {
    final post = getPostById(postId);
    if (post == null || post.isClosed || post.isMine) return null;
    final existingIndex = _sentApplications.indexWhere(
      (application) => application.postId == postId,
    );
    if (existingIndex >= 0) return _sentApplications[existingIndex];
    if (post.isApplied) return null;

    final application = CommunityApplication(
      id: 'application-${++_nextLocalId}',
      postId: postId,
      postTitle: post.title,
      applicantName: applicantName,
      applicantRole: applicantRole,
      applicantSchool: applicantSchool,
      applicantGrade: applicantGrade,
      applicantDepartment: applicantDepartment,
      peerRating: peerRating,
      insightSummary: insightSummary,
      motivation: motivation,
      portfolioSummary: portfolioSummary,
      createdAt: DateTime.now(),
    );
    _sentApplications.insert(0, application);
    final postIndex = _posts.indexWhere((item) => item.id == postId);
    _posts[postIndex] = post.copyWith(isApplied: true);
    _addApplicationRoom(application, waiting: true);
    notifyListeners();
    return application;
  }

  void respondToApplication(String appId, String status) {
    if (status != 'ACCEPTED' && status != 'REJECTED') return;
    final index = _receivedApplications.indexWhere((item) => item.id == appId);
    if (index < 0 || _receivedApplications[index].status != 'PENDING') return;
    final application = _receivedApplications[index].copyWith(status: status);
    _receivedApplications[index] = application;
    if (status == 'ACCEPTED') _addApplicationRoom(application, waiting: false);
    notifyListeners();
  }

  void _addApplicationRoom(
    CommunityApplication application, {
    required bool waiting,
  }) {
    _localPreChatRooms.insert(
      0,
      LocalPreChatRoom(
        id: 'pre-chat-${application.id}',
        applicationId: application.id,
        postId: application.postId,
        title: waiting ? application.postTitle : application.applicantName,
        subtitle: waiting
            ? '참여 문의를 보냈어요. 팀장이 수락하면 팀 채팅이 열려요.'
            : '${application.postTitle} 참여 의사를 확인해 주세요.',
        status: waiting ? 'WAITING' : 'PRE_CONFIRM',
      ),
    );
  }

  void toggleStarTeam(String teamId) {
    if (!_starredTeamIds.add(teamId)) _starredTeamIds.remove(teamId);
    notifyListeners();
  }

  LocalChatMessage addLocalAttachment({
    required String roomId,
    required String attachmentName,
    required String attachmentType,
    String senderName = '나',
    bool isMe = true,
    String content = '',
    String? timeLabel,
    bool? isRead,
  }) {
    final now = DateTime.now();
    final hour = now.hour.toString().padLeft(2, '0');
    final minute = now.minute.toString().padLeft(2, '0');
    final attachment = LocalChatMessage(
      id: 'attachment-${++_nextLocalId}',
      senderName: senderName,
      isMe: isMe,
      content: content,
      attachmentName: attachmentName,
      attachmentType: attachmentType,
      timeLabel: timeLabel ?? '$hour:$minute',
      isRead: isRead ?? isMe,
    );
    _localAttachmentsByRoom[roomId] = List.unmodifiable([
      ...?_localAttachmentsByRoom[roomId],
      attachment,
    ]);
    notifyListeners();
    return attachment;
  }

  void setVacancyChoice(String? choice) {
    if (choice != null && choice != 'START_3' && choice != 'RECRUIT_MORE') {
      return;
    }
    if (choice == _vacancyChoice) return;
    _vacancyChoice = choice;
    notifyListeners();
  }

  String getInviteCodeForTeam(String teamId) =>
      _teamInviteCodes[teamId] ?? 'TEAM-2026';

  void setInviteCodeForTeam(String teamId, String code) {
    final value = code.trim();
    if (value.isEmpty || getInviteCodeForTeam(teamId) == value) return;
    _teamInviteCodes[teamId] = value;
    notifyListeners();
  }

  void saveProfileAnalysis({
    required List<String> strengthRoles,
    required List<String> interestProjects,
    required List<String> collaborationStyles,
  }) {
    _strengthRoles = List.unmodifiable(strengthRoles);
    _interestProjects = List.unmodifiable(interestProjects);
    _collaborationStyles = List.unmodifiable(collaborationStyles);
    notifyListeners();
  }

  void togglePrivacyField(String key) {
    final isPublic = _profilePrivacy[key];
    if (key == 'school' || isPublic == null) return;
    _profilePrivacy[key] = !isPublic;
    notifyListeners();
  }

  ActivityRecord addActivity({
    required String kind,
    required String title,
    required String period,
    required String description,
    required String role,
    required String contribution,
    required String result,
  }) {
    final record = ActivityRecord(
      id: 'activity-${++_nextLocalId}',
      kind: kind,
      title: title,
      period: period,
      description: description,
      role: role,
      contribution: contribution,
      result: result,
      createdAt: DateTime.now(),
    );
    _activityRecords.insert(0, record);
    notifyListeners();
    return record;
  }

  void deleteActivity(String id) {
    final index = _activityRecords.indexWhere((item) => item.id == id);
    if (index < 0) return;
    _activityRecords.removeAt(index);
    notifyListeners();
  }

  void markLocalProjectEvaluated(String id) {
    final index = _localProjectProgress.indexWhere((item) => item.id == id);
    if (index < 0) return;
    final project = _localProjectProgress[index];
    if (!project.isCompleted || project.evaluationDone) return;
    _localProjectProgress[index] = project.copyWith(evaluationDone: true);
    notifyListeners();
  }

  LocalCertSubmission addCertSubmission({
    required String name,
    required String category,
    required String field,
    required String grade,
    int? acquiredYear,
    required String evidenceFileName,
    required String evidenceMethod,
    required String applicantName,
  }) {
    final submission = LocalCertSubmission(
      id: 'cert-submission-${++_nextLocalId}',
      name: name,
      category: category,
      field: field,
      grade: grade,
      acquiredYear: acquiredYear,
      evidenceFileName: evidenceFileName,
      evidenceMethod: evidenceMethod,
      applicantName: applicantName,
      submittedAt: DateTime.now(),
    );
    _certSubmissions.insert(0, submission);
    notifyListeners();
    return submission;
  }

  void reviewCertSubmission(String id, String status, {String? reason}) {
    if (status != 'APPROVED' && status != 'REJECTED') return;
    final index = _certSubmissions.indexWhere((item) => item.id == id);
    if (index < 0) return;
    final current = _certSubmissions[index];
    if (status == 'APPROVED' && current.evidenceFileName.trim().isEmpty) return;
    final next = current.withReview(status, reason: reason);
    if (current.status == next.status &&
        current.rejectionReason == next.rejectionReason) {
      return;
    }
    _certSubmissions[index] = next;
    notifyListeners();
  }

  void verifyEmailDemo() {
    if (_emailVerified) return;
    _emailVerified = true;
    notifyListeners();
  }

  void addInterestKeyword(String keyword) {
    final value = keyword.trim();
    if (value.isEmpty || _interestKeywords.contains(value)) return;
    _interestKeywords.add(value);
    notifyListeners();
  }

  void removeInterestKeyword(String keyword) {
    if (_interestKeywords.remove(keyword)) notifyListeners();
  }

  void setDefaultBoard(String board) {
    if (board == _defaultBoard) return;
    _defaultBoard = board;
    notifyListeners();
  }

  void setDisplayMode(String mode) {
    if (mode == _displayMode) return;
    _displayMode = mode;
    notifyListeners();
  }

  void updateNotificationSettings({
    bool? notifyMatchResult,
    bool? notifyDeadline24h,
    bool? notifyTeamChat,
    bool? notifyCommunity,
  }) {
    _notifyMatchResult = notifyMatchResult ?? _notifyMatchResult;
    _notifyDeadline24h = notifyDeadline24h ?? _notifyDeadline24h;
    _notifyTeamChat = notifyTeamChat ?? _notifyTeamChat;
    _notifyCommunity = notifyCommunity ?? _notifyCommunity;
    notifyListeners();
  }

  void toggleScreenLock([bool? enabled]) {
    final value = enabled ?? !_screenLockEnabled;
    if (value == _screenLockEnabled) return;
    _screenLockEnabled = value;
    notifyListeners();
  }

  void clearCache() {
    if (_cacheSizeMb == 0) return;
    _cacheSizeMb = 0;
    notifyListeners();
  }

  void removeDevice(String id) {
    final index = _loggedInDevices.indexWhere(
      (device) => device['id'] == id && device['isCurrent'] != 'true',
    );
    if (index < 0) return;
    _loggedInDevices.removeAt(index);
    notifyListeners();
  }

  void setMarketingConsent(bool value) {
    if (value == _marketingConsent) return;
    _marketingConsent = value;
    notifyListeners();
  }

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
    final applicationIndex = _sentApplications.indexWhere(
      (item) => item.postId == postId && item.status == 'PENDING',
    );
    if (applicationIndex >= 0) {
      final postIndex = _posts.indexWhere((item) => item.id == postId);
      if (postIndex < 0 || _posts[postIndex].isClosed) return;
      final application = _sentApplications.removeAt(applicationIndex);
      final roomId = 'pre-chat-${application.id}';
      _localPreChatRooms.removeWhere((room) => room.id == roomId);
      _localAttachmentsByRoom.remove(roomId);
      _posts[postIndex] = _posts[postIndex].copyWith(isApplied: false);
      notifyListeners();
      return;
    }
    _posts = _posts.map((p) {
      if (p.id != postId || p.isClosed) return p;
      final nextApplied = !p.isApplied;
      final nextMembers = nextApplied
          ? (p.currentMembers < p.maxMembers
                ? p.currentMembers + 1
                : p.currentMembers)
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
    const contestPrefix = 'contest-';
    if (eventId.startsWith(contestPrefix)) {
      _addedContestNumbers.remove(
        int.tryParse(eventId.substring(contestPrefix.length)),
      );
    }
    _events = _events.where((e) => e.id != eventId).toList();
    notifyListeners();
  }

  static List<ProjectIdea> _seedProjectIdeas() {
    return List.unmodifiable([
      ProjectIdea(
        id: 'idea-empty-classrooms',
        title: '캠퍼스 빈 강의실 찾기 서비스',
        summary: '공강 시간에 비어 있는 강의실을 찾아 주는 앱',
        description: '시간표와 강의실 사용 정보를 바탕으로 지금 비어 있는 강의실을 알려 주는 모바일 서비스예요. 공강 시간에 공부할 곳을 찾는 학생들의 불편을 줄여요.',
        matchReason: '관심 분야인 서비스 기획·UI/UX와 맞고, 지난 프로젝트에서 맡은 기획 경험을 살릴 수 있어요.',
        tags: ['서비스 기획', 'UI/UX', '앱 개발'],
        recommendedRoles: ['기획 1명', '디자인 1명', '프론트엔드 1명', '백엔드 1명'],
        teamSizeLabel: '총 4명',
        durationLabel: '6주',
      ),
      ProjectIdea(
        id: 'idea-cafeteria-reviews',
        title: '학식 메뉴 리뷰 커뮤니티',
        summary: '오늘 학식 메뉴와 리뷰를 한눈에 보는 서비스',
        description: '교내 식당별 오늘의 메뉴를 모아 보고, 학생들이 리뷰를 남겨 다음 식사를 고르는 데 도움을 줘요.',
        matchReason: '사용자 조사와 서비스 기획 경험을 활용할 수 있어요.',
        tags: ['대학생활', '커뮤니티', '웹 서비스'],
        recommendedRoles: ['기획 1명', '디자인 1명', '개발 1명'],
        teamSizeLabel: '총 3명',
        durationLabel: '4주',
      ),
      ProjectIdea(
        id: 'idea-club-recruitment',
        title: '동아리 모집 통합 플랫폼',
        summary: '흩어진 동아리 모집 공고를 한곳에 모아요',
        description: '동아리 모집 일정과 활동 정보를 모아서 학생들이 관심사에 맞는 동아리를 찾고 지원하도록 도와요.',
        matchReason: '관심사 탐색과 지원 흐름을 설계하면서 UI/UX 강점을 살릴 수 있어요.',
        tags: ['UI/UX', '대학생활', '웹 서비스'],
        recommendedRoles: ['기획 1명', '디자인 1명', '프론트엔드 1명', '백엔드 1명'],
        teamSizeLabel: '총 4명',
        durationLabel: '8주',
      ),
    ]);
  }

  static List<LocalNotificationItem> _seedLocalNotifications() {
    return [
      const LocalNotificationItem(
        id: 'notification-vacancy',
        category: 'MATCHING',
        title: '캠퍼스 서비스 팀에 결원이 생겼어요',
        body: '진행 방식을 정해 주세요. 3명으로 시작하거나 추가 인원을 받을 수 있어요.',
        timeLabel: '방금',
        actionType: 'VACANCY',
      ),
      const LocalNotificationItem(
        id: 'notification-applications',
        category: 'COMMUNITY',
        title: '새 지원서 3건이 도착했어요',
        body: '앱 서비스 기획자 한 분 구해요 · 지원서 확인하기',
        timeLabel: '5분 전',
        actionType: 'APPLICATIONS',
      ),
      const LocalNotificationItem(
        id: 'notification-proposal',
        category: 'MATCHING',
        title: '캠퍼스 서비스 팀 추천이 도착했어요',
        body: '팀원 프로필을 확인하고 24시간 안에 참여를 정해 주세요.',
        timeLabel: '10분 전',
        actionType: 'PROPOSAL',
      ),
      const LocalNotificationItem(
        id: 'notification-open-post',
        category: 'COMMUNITY',
        title: '관심 분야 구인글이 올라왔어요',
        body: '서비스 기획 · 앱 서비스 기획자 한 분 구해요',
        timeLabel: '32분 전',
        actionType: 'COMMUNITY',
      ),
      const LocalNotificationItem(
        id: 'notification-related-post',
        category: 'COMMUNITY',
        title: '관심사와 관련된 모집글이 있어요',
        body: '대학생활 · 이번 학기 사이드 프로젝트 하실 분',
        timeLabel: '1시간 전',
        actionType: 'COMMUNITY',
      ),
      const LocalNotificationItem(
        id: 'notification-expired',
        category: 'MATCHING',
        title: '수락 기한이 지났어요',
        body: '대학생 공모전 팀 매칭이 취소됐어요.',
        timeLabel: '어제',
        actionType: 'PROPOSAL',
        isRead: true,
      ),
      const LocalNotificationItem(
        id: 'notification-no-match',
        category: 'MATCHING',
        title: '지금 추천할 팀원이 부족해요',
        body: '조건을 넓히거나 구인글을 올려 보세요.',
        timeLabel: '어제',
        actionType: 'MATCHING',
        isRead: true,
      ),
      const LocalNotificationItem(
        id: 'notification-request-received',
        category: 'MATCHING',
        title: '추천 요청이 접수됐어요',
        body: '조건에 맞는 팀원을 찾으면 바로 알려 드릴게요.',
        timeLabel: '어제',
        actionType: 'MATCHING',
        isRead: true,
      ),
    ];
  }

  static List<CommunityApplication> _seedReceivedApplications() {
    const postId = 'post-app-planner';
    const postTitle = '앱 서비스 기획자 한 분 구해요';
    return [
      CommunityApplication(
        id: 'application-campus-runner',
        postId: postId,
        postTitle: postTitle,
        applicantName: '캠퍼스러너',
        applicantRole: '서비스 기획',
        applicantSchool: '한양대',
        applicantGrade: 3,
        applicantDepartment: '경영학',
        peerRating: 4.3,
        insightSummary:
            '모집 역할(서비스 기획)과 일치해요. 사용자 조사 경험이 많아 팀의 조사 역할을 채울 수 있어요.',
        motivation:
            '캠퍼스 앱 사용자 인터뷰를 3번 진행해 봤어요. 문제 정의와 기능 우선순위를 정리하는 일을 맡고 싶어요.',
        portfolioSummary: '서비스 기획서 1건',
        createdAt: DateTime(2026, 11, 28, 14, 15),
      ),
      CommunityApplication(
        id: 'application-planning-bear',
        postId: postId,
        postTitle: postTitle,
        applicantName: '기획하는곰',
        applicantRole: '서비스 기획',
        applicantSchool: '건국대',
        applicantGrade: 2,
        applicantDepartment: '미디어',
        insightSummary: '관심 키워드인 모바일 앱이 일치해요.',
        motivation: '학교생활에서 겪는 불편을 발견하고 앱 기획에 반영하고 싶어요.',
        portfolioSummary: '모바일 앱 화면 설계 과제 1건',
        createdAt: DateTime(2026, 11, 28, 14, 12),
      ),
      CommunityApplication(
        id: 'application-data-pang',
        postId: postId,
        postTitle: postTitle,
        applicantName: '데이터팡',
        applicantRole: '데이터 분석',
        applicantSchool: '한양대',
        applicantGrade: 4,
        applicantDepartment: '통계학',
        peerRating: 4,
        insightSummary: '모집 역할과 다르지만 현재 팀에 없는 데이터 분석을 맡을 수 있어요.',
        motivation: '학생들의 서비스 이용 데이터를 분석해 기능 개선에 참여하고 싶어요.',
        portfolioSummary: 'ADsP 자격증 · 설문 조사 분석 1건',
        createdAt: DateTime(2026, 11, 28, 14, 9),
      ),
    ];
  }

  static List<ActivityRecord> _seedActivityRecords() {
    return [
      ActivityRecord(
        id: 'activity-campus-service',
        kind: '프로젝트',
        title: '캠퍼스 생활 서비스 만들기',
        period: '2026.11 ~ 진행 중',
        description: '학교생활 속 불편을 해결하는 대학생 맞춤 서비스를 만드는 프로젝트예요. 강의실 찾기와 공강 시간 활용 기능을 기획하고 있어요.',
        role: '서비스 기획 · 팀장',
        contribution: '학생 인터뷰를 진행하고 주요 기능과 화면 흐름을 정리했어요.',
        result: '사용자 조사와 초기 기획안 작성 완료',
        createdAt: DateTime(2026, 11, 20),
      ),
      ActivityRecord(
        id: 'activity-service-contest',
        kind: '공모전',
        title: '대학생 서비스 아이디어 공모전',
        period: '2026.05 ~ 2026.07',
        description: '대학생활의 문제를 해결할 서비스 아이디어를 제안했어요.',
        role: '기획',
        contribution: '문제 정의, 설문 분석, 최종 발표 자료를 맡았어요.',
        result: '우수상',
        createdAt: DateTime(2026, 7, 31),
      ),
      ActivityRecord(
        id: 'activity-startup-supporters',
        kind: '대외활동',
        title: '한양 창업 아이디어 경진대회 서포터즈',
        period: '2026.03 ~ 2026.04',
        description: '교내 창업 아이디어 경진대회 운영을 지원했어요.',
        role: '운영 지원',
        contribution: '참가팀 안내와 행사 현장 진행을 맡았어요.',
        result: '서포터즈 활동 수료',
        createdAt: DateTime(2026, 4, 30),
      ),
    ];
  }

  static List<LocalProjectProgress> _seedProjectProgress() {
    return [
      LocalProjectProgress(
        id: 'project-campus-service',
        title: '캠퍼스 생활 서비스 만들기',
        statusLabel: '진행 중',
        memberCount: 3,
        stageLabel: '기획 단계',
        isCompleted: false,
        teammates: ['캠퍼스메이커', '디자인메이트'],
      ),
      LocalProjectProgress(
        id: 'project-service-contest',
        title: '대학생 서비스 아이디어 공모전',
        statusLabel: '완료',
        memberCount: 3,
        stageLabel: '결과물 제출 완료',
        isCompleted: true,
        teammates: ['캠퍼스러너', '데이터팡'],
      ),
    ];
  }

  static List<LocalCertSubmission> _seedCertSubmissions() {
    return [
      LocalCertSubmission(
        id: 'cert-submission-engineer',
        name: '정보처리기사',
        category: '국가기술자격',
        field: '정보통신',
        grade: '기사',
        acquiredYear: 2026,
        evidenceFileName: '정보처리기사_자격증.pdf',
        evidenceMethod: '증빙 파일',
        applicantName: '모으는사람',
        submittedAt: DateTime(2026, 11, 30, 9, 0),
      ),
      LocalCertSubmission(
        id: 'cert-submission-sqld',
        name: 'SQLD',
        category: '국가공인 민간자격',
        field: '데이터',
        grade: '개발자',
        acquiredYear: 2025,
        evidenceFileName: 'SQLD_자격증.pdf',
        evidenceMethod: '증빙 파일',
        applicantName: '모으는사람',
        submittedAt: DateTime(2026, 11, 29, 16, 30),
      ),
    ];
  }

  static List<CommunityPost> _seedCommunityPosts() {
    return [
      CommunityPost(
        id: 'post-1',
        scope: 'REGION',
        title: '2026 국가시범도시 AI 아이디어 공모전 팀원 모집',
        summary: '캠퍼스·도시 이동 편의 AI 서비스 기획 및 웹 프로토타입 제작',
        description: '국토교통부 주관 국가시범도시 AI 공모전을 목표로 기획자 1명, 프론트엔드 1명, AI/데이터 1명을 찾고 있습니다. 주 2회 온라인/서울권 오프라인 미팅을 진행합니다.',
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
        description: '우리 캠퍼스 내부 건물 경사로와 엘리베이터 위치를 정리해 길찾기를 돕는 프로젝트입니다. 실제 학생회와 협업해 배포까지 목표로 하고 있습니다.',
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
        id: 'post-app-planner',
        scope: 'CAMPUS',
        title: '앱 서비스 기획자 한 분 구해요',
        summary: '캠퍼스 생활 앱을 같이 만들고 있어요.',
        description:
            '공강 시간과 교내 시설 정보를 알려 주는 앱을 만들어요. 사용자 조사와 기능 정리를 함께할 분을 찾고 있어요.',
        category: '서비스 기획',
        authorName: '모으는사람',
        authorSchool: '한양대',
        authorDepartment: '정보시스템학과',
        region: '서울',
        recruitingRoles: ['서비스 기획'],
        keywords: ['모바일 앱', '서비스 기획', '대학생활'],
        currentMembers: 3,
        maxMembers: 4,
        deadline: DateTime(2026, 12, 12),
        createdAt: DateTime(2026, 11, 28, 14, 0),
        likes: 11,
        isClosed: false,
        isApplied: false,
        isMine: true,
        comments: const [],
      ),
      CommunityPost(
        id: 'post-contest-designer',
        scope: 'REGION',
        title: '공모전 함께 나갈 디자이너 모집',
        summary: '기획 1명, 개발 1명이 함께하고 있어요.',
        description: '대학생 서비스 아이디어 공모전에 낼 서비스의 화면과 발표 자료를 함께 디자인할 분을 구해요.',
        category: 'UI·UX 디자인',
        authorName: '공모전메이트',
        authorSchool: '건국대',
        authorDepartment: '컴퓨터공학과',
        region: '서울',
        recruitingRoles: ['UI/UX 디자이너'],
        keywords: ['공모전', 'UX/UI', '프로토타입'],
        currentMembers: 2,
        maxMembers: 3,
        deadline: DateTime(2026, 12, 15),
        createdAt: DateTime(2026, 11, 28, 13, 38),
        likes: 7,
        isClosed: false,
        isApplied: false,
        isMine: false,
        comments: const [],
      ),
      CommunityPost(
        id: 'post-semester-side-project',
        scope: 'CAMPUS',
        title: '이번 학기 사이드 프로젝트 하실 분',
        summary: '작은 프로젝트부터 완성해 보고 싶어요.',
        description: '학교생활에서 필요한 기능을 하나 골라 기획부터 개발까지 함께해요. 프로젝트가 처음이어도 환영해요.',
        category: '앱·웹 개발',
        authorName: '캠퍼스메이커',
        authorSchool: '한양대',
        authorDepartment: '컴퓨터소프트웨어학부',
        region: '서울',
        recruitingRoles: ['프론트엔드 개발자', '백엔드 개발자'],
        keywords: ['대학생활', '웹 서비스', '사이드 프로젝트'],
        currentMembers: 1,
        maxMembers: 4,
        deadline: DateTime(2026, 12, 18),
        createdAt: DateTime(2026, 11, 28, 13, 10),
        likes: 15,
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
        description: '2027 MRC 대회 준비 팀입니다. 임베디드/로보틱스 경험이 있거나 컴퓨터비전 모델 경량화에 관심 있는 대학(원)생 환영합니다.',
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
        description: '마케팅 전략과 생성형 AI 영상 툴을 활용한 로컬브랜드 캠페인 기획 팀입니다. 모집이 완료되었습니다.',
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
