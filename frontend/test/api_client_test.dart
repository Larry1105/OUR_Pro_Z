import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pro_z/core/api_exception.dart';
import 'package:pro_z/services/api_client.dart';

void main() {
  group('ApiClient', () {
    test('suspension stops a signed-in session and exposes the reason', () async {
      final client = ApiClient(
        httpClient: MockClient((req) async => http.Response.bytes(
          utf8.encode(jsonEncode({
            'detail': {'code': 'ACCOUNT_SUSPENDED', 'reason': '사유', 'ends_at': null},
          })), 403,
        )),
        uriBuilder: (path, [q]) => Uri.http('localhost', path, q),
      );
      client.setAccessToken('session');
      Map<String, dynamic>? restriction;
      client.onRestriction = (value) => restriction = value;
      await expectLater(client.getCertifications(), throwsA(isA<ApiException>()));
      expect(restriction?['reason'], '사유');
      client.dispose();
    });

    test('handles 204 delete and binary evidence without JSON decoding', () async {
      final mock = MockClient((req) async {
        expect(req.headers['Authorization'], 'Bearer tok-123');
        if (req.method == 'DELETE' && req.url.path == '/v1/me/portfolio-items/item-1') {
          return http.Response('', 204);
        }
        if (req.method == 'GET' &&
            req.url.path == '/v1/me/school-verifications/ver-1/evidence') {
          return http.Response.bytes(
            Uint8List.fromList([0x89, 0x50, 0x4E, 0x47]),
            200,
            headers: {'content-type': 'application/octet-stream'},
          );
        }
        return http.Response('not found', 404);
      });

      final client = ApiClient(
        httpClient: mock,
        uriBuilder: (path, [q]) => Uri.http('127.0.0.1:8000', path, q),
      );
      client.setAccessToken('tok-123');

      await client.deletePortfolioItem('item-1');
      final bytes = await client.downloadSchoolEvidence('ver-1');
      expect(bytes, [0x89, 0x50, 0x4E, 0x47]);
    });

    test('distinguishes string business errors and array validation errors', () async {
      var unauthorizedCalled = false;
      final mock = MockClient((req) async {
        if (req.url.path == '/v1/match-requests/r1/submit') {
          return http.Response(
            jsonEncode({'detail': 'active_request_exists'}),
            409,
          );
        }
        if (req.url.path == '/v1/match-requests') {
          return http.Response(
            jsonEncode({
              'detail': [
                {
                  'loc': ['body', 'keywords'],
                  'msg': 'List should have at least 1 item',
                  'type': 'too_short',
                }
              ],
            }),
            422,
          );
        }
        if (req.url.path == '/v1/me') {
          return http.Response(jsonEncode({'detail': 'invalid_token'}), 401);
        }
        return http.Response('{}', 200);
      });

      final client = ApiClient(
        httpClient: mock,
        uriBuilder: (path, [q]) => Uri.http('127.0.0.1:8000', path, q),
      );
      client.onUnauthorized = () => unauthorizedCalled = true;

      await expectLater(
        () => client.submitMatchRequest('r1'),
        throwsA(
          isA<ApiException>()
              .having((e) => e.statusCode, 'statusCode', 409)
              .having((e) => e.code, 'code', 'active_request_exists'),
        ),
      );

      await expectLater(
        () => client.createMatchRequest(
          regionFilter: 'SAME_REGION',
          gradeFilter: const [2],
          keywords: const [],
          minTeamSize: 4,
          maxTeamSize: 4,
        ),
        throwsA(
          isA<ApiException>()
              .having((e) => e.statusCode, 'statusCode', 422)
              .having((e) => e.fieldErrors['keywords'], 'keywords error', isNotNull),
        ),
      );

      await expectLater(
        () => client.getMe(),
        throwsA(isA<ApiException>().having((e) => e.isUnauthorized, '401', true)),
      );
      expect(unauthorizedCalled, isTrue);
    });
  });

  test('reads and patches profile extensions, and lists, creates and deletes certifications', () async {
    final extensions = {
      'bio': '프로젝트 소개',
      'academic_status': 'LEAVE_OF_ABSENCE',
      'primary_role': '백엔드',
    };
    final certification = {
      'certification_id': 'cert-1',
      'user_id': 'me',
      'name': '정보처리기사',
      'category': '국가기술자격',
      'difficulty_score': 3.0,
      'acquired_at': '2026-06-01',
      'created_at': _timestamp,
    };
    final seen = <String>[];
    final client = _client((req) {
      seen.add('${req.method} ${req.url.path}');
      switch ((req.method, req.url.path)) {
        case ('GET', '/v1/me'):
          // Existing accounts can have no extension values.
          return _json(_profile);
        case ('PATCH', '/v1/me'):
          expect(jsonDecode(req.body), extensions);
          return _json({..._profile, ...extensions, 'personal_score': 10});
        case ('GET', '/v1/me/certifications'):
          return _json([certification]);
        case ('POST', '/v1/me/certifications'):
          expect(jsonDecode(req.body), {
            'name': '정보처리기사',
            'category': '국가기술자격',
            'difficulty_score': 3.0,
            'acquired_at': '2026-06-01',
          });
          return _json(certification, 201);
        case ('DELETE', '/v1/me/certifications/cert-1'):
          return http.Response('', 204);
        default:
          fail('Unexpected request: ${req.method} ${req.url}');
      }
    });
    addTearDown(client.dispose);

    expect((await client.getMe()).academicStatus, isNull);
    final profile = await client.patchMe(extensions);
    expect(profile.bio, '프로젝트 소개');
    expect(profile.academicStatus, 'LEAVE_OF_ABSENCE');
    expect(profile.primaryRole, '백엔드');
    expect(profile.personalScore, 10);
    expect((await client.getCertifications()).single.acquiredAt, '2026-06-01');
    final created = await client.createCertification(
      name: '정보처리기사',
      category: '국가기술자격',
      difficultyScore: 3,
      acquiredAt: '2026-06-01',
    );
    expect(created.difficultyScore, 3);
    await client.deleteCertification(created.certificationId);
    expect(seen, hasLength(5));
  });

  test('match request forwards filled filters and omits blank filters independently', () async {
    var calls = 0;
    final client = _client((req) {
      expect((req.method, req.url.path), ('POST', '/v1/match-requests'));
      final body = jsonDecode(req.body) as Map<String, dynamic>;
      final base = {
        'region_filter': 'SAME_REGION',
        'grade_filter': [2],
        'keywords': ['campus'],
        'min_team_size': 2,
        'max_team_size': 4,
      };
      expect(
        body,
        calls++ == 0
            ? {
                ...base,
                'department_filter': ['컴퓨터공학'],
                'role_filter': ['백엔드'],
                'min_personal_score': 0,
                'max_personal_score': 80,
              }
            : base,
      );
      return _json({
        'request_id': 'req-1',
        'requester_user_id': 'me',
        'member_ids': ['me'],
        'status': 'DRAFT',
        ...body,
      }, 201);
    });
    addTearDown(client.dispose);

    final filtered = await client.createMatchRequest(
      regionFilter: 'SAME_REGION',
      gradeFilter: [2],
      keywords: ['campus'],
      minTeamSize: 2,
      maxTeamSize: 4,
      departmentFilter: [' 컴퓨터공학 ', ''],
      roleFilter: ['백엔드'],
      minPersonalScore: 0,
      maxPersonalScore: 80,
    );
    expect(filtered.departmentFilter, ['컴퓨터공학']);
    expect(filtered.roleFilter, ['백엔드']);
    expect(filtered.minPersonalScore, 0);
    expect(filtered.maxPersonalScore, 80);
    final unfiltered = await client.createMatchRequest(
      regionFilter: 'SAME_REGION',
      gradeFilter: [2],
      keywords: ['campus'],
      minTeamSize: 2,
      maxTeamSize: 4,
      departmentFilter: [],
      roleFilter: [' '],
    );
    expect(unfiltered.departmentFilter, isNull);
    expect(unfiltered.roleFilter, isNull);
    expect(unfiltered.minPersonalScore, isNull);
  });

  test(
    'proposal and team chats preserve the cursor and use their own endpoints',
    () async {
      final paths = <String>[];
      final client = _client((req) {
        paths.add('${req.method} ${req.url.path}');
        final response = {
          'message_id': 'message-1',
          'sender_user_id': 'me',
          'sender_name': '가람',
          'content': '안녕하세요',
          'created_at': _timestamp,
        };
        if (req.method == 'GET') {
          expect(req.url.queryParameters, {'after': _timestamp, 'limit': '25'});
          return _json([response]);
        }
        expect(jsonDecode(req.body), {'content': '안녕하세요'});
        return _json(response, 201);
      });
      addTearDown(client.dispose);

      final proposal = await client.getProposalMessages(
        'prop-1',
        after: _timestamp,
        limit: 25,
      );
      expect(proposal.single.cursor, _timestamp);
      expect(proposal.single.senderName, '가람');
      expect(
        (await client.sendProposalMessage('prop-1', '안녕하세요')).messageId,
        'message-1',
      );
      final team = await client.getTeamMessages(
        'team-1',
        after: _timestamp,
        limit: 25,
      );
      expect(team.single.createdAt, DateTime.parse(_timestamp));
      expect(
        (await client.sendTeamMessage('team-1', '안녕하세요')).content,
        '안녕하세요',
      );
      expect(paths, [
        'GET /v1/match-proposals/prop-1/messages',
        'POST /v1/match-proposals/prop-1/messages',
        'GET /v1/teams/team-1/messages',
        'POST /v1/teams/team-1/messages',
      ]);
    },
  );

  test(
    'lists and submits ratings and reports with the backend field names',
    () async {
      final rating = {
        'rating_id': 'rating-1',
        'team_id': 'team-1',
        'rater_user_id': 'me',
        'ratee_user_id': 'other',
        'score': 4,
        'comment': '좋았어요',
        'created_at': _timestamp,
      };
      final report = {
        'report_id': 'report-1',
        'team_id': 'team-1',
        'reporter_user_id': 'me',
        'reported_user_id': 'other',
        'reason': '기타',
        'keywords': ['일정 미준수'],
        'description': '신고 내용',
        'status': 'RECEIVED',
        'created_at': _timestamp,
      };
      final client = _client((req) {
        switch ((req.method, req.url.path)) {
          case ('GET', '/v1/teams/team-1/ratings'):
            return _json([rating]);
          case ('POST', '/v1/teams/team-1/ratings'):
            expect(jsonDecode(req.body), {
              'ratee_user_id': 'other',
              'score': 4,
              'comment': '좋았어요',
            });
            return _json(rating, 201);
          case ('GET', '/v1/teams/team-1/reports'):
            return _json([report]);
          case ('POST', '/v1/teams/team-1/reports'):
            expect(jsonDecode(req.body), {
              'reported_user_id': 'other',
              'reason': '기타',
              'keywords': ['일정 미준수'],
              'description': '신고 내용',
            });
            return _json(report, 201);
          default:
            fail('Unexpected request: ${req.method} ${req.url}');
        }
      });
      addTearDown(client.dispose);

      expect(
        (await client.getTeamRatings('team-1')).single.rateeUserId,
        'other',
      );
      expect(
        (await client.createTeamRating('team-1', 'other', 4, '좋았어요')).score,
        4,
      );
      expect((await client.getTeamReports('team-1')).single.keywords, [
        '일정 미준수',
      ]);
      final submitted = await client.createTeamReport('team-1', 'other', '기타', [
        '일정 미준수',
      ], '신고 내용');
      expect(submitted.reporterUserId, 'me');
      expect(submitted.status, 'RECEIVED');
    },
  );

  test(
    'signup sends multipart registration + evidence with Idempotency-Key and completes onboarding',
    () async {
      String? seenIdempotencyKey;
      String? seenBody;
      final client = _client((req) {
        if (req.method == 'POST' && req.url.path == '/v1/auth/signup') {
          seenIdempotencyKey = req.headers['Idempotency-Key'];
          seenBody = utf8.decode(req.bodyBytes, allowMalformed: true);
          return _json({'status': 'EMAIL_CONFIRMATION_REQUIRED'}, 202);
        }
        if (req.method == 'POST' && req.url.path == '/v1/me/onboarding/complete') {
          return _json({
            ..._profile,
            'signup_source': 'SIGNUP',
            'onboarding_status': 'COMPLETED',
            'onboarding_bio_checked': true,
            'personal_score': 50.0,
            'score_breakdown': {
              'score_version': 2,
              'base_score': 45.0,
              'inactivity_penalty': 0.0,
              'onboarding_bio_bonus': 5.0,
              'onboarding_bio_cap': 5.0,
              'onboarding_project_bonus': 0.0,
              'onboarding_project_cap': 10.0,
              'project_bonus': 0.0,
              'project_cap': 20.0,
              'portfolio_update_bonus': 0.0,
              'portfolio_update_cap': 10.0,
              'certification_bonus': 0.0,
              'certification_cap': 10.0,
              'peer_delta': 0.0,
              'peer_bonus_cap': 10.0,
              'total_score': 50.0,
            },
          });
        }
        fail('Unexpected request: ${req.method} ${req.url}');
      });
      addTearDown(client.dispose);

      final res = await client.signup(
        registration: {
          'email': 'new@univ.ac.kr',
          'password': 'ValidPass!2026',
          'school_id': '가천대학교||경기도',
          'department': '컴퓨터공학과',
          'grade': 3,
          'academic_status': 'EXPECTED_GRADUATION',
          'primary_role': '백엔드 개발자',
          'nickname': '새유저',
        },
        evidenceBytes: Uint8List.fromList([0x89, 0x50, 0x4E, 0x47]),
        evidenceFilename: 'card.png',
        idempotencyKey: 'idem-signup-1',
      );
      expect(res.status, 'EMAIL_CONFIRMATION_REQUIRED');
      expect(seenIdempotencyKey, 'idem-signup-1');
      expect(seenBody, contains('EXPECTED_GRADUATION'));
      expect(seenBody, contains('card.png'));

      final completed = await client.completeOnboarding();
      expect(completed.signupSource, 'SIGNUP');
      expect(completed.onboardingStatus, 'COMPLETED');
      expect(completed.personalScore, 50.0);
      expect(completed.scoreBreakdown?.baseScore, 45.0);
      expect(completed.scoreBreakdown?.portfolioUpdateCap, 10.0);
    },
  );

  test('reanalyzeBio posts /v1/me/bio/analyze and parses bio_analysis', () async {
    final client = _client((req) {
      expect((req.method, req.url.path), ('POST', '/v1/me/bio/analyze'));
      return _json({
        ..._profile,
        'keywords': ['fastapi', 'ai'],
        'bio_analysis': {
          'strength_roles': ['백엔드 개발'],
          'interest_projects': ['AI·데이터'],
          'collaboration_styles': ['일정 관리'],
          'keywords': ['fastapi', 'ai'],
        },
      });
    });
    addTearDown(client.dispose);

    final updated = await client.reanalyzeBio();
    expect(updated.bioAnalysis?.strengthRoles, ['백엔드 개발']);
    expect(updated.bioAnalysis?.interestProjects, ['AI·데이터']);
    expect(updated.bioAnalysis?.collaborationStyles, ['일정 관리']);
    expect(updated.bioAnalysis?.keywords, ['fastapi', 'ai']);
  });

  test('section 15 MVP endpoints round-trip models cleanly', () async {
    final teamJson = {
      'team_id': 'team-1',
      'proposal_id': 'prop-1',
      'keywords': ['campus-map'],
      'confirmed_at': _timestamp,
      'status': 'COMPLETED',
      'capacity': 4,
      'vacant_roles': ['디자인'],
      'rematch_status': 'NONE',
      'evaluation_deadline': _timestamp,
      'members': [
        {'user_id': 'me', 'name': '가람', 'joined_at': _timestamp},
      ],
    };
    final client = _client((req) {
      switch ((req.method, req.url.path)) {
        case ('PUT', '/v1/me/portfolio-links'):
          expect(jsonDecode(req.body), {
            'links': ['https://github.com/proz'],
          });
          return _json({
            'links': ['https://github.com/proz'],
          });
        case ('GET', '/v1/teams/team-1/evaluations/status'):
          return _json({
            'team_id': 'team-1',
            'status': 'COMPLETED',
            'deadline': _timestamp,
            'days_remaining': 2,
            'is_closed': false,
            'members': [
              {'user_id': 'me', 'name': '가람', 'submitted': false},
            ],
          });
        case ('GET', '/v1/teams/team-1/join-requests'):
          return _json([
            {
              'request_id': 'jr-1',
              'team_id': 'team-1',
              'applicant': {'user_id': 'u3', 'name': '지원유저'},
              'approvals': [
                {'user_id': 'me', 'name': '가람', 'status': 'PENDING'},
              ],
              'status': 'PENDING',
              'created_at': _timestamp,
            },
          ]);
        case ('POST', '/v1/teams/team-1/join-requests/jr-1/responses'):
          return _json({
            'request_id': 'jr-1',
            'team_id': 'team-1',
            'applicant': {'user_id': 'u3', 'name': '지원유저'},
            'approvals': [
              {'user_id': 'me', 'name': '가람', 'status': 'ACCEPTED'},
            ],
            'status': 'APPROVED',
            'created_at': _timestamp,
          });
        case ('GET', '/v1/me/team-invites'):
          return _json([
            {
              'invite_id': 'inv-1',
              'team_id': 'team-1',
              'team_keywords': ['campus-map'],
              'inviter_user_id': 'u1',
              'inviter_name': '팀장',
              'member_count': 3,
              'capacity': 4,
              'vacant_roles': ['디자인'],
              'status': 'PENDING',
              'created_at': _timestamp,
            },
          ]);
        case ('POST', '/v1/team-invites/inv-1/responses'):
          return _json({
            'invite_id': 'inv-1',
            'status': 'ACCEPTED',
            'join_request_id': 'jr-1',
          });
        case ('POST', '/v1/teams/team-1/recruitment'):
          return _json({
            'recruitment_id': 'rec-1',
            'team_id': 'team-1',
            'method': 'REMATCH',
            'roles': ['디자인'],
            'status': 'ACTIVE',
            'created_at': _timestamp,
          }, 201);
        case ('POST', '/v1/teams/team-1/complete'):
          return _json(teamJson);
        case ('POST', '/v1/teams/team-1/leave'):
          return _json({'team_id': 'team-1', 'left_at': _timestamp});
        case ('POST', '/v1/teams/team-1/disband'):
          return _json({...teamJson, 'status': 'DISBANDED'});
        default:
          fail('Unexpected request: ${req.method} ${req.url}');
      }
    });
    addTearDown(client.dispose);

    expect(
      await client.putPortfolioLinks(['https://github.com/proz']),
      ['https://github.com/proz'],
    );
    final evalStatus = await client.getTeamEvaluationStatus('team-1');
    expect(evalStatus.daysRemaining, 2);
    expect(evalStatus.members.single.submitted, isFalse);
    final reqs = await client.getTeamJoinRequests('team-1');
    expect(reqs.single.applicant.name, '지원유저');
    final resp = await client.respondTeamJoinRequest(
      teamId: 'team-1',
      requestId: 'jr-1',
      status: 'ACCEPTED',
    );
    expect(resp.status, 'APPROVED');
    final invites = await client.listMyTeamInvites();
    expect(invites.single.inviterName, '팀장');
    final invResp = await client.respondTeamInvite(
      inviteId: 'inv-1',
      status: 'ACCEPTED',
    );
    expect(invResp.joinRequestId, 'jr-1');
    final rec = await client.startTeamRecruitment(
      teamId: 'team-1',
      method: 'REMATCH',
      roles: ['디자인'],
    );
    expect(rec.method, 'REMATCH');
    expect((await client.completeTeam('team-1')).status, 'COMPLETED');
    await client.leaveTeam('team-1');
    expect((await client.disbandTeam('team-1')).status, 'DISBANDED');
  });

  test('maps team rating business errors to user-facing messages', () {
    final notCompleted = ApiException.fromResponse(409, {'detail': 'team_not_completed'});
    expect(notCompleted.code, 'team_not_completed');
    expect(notCompleted.message, contains('완료된 팀'));

    final deadlinePassed = ApiException.fromResponse(409, {'detail': 'evaluation_deadline_passed'});
    expect(deadlinePassed.code, 'evaluation_deadline_passed');
    expect(deadlinePassed.message, contains('마감 기한'));

    final duplicate = ApiException.fromResponse(409, {'detail': 'rating_already_submitted'});
    expect(duplicate.code, 'rating_already_submitted');
    expect(duplicate.message, contains('이미'));
  });
}

const _timestamp = '2026-11-30T07:05:00.123456Z';

const _profile = {
  'user_id': 'me',
  'name': '가람',
  'email': 'me@example.test',
  'friend_code': 'ME123',
};

ApiClient _client(http.Response Function(http.Request) handler) => ApiClient(
  httpClient: MockClient((request) async => handler(request)),
  uriBuilder: (path, [query]) => Uri.http('127.0.0.1:8000', path, query),
);

http.Response _json(Object data, [int status = 200]) => http.Response.bytes(
  utf8.encode(jsonEncode(data)),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);
