import 'dart:convert';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pro_z/main.dart';
import 'package:pro_z/models/demo_models.dart';
import 'package:pro_z/screens/calendar_screen.dart';
import 'package:pro_z/screens/community_screen.dart';
import 'package:pro_z/screens/matching_screen.dart';
import 'package:pro_z/screens/mypage_screen.dart';
import 'package:pro_z/screens/proposal_screen.dart';
import 'package:pro_z/screens/signup_demo_screen.dart';
import 'package:pro_z/screens/teams_screen.dart';
import 'package:pro_z/services/api_client.dart';
import 'package:pro_z/state/app_state.dart';
import 'package:pro_z/state/demo_ui_state.dart';

void main() {
  testWidgets('Two-step login preserves email when going back', (tester) async {
    final mock = MockClient((_) async => http.Response('{}', 200));
    final appState = AppState(
      apiClient: ApiClient(
        httpClient: mock,
        uriBuilder: (p, [q]) => Uri.http('127.0.0.1:8000', p, q),
      ),
    );
    final demoState = DemoUiState()..loadFromParsed(universities: const [], contests: const [], certifications: const []);

    await tester.pumpWidget(ProZApp(appState: appState, demoState: demoState));
    expect(find.textContaining('대학생의 팀 프로젝트'), findsOneWidget);

    final startLogin = find.byKey(const Key('start-login-button'));
    await tester.ensureVisible(startLogin);
    await tester.tap(startLogin);
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('login-email-field')),
      'student1@dalrigi.example',
    );
    await tester.tap(find.byKey(const Key('login-next-button')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('login-password-field')), findsOneWidget);

    await tester.tap(find.byKey(const Key('login-back-button')));
    await tester.pumpAndSettle();

    final emailField = tester.widget<TextField>(
      find.byKey(const Key('login-email-field')),
    );
    expect(emailField.controller?.text, 'student1@dalrigi.example');
  });

  testWidgets('Signup demo filters departments by university and resets on change without HTTP', (tester) async {
    final demoState = DemoUiState()
      ..loadFromParsed(
        universities: const [
          UniversityCampus(
            key: 'u1',
            universityName: '가천대학교',
            campus: '',
            sido: '경기도',
            sigungu: '성남시',
            departments: ['경영학과', '컴퓨터공학과'],
          ),
          UniversityCampus(
            key: 'u2',
            universityName: '가야대학교(김해)',
            campus: '김해',
            sido: '경상남도',
            sigungu: '김해시',
            departments: ['간호학과'],
          ),
        ],
        contests: const [],
        certifications: const [],
      );

    await tester.pumpWidget(
      MaterialApp(
        home: SignupDemoScreen(demoState: demoState, onGoToLogin: () {}),
      ),
    );

    // Step 0: Email
    await tester.enterText(find.byKey(const Key('signup-email-field')), 'demo@univ.kr');
    await tester.tap(find.byKey(const Key('signup-next-button')));
    await tester.pumpAndSettle();

    // Step 1: Password
    await tester.enterText(find.byKey(const Key('signup-pw-field')), 'TestPass!2026');
    await tester.enterText(find.byKey(const Key('signup-pw-confirm-field')), 'TestPass!2026');
    await tester.tap(find.byKey(const Key('signup-next-button')));
    await tester.pumpAndSettle();

    // Step 2: Evidence sample file
    await tester.tap(find.byKey(const Key('signup-sample-file-button')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('signup-next-button')));
    await tester.pumpAndSettle();

    // Step 3: Select first university -> check departments
    await tester.tap(find.text('가천대학교 (경기도)'));
    await tester.pumpAndSettle();
    expect(find.text('학과 선택 (2개)'), findsOneWidget);

    // Switch university -> department list updates to 1 item
    await tester.tap(find.text('가야대학교(김해) (경상남도)'));
    await tester.pumpAndSettle();
    expect(find.text('학과 선택 (1개)'), findsOneWidget);
  });

  testWidgets('Community and Calendar UI-only screens operate purely on local state', (tester) async {
    final demoState = DemoUiState()
      ..loadFromParsed(
        universities: const [],
        contests: [
          ContestItem(
            number: 1,
            title: '샘플 AI 공모전',
            periodText: '2026-11-01 ~ 2026-11-30',
            startDate: DateTime(2026, 11, 1),
            endDate: DateTime(2026, 11, 30),
            organizer: '테스트재단',
            category: 'IT/AI',
            target: '대학생',
            prize: '500만 원',
          ),
        ],
        certifications: const [],
      );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CommunityScreen(
            demoState: demoState,
            currentUserName: '가람',
            currentUserSchool: 'hanbit',
            currentUserDepartment: '컴퓨터공학',
          ),
        ),
      ),
    );

    expect(find.textContaining('팀원 모집 게시판'), findsOneWidget);
    expect(find.textContaining('국가시범도시 AI'), findsOneWidget);

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: CalendarScreen(
            demoState: demoState,
            demoTeamNames: const ['테스트 팀'],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('샘플 AI 공모전'),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('샘플 AI 공모전'), findsOneWidget);
  });

  testWidgets(
    'Non-leader can chat, polls with after, and stops sending on proposal conflict',
    (tester) async {
      final expires = DateTime.now()
          .toUtc()
          .add(const Duration(hours: 1))
          .toIso8601String();
      var polls = 0;
      var sends = 0;
      final mock = MockClient((req) async {
        if (req.url.path == '/v1/match-proposals/prop-1/messages') {
          if (req.method == 'POST') {
            sends++;
            final content = (jsonDecode(req.body) as Map)['content'] as String;
            if (sends == 1) {
              expect(content, '함께 이야기해요');
              return _json(_message('m3', content, _laterTimestamp), 201);
            }
            return _json({'detail': 'proposal_not_active'}, 409);
          }
          polls++;
          final after = req.url.queryParameters['after'];
          if (polls == 1) {
            expect(after, isNull);
            return _json([_message('m1', '안녕하세요', _timestamp)]);
          }
          if (polls == 2) {
            expect(after, _timestamp);
            return _json([_message('m2', '반가워요', _nextTimestamp)]);
          }
          expect(after, _nextTimestamp);
          return _json([_message('m3', '함께 이야기해요', _laterTimestamp)]);
        }
        if (req.url.path == '/v1/match-proposals/prop-1') {
          return http.Response.bytes(
            utf8.encode(
              jsonEncode({
                'proposal_id': 'prop-1',
                'status': 'PENDING',
                'proposed_at': '2026-11-30T07:00:00Z',
                'expires_at': expires,
                'reason': '요청 조건 충족',
                'team_id': null,
                'my_request_id': 'req-1',
                'can_respond': false,
                'parties': [
                  {
                    'response_status': 'PENDING',
                    'responded_at': null,
                    'members': [
                      {'name': '가람', 'department': '컴퓨터공학', 'projects': []},
                      {'name': '나래', 'department': '디자인', 'projects': []},
                    ],
                  },
                  {
                    'response_status': 'PENDING',
                    'responded_at': null,
                    'members': [
                      {'name': '다온', 'department': '데이터과학', 'projects': []},
                    ],
                  },
                  {
                    'response_status': 'PENDING',
                    'responded_at': null,
                    'members': [
                      {'name': '라온', 'department': '정보시스템', 'projects': []},
                    ],
                  },
                ],
              }),
            ),
            200,
            headers: {'content-type': 'application/json; charset=utf-8'},
          );
        }
        return http.Response('[]', 200);
      });

      final appState = AppState(
        apiClient: ApiClient(
          httpClient: mock,
          uriBuilder: (p, [q]) => Uri.http('127.0.0.1:8000', p, q),
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: ProposalScreen(appState: appState, proposalId: 'prop-1'),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('proposal-accept-button')), findsNothing);
      expect(find.byKey(const Key('proposal-reject-button')), findsNothing);
      expect(find.textContaining('0 / 3 파티 수락'), findsOneWidget);
      final notice = find.byKey(const Key('proposal-no-vote-notice'));
      await tester.scrollUntilVisible(
        notice,
        180,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(notice, findsOneWidget);
      expect(find.text('안녕하세요'), findsOneWidget);

      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      expect(find.text('반가워요'), findsOneWidget);
      final composer = find.byType(TextField);
      await tester.enterText(composer, '함께 이야기해요');
      await tester.tap(find.text('보내기'));
      await tester.pumpAndSettle();
      expect(find.text('함께 이야기해요'), findsOneWidget);

      await tester.enterText(composer, '제안 종료와 겹친 메시지');
      await tester.tap(find.text('보내기'));
      await tester.pumpAndSettle();
      expect(tester.widget<TextField>(composer).enabled, isFalse);
      expect(find.text('제안이 종료되어 메시지를 보낼 수 없어요.'), findsOneWidget);
      final stoppedAt = polls;
      await tester.pump(const Duration(seconds: 6));
      expect(polls, stoppedAt);

      // Cleanly dispose ProposalScreen timers before test teardown.
      await tester.pumpWidget(const SizedBox.shrink());
      appState.dispose();
    },
  );

  testWidgets(
    'An expired proposal shows chat history with its composer disabled',
    (tester) async {
      var messageReads = 0;
      final appState = await _signedIn((req) {
        switch ((req.method, req.url.path)) {
          case ('GET', '/v1/match-proposals/expired'):
            return _json({
              'proposal_id': 'expired',
              'status': 'PENDING',
              'proposed_at': _timestamp,
              'expires_at': DateTime.now()
                  .toUtc()
                  .subtract(const Duration(minutes: 1))
                  .toIso8601String(),
              'reason': '요청 조건 충족',
              'my_request_id': 'r1',
              'can_respond': true,
              'parties': [],
            });
          case ('GET', '/v1/match-proposals/expired/messages'):
            messageReads++;
            return _json([_message('m1', '이전 메시지', _timestamp)]);
        }
        return null;
      });
      addTearDown(appState.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: ProposalScreen(appState: appState, proposalId: 'expired'),
        ),
      );
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 6));
      await tester.pumpAndSettle();

      expect(find.text('이전 메시지'), findsOneWidget);
      expect(tester.widget<TextField>(find.byType(TextField)).enabled, isFalse);
      expect(find.byKey(const Key('proposal-accept-button')), findsNothing);
      expect(messageReads, 1);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'Matching submits filled conditions and displays them on the active request',
    (tester) async {
      Map<String, dynamic>? request;
      final appState = await _signedIn((req) {
        switch ((req.method, req.url.path)) {
          case ('POST', '/v1/match-requests'):
            final body = jsonDecode(req.body) as Map<String, dynamic>;
            expect(body['department_filter'], ['컴퓨터공학', '디자인']);
            expect(body['role_filter'], ['백엔드']);
            expect(body['min_personal_score'], 30);
            expect(body['max_personal_score'], 85);
            request = {
              ...body,
              'request_id': 'r1',
              'requester_user_id': 'me',
              'member_ids': ['me'],
              'status': 'DRAFT',
            };
            return _json(request!, 201);
          case ('GET', '/v1/match-requests'):
            return _json([?request]);
          case ('GET', '/v1/match-requests/r1'):
            return _json(request!);
        }
        return null;
      });
      addTearDown(appState.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: MatchingScreen(appState: appState)),
        ),
      );
      await tester.pumpAndSettle();
      final extra = find.text('추가 조건 (전공·역할·점수)');
      await tester.scrollUntilVisible(
        extra,
        250,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(extra);
      await tester.pumpAndSettle();
      final department = _field('희망 전공');
      await tester.scrollUntilVisible(
        department,
        150,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.enterText(department, '컴퓨터공학, 디자인, ');
      final role = find.widgetWithText(
        DropdownButtonFormField<String>,
        '희망 대표 역할',
      );
      await tester.ensureVisible(role);
      await tester.pumpAndSettle();
      await tester.tap(role);
      await tester.pumpAndSettle();
      await tester.tap(find.text('백엔드').last);
      await tester.pumpAndSettle();
      final range = find.byType(RangeSlider);
      await tester.scrollUntilVisible(
        range,
        100,
        scrollable: find.byType(Scrollable).first,
      );
      tester.widget<RangeSlider>(range).onChanged!(const RangeValues(30, 85));
      await tester.pumpAndSettle();
      final submit = find.byKey(const Key('matching-create-draft-button'));
      await tester.scrollUntilVisible(
        submit,
        100,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(submit);
      await tester.pumpAndSettle();
      final filters = find.text('희망 전공 · 컴퓨터공학, 디자인');
      await tester.scrollUntilVisible(
        filters,
        -150,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(filters, findsOneWidget);
      expect(find.text('희망 역할 · 백엔드'), findsOneWidget);
      expect(find.text('개인 점수 · 30~85점'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets('Profile persists extended fields and shows the updated score', (
    tester,
  ) async {
    final appState = await _signedIn((req) {
      if (req.method != 'PATCH' || req.url.path != '/v1/me') return null;
      final patch = jsonDecode(req.body) as Map<String, dynamic>;
      expect(patch, {
        'bio': '새 자기소개',
        'academic_status': 'GRADUATED',
        'primary_role': '디자인',
      });
      return _json({..._profile, ...patch, 'personal_score': 27});
    });
    final demo = DemoUiState()..loadFromParsed();
    addTearDown(appState.dispose);
    addTearDown(demo.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: MyPageScreen(appState: appState, demoState: demo),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('수정 →'));
    await tester.pumpAndSettle();
    await _selectDropdown(tester, '학적 상태', '졸업');
    await _selectDropdown(tester, '대표 역할', '디자인');
    final bio = _field('자기소개');
    await tester.scrollUntilVisible(
      bio,
      120,
      scrollable: find.byType(Scrollable).first,
    );
    expect(tester.widget<TextField>(bio).controller?.text, '기존 자기소개');
    await tester.enterText(bio, '새 자기소개');
    final save = find.text('저장');
    await tester.scrollUntilVisible(
      save,
      120,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(save);
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('새 자기소개'), findsOneWidget);
    expect(find.text('27 / 100'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'Certification adds a catalog selection or custom entry and refreshes score on changes',
    (tester) async {
      final items = <Map<String, dynamic>>[];
      var nextId = 0;
      final appState = await _signedIn((req) {
        switch ((req.method, req.url.path)) {
          case ('GET', '/v1/me'):
            return _json({
              ..._profile,
              'personal_score': 20 + 3 * items.length,
            });
          case ('GET', '/v1/me/certifications'):
            return _json(items);
          case ('POST', '/v1/me/certifications'):
            final body = jsonDecode(req.body) as Map<String, dynamic>;
            if (nextId == 0) {
              expect(body, {
                'name': '정보처리기사',
                'category': '국가기술자격',
                'difficulty_score': 3.0,
                'acquired_at': '2026-06-01',
              });
            } else {
              expect(body, {
                'name': '직접 입력 자격증',
                'category': '기타',
                'difficulty_score': 1.0,
              });
            }
            final entry = {
              ...body,
              'certification_id': 'cert-${++nextId}',
              'user_id': 'me',
              'created_at': _timestamp,
            };
            items.add(entry);
            return _json(entry, 201);
          case ('DELETE', '/v1/me/certifications/cert-1'):
            items.removeWhere((item) => item['certification_id'] == 'cert-1');
            return http.Response('', 204);
        }
        return null;
      });
      final demo = DemoUiState()
        ..loadFromParsed(
          certifications: const [
            CertificationCatalogItem(
              number: 1,
              name: '정보처리기사',
              category: '국가기술자격',
              field: 'IT',
              grade: '기사',
              difficulty: '중상',
              difficultyScore: 3,
              usage: '',
            ),
          ],
        );
      addTearDown(appState.dispose);
      addTearDown(demo.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: PortfolioScreen(appState: appState, demoState: demo),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('자격증'));
      await tester.pumpAndSettle();
      expect(find.text('등록한 자격증이 없습니다.'), findsOneWidget);
      await tester.tap(find.text('추가'));
      await tester.pumpAndSettle();
      final acquiredAt = _field('취득일 (선택)');
      await tester.ensureVisible(acquiredAt);
      await tester.enterText(acquiredAt, '2026-06-01');
      await tester.tap(find.text('등록'));
      await tester.pumpAndSettle();
      expect(find.textContaining('2026-06-01'), findsOneWidget);
      expect(appState.me!.personalScore, 23);

      await tester.tap(find.text('직접 입력'));
      await tester.pumpAndSettle();
      await tester.enterText(_field('자격증명'), '직접 입력 자격증');
      await tester.tap(find.text('등록'));
      await tester.pumpAndSettle();
      expect(find.text('직접 입력 자격증'), findsOneWidget);
      expect(appState.me!.personalScore, 26);

      await tester.tap(find.byTooltip('정보처리기사 삭제'));
      await tester.pumpAndSettle();
      expect(find.byTooltip('정보처리기사 삭제'), findsNothing);
      expect(appState.me!.personalScore, 23);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'Confirmed team polls chat and shows submitted ratings and reports',
    (tester) async {
      final team = {
        'team_id': 'team-1',
        'proposal_id': 'prop-1',
        'keywords': ['campus'],
        'confirmed_at': _timestamp,
        'members': [
          {'user_id': 'me', 'name': '가람', 'joined_at': _timestamp},
          {'user_id': 'other', 'name': '나래', 'joined_at': _timestamp},
        ],
      };
      final previousRating = {
        'rating_id': 'rating-1',
        'team_id': 'team-1',
        'rater_user_id': 'me',
        'ratee_user_id': 'other',
        'score': 4,
        'comment': '좋은 협업',
        'created_at': _timestamp,
      };
      final previousReport = {
        'report_id': 'report-1',
        'team_id': 'team-1',
        'reporter_user_id': 'me',
        'reported_user_id': 'other',
        'reason': '기타',
        'keywords': [],
        'description': '이전 신고 내용',
        'status': 'RECEIVED',
        'created_at': _timestamp,
      };
      var chatReads = 0;
      var ratingReads = 0;
      var reportReads = 0;
      final appState = await _signedIn((req) {
        switch ((req.method, req.url.path)) {
          case ('GET', '/v1/teams/team-1'):
            return _json(team);
          case ('GET', '/v1/teams/team-1/messages'):
            chatReads++;
            if (chatReads == 1) {
              expect(req.url.queryParameters['after'], isNull);
              return _json([_message('m1', '팀 채팅 시작', _timestamp)]);
            }
            if (chatReads == 2) {
              expect(req.url.queryParameters['after'], _timestamp);
              return _json([_message('m2', '새 팀 메시지', _nextTimestamp)]);
            }
            return _json([]);
          case ('POST', '/v1/teams/team-1/messages'):
            expect(jsonDecode(req.body), {'content': '회의 시간 확인'});
            return _json(_message('m3', '회의 시간 확인', _laterTimestamp), 201);
          case ('GET', '/v1/teams/team-1/ratings'):
            // Another tab has already submitted the rating when this tab tries to send it.
            return _json(ratingReads++ == 0 ? [] : [previousRating]);
          case ('POST', '/v1/teams/team-1/ratings'):
            expect(jsonDecode(req.body), {
              'ratee_user_id': 'other',
              'score': 5,
            });
            return _json({'detail': 'rating_already_submitted'}, 409);
          case ('GET', '/v1/teams/team-1/reports'):
            reportReads++;
            return _json([previousReport]);
          case ('POST', '/v1/teams/team-1/reports'):
            final body = jsonDecode(req.body) as Map<String, dynamic>;
            expect(body, {
              'reported_user_id': 'other',
              'reason': '욕설·비방',
              'keywords': ['연락 두절'],
              'description': '새 신고 내용',
            });
            return _json({
              ...previousReport,
              ...body,
              'report_id': 'report-2',
            }, 201);
        }
        return null;
      });
      addTearDown(appState.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: TeamDetailScreen(appState: appState, teamId: 'team-1'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('팀 채팅 시작'), findsOneWidget);
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      expect(find.text('새 팀 메시지'), findsOneWidget);
      await tester.enterText(find.byType(TextField), '회의 시간 확인');
      await tester.tap(find.text('보내기'));
      await tester.pumpAndSettle();
      expect(find.text('회의 시간 확인'), findsOneWidget);

      final evaluation = find.text('팀원 별점 평가');
      final teamScroll = find
          .descendant(
            of: find.byType(ListView).first,
            matching: find.byType(Scrollable),
          )
          .first;
      await tester.scrollUntilVisible(evaluation, 150, scrollable: teamScroll);
      await tester.pumpAndSettle();
      await tester.tap(evaluation);
      await tester.pumpAndSettle();
      final ratingButton = find.text('별점 5점 등록');
      await tester.scrollUntilVisible(
        ratingButton,
        100,
        scrollable: teamScroll,
      );
      await tester.pumpAndSettle();
      await tester.tap(ratingButton);
      await tester.pumpAndSettle();
      expect(ratingButton, findsNothing);
      expect(find.text('제출한 별점 · 4 / 5'), findsOneWidget);
      expect(ratingReads, 2);

      await tester.tap(find.byKey(const Key('team-report-button')));
      await tester.pumpAndSettle();
      final description = _field('추가 설명');
      await tester.scrollUntilVisible(
        description,
        150,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.enterText(description, '새 신고 내용');
      final report = find.byKey(const Key('report-submit-button'));
      await tester.scrollUntilVisible(
        report,
        100,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(report);
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.textContaining('이전 신고 내용'),
        120,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.textContaining('접수됨'), findsNWidgets(2));
      expect(find.textContaining('새 신고 내용'), findsOneWidget);
      expect(reportReads, 1);
      await tester.pumpWidget(const SizedBox.shrink());
      final lastRead = chatReads;
      await tester.pump(const Duration(seconds: 6));
      expect(chatReads, lastRead);
    },
  );
}

const _timestamp = '2026-11-30T07:05:00.123456Z';
const _nextTimestamp = '2026-11-30T07:05:01.123456Z';
const _laterTimestamp = '2026-11-30T07:05:02.123456Z';

const _profile = {
  'user_id': 'me',
  'name': '가람',
  'email': 'me@example.test',
  'friend_code': 'ME123',
  'bio': '기존 자기소개',
  'academic_status': 'ENROLLED',
  'primary_role': '개발',
  'personal_score': 20,
};

Map<String, Object> _message(String id, String content, String date) => {
  'message_id': id,
  'sender_user_id': 'other',
  'sender_name': '나래',
  'content': content,
  'created_at': date,
};

http.Response _json(Object data, [int status = 200]) => http.Response.bytes(
  utf8.encode(jsonEncode(data)),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

Future<AppState> _signedIn(http.Response? Function(http.Request) handle) async {
  final app = AppState(
    apiClient: ApiClient(
      httpClient: MockClient((req) async {
        final response = handle(req);
        if (response != null) return response;
        if (req.url.path == '/v1/auth/token') {
          return _json({
            'access_token': 'token',
            'token_type': 'bearer',
            'expires_in': 3600,
          });
        }
        if (req.url.path == '/v1/me' && req.method == 'GET') {
          return _json(_profile);
        }
        const lists = {
          '/v1/match-requests',
          '/v1/friendships',
          '/v1/match-requests/invites/incoming',
          '/v1/teams',
          '/v1/notifications',
          '/v1/me/portfolio-items',
          '/v1/me/school-verifications',
          '/v1/match-requests/r1/invites',
        };
        if (req.method == 'GET' && lists.contains(req.url.path)) {
          return _json([]);
        }
        return _json({'detail': 'unexpected_test_request'}, 404);
      }),
      uriBuilder: (p, [q]) => Uri.http('127.0.0.1:8000', p, q),
    ),
  );
  await app.login(email: 'me@example.test', password: 'test');
  return app;
}

Finder _field(String label) => find.byWidgetPredicate(
  (widget) => widget is TextField && widget.decoration?.labelText == label,
);

Future<void> _selectDropdown(
  WidgetTester tester,
  String label,
  String value,
) async {
  final dropdown = find.widgetWithText(DropdownButtonFormField<String>, label);
  await tester.scrollUntilVisible(
    dropdown,
    100,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.tap(dropdown);
  await tester.pumpAndSettle();
  await tester.tap(find.text(value).last);
  await tester.pumpAndSettle();
}
