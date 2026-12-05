import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pro_z/main.dart';
import 'package:pro_z/models/demo_models.dart';
import 'package:pro_z/screens/calendar_screen.dart';
import 'package:pro_z/screens/certifications_screen.dart';
import 'package:pro_z/screens/community_screen.dart';
import 'package:pro_z/screens/home_screen.dart';
import 'package:pro_z/screens/matching_screen.dart';
import 'package:pro_z/screens/mypage_screen.dart';
import 'package:pro_z/screens/onboarding_screen.dart';
import 'package:pro_z/screens/proposal_screen.dart';
import 'package:pro_z/screens/settings_screen.dart';
import 'package:pro_z/screens/signup_demo_screen.dart';
import 'package:pro_z/screens/teams_screen.dart';
import 'package:pro_z/services/api_client.dart';
import 'package:pro_z/state/app_state.dart';
import 'package:pro_z/state/demo_ui_state.dart';

void main() {
  testWidgets('Start screen and two-step login preserve email when going back', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(402, 874);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final mock = MockClient((_) async => http.Response('{}', 200));
    final appState = AppState(
      apiClient: ApiClient(
        httpClient: mock,
        uriBuilder: (p, [q]) => Uri.http('127.0.0.1:8000', p, q),
      ),
    );
    final demoState = DemoUiState()
      ..loadFromParsed(
        universities: const [],
        contests: const [],
        certifications: const [],
      );
    addTearDown(appState.dispose);
    addTearDown(demoState.dispose);

    await tester.pumpWidget(ProZApp(appState: appState, demoState: demoState));
    expect(find.textContaining('팀 프로젝트'), findsOneWidget);
    expect(find.text('회원가입'), findsOneWidget);

    final startLogin = find.byKey(const Key('start-login-button'));
    await tester.ensureVisible(startLogin);
    await tester.tap(startLogin);
    await tester.pumpAndSettle();

    await tester.enterText(
      find.byKey(const Key('login-email-field')),
      'student1@dalrigi.example',
    );
    await tester.tap(find.text('다음 · 비밀번호'));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('login-password-field')), findsOneWidget);

    await tester.tap(find.byKey(const Key('login-back-button')));
    await tester.pumpAndSettle();

    final emailField = tester.widget<TextField>(
      find.byKey(const Key('login-email-field')),
    );
    expect(emailField.controller?.text, 'student1@dalrigi.example');
  });

  testWidgets(
    'Signup 10-step demo filters departments by selected university without HTTP',
    (tester) async {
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
      addTearDown(demoState.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: SignupDemoScreen(demoState: demoState, onGoToLogin: () {}),
        ),
      );

      // Step 0: Email
      await tester.enterText(
        find.byKey(const Key('signup-email-field')),
        'demo@univ.kr',
      );
      await tester.tap(find.byKey(const Key('signup-next-button')));
      await tester.pumpAndSettle();

      // Step 1: Password
      await tester.enterText(
        find.byKey(const Key('signup-pw-field')),
        'TestPass!2026',
      );
      await tester.enterText(
        find.byKey(const Key('signup-pw-confirm-field')),
        'TestPass!2026',
      );
      await tester.tap(find.byKey(const Key('signup-next-button')));
      await tester.pumpAndSettle();

      // Step 2: Evidence sample file
      await tester.tap(find.byKey(const Key('signup-sample-file-button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('signup-next-button')));
      await tester.pumpAndSettle();

      // Step 3: Select first university -> Step 4: Department screen
      await tester.tap(find.text('가천대학교'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('signup-next-button')));
      await tester.pumpAndSettle();
      expect(find.text('경영학과'), findsOneWidget);
      expect(find.text('컴퓨터공학과'), findsOneWidget);

      // Switch university via 학교 변경 →
      await tester.tap(find.text('학교 변경 →'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('가야대학교(김해)'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('signup-next-button')));
      await tester.pumpAndSettle();
      expect(find.text('간호학과'), findsOneWidget);
      expect(find.text('경영학과'), findsNothing);
    },
  );

  testWidgets('Onboarding tutorial advances and finishes cleanly', (
    tester,
  ) async {
    final demoState = DemoUiState()..loadFromParsed();
    addTearDown(demoState.dispose);
    var completed = false;

    await tester.pumpWidget(
      MaterialApp(
        home: OnboardingScreen(
          demoState: demoState,
          displayName: '가람',
          onComplete: () => completed = true,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('1 / 8'), findsOneWidget);
    expect(find.text('건너뛰기'), findsOneWidget);

    await tester.tap(find.text('건너뛰기'));
    await tester.pumpAndSettle();
    expect(find.textContaining('자기소개'), findsWidgets);

    await tester.tap(find.text('나중에 작성하고 홈으로'));
    await tester.pumpAndSettle();
    expect(completed, isTrue);
  });

  testWidgets(
    'Home renders Figma sections cleanly and opens notifications with filters',
    (tester) async {
      final appState = await _signedIn((_) => null);
      final demoState = DemoUiState()..loadFromParsed();
      addTearDown(appState.dispose);
      addTearDown(demoState.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: HomeScreen(
              appState: appState,
              demoState: demoState,
              onSelectTab: (_) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('나의 팀 채팅'), findsOneWidget);
      expect(find.text('프로젝트 아이디어'), findsOneWidget);
      expect(find.text('추천 공모전'), findsOneWidget);
      expect(find.text('친구 관리'), findsNothing);

      await tester.tap(find.byKey(const Key('appbar-notifications-button')));
      await tester.pumpAndSettle();
      expect(find.text('모두 읽음'), findsOneWidget);
      expect(find.text('매칭'), findsWidgets);
      expect(find.text('커뮤니티'), findsWidgets);
    },
  );

  testWidgets(
    'Community and Calendar UI-only screens operate purely on local state',
    (tester) async {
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
      addTearDown(demoState.dispose);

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

      expect(find.text('팀원 모집 게시판'), findsOneWidget);
      expect(find.text('앱 서비스 기획자 한 분 구해요'), findsOneWidget);
      expect(find.text('지역'), findsOneWidget);
      expect(find.text('캠퍼스'), findsOneWidget);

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
      expect(find.text('캘린더'), findsOneWidget);
      await tester.tap(find.text('30'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text('샘플 AI 공모전'),
        300,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('샘플 AI 공모전'), findsOneWidget);
    },
  );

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
          return _json({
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
          });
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
      final notice = find.byKey(const Key('proposal-no-vote-notice'));
      await tester.scrollUntilVisible(
        notice,
        200,
        scrollable: find.byType(Scrollable).first,
      );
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
      final stoppedAt = polls;
      await tester.pump(const Duration(seconds: 6));
      expect(polls, stoppedAt);

      await tester.pumpWidget(const SizedBox.shrink());
      appState.dispose();
    },
  );

  testWidgets('An expired proposal displays the 18-T expiration state', (
    tester,
  ) async {
    final appState = await _signedIn((req) {
      if (req.method == 'GET' && req.url.path == '/v1/match-proposals/expired') {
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

    expect(find.text('수락 기한이 지났어요'), findsOneWidget);
    expect(find.text('다시 매칭하기'), findsOneWidget);
    expect(find.byKey(const Key('proposal-accept-button')), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets(
    'One-tap matching creates and submits request to queue immediately',
    (tester) async {
      Map<String, dynamic>? request;
      var submitted = false;
      final appState = await _signedIn((req) {
        switch ((req.method, req.url.path)) {
          case ('POST', '/v1/match-requests'):
            final body = jsonDecode(req.body) as Map<String, dynamic>;
            request = {
              ...body,
              'request_id': 'r1',
              'requester_user_id': 'me',
              'member_ids': ['me'],
              'status': 'DRAFT',
            };
            return _json(request!, 201);
          case ('POST', '/v1/match-requests/r1/submit'):
            submitted = true;
            request = {...request!, 'status': 'QUEUED'};
            return _json(request!, 202);
          case ('GET', '/v1/match-requests'):
            return _json([?request]);
          case ('GET', '/v1/match-requests/r1'):
            return _json(request!);
        }
        return null;
      });
      final demoState = DemoUiState()..loadFromParsed();
      addTearDown(appState.dispose);
      addTearDown(demoState.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MatchingScreen(appState: appState, demoState: demoState),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('어떤 팀원과 함께할까요?'), findsOneWidget);
      await tester.tap(find.byKey(const Key('matching-create-draft-button')));
      await tester.pumpAndSettle();

      expect(submitted, isTrue);
      expect(find.text('AI가 팀 구성을 분석하고 있어요'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'MyPage shows 0~100 experience score, persists profile edits, and opens settings',
    (tester) async {
      final appState = await _signedIn((req) {
        if (req.method == 'PATCH' && req.url.path == '/v1/me') {
          final patch = jsonDecode(req.body) as Map<String, dynamic>;
          expect(patch['academic_status'], 'GRADUATED');
          return _json({..._profile, ...patch, 'personal_score': 27});
        }
        return null;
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
      expect(find.text('나의 경험치 20 / 100'), findsOneWidget);
      expect(find.text('자기소개서 분석'), findsOneWidget);

      await tester.tap(find.text('수정 →'));
      await tester.pumpAndSettle();
      await _selectDropdown(tester, '학적 상태', '졸업');
      await tester.tap(find.text('저장'));
      await tester.pumpAndSettle();

      expect(find.text('나의 경험치 27 / 100'), findsOneWidget);

      // Verify Settings (16-S) opens and uses PRO Z branding
      await tester.pumpWidget(
        MaterialApp(
          home: SettingsScreen(appState: appState, demoState: demo),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('설정'), findsOneWidget);
      expect(find.text('계정'), findsOneWidget);
      expect(find.text('커뮤니티'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'Certifications screen adds catalog item via backend API and refreshes score',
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
            expect(body['name'], '정보처리기사');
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
              field: '정보통신',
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
          home: CertificationsScreen(appState: appState, demoState: demo),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('아직 등록된 자격증이 없어요.'), findsOneWidget);

      await tester.tap(find.text('수정하기'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('정보처리기사'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('취득·증빙 입력으로'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('입력 완료 · 취득·증빙 확인'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('최종 등록하기'));
      await tester.pumpAndSettle();

      expect(find.text('정보처리기사'), findsOneWidget);
      expect(appState.me!.personalScore, 23);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'Confirmed team polls chat, opens team menu, and submits report via member profile',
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
      var reported = false;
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
          case ('GET', '/v1/teams/team-1/reports'):
            return _json([previousReport]);
          case ('POST', '/v1/teams/team-1/reports'):
            reported = true;
            final body = jsonDecode(req.body) as Map<String, dynamic>;
            return _json({
              ...previousReport,
              ...body,
              'report_id': 'report-2',
            }, 201);
        }
        return null;
      });
      final demo = DemoUiState()..loadFromParsed();
      addTearDown(appState.dispose);
      addTearDown(demo.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: TeamDetailScreen(
            appState: appState,
            teamId: 'team-1',
            demoState: demo,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('팀 채팅 시작'), findsOneWidget);

      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      expect(find.text('새 팀 메시지'), findsOneWidget);

      await tester.enterText(find.byType(TextField), '회의 시간 확인');
      await tester.tap(find.text('전송'));
      await tester.pumpAndSettle();
      expect(find.text('회의 시간 확인'), findsOneWidget);

      // Open 19-M Team Chat Menu -> 19-A Member Profile -> 19-B Report
      await tester.tap(find.byIcon(Icons.menu));
      await tester.pumpAndSettle();
      expect(find.text('팀 채팅 메뉴'), findsOneWidget);
      expect(find.text('TEAM-2026'), findsOneWidget);

      final teammate = find.text('나래');
      await tester.scrollUntilVisible(
        teammate,
        150,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(teammate);
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('team-report-button')));
      await tester.pumpAndSettle();

      final description = _field('신고 내용을 입력해 주세요.');
      await tester.scrollUntilVisible(
        description,
        150,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.enterText(description, '새 신고 내용');
      final submit = find.byKey(const Key('report-submit-button'));
      await tester.scrollUntilVisible(
        submit,
        150,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(submit);
      await tester.pumpAndSettle();
      expect(reported, isTrue);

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

Future<AppState> _signedIn(
  http.Response? Function(http.Request) handle,
) async {
  final app = AppState(
    apiClient: ApiClient(
      httpClient: MockClient((req) async {
        final response = handle(req);
        if (response != null) {
          return response;
        }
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
          '/v1/me/certifications',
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
