import 'dart:async';

import 'package:flutter/foundation.dart';

import '../core/api_exception.dart';
import '../models/api_models.dart';
import '../services/api_client.dart';

/// Application state for all real FastAPI-backed flows.
///
/// Enforces:
/// - Session generation counter so late responses after logout/account switch are ignored.
/// - Single-flight sequential polling (request while waiting, proposal while pending).
/// - Notification deduplication by `notification_id`.
class AppState extends ChangeNotifier {
  AppState({ApiClient? apiClient}) : api = apiClient ?? ApiClient() {
    api.onUnauthorized = _handleUnauthorized;
    api.onRestriction = (detail) {
      logout();
      restriction = detail;
      notifyListeners();
    };
    api.onWarnings = (warnings) {
      _warnings = warnings;
      notifyListeners();
    };
  }

  final ApiClient api;
  Map<String, dynamic>? restriction;
  List<Map<String, dynamic>> _warnings = const [];
  Map<String, dynamic>? get warning =>
      isAuthenticated && _warnings.isNotEmpty ? _warnings.first : null;

  Future<void> confirmWarning() async {
    final id = warning?['sanction_id'];
    if (id is! String) return;
    final generation = _sessionGeneration;
    await api.acknowledgeWarning(id);
    if (generation != _sessionGeneration) return;
    _warnings.removeWhere((item) => item['sanction_id'] == id);
    notifyListeners();
  }

  int _sessionGeneration = 0;
  String? _accessToken;
  int? _expiresIn;
  UserProfile? _me;
  String? _sessionNotice;

  bool _isBusy = false;
  bool _isLoggingIn = false;

  List<MatchRequestView> _matchRequests = const [];
  MatchRequestView? _selectedRequest;
  List<MatchInviteItem> _requestInvites = const [];
  List<MatchInviteItem> _incomingInvites = const [];
  List<FriendshipItem> _friendships = const [];
  final Map<String, PublicUserProfile> _knownUsers = {};

  MatchProposalView? _currentProposal;
  List<TeamView> _teams = const [];
  List<AppNotificationItem> _notifications = const [];
  List<PortfolioItem> _portfolioItems = const [];
  List<SchoolVerificationItem> _schoolVerifications = const [];
  List<SchoolVerificationItem> _adminVerifications = const [];

  // Polling control
  Timer? _pollTimer;
  bool _pollInFlight = false;
  String? _pollingRequestId;
  String? _pollingProposalId;

  // Getters
  bool get isAuthenticated => _accessToken != null && _me != null;
  UserProfile? get me => _me;
  int? get expiresIn => _expiresIn;
  String? get sessionNotice => _sessionNotice;
  bool get isBusy => _isBusy;
  bool get isLoggingIn => _isLoggingIn;

  List<MatchRequestView> get matchRequests => _matchRequests;
  MatchRequestView? get selectedRequest => _selectedRequest;
  List<MatchInviteItem> get requestInvites => _requestInvites;
  List<MatchInviteItem> get incomingInvites => _incomingInvites;
  List<FriendshipItem> get friendships => _friendships;
  MatchProposalView? get currentProposal => _currentProposal;
  List<TeamView> get teams => _teams;
  List<AppNotificationItem> get notifications => _notifications;
  List<PortfolioItem> get portfolioItems => _portfolioItems;
  List<SchoolVerificationItem> get schoolVerifications => _schoolVerifications;
  List<SchoolVerificationItem> get adminVerifications => _adminVerifications;

  MatchRequestView? get activeRequest {
    for (final req in _matchRequests) {
      if (req.isActive) return req;
    }
    return null;
  }

  int get pendingIncomingFriendsCount {
    final uid = _me?.userId;
    if (uid == null) return 0;
    return _friendships.where((f) => f.isIncomingPending(uid)).length;
  }

  int get pendingIncomingInvitesCount =>
      _incomingInvites.where((i) => i.status == 'PENDING').length;

  List<FriendshipItem> get acceptedFriendships =>
      _friendships.where((f) => f.status == 'ACCEPTED').toList();

  String displayNameForUser(String userId) {
    if (_me != null && _me!.userId == userId) {
      return '${_me!.name} (나)';
    }
    final known = _knownUsers[userId];
    if (known != null) {
      return '${known.name} (${known.friendCode})';
    }
    for (final team in _teams) {
      for (final member in team.members) {
        if (member.userId == userId) {
          return member.name;
        }
      }
    }
    return userId;
  }

  void clearSessionNotice() {
    if (_sessionNotice != null) {
      _sessionNotice = null;
      notifyListeners();
    }
  }

  void _handleUnauthorized() {
    if (!isAuthenticated && _accessToken == null) return;
    logout(notice: '세션이 만료되었습니다. 다시 로그인해 주세요.');
  }

  Future<void> login({
    required String email,
    required String password,
  }) async {
    if (_isLoggingIn) return;
    _isLoggingIn = true;
    _sessionNotice = null;
    notifyListeners();

    final gen = ++_sessionGeneration;
    try {
      final tokenRes = await api.login(email: email.trim(), password: password);
      if (gen != _sessionGeneration) return;
      _accessToken = tokenRes.accessToken;
      _expiresIn = tokenRes.expiresIn;
      api.setAccessToken(_accessToken);

      final profile = await api.getMe();
      if (gen != _sessionGeneration) return;
      _me = profile;
      notifyListeners();

      await refreshDashboard(generation: gen);
    } catch (e) {
      if (gen == _sessionGeneration) {
        _accessToken = null;
        _expiresIn = null;
        _me = null;
        api.setAccessToken(null);
      }
      rethrow;
    } finally {
      if (gen == _sessionGeneration) {
        _isLoggingIn = false;
        notifyListeners();
      }
    }
  }

  void logout({String? notice}) {
    restriction = null;
    _warnings = const [];
    stopPolling();
    _sessionGeneration++;
    _accessToken = null;
    _expiresIn = null;
    _me = null;
    _sessionNotice = notice;
    api.setAccessToken(null);

    _matchRequests = const [];
    _selectedRequest = null;
    _requestInvites = const [];
    _incomingInvites = const [];
    _friendships = const [];
    _knownUsers.clear();
    _currentProposal = null;
    _teams = const [];
    _notifications = const [];
    _portfolioItems = const [];
    _schoolVerifications = const [];
    _adminVerifications = const [];
    _isBusy = false;
    _isLoggingIn = false;
    notifyListeners();
  }

  Future<void> refreshDashboard({int? generation}) async {
    if (!isAuthenticated) return;
    final gen = generation ?? _sessionGeneration;
    _isBusy = true;
    notifyListeners();
    try {
      final results = await Future.wait<dynamic>([
        api.getMe(),
        api.listMatchRequests(),
        api.listFriendships(),
        api.listIncomingInvites(),
        api.listTeams(),
        api.listNotifications(),
      ]);
      if (gen != _sessionGeneration) return;

      _me = results[0] as UserProfile;
      _matchRequests = results[1] as List<MatchRequestView>;
      _friendships = results[2] as List<FriendshipItem>;
      _incomingInvites = results[3] as List<MatchInviteItem>;
      _teams = results[4] as List<TeamView>;
      _notifications = _deduplicateNotifications(
        results[5] as List<AppNotificationItem>,
      );

      final active = activeRequest;
      if (active != null) {
        await refreshRequestDetail(active.requestId, generation: gen);
      } else {
        _selectedRequest = _matchRequests.isNotEmpty ? _matchRequests.first : null;
        _requestInvites = const [];
        stopPolling();
      }
    } finally {
      if (gen == _sessionGeneration) {
        _isBusy = false;
        notifyListeners();
      }
    }
  }

  Future<void> refreshMe() async {
    if (!isAuthenticated) return;
    final gen = _sessionGeneration;
    final profile = await api.getMe();
    if (gen != _sessionGeneration) return;
    _me = profile;
    notifyListeners();
  }

  Future<SignupAcceptedResponse> signup({
    required Map<String, dynamic> registration,
    required Uint8List evidenceBytes,
    required String evidenceFilename,
    required String idempotencyKey,
  }) {
    return api.signup(
      registration: registration,
      evidenceBytes: evidenceBytes,
      evidenceFilename: evidenceFilename,
      idempotencyKey: idempotencyKey,
    );
  }

  Future<UserProfile> completeOnboarding() async {
    final gen = _sessionGeneration;
    final updated = await api.completeOnboarding();
    if (gen == _sessionGeneration) {
      _me = updated;
      notifyListeners();
    }
    return updated;
  }

  Future<UserProfile> reanalyzeBio() async {
    final gen = _sessionGeneration;
    final updated = await api.reanalyzeBio();
    if (gen == _sessionGeneration) {
      _me = updated;
      notifyListeners();
    }
    return updated;
  }

  Future<UserProfile> updateProfile(Map<String, dynamic> patchFields) async {
    final gen = _sessionGeneration;
    final updated = await api.patchMe(patchFields);
    if (gen == _sessionGeneration) {
      _me = updated;
      notifyListeners();
    }
    return updated;
  }

  // School verification
  Future<void> loadSchoolVerifications() async {
    if (!isAuthenticated) return;
    final gen = _sessionGeneration;
    final list = await api.listMySchoolVerifications();
    if (gen != _sessionGeneration) return;
    _schoolVerifications = list;
    notifyListeners();
  }

  Future<SchoolVerificationItem> submitSchoolVerification({
    required String school,
    required String evidenceBase64,
  }) async {
    final gen = _sessionGeneration;
    final item = await api.applySchoolVerification(
      school: school,
      evidenceBase64: evidenceBase64,
    );
    if (gen == _sessionGeneration) {
      await Future.wait([loadSchoolVerifications(), refreshMe()]);
    }
    return item;
  }

  Future<Uint8List> downloadEvidence(String verificationId) {
    return api.downloadSchoolEvidence(verificationId);
  }

  Future<void> loadAdminSchoolVerifications({String status = 'PENDING'}) async {
    if (!isAuthenticated || _me?.isReviewer != true) return;
    final gen = _sessionGeneration;
    final list = await api.listAdminSchoolVerifications(status: status);
    if (gen != _sessionGeneration) return;
    _adminVerifications = list;
    notifyListeners();
  }

  Future<SchoolVerificationItem> reviewSchoolVerification({
    required String verificationId,
    required String status,
    String? note,
    String reloadStatus = 'PENDING',
  }) async {
    final gen = _sessionGeneration;
    final res = await api.respondAdminSchoolVerification(
      verificationId: verificationId,
      status: status,
      note: note,
    );
    if (gen == _sessionGeneration) {
      await loadAdminSchoolVerifications(status: reloadStatus);
    }
    return res;
  }

  // Portfolio
  Future<void> loadPortfolio() async {
    if (!isAuthenticated) return;
    final gen = _sessionGeneration;
    final items = await api.listPortfolioItems();
    if (gen != _sessionGeneration) return;
    _portfolioItems = items;
    notifyListeners();
  }

  Future<PortfolioItem> addPortfolioItem({
    required String title,
    required String rawText,
    String? sourceFileRef,
    String? idempotencyKey,
  }) async {
    final gen = _sessionGeneration;
    final item = await api.createPortfolioItem(
      title: title,
      rawText: rawText,
      sourceFileRef: sourceFileRef,
      idempotencyKey: idempotencyKey,
    );
    if (gen == _sessionGeneration) {
      await Future.wait([loadPortfolio(), refreshMe()]);
    }
    return item;
  }

  Future<PortfolioItem> editPortfolioItem({
    required String itemId,
    required Map<String, dynamic> patchFields,
    String? idempotencyKey,
  }) async {
    final gen = _sessionGeneration;
    final item = await api.updatePortfolioItem(
      itemId: itemId,
      patchFields: patchFields,
      idempotencyKey: idempotencyKey,
    );
    if (gen == _sessionGeneration) {
      await Future.wait([loadPortfolio(), refreshMe()]);
    }
    return item;
  }

  Future<void> removePortfolioItem(String itemId) async {
    final gen = _sessionGeneration;
    await api.deletePortfolioItem(itemId);
    if (gen == _sessionGeneration) {
      await Future.wait([loadPortfolio(), refreshMe()]);
    }
  }

  // Friends
  Future<void> refreshFriendships() async {
    if (!isAuthenticated) return;
    final gen = _sessionGeneration;
    final list = await api.listFriendships();
    if (gen != _sessionGeneration) return;
    _friendships = list;
    notifyListeners();
  }

  Future<PublicUserProfile> searchFriendCode(String code) async {
    final gen = _sessionGeneration;
    final user = await api.findUserByFriendCode(code);
    if (gen == _sessionGeneration) {
      _knownUsers[user.userId] = user;
      notifyListeners();
    }
    return user;
  }

  Future<FriendshipItem> sendFriendRequest(String userId) async {
    final gen = _sessionGeneration;
    final item = await api.sendFriendRequest(userId);
    if (gen == _sessionGeneration) {
      await refreshFriendships();
    }
    return item;
  }

  Future<FriendshipItem> respondFriendRequest({
    required String otherUserId,
    required String status,
  }) async {
    final gen = _sessionGeneration;
    final item = await api.respondFriendRequest(
      otherUserId: otherUserId,
      status: status,
    );
    if (gen == _sessionGeneration) {
      await refreshFriendships();
    }
    return item;
  }

  // Match Requests & Invites
  Future<void> refreshMatchRequests() async {
    if (!isAuthenticated) return;
    final gen = _sessionGeneration;
    final list = await api.listMatchRequests();
    if (gen != _sessionGeneration) return;
    _matchRequests = list;
    final active = activeRequest;
    if (active != null) {
      await refreshRequestDetail(active.requestId, generation: gen);
    } else if (_selectedRequest != null) {
      final matched = list.where((r) => r.requestId == _selectedRequest!.requestId);
      if (matched.isNotEmpty) {
        _selectedRequest = matched.first;
      }
      notifyListeners();
    } else {
      notifyListeners();
    }
  }

  Future<MatchRequestView> createMatchRequest({
    required String regionFilter,
    required List<int> gradeFilter,
    required List<String> keywords,
    required int minTeamSize,
    required int maxTeamSize,
    List<String>? departmentFilter,
    List<String>? roleFilter,
    int? minPersonalScore,
    int? maxPersonalScore,
  }) async {
    final gen = _sessionGeneration;
    final created = await api.createMatchRequest(
      regionFilter: regionFilter,
      gradeFilter: gradeFilter,
      keywords: keywords,
      minTeamSize: minTeamSize,
      maxTeamSize: maxTeamSize,
      departmentFilter: departmentFilter,
      roleFilter: roleFilter,
      minPersonalScore: minPersonalScore,
      maxPersonalScore: maxPersonalScore,
    );
    if (gen == _sessionGeneration) {
      _selectedRequest = created;
      _requestInvites = const [];
      await refreshMatchRequests();
    }
    return created;
  }

  Future<MatchRequestView> refreshRequestDetail(
    String requestId, {
    int? generation,
  }) async {
    final gen = generation ?? _sessionGeneration;
    final detail = await api.getMatchRequest(requestId);
    if (gen != _sessionGeneration) return detail;

    _selectedRequest = detail;
    _upsertRequest(detail);

    if (detail.status == 'DRAFT' && _me != null && detail.isLeader(_me!.userId)) {
      try {
        final invites = await api.listRequestInvites(requestId);
        if (gen == _sessionGeneration) {
          _requestInvites = invites;
        }
      } catch (_) {}
    } else {
      _requestInvites = const [];
    }

    if (detail.proposalId != null) {
      try {
        final proposal = await api.getProposal(detail.proposalId!);
        if (gen == _sessionGeneration) {
          _currentProposal = proposal;
        }
      } catch (_) {}
    }

    notifyListeners();
    return detail;
  }

  void _upsertRequest(MatchRequestView updated) {
    final list = List<MatchRequestView>.from(_matchRequests);
    final idx = list.indexWhere((r) => r.requestId == updated.requestId);
    if (idx >= 0) {
      list[idx] = updated;
    } else {
      list.insert(0, updated);
    }
    _matchRequests = list;
  }

  Future<MatchInviteItem> inviteFriend({
    required String requestId,
    required String friendUserId,
  }) async {
    final gen = _sessionGeneration;
    final invite = await api.inviteFriendToRequest(
      requestId: requestId,
      friendUserId: friendUserId,
    );
    if (gen == _sessionGeneration) {
      await refreshRequestDetail(requestId);
    }
    return invite;
  }

  Future<void> refreshIncomingInvites() async {
    if (!isAuthenticated) return;
    final gen = _sessionGeneration;
    final list = await api.listIncomingInvites();
    if (gen != _sessionGeneration) return;
    _incomingInvites = list;
    notifyListeners();
  }

  Future<MatchInviteItem> respondIncomingInvite({
    required String requestId,
    required String status,
  }) async {
    final gen = _sessionGeneration;
    final res = await api.respondIncomingInvite(
      requestId: requestId,
      status: status,
    );
    if (gen == _sessionGeneration) {
      await refreshIncomingInvites();
      if (status == 'ACCEPTED') {
        await refreshMatchRequests();
        await refreshRequestDetail(requestId);
      }
    }
    return res;
  }

  Future<MatchRequestView> submitMatchRequest(String requestId) async {
    final gen = _sessionGeneration;
    final submitted = await api.submitMatchRequest(requestId);
    if (gen == _sessionGeneration) {
      _selectedRequest = submitted;
      _upsertRequest(submitted);
      notifyListeners();
      startPollingRequest(requestId);
    }
    return submitted;
  }

  Future<MatchRequestView> cancelMatchRequest(String requestId) async {
    final gen = _sessionGeneration;
    final cancelled = await api.cancelMatchRequest(requestId);
    if (gen == _sessionGeneration) {
      stopPolling();
      _selectedRequest = cancelled;
      _upsertRequest(cancelled);
      _requestInvites = const [];
      notifyListeners();
    }
    return cancelled;
  }

  // Proposals, Teams, Notifications
  Future<MatchProposalView> loadProposal(String proposalId) async {
    final gen = _sessionGeneration;
    final proposal = await api.getProposal(proposalId);
    if (gen == _sessionGeneration) {
      _currentProposal = proposal;
      if (proposal.status == 'CONFIRMED' && proposal.teamId != null) {
        await Future.wait([refreshTeams(), refreshNotifications()]);
      }
      notifyListeners();
    }
    return proposal;
  }

  Future<MatchProposalView> respondToProposal({
    required String proposalId,
    required String status,
  }) async {
    final gen = _sessionGeneration;
    final proposal = await api.respondProposal(
      proposalId: proposalId,
      status: status,
    );
    if (gen == _sessionGeneration) {
      _currentProposal = proposal;
      await Future.wait([
        refreshTeams(),
        refreshNotifications(),
        refreshMatchRequests(),
      ]);
      if (proposal.status != 'PENDING') {
        stopPolling();
      }
      notifyListeners();
    }
    return proposal;
  }

  Future<void> refreshTeams() async {
    if (!isAuthenticated) return;
    final gen = _sessionGeneration;
    final list = await api.listTeams();
    if (gen != _sessionGeneration) return;
    _teams = list;
    notifyListeners();
  }

  Future<TeamView> loadTeamDetail(String teamId) async {
    final gen = _sessionGeneration;
    final team = await api.getTeam(teamId);
    if (gen == _sessionGeneration) {
      final updated = List<TeamView>.from(_teams);
      final idx = updated.indexWhere((t) => t.teamId == team.teamId);
      if (idx >= 0) {
        updated[idx] = team;
      } else {
        updated.insert(0, team);
      }
      _teams = updated;
      notifyListeners();
    }
    return team;
  }

  Future<void> refreshNotifications() async {
    if (!isAuthenticated) return;
    final gen = _sessionGeneration;
    final list = await api.listNotifications();
    if (gen != _sessionGeneration) return;
    _notifications = _deduplicateNotifications(list);
    notifyListeners();
  }

  List<AppNotificationItem> _deduplicateNotifications(
    List<AppNotificationItem> items,
  ) {
    final seen = <String>{};
    final result = <AppNotificationItem>[];
    for (final item in items) {
      if (seen.add(item.notificationId)) {
        result.add(item);
      }
    }
    return result;
  }

  // Single-flight sequential polling
  void startPollingRequest(String requestId) {
    if (_pollingRequestId == requestId && _pollTimer != null) return;
    stopPolling();
    _pollingRequestId = requestId;
    _scheduleNextPoll();
  }

  void startPollingProposal(String proposalId) {
    if (_pollingProposalId == proposalId && _pollTimer != null) return;
    stopPolling();
    _pollingProposalId = proposalId;
    _scheduleNextPoll();
  }

  void stopPolling() {
    _pollTimer?.cancel();
    _pollTimer = null;
    _pollingRequestId = null;
    _pollingProposalId = null;
  }

  void _scheduleNextPoll() {
    _pollTimer?.cancel();
    if (!isAuthenticated) return;
    if (_pollingRequestId == null && _pollingProposalId == null) return;

    final gen = _sessionGeneration;
    _pollTimer = Timer(const Duration(seconds: 2), () async {
      if (gen != _sessionGeneration || _pollInFlight) return;
      _pollInFlight = true;
      try {
        if (_pollingRequestId != null) {
          final reqId = _pollingRequestId!;
          final detail = await refreshRequestDetail(reqId, generation: gen);
          if (gen != _sessionGeneration) return;
          if (detail.proposalId != null) {
            _pollingRequestId = null;
            _pollingProposalId = detail.proposalId;
            await refreshNotifications();
          } else if (detail.isTerminal) {
            stopPolling();
            return;
          }
        } else if (_pollingProposalId != null) {
          final propId = _pollingProposalId!;
          final prop = await loadProposal(propId);
          if (gen != _sessionGeneration) return;
          if (prop.status != 'PENDING') {
            stopPolling();
            return;
          }
        }
      } on ApiException catch (e) {
        if (e.isNotFound || e.isUnauthorized) {
          stopPolling();
          return;
        }
      } catch (_) {
        // Keep polling gracefully on transient network hiccups.
      } finally {
        _pollInFlight = false;
      }

      if (gen == _sessionGeneration &&
          (_pollingRequestId != null || _pollingProposalId != null)) {
        _scheduleNextPoll();
      }
    });
  }

  @override
  void dispose() {
    api.onRestriction = null;
    api.onWarnings = null;
    stopPolling();
    api.dispose();
    super.dispose();
  }
}
