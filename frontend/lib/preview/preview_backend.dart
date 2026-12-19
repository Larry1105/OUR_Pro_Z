import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

/// 미리보기 빌드 전용: 서버 없이 로그인 뒤 화면을 둘러볼 수 있게 하는 가짜 백엔드.
/// `--dart-define=PREVIEW_DEMO=true`로 빌드할 때만 쓰인다.
class PreviewBackend {
  static const bool enabled = bool.fromEnvironment('PREVIEW_DEMO');

  /// 최종 프로토타입 캡처용: 데모·개발용 표시를 모두 숨긴다.
  static const bool finalPrototype = bool.fromEnvironment('FINAL_PROTOTYPE');

  static final Map<String, dynamic> _me = {
    'user_id': 'preview-user',
    'name': '김한양',
    'email': 'student@hanyang.ac.kr',
    'school': '한양대학교',
    'department': '정보시스템학과',
    'grade': 3,
    'friend_code': 'PROZ-2026',
    'is_reviewer': false,
    'consents': {},
    'school_verification_status': 'APPROVED',
    'keywords': ['서비스 기획', 'UI/UX', '데이터 분석'],
    'personal_score': 3.1,
    'peer_rating': 4.6,
    'bio':
        '사용자 문제를 데이터로 풀어내는 걸 좋아하는 서비스 기획자예요. '
        '교내 공모전 2회, 사이드 프로젝트 1회 경험이 있어요.',
    'academic_status': '재학',
    'primary_role': '서비스 / 비즈니스 기획자',
    'signup_source': 'LEGACY',
    'onboarding_status': 'COMPLETED',
    'onboarding_bio_checked': true,
    'portfolio_links': ['https://github.com/proz-demo'],
  };

  static Map<String, dynamic>? _request;
  static final List<Map<String, dynamic>> _certs = [];

  static Map<String, dynamic> _newRequest(Map<String, dynamic> b) => {
    'request_id': 'preview-request',
    'requester_user_id': 'preview-user',
    'region_filter': b['region_filter'] ?? 'SAME_REGION',
    'grade_filter': b['grade_filter'] ?? [1, 2, 3, 4],
    'keywords': b['keywords'] ?? <String>[],
    'min_team_size': b['min_team_size'] ?? 3,
    'max_team_size': b['max_team_size'] ?? 4,
    'status': 'DRAFT',
    'requested_at': DateTime.now().toUtc().toIso8601String(),
    'failure_reason': null,
    'member_ids': ['preview-user'],
    'proposal_id': null,
    'department_filter': b['department_filter'],
    'role_filter': b['role_filter'],
  };

  static http.Client client() => MockClient((req) async {
    await Future<void>.delayed(const Duration(milliseconds: 280));
    final path = req.url.path;
    Map<String, dynamic> json() => req.body.isEmpty
        ? <String, dynamic>{}
        : (jsonDecode(req.body) as Map<String, dynamic>);
    Object? body;
    // 매칭 요청: 제출하면 계속 '찾는 중'으로 남는다 (로켓 애니메이션 확인용).
    if (path == '/v1/match-requests' && req.method == 'POST') {
      body = _request = _newRequest(json());
    } else if (path == '/v1/match-requests' && req.method == 'GET') {
      body = [?_request];
    } else if (path.startsWith('/v1/match-requests/preview-request')) {
      final tail = path.substring('/v1/match-requests/preview-request'.length);
      if (tail == '/submit') _request?['status'] = 'PROCESSING';
      if (tail == '/cancel') _request?['status'] = 'CANCELLED';
      body = tail == '/invites' ? <Object>[] : _request;
    } else if (path == '/v1/auth/signup' && req.method == 'POST') {
      // 시연용: 이미 쓰는 닉네임 예시(캠퍼스메이커)는 사용할 수 없다고 답한다.
      final raw = utf8.decode(req.bodyBytes, allowMalformed: true);
      if (raw.contains('캠퍼스메이커')) {
        return http.Response.bytes(
          utf8.encode(jsonEncode({'detail': 'nickname_unavailable'})),
          409,
          headers: {'content-type': 'application/json; charset=utf-8'},
        );
      }
      body = {'status': 'EMAIL_CONFIRMATION_REQUIRED'};
    } else if (path == '/v1/me' && req.method == 'PATCH') {
      _me.addAll(json());
      body = _me;
    } else if (path == '/v1/auth/token') {
      body = {
        'access_token': 'preview-token',
        'token_type': 'bearer',
        'expires_in': 86400,
      };
    } else if (path == '/v1/me/certifications' && finalPrototype) {
      // 최종 프로토타입: 등록한 자격증을 이 세션 동안 보여 준다.
      if (req.method == 'POST') {
        final b = json();
        final cert = {
          'certification_id': 'preview-cert-${_certs.length + 1}',
          'user_id': 'preview-user',
          'name': b['name'] ?? '자격증',
          'category': b['category'] ?? '',
          'difficulty_score': b['difficulty_score'] ?? 0,
          'acquired_at': b['acquired_at'],
          'created_at': DateTime.now().toUtc().toIso8601String(),
        };
        _certs.add(cert);
        body = cert;
      } else {
        body = _certs;
      }
    } else if (path == '/v1/teams' && req.method == 'GET' && finalPrototype) {
      // 최종 프로토타입: 확정된 팀 하나를 보여 줘 팀 채팅 메뉴까지 둘러볼 수 있게 한다.
      final now = DateTime.utc(2026, 11, 22, 5, 10).toIso8601String();
      body = [
        {
          'team_id': 'preview-team',
          'proposal_id': 'preview-proposal',
          'keywords': ['캠퍼스', '서비스 기획', 'UI/UX'],
          'confirmed_at': now,
          'status': 'ACTIVE',
          'capacity': 4,
          'vacant_roles': ['디자인'],
          'members': [
            {'user_id': 'preview-user', 'name': '김한양', 'joined_at': now},
            {'user_id': 'u-maker', 'name': '캠퍼스메이커', 'joined_at': now},
            {'user_id': 'u-rabbit', 'name': '기획하는토끼', 'joined_at': now},
          ],
        },
      ];
    } else if (path == '/v1/me') {
      body = _me;
    } else if (path == '/health') {
      body = {'status': 'ok'};
    } else if (req.method == 'GET') {
      body = <Object>[];
    } else {
      return http.Response.bytes(
        utf8.encode(jsonEncode({'detail': '미리보기에서는 저장되지 않아요.'})),
        400,
        headers: {'content-type': 'application/json; charset=utf-8'},
      );
    }
    return http.Response.bytes(
      utf8.encode(jsonEncode(body)),
      200,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );
  });
}
