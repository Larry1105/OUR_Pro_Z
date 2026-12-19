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
  testWidgets('Account warning acknowledgement and suspension during use', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(402, 874);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    var acknowledged = false;
    var blocked = false;
    final app = await _signedIn((req) {
      if (req.url.path == '/v1/me/warnings/w1/acknowledge' &&
          req.method == 'POST') {
        acknowledged = true;
        return http.Response('', 204);
      }
      if (req.url.path == '/v1/me') {
        return _json({
          ..._profile,
          'pending_warnings': [
            if (!acknowledged) {'sanction_id': 'w1', 'reason': '경고 사유'},
          ],
          if (blocked)
            'restriction': {
              'code': 'ACCOUNT_SUSPENDED',
              'reason': '제한 사유',
              'ends_at': null,
            },
        });
      }
      return null;
    });
    addTearDown(app.dispose);
    await tester.pumpWidget(ProZApp(appState: app));
    await tester.pumpAndSettle();
    expect(find.text('경고 사유'), findsOneWidget);
    await tester.tap(find.text('확인').last);
    await tester.pumpAndSettle();
    expect(acknowledged, isTrue);
    await app.refreshMe();
    await tester.pumpAndSettle();
    expect(find.text('경고 사유'), findsNothing);
    blocked = true;
    await expectLater(app.refreshMe(), throwsException);
    await tester.pumpAndSettle();
    expect(app.isAuthenticated, isFalse);
    expect(find.text('제한 사유'), findsOneWidget);
    await tester.tap(find.text('로그인 화면으로'));
    await tester.pumpAndSettle();
    expect(find.text('제한 사유'), findsNothing);
  });

  testWidgets(
    'School re-verification offers the profile school and the full catalog',
    (tester) async {
      tester.view.physicalSize = const Size(402, 874);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final app = await _signedIn((req) {
        if (req.url.path == '/v1/me' && req.method == 'GET') {
          return _json({
            ..._profile,
            'school': '한양대학교||서울특별시',
            'school_verification_status': 'REJECTED',
          });
        }
        return null;
      });
      addTearDown(app.dispose);
      final demoState = DemoUiState()
        ..loadFromParsed(
          universities: const [
            UniversityCampus(
              key: '한양대학교||서울특별시',
              universityName: '한양대학교',
              campus: '',
              sido: '서울특별시',
              sigungu: '성동구',
              departments: ['컴퓨터소프트웨어학부'],
            ),
            UniversityCampus(
              key: '가천대학교||경기도',
              universityName: '가천대학교',
              campus: '',
              sido: '경기도',
              sigungu: '성남시',
              departments: ['경영학과'],
            ),
          ],
          contests: const [],
          certifications: const [],
        );
      addTearDown(demoState.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: SchoolVerificationScreen(appState: app, demoState: demoState),
        ),
      );
      await tester.pumpAndSettle();
      final field = find.byKey(const Key('school-verify-school-field'));
      expect(
        find.descendant(of: field, matching: find.text('한양대학교 (서울특별시)')),
        findsOneWidget,
      );

      await tester.tap(field);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, '가천');
      await tester.pumpAndSettle();
      await tester.tap(find.text('가천대학교 (경기도)'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('이 정보로 계속'));
      await tester.pumpAndSettle();
      expect(
        find.descendant(of: field, matching: find.text('가천대학교 (경기도)')),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    'Start screen and two-step login preserve email when going back',
    (tester) async {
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

      await tester.pumpWidget(
        ProZApp(appState: appState, demoState: demoState),
      );
      expect(find.text('ProZ'), findsOneWidget);
      expect(find.text('팀 프로젝트,\n함께 시작해요'), findsOneWidget);
      expect(find.text('회원가입하고 시작하기'), findsOneWidget);

      final startLogin = find.byKey(const Key('start-login-button'));
      await tester.ensureVisible(startLogin);
      await tester.tap(startLogin);
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('login-email-field')),
        'student1@dalrigi.example',
      );
      await tester.tap(find.text('다음'));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('login-password-field')), findsOneWidget);

      await tester.tap(find.byKey(const Key('login-back-button')));
      await tester.pumpAndSettle();

      final emailField = tester.widget<TextField>(
        find.byKey(const Key('login-email-field')),
      );
      expect(emailField.controller?.text, 'student1@dalrigi.example');
    },
  );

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

      // Switch university via 학교 변경
      await tester.tap(find.text('학교 변경'));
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

      expect(find.text('팀 채팅'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('프로젝트 아이디어'), 300);
      expect(find.text('프로젝트 아이디어'), findsOneWidget);
      await tester.scrollUntilVisible(find.text('추천 공모전'), 300);
      expect(find.text('추천 공모전'), findsOneWidget);
      await tester.drag(find.byType(Scrollable).first, const Offset(0, 2000));
      await tester.pumpAndSettle();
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
      expect(find.text('CALENDAR'), findsOneWidget);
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
      await tester.tap(find.byTooltip('보내기'));
      await tester.pumpAndSettle();
      expect(find.text('함께 이야기해요'), findsOneWidget);

      await tester.enterText(composer, '제안 종료와 겹친 메시지');
      await tester.tap(find.byTooltip('보내기'));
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
      if (req.method == 'GET' &&
          req.url.path == '/v1/match-proposals/expired') {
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
      expect(find.text('AI가 팀 구성을\n분석하고 있어요'), findsOneWidget);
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
      expect(find.text('경험치 20 / 100 · D0'), findsOneWidget);
      await tester.tap(find.text('경험치 20 / 100 · D0'));
      await tester.pumpAndSettle();
      expect(find.text('/ 100 · D0'), findsOneWidget);
      Navigator.of(tester.element(find.byType(ExperienceScoreScreen))).pop();
      await tester.pumpAndSettle();
      expect(find.text('자기소개서 분석'), findsOneWidget);

      await tester.tap(find.byKey(const Key('mypage-edit-profile-tile')));
      await tester.pumpAndSettle();
      final graduatedOption = find.text('○   졸업');
      await tester.scrollUntilVisible(
        graduatedOption,
        120,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(graduatedOption);
      await tester.pumpAndSettle();
      await tester.tap(graduatedOption);
      await tester.pumpAndSettle();
      await tester.tap(find.text('저장'));
      await tester.pumpAndSettle();

      expect(find.text('경험치 27 / 100 · D0'), findsOneWidget);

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
      await tester.tap(find.byTooltip('전송'));
      await tester.pumpAndSettle();
      expect(find.text('회의 시간 확인'), findsOneWidget);

      // Open 19-M Team Chat Menu -> 19-A Member Profile -> 19-B Report
      await tester.tap(find.text('≡'));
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

      final description = _field('신고 상세 내용을 입력해 주세요.');
      await tester.scrollUntilVisible(
        description,
        150,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(description);
      await tester.pumpAndSettle();
      await tester.enterText(description, '새 신고 내용');
      final submit = find.byKey(const Key('report-submit-button'));
      await tester.ensureVisible(submit);
      await tester.pumpAndSettle();
      await tester.tap(submit);
      await tester.pumpAndSettle();
      expect(reported, isTrue);

      await tester.pumpWidget(const SizedBox.shrink());
      final lastRead = chatReads;
      await tester.pump(const Duration(seconds: 6));
      expect(chatReads, lastRead);
    },
  );

  testWidgets(
    'Signup submits multipart API, returns to nickname on 409, and shows email confirmation on 202',
    (tester) async {
      var attempts = 0;
      String? firstKey;
      String? secondKey;
      final mock = MockClient((req) async {
        if (req.method == 'POST' && req.url.path == '/v1/auth/signup') {
          attempts++;
          if (attempts == 1) {
            firstKey = req.headers['Idempotency-Key'];
            return _json({'detail': 'nickname_unavailable'}, 409);
          }
          secondKey = req.headers['Idempotency-Key'];
          return _json({'status': 'EMAIL_CONFIRMATION_REQUIRED'}, 202);
        }
        return _json({}, 200);
      });
      final appState = AppState(
        apiClient: ApiClient(
          httpClient: mock,
          uriBuilder: (p, [q]) => Uri.http('127.0.0.1:8000', p, q),
        ),
      );
      final demoState = DemoUiState()
        ..loadFromParsed(
          universities: const [
            UniversityCampus(
              key: '가천대학교||경기도',
              universityName: '가천대학교',
              campus: '',
              sido: '경기도',
              sigungu: '성남시',
              departments: ['컴퓨터공학과'],
            ),
          ],
          contests: const [],
          certifications: const [],
        );
      addTearDown(appState.dispose);
      addTearDown(demoState.dispose);
      var wentToLogin = false;

      await tester.pumpWidget(
        MaterialApp(
          home: SignupDemoScreen(
            demoState: demoState,
            appState: appState,
            onGoToLogin: () => wentToLogin = true,
          ),
        ),
      );

      // Step 0: Email
      await tester.enterText(
        find.byKey(const Key('signup-email-field')),
        'fresh@univ.ac.kr',
      );
      await tester.tap(find.byKey(const Key('signup-next-button')));
      await tester.pumpAndSettle();

      // Step 1: Password
      await tester.enterText(
        find.byKey(const Key('signup-pw-field')),
        'ValidPass!2026',
      );
      await tester.enterText(
        find.byKey(const Key('signup-pw-confirm-field')),
        'ValidPass!2026',
      );
      await tester.tap(find.byKey(const Key('signup-next-button')));
      await tester.pumpAndSettle();

      // Step 2: Evidence
      await tester.tap(find.byKey(const Key('signup-sample-file-button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('signup-next-button')));
      await tester.pumpAndSettle();

      // Step 3: School
      await tester.tap(find.text('가천대학교'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('signup-next-button')));
      await tester.pumpAndSettle();

      // Step 4: Department
      await tester.tap(find.text('컴퓨터공학과'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('signup-next-button')));
      await tester.pumpAndSettle();

      // Step 5: Grade
      await tester.tap(find.text('○   3학년'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('signup-next-button')));
      await tester.pumpAndSettle();

      // Step 6: Academic status (졸업 예정)
      await tester.tap(find.text('○   졸업 예정'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('signup-next-button')));
      await tester.pumpAndSettle();

      // Step 7: Role (use role search to filter and auto-expand category)
      await tester.enterText(find.byType(TextField), '백엔드');
      await tester.pumpAndSettle();
      await tester.tap(find.text('○   백엔드 개발자'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('signup-next-button')));
      await tester.pumpAndSettle();

      // Step 8: Nickname
      await tester.enterText(
        find.byKey(const Key('signup-nickname-field')),
        '중복닉네임',
      );
      await tester.tap(find.byKey(const Key('signup-next-button')));
      await tester.pumpAndSettle();

      // Step 9: Consents -> submit -> 409 bounces back to step 8!
      await tester.tap(find.text('전체 동의'));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('signup-next-button')));
      await tester.pumpAndSettle();

      expect(attempts, 1);
      expect(find.byKey(const Key('signup-nickname-field')), findsOneWidget);
      expect(find.text('사용할 수 없는 닉네임이에요'), findsOneWidget);

      // Change nickname and re-submit -> 202 email confirmation screen!
      await tester.enterText(
        find.byKey(const Key('signup-nickname-field')),
        '새닉네임',
      );
      await tester.tap(find.byKey(const Key('signup-next-button')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('signup-next-button')));
      await tester.pumpAndSettle();

      expect(attempts, 2);
      expect(firstKey, isNotNull);
      expect(secondKey, isNotNull);
      expect(secondKey, isNot(equals(firstKey)));
      expect(find.text('이메일 인증'), findsOneWidget);
      expect(find.text('이메일 인증하기'), findsOneWidget);
      expect(find.textContaining('fresh@univ.ac.kr'), findsOneWidget);

      await tester.tap(find.byKey(const Key('signup-go-to-login-button')));
      await tester.pumpAndSettle();
      expect(wentToLogin, isTrue);
    },
  );

  testWidgets(
    'First-login signup onboarding walks 8 steps (with 시작하기 on 8/8), saves 500+ bio & project, and displays v2 score breakdown',
    (tester) async {
      tester.view.physicalSize = const Size(402, 874);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      var onboardingStatus = 'PENDING';
      var bioBonus = 0.0;
      var onbProjectBonus = 0.0;
      var savedBio = '';
      var completedCalls = 0;

      Map<String, dynamic> currentProfile() => {
        ..._profile,
        'user_id': 'new-signup-user',
        'name': '신규유저',
        'school': null,
        'bio': savedBio.isEmpty ? null : savedBio,
        'academic_status': 'EXPECTED_GRADUATION',
        'signup_source': 'SIGNUP',
        'onboarding_status': onboardingStatus,
        'onboarding_bio_checked':
            bioBonus > 0 || onboardingStatus == 'COMPLETED',
        'personal_score': 45.0 + bioBonus + onbProjectBonus,
        'score_breakdown': {
          'score_version': 2,
          'base_score': 45.0,
          'inactivity_penalty': 0.0,
          'onboarding_bio_bonus': bioBonus,
          'onboarding_bio_cap': 5.0,
          'onboarding_project_bonus': onbProjectBonus,
          'onboarding_project_cap': 10.0,
          'project_bonus': 0.0,
          'project_cap': 20.0 - onbProjectBonus,
          'portfolio_update_bonus': 0.0,
          'portfolio_update_cap': bioBonus >= 5.0 ? 10.0 : 15.0,
          'certification_bonus': 0.0,
          'certification_cap': 10.0,
          'peer_delta': 0.0,
          'peer_bonus_cap': 10.0,
          'total_score': 45.0 + bioBonus + onbProjectBonus,
        },
      };

      final appState = await _signedIn((req) {
        if (req.method == 'GET' && req.url.path == '/v1/me') {
          return _json(currentProfile());
        }
        if (req.method == 'PATCH' && req.url.path == '/v1/me') {
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          savedBio = (body['bio'] as String?) ?? savedBio;
          if (savedBio.trim().length >= 500) bioBonus = 5.0;
          return _json(currentProfile());
        }
        if (req.method == 'POST' && req.url.path == '/v1/me/portfolio-items') {
          onbProjectBonus = (onbProjectBonus + 2.0).clamp(0.0, 10.0);
          return _json({
            'item_id': 'item-1',
            'title': '가입 프로젝트',
            'raw_text': '백엔드 구현',
            'source_file_ref': null,
            'normalized_text': null,
            'updated_at': _timestamp,
          }, 201);
        }
        if (req.method == 'POST' &&
            req.url.path == '/v1/me/onboarding/complete') {
          completedCalls++;
          onboardingStatus = 'COMPLETED';
          return _json(currentProfile());
        }
        return null;
      });
      final demoState = DemoUiState()..loadFromParsed();
      addTearDown(appState.dispose);
      addTearDown(demoState.dispose);

      await tester.pumpWidget(
        ProZApp(appState: appState, demoState: demoState),
      );
      await tester.pumpAndSettle();

      // Auto-opened OnboardingScreen on step 1 / 8!
      expect(find.textContaining('1 / 8'), findsOneWidget);
      expect(find.text('건너뛰기'), findsOneWidget);

      // Walk through steps 1..7 to reach 8 / 8
      for (var i = 0; i < 7; i++) {
        await tester.tap(find.text('다음'));
        await tester.pumpAndSettle();
      }
      expect(find.textContaining('8 / 8'), findsOneWidget);
      expect(find.text('건너뛰기'), findsNothing);
      expect(find.text('시작하기'), findsOneWidget);

      await tester.tap(find.text('시작하기'));
      await tester.pumpAndSettle();
      expect(find.text('자기소개 작성 안내'), findsOneWidget);

      // Open IntroductionScreen directly and save 500-char bio
      await tester.tap(find.byKey(const Key('onboarding-write-bio-button')));
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byKey(const Key('intro-bio-field')),
        '가' * 500,
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('intro-save-button')));
      await tester.pumpAndSettle();

      // Advances to project experience step!
      expect(find.byKey(const Key('onboarding-project-title')), findsOneWidget);
      await tester.enterText(
        find.byKey(const Key('onboarding-project-title')),
        '가입 프로젝트',
      );
      await tester.enterText(
        find.byKey(const Key('onboarding-project-text')),
        '백엔드 구현',
      );
      await tester.tap(find.byKey(const Key('onboarding-project-add-button')));
      await tester.pumpAndSettle();

      // Complete onboarding
      await tester.tap(find.byKey(const Key('onboarding-complete-button')));
      await tester.pumpAndSettle();
      expect(completedCalls, 1);
      expect(appState.me!.personalScore, 52.0);

      // Verify ExperienceScoreScreen renders server v2 breakdown accurately!
      await tester.pumpWidget(
        MaterialApp(
          home: ExperienceScoreScreen(appState: appState, demoState: demoState),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('가입 자기소개서'), findsOneWidget);
      expect(find.text('5 / 5'), findsOneWidget);
      expect(find.text('가입 프로젝트 경험'), findsOneWidget);
      expect(find.text('2 / 10'), findsOneWidget);
      expect(find.text('0 / 18'), findsOneWidget);
      expect(find.text('포트폴리오 갱신'), findsOneWidget);
      await tester.scrollUntilVisible(
        find.text('자격증 등록'),
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      expect(find.text('0 / 10'), findsNWidgets(2));
    },
  );

  testWidgets(
    'Logging in via LoginScreen after signup opens OnboardingScreen and keeps it open after LoginScreen pops',
    (tester) async {
      tester.view.physicalSize = const Size(402, 874);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final signupProfile = {
        ..._profile,
        'user_id': 'fresh-login-user',
        'name': '신규가입자',
        'signup_source': 'SIGNUP',
        'onboarding_status': 'PENDING',
        'onboarding_bio_checked': false,
        'personal_score': 45.0,
      };
      final mock = MockClient((req) async {
        if (req.url.path == '/v1/auth/token') {
          return _json({
            'access_token': 'tok-fresh',
            'token_type': 'bearer',
            'expires_in': 3600,
          });
        }
        if (req.url.path == '/v1/me' && req.method == 'GET') {
          return _json(signupProfile);
        }
        if (req.url.path == '/v1/match-requests') {
          // Simulate async dashboard latency while LoginScreen is still mounted.
          await Future<void>.delayed(const Duration(milliseconds: 50));
          return _json([]);
        }
        return _json([]);
      });
      final appState = AppState(
        apiClient: ApiClient(
          httpClient: mock,
          uriBuilder: (p, [q]) => Uri.http('127.0.0.1:8000', p, q),
        ),
      );
      final demoState = DemoUiState()..loadFromParsed();
      addTearDown(appState.dispose);
      addTearDown(demoState.dispose);

      await tester.pumpWidget(
        ProZApp(appState: appState, demoState: demoState),
      );
      await tester.pumpAndSettle();

      // Open LoginScreen from StartScreen (LoginScreen is pushed on top of root route).
      final startLogin = find.byKey(const Key('start-login-button'));
      await tester.ensureVisible(startLogin);
      await tester.tap(startLogin);
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('login-email-field')),
        'fresh@univ.ac.kr',
      );
      await tester.tap(find.byKey(const Key('login-next-button')));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('login-password-field')),
        'ValidPass!2026',
      );
      await tester.tap(find.byKey(const Key('login-submit-button')));

      // Pump through login + refreshDashboard + LoginScreen popUntil + OnboardingScreen open.
      await tester.pump(const Duration(milliseconds: 20));
      await tester.pump(const Duration(milliseconds: 80));
      await tester.pumpAndSettle();

      // OnboardingScreen must be visible and remain open (not dismissed by LoginScreen.popUntil)!
      expect(find.textContaining('1 / 8'), findsOneWidget);
      expect(find.text('건너뛰기'), findsOneWidget);
      expect(find.text('다음'), findsOneWidget);
    },
  );

  testWidgets(
    'Tapping a recommended contest card on Home opens ContestDetailScreen instead of jumping to Calendar',
    (tester) async {
      final appState = await _signedIn((_) => null);
      final demoState = DemoUiState()..loadFromParsed();
      addTearDown(appState.dispose);
      addTearDown(demoState.dispose);
      int? selectedTab;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: HomeScreen(
              appState: appState,
              demoState: demoState,
              onSelectTab: (tab) => selectedTab = tab,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final contestCard = find.text('대학생 서비스 아이디어 공모전');
      await tester.scrollUntilVisible(
        contestCard,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.ensureVisible(contestCard);
      await tester.pumpAndSettle();
      await tester.tap(contestCard);
      await tester.pumpAndSettle();

      expect(selectedTab, isNull);
      expect(find.text('공모전 상세'), findsOneWidget);
      expect(
        find.image(const AssetImage('assets/images/service_idea_contest.png')),
        findsOneWidget,
      );
      expect(find.text('포스터 이미지'), findsNothing);
      expect(find.text('대학생 창업 지원 협회 (예시)'), findsOneWidget);
      expect(find.text('프로젝트 참여하기'), findsOneWidget);

      await tester.tap(find.text('프로젝트 참여하기'));
      await tester.pumpAndSettle();
      expect(selectedTab, 1);
      expect(demoState.pendingMatchingIdea?.title, '대학생 서비스 아이디어 공모전');
    },
  );

  testWidgets(
    'MyPage displays server bio_analysis tags, reanalyzes via API, and persists edits',
    (tester) async {
      var reanalyzeCalls = 0;
      Map<String, dynamic>? savedPatch;
      var analysis = <String, dynamic>{
        'strength_roles': ['백엔드 개발'],
        'interest_projects': ['AI·데이터'],
        'collaboration_styles': ['일정 관리'],
        'keywords': ['fastapi', 'llm'],
      };
      final appState = await _signedIn((req) {
        if (req.method == 'GET' && req.url.path == '/v1/me') {
          return _json({
            ..._profile,
            'bio_analysis': analysis,
            'keywords': analysis['keywords'],
          });
        }
        if (req.method == 'POST' && req.url.path == '/v1/me/bio/analyze') {
          reanalyzeCalls++;
          analysis = {
            'strength_roles': ['백엔드 개발', '서비스 기획'],
            'interest_projects': ['모바일 앱'],
            'collaboration_styles': ['문서 정리'],
            'keywords': ['fastapi', '모바일 앱'],
          };
          return _json({
            ..._profile,
            'bio_analysis': analysis,
            'keywords': analysis['keywords'],
          });
        }
        if (req.method == 'PATCH' && req.url.path == '/v1/me') {
          savedPatch = jsonDecode(req.body) as Map<String, dynamic>;
          final next = savedPatch!['bio_analysis'] as Map<String, dynamic>;
          analysis = {...analysis, ...next};
          return _json({
            ..._profile,
            'bio_analysis': analysis,
            'keywords': analysis['keywords'],
          });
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

      expect(find.textContaining('강점 역할: 백엔드 개발'), findsOneWidget);
      expect(find.textContaining('추출 키워드: fastapi · llm'), findsOneWidget);

      await tester.tap(find.text('자기소개서 분석'));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('bio-analysis-reanalyze-button')));
      await tester.pumpAndSettle();
      expect(reanalyzeCalls, 1);
      expect(find.text('서비스 기획  ×'), findsOneWidget);
      expect(find.text('#모바일 앱'), findsOneWidget);

      await tester.tap(find.byKey(const Key('bio-analysis-save-button')));
      await tester.pumpAndSettle();
      expect(savedPatch?['bio_analysis']?['strength_roles'], [
        '백엔드 개발',
        '서비스 기획',
      ]);
    },
  );

  testWidgets(
    'Matching keeps waiting screen for 5 minutes even when no_candidates arrives early',
    (tester) async {
      var now = DateTime.utc(2026, 12, 10, 8, 0, 0);
      Map<String, dynamic>? request;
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
            request = {
              ...request!,
              'status': 'QUEUED',
              'requested_at': now.toIso8601String(),
              'failure_reason': null,
            };
            return _json(request!, 202);
          case ('GET', '/v1/match-requests'):
            return _json([?request]);
          case ('GET', '/v1/match-requests/r1'):
            if (request != null && request!['status'] == 'QUEUED') {
              request = {...request!, 'failure_reason': 'no_candidates'};
            }
            return _json(request!);
        }
        return null;
      });
      final demoState = DemoUiState()..loadFromParsed();
      addTearDown(appState.dispose);
      addTearDown(demoState.dispose);

      final screen = MatchingScreen(
        appState: appState,
        demoState: demoState,
        clock: () => now,
      );
      expect(screen.noCandidatesGracePeriod, const Duration(minutes: 5));

      await tester.pumpWidget(MaterialApp(home: Scaffold(body: screen)));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('matching-create-draft-button')));
      await tester.pumpAndSettle();
      expect(find.text('AI가 팀 구성을\n분석하고 있어요'), findsOneWidget);

      // First 2-second poll receives failure_reason='no_candidates', but UI stays on waiting screen.
      now = now.add(const Duration(seconds: 2));
      await tester.pump(const Duration(seconds: 2));
      await tester.pump();
      expect(appState.activeRequest?.failureReason, 'no_candidates');
      expect(find.text('AI가 팀 구성을\n분석하고 있어요'), findsOneWidget);
      expect(find.text('추천할 팀원을\n아직 찾지 못했어요'), findsNothing);

      // At 4m 59s elapsed, waiting screen is still displayed.
      now = now.add(const Duration(minutes: 4, seconds: 57));
      await tester.pump(const Duration(minutes: 4, seconds: 57));
      await tester.pump();
      expect(find.text('AI가 팀 구성을\n분석하고 있어요'), findsOneWidget);
      expect(find.text('추천할 팀원을\n아직 찾지 못했어요'), findsNothing);

      // Once 5 minutes have elapsed, transitions to the no-candidates view.
      now = now.add(const Duration(seconds: 1));
      await tester.pump(const Duration(seconds: 1));
      await tester.pump();
      expect(find.text('추천할 팀원을\n아직 찾지 못했어요'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'Matching shows no_candidates immediately when active request waited 5+ minutes',
    (tester) async {
      final now = DateTime.utc(2026, 12, 10, 8, 10, 0);
      final oldRequest = {
        'request_id': 'r1',
        'requester_user_id': 'me',
        'region_filter': 'SAME_SCHOOL',
        'grade_filter': [1, 2, 3, 4],
        'keywords': ['모바일 앱'],
        'min_team_size': 3,
        'max_team_size': 5,
        'status': 'QUEUED',
        'requested_at': now
            .subtract(const Duration(minutes: 6))
            .toIso8601String(),
        'failure_reason': 'no_candidates',
        'member_ids': ['me'],
        'proposal_id': null,
      };
      final appState = await _signedIn((req) {
        if (req.method == 'GET' && req.url.path == '/v1/match-requests') {
          return _json([oldRequest]);
        }
        if (req.method == 'GET' && req.url.path == '/v1/match-requests/r1') {
          return _json(oldRequest);
        }
        return null;
      });
      final demoState = DemoUiState()..loadFromParsed();
      addTearDown(appState.dispose);
      addTearDown(demoState.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MatchingScreen(
              appState: appState,
              demoState: demoState,
              clock: () => now,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('추천할 팀원을\n아직 찾지 못했어요'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'Matching cancel restores submitted keywords and allows immediate re-submit with same conditions',
    (tester) async {
      final createdBodies = <Map<String, dynamic>>[];
      final requests = <String, Map<String, dynamic>>{};
      var seq = 0;
      final appState = await _signedIn((req) {
        if (req.method == 'POST' && req.url.path == '/v1/match-requests') {
          seq += 1;
          final id = 'r$seq';
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          createdBodies.add(body);
          requests[id] = {
            ...body,
            'request_id': id,
            'requester_user_id': 'me',
            'member_ids': ['me'],
            'status': 'DRAFT',
            'requested_at': null,
            'failure_reason': null,
            'proposal_id': null,
          };
          return _json(requests[id]!, 201);
        }
        if (req.method == 'POST' && req.url.path.endsWith('/submit')) {
          final id = req.url.pathSegments[2];
          requests[id] = {
            ...requests[id]!,
            'status': 'QUEUED',
            'requested_at': DateTime.utc(2026, 12, 10, 8, 0).toIso8601String(),
          };
          return _json(requests[id]!, 202);
        }
        if (req.method == 'POST' && req.url.path.endsWith('/cancel')) {
          final id = req.url.pathSegments[2];
          requests[id] = {...requests[id]!, 'status': 'CANCELLED'};
          return _json(requests[id]!, 200);
        }
        if (req.method == 'GET' && req.url.path == '/v1/match-requests') {
          return _json(requests.values.toList().reversed.toList());
        }
        if (req.method == 'GET' &&
            req.url.path.startsWith('/v1/match-requests/')) {
          final id = req.url.pathSegments[2];
          if (requests.containsKey(id)) return _json(requests[id]!);
        }
        return null;
      });
      final demoState = DemoUiState()..loadFromParsed();
      demoState.setPendingMatchingIdea(
        ProjectIdea(
          id: 'contest--1',
          title: '대학생 서비스 아이디어 공모전',
          summary: '기획/아이디어',
          description: '설명',
          matchReason: '추천',
          tags: ['기획', '아이디어'],
          recommendedRoles: [],
          teamSizeLabel: '2~4인',
          durationLabel: '2026.11',
        ),
      );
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

      // 1st submit using contest tags
      await tester.tap(find.byKey(const Key('matching-create-draft-button')));
      await tester.pumpAndSettle();
      expect(find.text('AI가 팀 구성을\n분석하고 있어요'), findsOneWidget);
      expect(createdBodies.last['keywords'], ['기획', '아이디어']);

      // Cancel active request -> form restores the exact submitted keywords
      await tester.tap(find.text('대기 취소'));
      await tester.pumpAndSettle();
      expect(find.text('어떤 팀원과 함께할까요?'), findsOneWidget);
      expect(find.text('기획  ✕'), findsOneWidget);
      expect(find.text('아이디어  ✕'), findsOneWidget);

      // Re-submit immediately with the exact same conditions
      await tester.tap(find.byKey(const Key('matching-create-draft-button')));
      await tester.pumpAndSettle();
      expect(find.text('AI가 팀 구성을\n분석하고 있어요'), findsOneWidget);
      expect(createdBodies.length, 2);
      expect(createdBodies[1]['keywords'], ['기획', '아이디어']);

      await tester.pumpWidget(const SizedBox.shrink());
    },
  );

  testWidgets(
    'TeamChatMenuScreen reflects completion immediately and supports vote toggle',
    (tester) async {
      tester.view.physicalSize = const Size(402, 874);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      var status = 'ACTIVE';
      var completeVotes = 0;
      var myVotes = <String>[];
      var callCount = 0;
      Map<String, dynamic> teamJson() => {
        'team_id': 't1',
        'proposal_id': 'p1',
        'keywords': ['기획', '개발'],
        'confirmed_at': _timestamp,
        'status': status,
        'capacity': 2,
        'complete_vote_count': completeVotes,
        'disband_vote_count': 0,
        'required_vote_count': 2,
        'my_votes': myVotes,
        'members': [
          {'user_id': 'me', 'name': '가람', 'joined_at': _timestamp},
          {'user_id': 'u2', 'name': '나래', 'joined_at': _timestamp},
        ],
      };

      final app = await _signedIn((req) {
        if (req.method == 'GET' && req.url.path == '/v1/teams') {
          return _json([teamJson()]);
        }
        if (req.method == 'GET' && req.url.path == '/v1/teams/t1') {
          return _json(teamJson());
        }
        if (req.method == 'POST' && req.url.path == '/v1/teams/t1/complete') {
          callCount++;
          if (callCount == 1) {
            completeVotes = 1;
            myVotes = ['COMPLETE'];
          } else if (callCount == 2) {
            completeVotes = 0;
            myVotes = [];
          } else {
            completeVotes = 2;
            myVotes = ['COMPLETE'];
            status = 'COMPLETED';
          }
          return _json(teamJson());
        }
        return null;
      });
      addTearDown(app.dispose);
      final demoState = DemoUiState()
        ..loadFromParsed(
          universities: const [],
          contests: const [],
          certifications: const [],
        );
      addTearDown(demoState.dispose);

      await tester.pumpWidget(
        MaterialApp(
          home: TeamChatMenuScreen(
            appState: app,
            team: app.teams.first,
            demoState: demoState,
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('팀원 별점 평가'), findsNothing);

      // 1st click: vote COMPLETE (1/2) -> still ACTIVE, rating button stays hidden
      await tester.scrollUntilVisible(find.text('팀 관리'), 200);
      await tester.tap(find.text('팀 관리'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('팀 종료하기'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, '팀 종료하기'));
      await tester.pumpAndSettle();
      expect(find.text('팀원 별점 평가'), findsNothing);

      // Re-open 팀 관리 -> shows toggle cancel label ('팀 종료 요청 취소')
      await tester.scrollUntilVisible(find.text('팀 관리'), 200);
      await tester.tap(find.text('팀 관리'));
      await tester.pumpAndSettle();
      expect(find.text('팀 종료 요청 취소'), findsOneWidget);
      await tester.tap(find.text('팀 종료 요청 취소'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, '팀 종료 요청 취소'));
      await tester.pumpAndSettle();

      // 3rd click: reaches 2/2 -> COMPLETED -> rating button appears immediately on pop!
      await tester.scrollUntilVisible(find.text('팀 관리'), 200);
      await tester.tap(find.text('팀 관리'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('팀 종료하기'));
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(TextButton, '팀 종료하기'));
      await tester.pumpAndSettle();
      expect(find.text('팀원 별점 평가'), findsOneWidget);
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
  (widget) =>
      widget is TextField &&
      (widget.decoration?.labelText == label ||
          widget.decoration?.hintText == label),
);
