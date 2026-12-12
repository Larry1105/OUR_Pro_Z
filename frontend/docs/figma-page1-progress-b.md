# Figma Page 1 작업 인수인계 — 에이전트 B

Figma 파일 `WsebWkB7wGTU5C0MmyzS1y`, Page 1. 프레임별 상태는 `docs/figma-page1-checklist-b.md`에 있다.
마지막 `flutter analyze` 결과: 이상 없음. 커밋은 하지 않았다. dev proxy(:3002)는 실행 중이 아니다.

## 1. 멈춘 지점

- **섹션 15 작업 중에 멈췄다.** 16개 프레임 가운데 5개를 끝냈다.
  - 끝낸 프레임: 19-T, 19-J, 19-K, 19-R, 19-X.
  - 남은 프레임: 16-A5, 관리자 · 학교 인증 심사, 16-F3, 16-F4, 16-F5, 16-K2, 16-G12, 관리자 · 개별 증빙 심사 · 처리 선택, 16-S25A, 16-S25B, 관리자 · 신고 처리.
  - 남은 11개 모두 `get_design_context` 값은 이미 받아 두었다. 값은 아래 §5에 적었다.
- 다음에 하려던 작업: `certifications_screen.dart`의 16-G12와 관리자 처리 선택(650:7219). 이 파일은 아직 손대지 않았다(섹션 15 기준). 계획은 §5에 있다.
- 섹션 15용 공용 위젯은 이미 `lib/widgets/conversation.dart`에 추가해 두었다. 남은 프레임은 이 위젯들을 조합해서 바로 만들면 된다. 목록은 §2의 conversation.dart 항목에 있다.

## 2. 파일별 현황

### lib/widgets/conversation.dart
- **구현한 프레임**
  - 채팅 계열: 19 / 19-D / 19-S / 19-F(`_AttachmentPickerPage` :684) / 19-P / 19-DP / 19-FA / 19-IA(`ChatBubble` :776).
- **공용 P1 위젯**
  - `P1InlineHeader` :1058, `P1BottomButton` :1148.
  - `P1PrimaryButton` :1183: 비활성이면 opacity .5, 패딩 15(테두리 1px 포함 53px).
  - `P1FillButton` :1221.
  - `P1OutlineButton` :1252: 이번에 `borderColor` 파라미터와 `.danger` 생성자(#F2C4C4 / #D93A3A)를 추가했다.
  - `P1InfoCard` :1303: #F7F7FA, r20, p14, gap8.
  - `P1ChevronLink`, `P1DeadlineNotice`, `P1ProfileSummaryCard`, `P1DecisionRow`, `P1ResultIcon`, `P1DashedRRectPainter`, `showP1SelectSheet` :1652, `P1DisabledButton` :1773.
- **섹션 15 공용 위젯 (이번에 추가)**
  - `p1DangerText` :1803.
  - `P1TagTone` :1806: green / amber / orange / red / purple / grey. Figma 색을 그대로 썼다.
  - `P1Tag` :1830: px8, py3, r10, 11px bold.
  - `P1ListCard` :1857: 흰색, 1px 테두리, r16, p14(테두리 1px 포함 15), gap10.
    - `filled`: #F7F7FA 변형.
    - `selected`: 앱 전용 보라색 테두리.
  - `P1Field` :1934: #F7F7FA, r12, p14, 16px, 힌트색 #8E92A0.
  - `P1ChoiceRow` :1975: 650:7252 형태의 선택 칸. 선택된 칸은 #F1F1F5 + 1px #696969 + bold. **아직 쓰는 곳이 없다.** 7219와 신고 처리 화면에서 쓸 예정이다.
  - `P1FlowPage` :2036: 섹션 15 페이지 틀.
    - 헤더는 `FigmaSubPageHeader`, 본문은 px24, py12, gap14.
    - 하단은 pt12, pb16, px24. 하단 버튼이 없으면 78px 빈 칸을 둔다(Figma의 하단 h106).
  - `P1Label` :2080: 14px, 또는 13px bold.
  - `P1Note` :2099: 12px, #5F6372.

### lib/screens/teams_screen.dart
- **구현한 프레임**
  - 17 / 17-A: `ProjectMatchingDetailScreen` :1748.
  - 18-A / 18-A2: `TeamsScreen` :31.
  - 18-D / 18-E / 18-E2: `LocalContactScreen` :1529.
  - 19 / 19-D: `TeamDetailScreen` :308.
  - 19-I / 19-L / 19-M / 19-M2: `TeamChatMenuScreen` :437.
  - 19-A: `MemberProfileScreen` :994.
  - 19-B: `ReportMemberScreen` :1202.
  - 19-C: `ReportCompleteScreen` :1490.
  - 섹션 15
    - 19-T: `TeamConfirmedScreen` :2617.
    - 19-J: `_TeamJoinRequestScreen` :2700.
    - 19-R: `_TeamRecruitScreen` :2768.
    - 19-X: `_TeamManageScreen` :2825.
- **private 헬퍼**
  - 위젯: `_LargeWhiteHeader` :2094, `_BottomAction` :2105, `_SecondaryCardButton` :2121(= P1OutlineButton), `_CopyChipButton`, `_SquircleAvatar`, `_QrPainter` :2546.
  - 텍스트 스타일: `_menuLabel`, `_cardBody`, `_muted`.
  - 시연용 응답 저장소: `_teamDemoRequests` / `_joinAnswers` :2613. 메모리에만 있다.
- **이번에 바꾼 것**
  - 팀원 평가 행(`_TeamRatings`)의 Icons.star를 ★/☆ 텍스트(22px)로 바꿨다.
  - 팀 채팅 메뉴에 섹션 15 진입 버튼 3개를 추가했다(앱 전용).

### lib/screens/proposal_screen.dart
- **구현한 프레임**
  - 18 / 18-B / 18-B2 / 18-C / 18-T(`_expiredScreen`): `ProposalScreen`.
  - 18-V / 18-V1 / 18-V2 / 18-V3: `VacancyDecisionScreen` :507.
- **이번에 바꾼 것**: '확정된 팀 채팅 열기'를 누르면 `TeamConfirmedScreen`(19-T)이 먼저 열린다. 그 화면의 '팀 채팅 시작하기'가 `pushReplacement`로 `TeamDetailScreen`을 연다.

### lib/screens/invites_screen.dart
- **구현한 것**
  - 앱 전용 `InvitesScreen`: 재스타일만 했다.
  - 섹션 15 19-K: `_TeamInviteScreen` :260. 응답은 `_teamInviteAnswer` :257에 저장한다(메모리).
  - 목록 끝에 시연용 진입 카드를 추가했다(앱 전용 `P1ListCard`, '팀 초대' 태그).

### lib/screens/friends_screen.dart
- 앱 전용 `FriendsScreen`: 재스타일만 했다.

### lib/screens/mypage_screen.dart
- **공용 틀**
  - `_MyPageSubPage` :64: 헤더(IosBackButton + 캡션) + 27px 제목, 하단 바.
    - 파라미터: `backLabel`, `titleLeading`, `bottom`, `headerTopPadding`(기본 8).
  - `_FillCard` :175: #F7F7FA. `radius` 기본 20, `padding` 지정 가능.
- **구현한 프레임**
  - 16: `MyPageScreen` :200.
  - 16-A: `ProfileEditScreen` :1744. `_chooseSchool` :1772.
  - 16-A2–A4: `SchoolVerificationScreen` :2648.
  - 16-B: `_ProfileAccount` :2467.
  - 16-C: `PortfolioScreen` :2985.
  - 16-D: `_PrimaryRoleEditor` :2547.
  - 16-E: `_NotifyPrivacyPage` :2504.
  - 16-F / 16-F2: `ProjectProgressScreen` :3783, `_progressCard` :3896.
  - 16-H / 16-J: `_ActivitiesScreen` :3186.
  - 16-H1–H3: `_ServerActivityDetail` :3501 + `_activityCard` / `_detailBlock` / `_detailRow`.
  - 16-I: `_ActivityEditor` :3575.
  - 16-K: `TeamEvaluationScreen` :3988(`_tag` :4156, `_memberCard` :4193).
  - 16-N: `ExperienceScoreScreen` :814(`_scoreRow` :1139).
  - 16-P: `ProfilePrivacyScreen` :1218(`_row` / `_toggle` / `_section`).
  - 16-AI: `ProfileAnalysisScreen` :1420.
  - 학교·학과 설정(167:632 / 167:633): `_SchoolPicker` :2086. 바텀시트에서 fullscreenDialog 페이지로 바꿨다.
- **손대지 않은 것**: `AdminVerificationScreen` :4404는 옛 스타일 그대로다. 섹션 15 '관리자 · 학교 인증 심사'를 이 화면에서 들어가게 붙일 예정이었다.

### lib/screens/certifications_screen.dart
- **공용 틀**
  - `_CertSubPage` :36: 자체 헤더(IosBackButton + 12px 캡션) + 27px 제목, gap14.
    - 파라미터: `backLabelColor`(섹션 10은 p1Text), `bodyPadding`, `bottomTopPadding`(관리자 화면은 **37**).
- **헬퍼**
  - 텍스트 스타일: `_ink12`, `_ink11`, `_bold13`, `_bold14`.
  - 위젯: `_emptyBox` :152, `_countRow` :180, `_borderBox` :224.
  - 시트: `_showCertSheet` :251. 배경 0x47000000, r32, 그래버 36×5, '닫기' pill.
  - 시트 부품: `_sheetButton` :344, `_sheetRow` :365.
- **구현한 프레임**
  - 16-G / 16-G11: `CertificationsScreen` :383.
  - 16-G1 / G2 / G3: `_CatalogScreen` :750.
  - 16-G4–G10: `_EvidenceEditor` :1256.
  - 관리자 252:935: `AdminCertReviewScreen` :1812.
  - 관리자 252:949: `AdminCertDetailScreen` :1934.
- **관리자 하단 바**: 두 화면 모두 이제 Figma 값대로 상단 패딩 **37px**를 쓴다.

### lib/screens/settings_screen.dart
- **구현한 프레임**
  - 16-S: `SettingsScreen` :67.
  - 16-S1–S27, S9b: `SettingsDetailScreen` :258. 이번에 전부 다시 만들었다.
- **틀**: `_SettingsSubPage` :22. 흰색, FigmaSubPageHeader, 본문 px24 py12 gap12, 하단 pt12 pb16 px24.
- **헬퍼 (State 안, :451–:899)**
  - `_label`, `_note`.
  - `_field`: #F7F7FA r12.
  - `_input` / `_inputDecoration`.
  - `_pillButton`: 1px r12 px8 py4.
  - `_infoCard`: 흰색, 1px, r8.
  - `_article` / `_articles`: #F7F7FA r8.
  - `_choice`: ○/● 선택 카드.
  - `_toggle`: toggle_on/off.svg 44×26.
  - `_extraToggle`, `_linkRow`.
  - `_empty`: py60 빈 상태.
  - `_segment`: S9 스크랩 탭.
  - `_action`: P1PrimaryButton.
- `build`는 :899에 있다. 화면마다 `// 16-Sx (node)` 주석을 달아 두었다.
- 로직(_confirm, _unavailable, consent 업데이트, validator, _feedback)은 그대로 유지했다.
- Material Switch, Icons.add, CheckboxListTile, ExpansionTile은 모두 제거했다.

## 3. 한쪽에만 있는 요소와 처리

- **Figma에만 있는 것: 그렸고, 기능이 없으면 비활성**
  - 16-P: 나이, 성별, '팀원에게 전하고 싶은 말'(입력 박스 포함), 이메일 → 비활성 행.
  - 학교 picker: '학교를 먼저 선택해 주세요' 학과 박스 → 비활성.
  - 16-S13: '공고' 게시판 → 비활성 선택지.
  - 16-S16: 'Face ID로 잠금 해제' → 비활성 토글.
  - 18-E: '수락 현황 보기' → 비활성.
- **앱에만 있는 것: 유지하고 재스타일**
  - 16
    - '연동 기능 관리'.
    - 관리자 행 2개.
    - 시연 정보.
  - 16-A
    - '학적 상태' 라벨.
    - '전문 분야'.
    - '계정 정보'.
  - 16-D: 역할 목록 데이터.
  - 16-F: 서버 팀 카드(진행 중 평가 가능).
  - 16-H1
    - 기여 내용.
    - 포트폴리오 링크.
    - 서버 상세 하단 액션.
  - 16-I: 추가 입력 필드.
  - 16-K: '제출 완료' 태그.
  - 16-N
    - v2 점수 행.
    - 학교 인증 행.
  - 16-P: 자기소개, 경험치 공개 토글.
  - 16-AI: 재분석 버튼, 키워드 블록.
  - 학교 picker: 검색 결과 목록.
  - G1: '+ 직접 입력', 선택 칩.
  - 자격증 상세 페이지 `_detail`.
  - G4: draft 카드.
  - `_CustomCertification` / 삭제 AlertDialog.
  - 관리자 252:949: '반려' 버튼, 반려 사유 입력, 신청자 행.
  - 16-S: '온보딩 튜토리얼 다시 보기'.
  - S11: '추가' pill(제출 키 대신).
  - S20: 3번째 공지.
  - S24: 실제 라이브러리 목록. Figma에는 React Native / Firebase / Lottie / Pretendard가 있다.
  - 18-B: 'x / y 파티 수락'.
  - 18-V2: '팀 채팅 열기'.
  - 19-M
    - '전체 보기'.
    - '팀원 별점 평가 →'.
    - '친구 관리 · 파티 초대 →'.
    - 섹션 15 진입 버튼 3개.
  - 19-B: '접수 내역'.
  - 19-I: 복사 칩.
  - 19-X: 확인 AlertDialog.
  - 받은 파티 초대: 19-K 시연 카드.
- **흐름 변경**
  - 16-A3: 중간 picker 단계를 없앴다.
  - 학교 picker: 바텀시트에서 전체 화면 페이지로 바꿨다.

## 4. 정확히 재현하지 못한 값

- **리드가 사용자에게 확인하기로 한 것**
  - 252:935: 뒤로가기 버튼을 유지했다(Figma에는 없다).
  - 경험치는 0–100 체계를 유지했다(Figma: 3.1 / 4.5).
  - 19-M2: Figma 이미지 대신 실제 QR을 그렸다.
  - ⏱ 이모지: 컬러 이모지 폰트로 대체되어 그려진다.
- **관리자 하단 바**: 37px로 수정했다.
- **16-P**: 학과, 학년, 학적 상태는 Figma에서 '항상 공개' 아래에 있다. 앱에서는 토글로 유지했다.
- **활동 이력**
  - 문법이 Figma와 다르다.
  - '선택한 이미지/파일 1개' 표기.
  - 16-D 토글.
- **자격증**
  - G1: 체크된 체크박스(#6C4DC4 + ✓)는 Figma에 상태가 없어 근사치다.
  - G6: 올해는 굵게, 선택은 ●로 표시했다.
  - G8 / G10: 예시 파일명 대신 '내 사진 선택' / '내 파일 선택'을 썼다. 와이어프레임 캡션은 그대로 복사했다.
- **학교 picker**: 학교를 바꾸면 학과 박스가 '—'로 표시된다.
- **설정**
  - S13: 게시판 값은 앱 값(지역 / 캠퍼스 / 팀원 모집)이다. Figma는 공고 / 지역 / 캠퍼스 / 팀원 구인이다.
  - S20, S21: '팀플링'을 'PRO Z'로 바꿨다.
  - S27: 로그아웃 대화상자는 Figma처럼 페이지 안에 그린 카드다.
- **섹션 15**
  - 19-R: '현재 N / M명 · 비어 있는 역할 X' 대신 '현재 N명'만 표시한다(정원·빈 역할 데이터 없음).
  - 19-R: 선택 상태 테두리는 Figma에 없다.
  - 19-T: 빈 역할은 수락하지 않은 파티원의 역할로 계산한다. 없으면 '빈'으로 표시한다.
  - 19-J: 신청자는 시연 고정값이다.
  - 19-K: 팀·초대자는 시연 고정값이다.

## 5. 섹션 15 — 진입점과 필요한 백엔드 API

공통: 현재 응답은 모두 메모리(로컬)에만 저장한다. 아래 API는 백엔드에 아직 없다.

### 완료한 프레임

**19-T 팀 확정 완료 (650:6780)** — `teams_screen.dart:TeamConfirmedScreen`
- 진입: 제안 화면 → '확정된 팀 채팅 열기'.
- 데이터: 기존 `GET /proposals/{id}`의 parties[].responseStatus, members[].name / department / projects[].role, totalMemberCount.
- 필요한 API: 없음. 남은 자리 재매칭을 서버에 보이게 하려면 `GET /teams/{team_id}`가 다음을 돌려줘야 한다.
  - `capacity`: int.
  - `vacant_roles`: [str].
  - `rematch_status`: "SEARCHING" | "NONE".

**19-J 새 멤버 합류 승인 (650:6836)** — `teams_screen.dart:_TeamJoinRequestScreen`
- 진입: 팀 채팅 메뉴 → '합류 요청 →'.
- 필요한 API
  - `GET /teams/{team_id}/join-requests`
    - 응답: `[{request_id, applicant:{user_id, name, role, school, grade, department, peer_rating}, approvals:[{user_id, name, status: PENDING|ACCEPTED|REJECTED}], status, created_at}]`.
  - `POST /teams/{team_id}/join-requests/{request_id}/responses`
    - 요청: `{status: ACCEPTED|REJECTED}`.
    - 응답: `{request_id, status, approvals:[…]}`.
    - 모든 팀원이 ACCEPTED이면 서버가 멤버를 추가한다.

**19-K 팀 초대 수락 (650:6890)** — `invites_screen.dart:_TeamInviteScreen`
- 진입: 받은 파티 초대 화면 → 시연 카드 '캠퍼스 서비스 팀에서 초대했어요'.
- 필요한 API
  - `GET /me/team-invites`
    - 응답: `[{invite_id, team_id, team_title, inviter:{user_id,name}, member_count, capacity, needed_roles:[str], status, created_at}]`.
  - `POST /team-invites/{invite_id}/responses`
    - 요청: `{status: ACCEPTED|REJECTED}`.
    - 응답: `{invite_id, status, join_request_id?}`. 수락하면 19-J의 join-request가 만들어진다.

**19-R 빈자리 재모집 (650:6928)** — `teams_screen.dart:_TeamRecruitScreen`
- 진입: 팀 채팅 메뉴 → '빈자리 다시 모집 →'.
- 선택에 따른 동작
  - '초대 코드': 메뉴로 돌아간다. 메뉴에 코드가 있다.
  - 나머지 두 가지: 스낵바만 띄운다.
- 필요한 API
  - `POST /teams/{team_id}/recruitment`
    - 요청: `{method: "REMATCH"|"POST"|"INVITE_CODE", roles?:[str]}`.
    - 응답: `{team_id, method, status, post_id?}`.
  - `GET /teams/{team_id}` (capacity, vacant_roles).

**19-X 팀 나가기·해산·종료 (650:6977)** — `teams_screen.dart:_TeamManageScreen`
- 진입: 팀 채팅 메뉴 → '팀 관리 →'.
- 필요한 API
  - `POST /teams/{team_id}/leave`
    - 응답: `{team_id, left_at}`. 팀이 모두 모이기 전에만 허용된다.
    - 실패하면 409 `{detail:"TEAM_FULL"}`.
  - `POST /teams/{team_id}/complete`
    - 응답: `{team_id, status:"COMPLETED", evaluation_deadline}`.
  - `POST /teams/{team_id}/disband`
    - 요청: `{reason?}`.
    - 응답: `{team_id, status:"DISBANDED"}`. 모든 팀원에게 알림이 간다.

### 미착수 프레임 (값 수집 완료)

모든 프레임의 공통 구조: `P1FlowPage`. 카드는 `P1InfoCard`(#F7F7FA r20 p14 gap8, 14 bold + 13 regular #191A23). 목록은 `P1ListCard` + `P1Tag`.

**16-A5 학교 변경 · 재인증 필요 (650:6169)**
- 화면: 16-A 위에 바텀시트가 뜬다.
  - 딤 #00000047, 시트 r32, pt28 pb48 px20 gap12, 그래버 36×5 #D9DAE1 top8.
  - 제목 '학교를 변경하면 다시 인증해야 해요' 20 bold.
  - 본문 '학교·학과를 바꾸면 학생증 또는 합격증으로\n재인증을 받아야 해요.' 13.
  - 안내 '승인 전까지는 이전 정보가 프로필에 보여요.' 12 #5F6372.
  - 4px 간격 → '재인증하기'(primary) → '취소'(outline).
  - 16-A 본문 끝에 '학교를 변경하면 재인증이 필요해요. 승인 전까지는 이전 정보가 보여요.' 12px를 둔다.
- 계획
  - `mypage_screen.dart _chooseSchool` :1772에서 다른 학교를 고르면 시트를 띄운다.
  - 취소하면 이전 학교로 되돌린다.
  - 저장 흐름은 기존 `_save`에서 SchoolVerification을 여는 그대로 둔다.
- API: 기존 것을 쓴다(`PATCH /me` + 학교 인증 제출).

**관리자 · 학교 인증 심사 (650:6208)**
- 화면 구성
  - P1Note '관리자 전용 · 심사 화면 예시'.
  - InfoCard '신청자'(이름 · 학교 · 학과 · 학년).
  - InfoCard '제출된 인증 자료'(파일명 + '민감한 개인정보가 가려졌는지 확인해 주세요.').
  - InfoCard '현재 상태' + P1Tag('심사 대기', amber).
  - P1Label '반려 사유 · 반려 시 선택'.
  - P1Field(hint '예: 학교명이 보이지 않아요').
  - `P1OutlineButton.danger('반려')`.
  - 하단 primary '승인'.
- 계획
  - `AdminVerificationScreen` :4404의 카드를 누르면 상세 페이지를 연다.
  - `_review(item, status)`가 사유를 인자로 받게 한다. 사유가 있으면 다이얼로그를 건너뛴다.
- API: 기존 것을 쓴다(`appState.reviewSchoolVerification`).

**16-F3 프로젝트 현황 · 미승인 (650:6653)**
- 화면: 16-F에 '지원한 프로젝트'(12 bold #5F6372) 섹션을 '진행 중' 위에 추가한다.
  - 카드: 흰색, 1px, r20, p14, gap8.
  - 제목행: 14 bold + P1Tag('미승인', red), gap8.
  - 상세: '커뮤니티 모집글 · {role} 지원 · {M.dd} 미승인' 13 #191A23.
- 데이터: `demoState.sentApplications`(CommunityApplication.status PENDING / ACCEPTED / REJECTED).
- API: `GET /me/applications`
  - 응답: `[{application_id, post_id, post_title, role, status: PENDING|ACCEPTED|REJECTED, decided_at}]`.

**16-F4 결과물 제출 (650:7020)**
- 화면
  - InfoCard(프로젝트명, '팀원 N명 · 결과물은 팀원 중 한 명이 제출하면 돼요.').
  - P1Label '결과물 제목'(13) + P1Field '예: 캠퍼스 생활 서비스 최종 발표 자료'.
  - P1Label '파일 첨부'(14).
  - P1ListCard(filled, '선택한 파일 없음', 'PDF, 이미지, 문서 파일을 올릴 수 있어요.', P1Tag('파일 선택', purple)) → pickLocalFile.
  - P1Label '설명 · 선택'(13) + P1Field '결과물에 대한 설명을 적어 주세요.'.
  - 하단 '결과물 제출하기'.
- 진입 계획: 16-F의 진행 중 로컬 카드를 누른다(`_progressCard`의 openTeam).
- API: `POST /projects/{project_id}/deliverables` (multipart)
  - 요청: `title`, `file`, `description?`.
  - 응답: `{deliverable_id, title, file_url, description, submitted_by, submitted_at}`.

**16-F5 포트폴리오 링크 입력 (650:7066)**
- 화면
  - InfoCard('포트폴리오 링크를 등록해 주세요', '팀원이 내 프로필에서 작업물을 바로 볼 수 있어요.').
  - P1Label '링크'(13) + P1Field 'https://'.
  - P1Note 'GitHub, Notion, Behance 등 공개된 링크를 입력해 주세요.'.
  - 등록된 링크: P1ListCard(url, '등록된 링크', P1Tag('삭제', grey)).
  - 하단 '저장'.
- 진입 계획: 16-C `PortfolioScreen`에 앱 전용 카드 '포트폴리오 링크 ›'.
- API: `PUT /me/portfolio-links`
  - 요청: `{links:[str]}`.
  - 응답: `{links:[{url, created_at}]}`.

**16-K2 평가 기한 · 미제출 (650:7109)**
- 화면
  - InfoCard('평가 마감까지 N일 남았어요', '{프로젝트} · {M.dd} 마감', P1Tag('D-N', orange)).
  - P1Label '팀원 평가 현황'.
  - 행: 제출 → green '제출' / '평가를 제출했어요'. 미제출 → red '미제출' / '아직 평가하지 않았어요'. 내 이름에는 ' · 나'를 붙인다.
  - P1Note '평가 기한과 미제출 처리 기준은 운영 정책 확인이 필요해요.'.
  - 하단 '팀원 평가하기' → TeamEvaluationScreen.
- 진입 계획: 16-F 완료 카드의 '팀원 평가하기'.
- 데이터: `LocalProjectProgress.teammates`.
- API: `GET /projects/{id}/evaluations/status`
  - 응답: `{deadline, members:[{user_id, name, submitted: bool}]}`.

**16-G12 자격증 심사 결과 (650:7164)**
- 화면
  - P1Note '심사 결과에 따라 승인 완료 · 보완 요청 · 반려 · 승인 철회로 표시돼요.'.
  - 상태별 P1ListCard
    - 승인 완료(green): '{year}년 취득 · 경험치에 반영됐어요'.
    - 보완 요청(amber): 사유.
    - 반려(red): 사유.
    - 승인 철회(grey): 사유.
  - 하단 '보완 자료 첨부하기'.
- 계획
  - `certifications_screen.dart`의 앱 전용 `_detail` :487에 진입 버튼을 둔다.
  - 보완 요청 / 철회는 demoState가 APPROVED / REJECTED만 받으므로(`reviewCertSubmission` demo_ui_state.dart:449) 파일 상단 로컬 맵에 저장한다.
- API
  - `GET /me/certifications`: 응답 항목에 `review_status: PENDING|APPROVED|NEEDS_SUPPLEMENT|REJECTED|REVOKED`, `review_reason` 필드.
  - `POST /certifications/{id}/evidence` (multipart file): 보완 자료 제출.

**관리자 · 개별 증빙 심사 · 처리 선택 (650:7219)**
- 화면
  - P1Note '관리자 전용 · 심사 화면 예시'.
  - InfoCard(자격증명, '{분류 · 분야 · year년 취득}\n유효기간 안의 취득연도인지 확인해 주세요.').
  - P1Label '처리 결과 선택'.
  - P1ChoiceRow(승인 / 보완 요청 / 반려 / 승인 철회).
  - P1Label('사유 · 보완 요청·반려·철회 시 필수', size 13) + P1Field '예: 증빙 사진이 흐려요. 다시 첨부해 주세요.'.
  - 하단 '처리 완료'.
- 계획
  - `AdminCertDetailScreen`의 앱 전용 '반려' 버튼(:2003)을 누르면 이 화면을 연다. 반려를 미리 선택해 둔다.
  - 그러면 상세 화면의 `_reason` 입력(:1950, :2085)은 필요 없어진다.
- API: `POST /admin/certifications/{id}/review`
  - 요청: `{decision: APPROVE|REQUEST_SUPPLEMENT|REJECT|REVOKE, reason?}`. APPROVE가 아니면 reason이 필수다.
  - 응답: `{id, review_status, review_reason, reviewed_at}`.

**16-S25A AI 분석 동의 상세 (650:7266)**
- 화면
  - InfoCard('자기소개서 AI 분석', '{date} 동의', P1Tag('동의함', green)).
  - InfoCard('수집 항목', '자기소개서 · 전문 분야 · 활동 이력').
  - InfoCard('이용 목적', '추천 매칭과 역할 분석에 사용해요.').
  - InfoCard('보관 기간', '동의를 철회하면 분석 결과를 더 이상 사용하지 않아요.').
  - `P1OutlineButton.danger('동의 철회하기')`.
  - 하단 '확인'.
- 진입 계획: 16-S25 '동의 설정'에 앱 전용 `_linkRow('AI 분석 동의', …)`.

**16-S25B AI 동의 철회·재동의 (650:7312)**
- 화면
  - InfoCard('AI 분석 동의를 철회했어요', '{date} 철회', P1Tag('철회함', grey)).
  - InfoCard('철회 후에는', 'AI 분석 결과가 추천 매칭에 쓰이지 않아요.\n언제든 다시 동의할 수 있어요.').
  - P1Note '철회에 따른 매칭 영향은 운영 정책 확인이 필요해요.'.
  - 하단 '다시 동의하기'.
- API (S25A·S25B 공통): 기존 `PATCH /me` `{consent:{policy_version:"ai-analysis-v1", accepted: bool}}`. `GET /me`의 `consents[]`에 `accepted_at` / `revoked_at`이 있어야 날짜를 보여줄 수 있다.

**관리자 · 신고 처리 (650:7351)**
- 화면
  - P1Note '관리자 전용 · 신고 처리 화면 예시'.
  - InfoCard('신고 대상 · {name}', '신고 유형  {type}\n신고자  {name} · {M.dd} 접수'(본문 #5F6372, 두 칸 공백 유지), P1Tag('처리 대기', amber)).
  - InfoCard('상세 내용', …).
  - P1Label '처리 결과 선택'.
  - P1ChoiceRow(경고 / 이용 제한 / 신고 기각).
  - P1Note '처리 결과는 신고자와 대상자에게 알림으로 보내져요.'.
  - 하단 '처리 완료'.
- 진입 계획: 마이페이지 관리자 행(:602 부근)에 '관리자 · 신고 처리' 행을 추가한다. 데이터는 19-B 신고 접수 로컬 데이터를 쓴다.
- API
  - `GET /admin/reports?status=PENDING`
    - 응답: `[{report_id, target:{user_id,name}, reporter:{user_id,name}, type, detail, status, created_at}]`.
  - `POST /admin/reports/{id}/resolution`
    - 요청: `{action: WARN|RESTRICT|DISMISS, note?}`.
    - 응답: `{report_id, status:"RESOLVED", action, resolved_at}`.

## 6. 텍스트 변경으로 실패할 테스트

- `test/widget_test.dart:514` 기대값 '나의 경험치 20 / 100' → 실제 '나의 경험치  20 / 100'(두 칸 공백, mypage_screen.dart:392).
- `test/widget_test.dart:530` '나의 경험치 27 / 100' → '나의 경험치  27 / 100'.
- `test/widget_test.dart:703` `find.byIcon(Icons.menu)`: 팀 채팅 헤더가 이제 SVG 아이콘이라 찾지 못한다. `find.bySemanticsLabel` 또는 key로 바꿔야 한다.
- 이전 전체 `flutter test` 실행에서 그 밖의 실패는 에이전트 A 쪽이었다.
- 섹션 11(설정 상세)과 섹션 15 변경 뒤로는 `flutter test`를 실행하지 않았다.
- grep 기준으로 Switch, FilledButton, CheckboxListTile, ExpansionTile을 찾는 테스트는 없다.

## 7. 추가한 에셋 (frontend/assets/icons/)

| 파일 | Figma 에셋 / 출처 |
|---|---|
| `lock_always_public.svg` | 1a071ec3ac6ed6ad, 14px (16-P) |
| `toggle_on.svg` | 156b6ca959f76c22, 44×26 (16-P, 설정) |
| `toggle_off.svg` | 66a5451431225614 (16-P, 설정) |
| `disclosure_chevron.svg` | — |
| `clock_expired.svg` | 18-T |
| `vacancy_start_team.svg` | 18-V1 |
| `vacancy_searching.svg` | 18-V3 |
| `attach_album.svg`, `attach_camera.svg`, `attach_file.svg` | 19-P |

- 재사용한 에셋: `chevron_right_dark.svg`. Figma d9e0d47654c03a68과 동일하다.
- 섹션 15 프레임에는 뒤로가기 chevron(6607f9764da43b66) 말고 새 에셋이 없다. 뒤로가기는 공용 `IosBackButton`을 쓴다.

## 8. 알아둘 점

- **Figma 호출**
  - `get_design_context`는 sessionId `fadd2df5-3335-4da6-b55d-69ef71388952`, skillNames "resource:figma-design-to-code", excludeScreenshot true로 부른다.
  - 프레임 하나가 약 6–8k 토큰이다. 텍스트와 위치만 필요하면 `scratchpad/fe/page1.xml`(메타데이터)을 파싱하는 편이 싸다.
  - 노드 id는 `fe/page1.xml`에 있다. `glass/page1.xml`이 아니다.
- **치수 함정**
  - Figma stroke는 레이아웃 크기에 포함된다. 테두리 있는 박스는 Material shape side를 쓰면 패딩에 +1을 해야 한다(예: p14 → 15).
  - `Container` + `BoxDecoration` border는 자동으로 테두리만큼 안쪽으로 들어간다.
- **환경**
  - Windows 콘솔(cp949)에서 python으로 한글을 출력하면 `UnicodeEncodeError`가 난다. `PYTHONIOENCODING=utf-8`을 지정한다.
  - 편집 후에는 `dart format`을 돌린다.
- **공용 코드**
  - `openSection()`은 `community_screen.dart`에 정의되어 있다. `teams_screen.dart`는 이를 import하지 않으므로 `Navigator.push(MaterialPageRoute)`를 쓴다.
  - `FigmaSubPageHeader`의 캡션 색은 p1TextSub로 고정이다. 섹션 10은 캡션이 p1Text라서 `_CertSubPage`가 헤더를 직접 그린다.
- **화면 도달 경로**
  - 마이페이지 탭 → 각 행: 16-A / B / C / E / F / N / P, 자격증(16-G), 설정(16-S).
  - 관리자 행 2개(검수자 계정일 때만): 학교 인증 심사, 자격증 심사.
  - 팀 연락 목록(18-A) → 팀 → 채팅(19) → 헤더 메뉴 → 19-M.
    - 19-M 하단 버튼 → 섹션 15의 팀 관리(19-X) / 빈자리 다시 모집(19-R) / 합류 요청(19-J).
  - 매칭 제안 → 확정 → '확정된 팀 채팅 열기' → 19-T.
  - 마이페이지 → 받은 파티 초대 → 시연 카드 → 19-K.
