import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../core/api_exception.dart';
import '../core/config.dart';
import '../models/api_models.dart';

/// REST client for the PRO Z FastAPI backend.
class ApiClient {
  ApiClient({
    http.Client? httpClient,
    Uri Function(String path, [Map<String, String>? query])? uriBuilder,
  })  : _client = httpClient ?? http.Client(),
        _uriBuilder = uriBuilder ?? AppConfig.buildUri;

  final http.Client _client;
  final Uri Function(String path, [Map<String, String>? query]) _uriBuilder;

  String? _accessToken;
  void Function()? onUnauthorized;
  void Function(Map<String, dynamic>)? onRestriction;
  void Function(List<Map<String, dynamic>>)? onWarnings;

  void _checkRestriction(dynamic data, String? token) {
    if (token == null || token != _accessToken || data is! Map) return;
    final detail = data['restriction'] ?? data['detail'];
    if (detail is Map<String, dynamic> && detail['code'] == 'ACCOUNT_SUSPENDED') {
      onRestriction?.call(detail);
      throw ApiException(statusCode: 403, code: 'ACCOUNT_SUSPENDED',
          message: '서비스 이용이 제한된 계정이에요.');
    }
  }

  Future<void> acknowledgeWarning(String id) async {
    await _requestJson('POST', '/v1/me/warnings/$id/acknowledge');
  }

  void setAccessToken(String? token) {
    _accessToken = token;
  }

  Map<String, String> _headers({bool auth = true, bool jsonBody = false}) {
    final headers = <String, String>{};
    if (jsonBody) {
      headers['Content-Type'] = 'application/json';
    }
    if (auth && _accessToken != null && _accessToken!.isNotEmpty) {
      headers['Authorization'] = 'Bearer $_accessToken';
    }
    return headers;
  }

  Future<dynamic> _requestJson(
    String method,
    String path, {
    Object? body,
    Map<String, String>? query,
    Map<String, String>? extraHeaders,
    bool auth = true,
  }) async {
    final uri = _uriBuilder(path, query);
    final token = auth ? _accessToken : null;
    final encodedBody = body != null ? jsonEncode(body) : null;
    final headers = _headers(auth: auth, jsonBody: body != null);
    if (extraHeaders != null) {
      headers.addAll(extraHeaders);
    }

    http.Response response;
    try {
      final request = http.Request(method, uri);
      request.headers.addAll(headers);
      if (encodedBody != null) {
        request.body = encodedBody;
      }
      final streamed =
          await _client.send(request).timeout(const Duration(seconds: 25));
      response = await http.Response.fromStream(streamed);
    } on TimeoutException {
      throw ApiException.network(
        '서버 응답 시간이 초과되었습니다. 중복 요청 전에 목록에서 반영 여부를 확인해 주세요.',
      );
    } catch (_) {
      throw ApiException.network();
    }

    if (response.statusCode == 204) {
      return null;
    }

    dynamic decoded;
    if (response.bodyBytes.isNotEmpty) {
      final text = utf8.decode(response.bodyBytes);
      if (text.trim().isNotEmpty) {
        try {
          decoded = jsonDecode(text);
        } catch (_) {
          decoded = text;
        }
      }
    }

    _checkRestriction(decoded, token);
    if (response.statusCode >= 200 && response.statusCode < 300) {
      if (path == '/v1/me' && token != null && token == _accessToken &&
          decoded is Map && decoded['pending_warnings'] is List) {
        onWarnings?.call((decoded['pending_warnings'] as List)
            .whereType<Map<String, dynamic>>().toList());
      }
      return decoded;
    }

    final exception = ApiException.fromResponse(response.statusCode, decoded);
    if (auth && response.statusCode == 401) {
      onUnauthorized?.call();
    }
    throw exception;
  }

  Future<List<T>> _getList<T>(
    String path,
    T Function(Map<String, dynamic>) fromJson, {
    Map<String, String>? query,
  }) async {
    final data = await _requestJson('GET', path, query: query) as List<dynamic>;
    return data.map((item) => fromJson(item as Map<String, dynamic>)).toList();
  }

  // Health
  Future<bool> checkHealth() async {
    final res = await _requestJson('GET', '/health', auth: false);
    return res is Map<String, dynamic> && res['status'] == 'ok';
  }

  // Auth & Account
  Future<AccessTokenResponse> login({
    required String email,
    required String password,
  }) async {
    final data = await _requestJson(
      'POST',
      '/v1/auth/token',
      auth: false,
      body: {'email': email, 'password': password},
    );
    return AccessTokenResponse.fromJson(data as Map<String, dynamic>);
  }

  Future<SignupAcceptedResponse> signup({
    required Map<String, dynamic> registration,
    required Uint8List evidenceBytes,
    required String evidenceFilename,
    required String idempotencyKey,
  }) async {
    final uri = _uriBuilder('/v1/auth/signup');
    final request = http.MultipartRequest('POST', uri)
      ..headers['Idempotency-Key'] = idempotencyKey
      ..fields['registration'] = jsonEncode(registration)
      ..files.add(
        http.MultipartFile.fromBytes(
          'evidence',
          evidenceBytes,
          filename: evidenceFilename,
        ),
      );

    http.Response response;
    try {
      final streamed =
          await _client.send(request).timeout(const Duration(seconds: 25));
      response = await http.Response.fromStream(streamed);
    } on TimeoutException {
      throw ApiException.network(
        '서버 응답 시간이 초과되었습니다. 잠시 후 다시 시도해 주세요.',
      );
    } catch (_) {
      throw ApiException.network();
    }

    dynamic decoded;
    if (response.bodyBytes.isNotEmpty) {
      final text = utf8.decode(response.bodyBytes);
      if (text.trim().isNotEmpty) {
        try {
          decoded = jsonDecode(text);
        } catch (_) {
          decoded = text;
        }
      }
    }

    if (response.statusCode >= 200 && response.statusCode < 300) {
      if (decoded is Map<String, dynamic>) {
        return SignupAcceptedResponse.fromJson(decoded);
      }
      return const SignupAcceptedResponse(status: 'EMAIL_CONFIRMATION_REQUIRED');
    }

    throw ApiException.fromResponse(response.statusCode, decoded);
  }

  Future<UserProfile> completeOnboarding() async {
    final data = await _requestJson('POST', '/v1/me/onboarding/complete');
    return UserProfile.fromJson(data as Map<String, dynamic>);
  }

  Future<UserProfile> reanalyzeBio() async {
    final data = await _requestJson('POST', '/v1/me/bio/analyze');
    return UserProfile.fromJson(data as Map<String, dynamic>);
  }

  Future<UserProfile> getMe() async {
    final data = await _requestJson('GET', '/v1/me');
    return UserProfile.fromJson(data as Map<String, dynamic>);
  }

  Future<UserProfile> patchMe(Map<String, dynamic> patchFields) async {
    final data = await _requestJson('PATCH', '/v1/me', body: patchFields);
    return UserProfile.fromJson(data as Map<String, dynamic>);
  }

  Future<List<Certification>> getCertifications() =>
      _getList('/v1/me/certifications', Certification.fromJson);

  Future<Certification> createCertification({
    required String name,
    required String category,
    double? difficultyScore,
    String? acquiredAt,
  }) async {
    final data = await _requestJson('POST', '/v1/me/certifications', body: {
      'name': name,
      'category': category,
      'difficulty_score': ?difficultyScore,
      'acquired_at': ?acquiredAt,
    });
    return Certification.fromJson(data as Map<String, dynamic>);
  }

  Future<void> deleteCertification(String id) async {
    await _requestJson('DELETE', '/v1/me/certifications/$id');
  }

  Future<List<ChatMessage>> getProposalMessages(
    String proposalId, {
    String? after,
    int? limit,
  }) => _getMessages('/v1/match-proposals/$proposalId/messages', after, limit);

  Future<ChatMessage> sendProposalMessage(String proposalId, String content) =>
      _sendMessage('/v1/match-proposals/$proposalId/messages', content);

  Future<List<ChatMessage>> getTeamMessages(
    String teamId, {
    String? after,
    int? limit,
  }) => _getMessages('/v1/teams/$teamId/messages', after, limit);

  Future<ChatMessage> sendTeamMessage(String teamId, String content) =>
      _sendMessage('/v1/teams/$teamId/messages', content);

  Future<List<ChatMessage>> _getMessages(String path, String? after, int? limit) =>
      _getList(path, ChatMessage.fromJson, query: {
        'after': ?after,
        if (limit != null) 'limit': '$limit',
      });

  Future<ChatMessage> _sendMessage(String path, String content) async {
    final data = await _requestJson('POST', path, body: {'content': content});
    return ChatMessage.fromJson(data as Map<String, dynamic>);
  }

  Future<List<TeamRating>> getTeamRatings(String teamId) =>
      _getList('/v1/teams/$teamId/ratings', TeamRating.fromJson);

  Future<TeamRating> createTeamRating(
    String teamId,
    String rateeUserId,
    int score,
    String? comment,
  ) async {
    final data = await _requestJson('POST', '/v1/teams/$teamId/ratings', body: {
      'ratee_user_id': rateeUserId,
      'score': score,
      if (comment != null && comment.trim().isNotEmpty) 'comment': comment.trim(),
    });
    return TeamRating.fromJson(data as Map<String, dynamic>);
  }

  Future<List<TeamReport>> getTeamReports(String teamId) =>
      _getList('/v1/teams/$teamId/reports', TeamReport.fromJson);

  Future<TeamReport> createTeamReport(
    String teamId,
    String reportedUserId,
    String reason,
    List<String> keywords,
    String description,
  ) async {
    final data = await _requestJson('POST', '/v1/teams/$teamId/reports', body: {
      'reported_user_id': reportedUserId,
      'reason': reason,
      'keywords': keywords,
      'description': description,
    });
    return TeamReport.fromJson(data as Map<String, dynamic>);
  }

  // School Verifications
  Future<List<SchoolVerificationItem>> listMySchoolVerifications() async {
    final data = await _requestJson('GET', '/v1/me/school-verifications');
    return (data as List<dynamic>)
        .map((e) => SchoolVerificationItem.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<SchoolVerificationItem> applySchoolVerification({
    required String school,
    required String evidenceBase64,
  }) async {
    final data = await _requestJson(
      'POST',
      '/v1/me/school-verifications',
      body: {'school': school, 'evidence_base64': evidenceBase64},
    );
    return SchoolVerificationItem.fromJson(data as Map<String, dynamic>);
  }

  Future<Uint8List> downloadSchoolEvidence(String verificationId) async {
    final token = _accessToken;
    final uri =
        _uriBuilder('/v1/me/school-verifications/$verificationId/evidence');
    http.Response response;
    try {
      response = await _client
          .get(uri, headers: _headers(auth: true))
          .timeout(const Duration(seconds: 25));
    } on TimeoutException {
      throw ApiException.network('증빙 다운로드 시간이 초과되었습니다.');
    } catch (_) {
      throw ApiException.network();
    }

    if (response.statusCode >= 200 && response.statusCode < 300) {
      return response.bodyBytes;
    }

    dynamic decoded;
    if (response.bodyBytes.isNotEmpty) {
      try {
        decoded = jsonDecode(utf8.decode(response.bodyBytes));
      } catch (_) {}
    }
    _checkRestriction(decoded, token);
    final exc = ApiException.fromResponse(response.statusCode, decoded);
    if (response.statusCode == 401) {
      onUnauthorized?.call();
    }
    throw exc;
  }

  Future<List<SchoolVerificationItem>> listAdminSchoolVerifications({
    String status = 'PENDING',
  }) async {
    final data = await _requestJson(
      'GET',
      '/v1/admin/school-verifications',
      query: {'status': status},
    );
    return (data as List<dynamic>)
        .map((e) => SchoolVerificationItem.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<SchoolVerificationItem> respondAdminSchoolVerification({
    required String verificationId,
    required String status, // 'APPROVED' or 'REJECTED'
    String? note,
  }) async {
    final body = <String, dynamic>{'status': status};
    if (note != null && note.trim().isNotEmpty) {
      body['note'] = note.trim();
    }
    final data = await _requestJson(
      'PUT',
      '/v1/admin/school-verifications/$verificationId/response',
      body: body,
    );
    return SchoolVerificationItem.fromJson(data as Map<String, dynamic>);
  }

  // Portfolio
  Future<List<PortfolioItem>> listPortfolioItems() async {
    final data = await _requestJson('GET', '/v1/me/portfolio-items');
    return (data as List<dynamic>)
        .map((e) => PortfolioItem.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<PortfolioItem> createPortfolioItem({
    required String title,
    required String rawText,
    String? sourceFileRef,
    String? idempotencyKey,
  }) async {
    final body = <String, dynamic>{
      'title': title,
      'raw_text': rawText,
    };
    if (sourceFileRef != null && sourceFileRef.trim().isNotEmpty) {
      body['source_file_ref'] = sourceFileRef.trim();
    }
    final data = await _requestJson(
      'POST',
      '/v1/me/portfolio-items',
      body: body,
      extraHeaders: idempotencyKey != null
          ? {'Idempotency-Key': idempotencyKey}
          : null,
    );
    return PortfolioItem.fromJson(data as Map<String, dynamic>);
  }

  Future<PortfolioItem> updatePortfolioItem({
    required String itemId,
    required Map<String, dynamic> patchFields,
    String? idempotencyKey,
  }) async {
    final data = await _requestJson(
      'PATCH',
      '/v1/me/portfolio-items/$itemId',
      body: patchFields,
      extraHeaders: idempotencyKey != null
          ? {'Idempotency-Key': idempotencyKey}
          : null,
    );
    return PortfolioItem.fromJson(data as Map<String, dynamic>);
  }

  Future<void> deletePortfolioItem(String itemId) async {
    await _requestJson('DELETE', '/v1/me/portfolio-items/$itemId');
  }

  // Friends
  Future<PublicUserProfile> findUserByFriendCode(String code) async {
    final encoded = Uri.encodeComponent(code.trim());
    final data = await _requestJson('GET', '/v1/users/by-friend-code/$encoded');
    return PublicUserProfile.fromJson(data as Map<String, dynamic>);
  }

  Future<List<FriendshipItem>> listFriendships() async {
    final data = await _requestJson('GET', '/v1/friendships');
    return (data as List<dynamic>)
        .map((e) => FriendshipItem.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<FriendshipItem> sendFriendRequest(String targetUserId) async {
    final data = await _requestJson(
      'POST',
      '/v1/friendships',
      body: {'user_id': targetUserId},
    );
    return FriendshipItem.fromJson(data as Map<String, dynamic>);
  }

  Future<FriendshipItem> respondFriendRequest({
    required String otherUserId,
    required String status, // 'ACCEPTED' or 'REJECTED'
  }) async {
    final data = await _requestJson(
      'PUT',
      '/v1/friendships/$otherUserId/response',
      body: {'status': status},
    );
    return FriendshipItem.fromJson(data as Map<String, dynamic>);
  }

  // Match Requests & Invites
  Future<List<MatchRequestView>> listMatchRequests() async {
    final data = await _requestJson('GET', '/v1/match-requests');
    return (data as List<dynamic>)
        .map((e) => MatchRequestView.fromJson(e as Map<String, dynamic>))
        .toList();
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
    final departments = _cleanFilter(departmentFilter);
    final roles = _cleanFilter(roleFilter);
    final data = await _requestJson(
      'POST',
      '/v1/match-requests',
      body: {
        'region_filter': regionFilter,
        'grade_filter': gradeFilter,
        'keywords': keywords,
        'min_team_size': minTeamSize,
        'max_team_size': maxTeamSize,
        if (departments.isNotEmpty) 'department_filter': departments,
        if (roles.isNotEmpty) 'role_filter': roles,
        'min_personal_score': ?minPersonalScore,
        'max_personal_score': ?maxPersonalScore,
      },
    );
    return MatchRequestView.fromJson(data as Map<String, dynamic>);
  }

  List<String> _cleanFilter(List<String>? values) =>
      (values ?? const []).map((value) => value.trim())
          .where((value) => value.isNotEmpty).toList();

  Future<MatchRequestView> getMatchRequest(String requestId) async {
    final data = await _requestJson('GET', '/v1/match-requests/$requestId');
    return MatchRequestView.fromJson(data as Map<String, dynamic>);
  }

  Future<List<MatchInviteItem>> listRequestInvites(String requestId) async {
    final data =
        await _requestJson('GET', '/v1/match-requests/$requestId/invites');
    return (data as List<dynamic>)
        .map((e) => MatchInviteItem.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<MatchInviteItem> inviteFriendToRequest({
    required String requestId,
    required String friendUserId,
  }) async {
    final data = await _requestJson(
      'POST',
      '/v1/match-requests/$requestId/invites',
      body: {'user_id': friendUserId},
    );
    return MatchInviteItem.fromJson(data as Map<String, dynamic>);
  }

  Future<List<MatchInviteItem>> listIncomingInvites() async {
    final data =
        await _requestJson('GET', '/v1/match-requests/invites/incoming');
    return (data as List<dynamic>)
        .map((e) => MatchInviteItem.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<MatchInviteItem> respondIncomingInvite({
    required String requestId,
    required String status, // 'ACCEPTED' or 'REJECTED'
  }) async {
    final data = await _requestJson(
      'PUT',
      '/v1/match-requests/$requestId/invites/response',
      body: {'status': status},
    );
    return MatchInviteItem.fromJson(data as Map<String, dynamic>);
  }

  Future<MatchRequestView> submitMatchRequest(String requestId) async {
    final data =
        await _requestJson('POST', '/v1/match-requests/$requestId/submit');
    return MatchRequestView.fromJson(data as Map<String, dynamic>);
  }

  Future<MatchRequestView> cancelMatchRequest(String requestId) async {
    final data =
        await _requestJson('POST', '/v1/match-requests/$requestId/cancel');
    return MatchRequestView.fromJson(data as Map<String, dynamic>);
  }

  // Proposals, Teams, Notifications
  Future<MatchProposalView> getProposal(String proposalId) async {
    final data = await _requestJson('GET', '/v1/match-proposals/$proposalId');
    return MatchProposalView.fromJson(data as Map<String, dynamic>);
  }

  Future<MatchProposalView> respondProposal({
    required String proposalId,
    required String status, // 'ACCEPTED' or 'REJECTED'
  }) async {
    final data = await _requestJson(
      'PUT',
      '/v1/match-proposals/$proposalId/response',
      body: {'status': status},
    );
    return MatchProposalView.fromJson(data as Map<String, dynamic>);
  }

  Future<List<TeamView>> listTeams() async {
    final data = await _requestJson('GET', '/v1/teams');
    return (data as List<dynamic>)
        .map((e) => TeamView.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<TeamView> getTeam(String teamId) async {
    final data = await _requestJson('GET', '/v1/teams/$teamId');
    return TeamView.fromJson(data as Map<String, dynamic>);
  }

  // Section 15 MVP: Portfolio links, Deliverables, Evaluation status, Team lifecycle/invites/join-requests/recruitment
  Future<List<String>> getPortfolioLinks() async {
    final data =
        await _requestJson('GET', '/v1/me/portfolio-links') as Map<String, dynamic>;
    return (data['links'] as List<dynamic>? ?? const [])
        .map((e) => e.toString())
        .toList();
  }

  Future<List<String>> putPortfolioLinks(List<String> links) async {
    final data =
        await _requestJson(
              'PUT',
              '/v1/me/portfolio-links',
              body: {'links': links},
            )
            as Map<String, dynamic>;
    return (data['links'] as List<dynamic>? ?? const [])
        .map((e) => e.toString())
        .toList();
  }

  Future<List<TeamDeliverable>> getTeamDeliverables(String teamId) =>
      _getList('/v1/teams/$teamId/deliverables', TeamDeliverable.fromJson);

  Future<TeamDeliverable> createTeamDeliverable({
    required String teamId,
    required String title,
    String? description,
    Uint8List? fileBytes,
    String? fileName,
  }) async {
    final uri = _uriBuilder('/v1/teams/$teamId/deliverables');
    final token = _accessToken;
    final request = http.MultipartRequest('POST', uri)
      ..headers.addAll(_headers(auth: true))
      ..fields['title'] = title;
    if (description != null && description.trim().isNotEmpty) {
      request.fields['description'] = description.trim();
    }
    if (fileBytes != null && fileBytes.isNotEmpty) {
      request.files.add(
        http.MultipartFile.fromBytes(
          'file',
          fileBytes,
          filename: fileName ?? 'deliverable.bin',
        ),
      );
    }

    http.Response response;
    try {
      final streamed =
          await _client.send(request).timeout(const Duration(seconds: 25));
      response = await http.Response.fromStream(streamed);
    } on TimeoutException {
      throw ApiException.network('결과물 업로드 시간이 초과되었습니다.');
    } catch (_) {
      throw ApiException.network();
    }

    dynamic decoded;
    if (response.bodyBytes.isNotEmpty) {
      final text = utf8.decode(response.bodyBytes);
      if (text.trim().isNotEmpty) {
        try {
          decoded = jsonDecode(text);
        } catch (_) {
          decoded = text;
        }
      }
    }
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return TeamDeliverable.fromJson(decoded as Map<String, dynamic>);
    }
    _checkRestriction(decoded, token);
    final exc = ApiException.fromResponse(response.statusCode, decoded);
    if (response.statusCode == 401) {
      onUnauthorized?.call();
    }
    throw exc;
  }

  Future<EvaluationStatusView> getTeamEvaluationStatus(String teamId) async {
    final data = await _requestJson('GET', '/v1/teams/$teamId/evaluations/status');
    return EvaluationStatusView.fromJson(data as Map<String, dynamic>);
  }

  Future<List<TeamJoinRequestView>> getTeamJoinRequests(String teamId) =>
      _getList('/v1/teams/$teamId/join-requests', TeamJoinRequestView.fromJson);

  Future<TeamJoinRequestView> createTeamJoinRequest(String teamId) async {
    final data = await _requestJson('POST', '/v1/teams/$teamId/join-requests');
    return TeamJoinRequestView.fromJson(data as Map<String, dynamic>);
  }

  Future<TeamJoinRequestView> respondTeamJoinRequest({
    required String teamId,
    required String requestId,
    required String status,
  }) async {
    final data = await _requestJson(
      'POST',
      '/v1/teams/$teamId/join-requests/$requestId/responses',
      body: {'status': status},
    );
    return TeamJoinRequestView.fromJson(data as Map<String, dynamic>);
  }

  Future<List<TeamInviteView>> listMyTeamInvites() =>
      _getList('/v1/me/team-invites', TeamInviteView.fromJson);

  Future<TeamInviteView> createTeamInvite({
    required String teamId,
    required String userId,
  }) async {
    final data = await _requestJson(
      'POST',
      '/v1/teams/$teamId/invites',
      body: {'user_id': userId},
    );
    return TeamInviteView.fromJson(data as Map<String, dynamic>);
  }

  Future<TeamInviteResponseView> respondTeamInvite({
    required String inviteId,
    required String status,
  }) async {
    final data = await _requestJson(
      'POST',
      '/v1/team-invites/$inviteId/responses',
      body: {'status': status},
    );
    return TeamInviteResponseView.fromJson(data as Map<String, dynamic>);
  }

  Future<TeamRecruitmentView> startTeamRecruitment({
    required String teamId,
    required String method,
    List<String> roles = const [],
  }) async {
    final data = await _requestJson(
      'POST',
      '/v1/teams/$teamId/recruitment',
      body: {'method': method, 'roles': roles},
    );
    return TeamRecruitmentView.fromJson(data as Map<String, dynamic>);
  }

  Future<void> leaveTeam(String teamId) async {
    await _requestJson('POST', '/v1/teams/$teamId/leave');
  }

  Future<TeamView> completeTeam(String teamId) async {
    final data = await _requestJson('POST', '/v1/teams/$teamId/complete');
    return TeamView.fromJson(data as Map<String, dynamic>);
  }

  Future<TeamView> disbandTeam(String teamId, {String? reason}) async {
    final data = await _requestJson(
      'POST',
      '/v1/teams/$teamId/disband',
      body: reason != null && reason.trim().isNotEmpty
          ? {'reason': reason.trim()}
          : null,
    );
    return TeamView.fromJson(data as Map<String, dynamic>);
  }

  Future<List<AppNotificationItem>> listNotifications() async {
    final data = await _requestJson('GET', '/v1/notifications');
    return (data as List<dynamic>)
        .map((e) => AppNotificationItem.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  void dispose() {
    _client.close();
  }
}
