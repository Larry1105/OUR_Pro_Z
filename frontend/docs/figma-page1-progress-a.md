# Figma Page 1 — 에이전트 A 진행 기록 (다음 에이전트용)

범위: Figma `WsebWkB7wGTU5C0MmyzS1y` Page 1의 섹션 01–07과 섹션 15 프레임 15개. 프레임별 상태는 `docs/figma-page1-checklist-a.md`(129행)에 있다.
규칙은 `scratchpad\tools\BRIEF.md`에 있다. Figma를 그대로 옮기고, 아이콘은 Figma SVG만 쓰고, 모든 기호를 원문 그대로 둔다.
사용자 지침이 바뀐 뒤(빌드·브라우저·스크린샷 비교 금지)에는 코드만 고쳤다. 그래서 01–02 일부를 빼면 모두 시각 검증이 안 되어 있다.
`flutter analyze`(전체)는 마지막 실행에서 **이상 없음**이었다. 커밋하지 않았고 dev proxy(3001)와 브라우저 탭도 닫혀 있다.

## 1. 멈춘 지점

- 섹션 15 프레임 15개를 모두 구현한 뒤 체크리스트를 정리하다가 멈췄다. 진행 중이던 프레임은 없다.
- 구현은 했지만 Figma 값과 대조하지 않은 것("일부 수정" / "미착수"):
  - 13-P 289:646, 13-S 45:3255: 13 폼과 같은 코드라 별도 대조를 하지 않았다.
  - 매칭 조건 선택 화면 17개(161:1629, 161:1651, 161:1060, 역할 선택 11종, 161:1662, 339:677, 161:1618, 161:1640): **손대지 않았다**.
    - 코드 위치: `matching_screen.dart`의 시트/선택 화면. `_openRolePicker` 등 `showFigmaBottomSheet`를 호출하는 곳.
  - 14 캠퍼스 161:1307, 14-C 45:4017, 14-D 45:4125, 14-E 161:2075, 14-G 405:2803: p1 공용 스타일만 들어갔다.
  - 15-B 3종, 15-C 187:728 / 203:216 (`calendar_screen.dart:_addContest`, 약 1760행), 15-K1–K5 (`ContestDetailScreen`, 약 1990행), 15-L 325:899 (`_FilterResults`): 대조 안 함.
    - 15-C 시트는 아직 예전 스타일이다. 테두리가 borderDark이고 r=AppRadii.button이다.

## 2. 파일별 상태 (모두 `frontend/lib/screens/`)

### start_screen.dart, login_screen.dart, signup_demo_screen.dart (섹션 01–02)

이전 세션에서 끝냈다. 체크리스트 행 00–11-C를 참고한다.

login_screen.dart에 공용 헬퍼가 있다.
- `p1PrimaryButtonStyle`, `p1OutlinedButtonStyle` (약 30–60행)
- `AuthStepLayout`
- **새로 추가한 `showP1Sheet` (861행)**
  - 섹션 15의 모든 하단 시트가 이것을 쓴다.
  - 모양: 흰 배경, 위쪽 r32, 패딩 pt28 / pb48 / px20, 그래버 36×5 `#D9DAE1`, 딤 28%.
  - 텍스트 슬롯: title 20 bold, caption 12 sub, subtitle 14 bold, body 13 (`bodyColor` 지정 가능).
  - 버튼 옵션: primary/secondary, `primaryDestructive`, `secondaryDestructive`(흰 배경 + `#F2C4C4` 테두리 + `#D93A3A` 글자), `stadiumButtons`(r26.5).
  - 반환값: 누른 버튼의 라벨.

signup_demo_screen.dart
- `_next()`: 3단계(학교)에서 학교를 고르지 않으면 06-N 시트를 띄운다. 예전에는 에러 문구를 보여 줬다.
- **새로 추가**
  - `SchoolReviewPendingScreen` (2166행): 05-W 화면.
  - `_ReviewCard` (2226행)
  - 상수 `_reviewBlockedBg`, `_reviewBlockedText`

### onboarding_screen.dart (섹션 03)

- `_steps`: Figma의 문구와 좌표를 그대로 옮겼다.
- `_target`: 강조 블록을 Figma 노드에서 다시 만들었다. 약 890행부터.
- `_tooltipPointer` (637행), `_PreviewButton` (1787행)
- `_invitation`: T-S 화면.
- **추가 1**: 강조 영역 안에서 `_target`을 `OverflowBox(maxHeight: ∞)`로 감쌌다. 약 456행.
  - 이유: 테스트 캔버스(800×600)에서 생기던 RenderFlex 넘침을 없애기 위해서다.
- **추가 2**: `OnboardingScreen.appStateFor(DemoUiState)` 역방향 조회 (38행). `bindDemoState`가 함께 등록한다.
  - DemoUiState만 받는 커뮤니티와 캘린더가 `AppState.me`(자기소개, 학교 인증 상태)를 읽을 때 쓴다.
- 반만 된 것: 스크림 아래 미리보기 배경 `_previewBody`, `_previewHeader`는 근사치다.

### home_screen.dart (섹션 04, 12 / 12-S / 12-B / 12-C)

- 위젯 위치:

  | 위젯 | 행 |
  |---|---|
  | `_HomeHeroBanner` | 425 |
  | `_LinkRow` | 497 |
  | `_HomeOutlinedCard` | 520 |
  | `_HomeTeamCard` | 547 |
  | `_HomeHeading` | 598 |
  | `_CardTexts` | 648 |
  | `_LargeTitleHeader` | 721 |
  | `_IdeaListCard` | 941 |

- 헤더 구성: logo_home_header + '홈' + 종 아이콘 + 안 읽음 점(bell_home, bell_unread_dot).

### notifications_screen.dart (12-A 계열)

- `_Filter` (387행), `_NoticeCard` (453행)
- **12-A 지원 미승인 카드**: `build()` 안 `cards` 리스트의 맨 앞.
  - 보낸 지원서(`sentApplications`) 가운데 status가 'REJECTED'인 것마다 카드를 하나 만든다.
  - 누르면 `ProjectDetailDemoScreen`을 연다.
  - 읽음 여부는 `_read.mark('application-rejected-<id>')`로 기록한다.

### matching_screen.dart (섹션 05)

폼
- 13 화면의 값을 반영했다.
- 키워드 검색창에 `_searchFocus`를 추가했다. 13-X 시트를 닫으면 여기로 포커스를 옮긴다.
- `_ModeTabPill` (1699행), `_KeywordChip` (1737행)

상태 화면 `_buildStatusScaffold` (591행)
- 13-A: 로켓 `logo_rocket_matching.svg` 110×102를 112 박스에 넣었다.
- 13-N: 104 크기 원, `#F7F7FA` 배경, `matching_no_candidates.svg`.
- 본문을 세로 가운데 정렬했다(LayoutBuilder + minHeight).
- 앱에만 있는 제안 도착(proposal) / DRAFT 상태: Material 아이콘을 `icon_users.svg`, `clock_expired.svg`로 바꿨다.
- `_MatchingStatusHeader` (1658행): IosBackButton과 선택적인 27pt 제목.

`_match()`의 처리 순서
1. 05-WD 확인: `ensureSchoolApproved`
2. 13-X 확인: 키워드가 없으면 시트를 띄운다.
3. 13-BS 확인: `showBioRequiredSheet`

**공개 헬퍼 (다른 파일에서도 씀)**
- `showBioRequiredSheet` (2316행)
- `ensureSchoolApproved(context, AppState?)` (2331행): status가 'PENDING'이면 05-WD 시트를 띄우고, '인증 상태 보기'를 누르면 05-W 화면을 연다.
- `ensureBioForAction(context, DemoUiState)` (2359행)
  - AppState가 없으면(테스트, 로컬 데모) 통과시킨다.
  - '자기소개 작성하러 가기'를 누르면 popUntil(first) 후 탭 4로 보낸다. 탭 선택기가 없으면 IntroductionScreen을 연다.

### community_screen.dart (섹션 06)

- 목록 화면
  - 게시판 탭은 112×44, r12이다.
  - 검색창, 최신순 / 분야 ▾ / 전체 분야 칩은 `#F7F7FA` r12이고 `_fillButton` (640행)을 쓴다.
  - 게시글 카드 `CommunityPostCard`: `#ECECF1` 테두리, r20, 패딩 14.
  - 글쓰기 버튼: '+ 팀원 모집 글쓰기', 높이 53, r14.
  - '팀원 모집' 탭의 예전 묶음 목록(`_groupedPostList`, `_GroupedPostRow`)은 지웠다. 모든 탭이 같은 카드 목록이다.
- `_PostEditor` (14-A): 필드 `#F7F7FA` r12 / r20, 라벨 14 bold `#242424`.
- `sectionBlock`: `#F7F7FA` r20 박스로 바꿨다. **mypage_screen.dart(B 담당)의 '소속 선택 완료'에도 반영된다.**
- `ApplyPostScreen` (14-F): 입력칸 placeholder 색은 `_hintText` `#8E92A0`.
- 14-H 거절 버튼: `_rejectText` `#5A3EAE`.
- `_FigmaOptionPickerScreen`: 닫기 / 옵션 / 적용 버튼을 r12 / r14로 바꿨다.
- 섹션 15 관련
  - 참여 문의하기: 14-B2 확인(`ensureBioForAction`)을 먼저 한다.
  - 글쓰기 버튼: 05-WD 확인을 먼저 한다.
  - 지원 취소: 14-I 시트를 띄운다.
  - `_openPostDetail`: 남의 글이 마감되었으면 14-L `ClosedPostScreen`(2732행)을 연다.
  - 내 글 상세: 예전 '수정' / '모집 마감' 버튼 대신 '내 모집글 관리' 버튼을 두었다. 누르면 14-K `ManagePostScreen`(2650행)을 연다.
  - 새 위젯: `_PostStatusCard` (2757행), `_ManageRow` (2819행)
- 이 파일이 새로 import하는 것: login_screen, matching_screen(show), onboarding_screen.

### calendar_screen.dart (섹션 07)

- 헤더의 ☰와 월 이동 ‹ › 는 Figma처럼 **텍스트 글리프**로 그린다. `_monthArrow` (650행).
- 달력 카드: 테두리, r20, 그림자 없음. 날짜 칸은 높이 32, r12, 선택 시 `#6C4DC4`.
- 공모전 카드: '공모전을 눌러 내 캘린더에 추가하기' + chevron_right_muted 6×11.
- 필터 시트
  - 검색창: `#F7F7FA` r14
  - 탭: r18
  - 칩: r17, 흰 배경, `#ECECF1` 테두리
  - 닫기: r18
  - 초기화 / 적용: r14
  - 사진 첨부: `#F7F7FA` r14. 점선은 없앴고 `_DashedBorderPainter`도 지웠다.
- Material 아이콘(menu, chevron, close, check)을 모두 없앴다.
- 섹션 15 관련
  - 할 일 편집기 `_EditorState` 계열: 하단 시트에서 **전체 화면(`openSection`)**으로 바꿨다. 15-T1 / 15-T2.
    - 헬퍼: `_EditorLabel` (1286행), `_EditorField` (1304행), `_editorDecoration`, 상수 `_editorHint` / `_statusChipBg` / `_dangerText` / `_dangerBorder`.
    - 같은 날짜에 같은 제목이 있으면 막는다(스낵바 문구는 T1 안내 문구 그대로).
  - 공모전에서 온 일정 카드를 누르면 15-G 시트(`_contestEventSheet`, 924행)를 띄운다.
  - `_addContest`: 이미 추가한 공모전이면 15-H 시트를 띄운다.
  - 공모전 상세 '프로젝트 참여하기'(`_join`): 15-K6 확인을 먼저 한다.

## 3. 한쪽에만 있는 요소 (규칙 7)

Figma에만 있는 것
- 13-N의 '후보 12명' 숫자: API에 없어서 앱 문장을 그대로 두었다.
- 홈 팀 카드의 '새 메시지 N개': 데이터가 없어 생략했다.
- 13의 두 번째 모드 pill '받은 제안 2': 표시만 한다.
- 13 Figma의 빈 21pt 칸(45:2430): 앱은 그 자리에 개인 점수를 둔다.

앱에만 있는 것 (유지하고 p1 스타일 적용)
- T-S의 점수 pill, '프로젝트 경험 먼저 등록하기'
- 12-S의 자기소개 배너
- 13의 개인 점수 블록(학년 뒤로 옮김), 필요한 역할 추가, 하단 고정 매칭 버튼(Figma는 스크롤 안에 있음), 프로젝트 설명 예시를 hint로 표시
- 매칭 상태 화면의 제안 도착 / DRAFT 상태
- 커뮤니티의 스크랩 북마크(카드와 상세), 댓글 ExpansionTile, 키워드 입력(글쓰기)
- 지원서의 파일 첨부 버튼 (attach_file.svg)
- 상세의 '지원 취소' 버튼
- 14-K의 '모집 다시 열기' 토글
- 내 글 상세의 '내 모집글 관리' 진입 버튼 (Figma 14-K의 진입점은 다른 화면)
- 15-T의 공개 범위 / '체크 가능한 할 일로 등록' pill
- 15-T2의 메모 필드
- 비밀번호 보기 아이콘
- 08의 '졸업' 옵션
- 09의 역할 카테고리 목록

제거한 것
- 13-B / 13-BS의 '그래도 매칭 진행하기': 섹션 15 시트에는 '닫기'만 있다. 자기소개가 없으면 매칭을 할 수 없다.

## 4. 그대로 재현하지 못한 값

- 공용 `FigmaSubPageHeader`의 제목은 27pt다. 14-A Figma는 24pt다. 공용 위젯이라 고치지 않았다.
- 15 필터 칩의 선택 상태: Figma에 그려져 있지 않아 p1ModePillBg와 p1Purple 테두리를 썼다.
- 15-T2 완료 상태 글리프 '✓': Figma에는 '□'만 있다.
- 디자인 컨텍스트 없이 **스크린샷만 보고** 만든 것: 05-W, 05-WD, 06-N, 13-X, 14-I, 14-K, 14-L.
  - 05-W 빨간 카드 배경 `#FFEFEF`는 추정값이다.
  - 14-K / 14-L 상태 칩 색은 15-T2 상태 칩 값을 빌려 썼다.
  - 행 간격과 패딩은 공용 p1 값으로 정했다.
  - 다음 에이전트는 get_design_context로 다시 대조해야 한다.
- 06-A의 캠퍼스 줄: 데이터에 campus가 없다.
- 11-B: 글꼴 폭 차이로 한 줄이 더 넘어간다.
- 튜토리얼 미리보기 배경은 근사치다.

## 5. 섹션 15: 진입점과 필요한 백엔드 API

| 프레임 | 진입점 | 필요한 API |
|---|---|---|
| 05-W 650:5953 | 05-WD 시트의 '인증 상태 보기' | 기존 `GET /me`의 `school_verification_status` ('PENDING'/'APPROVED'/'REJECTED'). 추가로 `GET /me/school-verification` → `{status, submitted_at, rejection_reason?}` 권장 |
| 05-WD 650:5993 | 매칭하기, 커뮤니티 글쓰기 (`ensureSchoolApproved`) | 서버도 막아야 함: `POST /match-requests`, `POST /community/posts`에서 PENDING이면 403 `{code: "school_verification_pending"}` |
| 06-N 650:6120 | 회원가입 3단계에서 학교 없이 다음 | 없음 (클라이언트 검증) |
| 12-A 650:6527 | 알림 목록 (보낸 지원서가 REJECTED) | `GET /notifications`에 type `APPLICATION_REJECTED`, payload `{post_id, post_title}`. 지원서: `GET /community/applications/sent` → `[{id, post_id, post_title, status}]` |
| 13-X 650:5726 | 매칭하기 (키워드 0개) | 없음. 서버는 `POST /match-requests`에서 keywords가 비면 422 |
| 13-BS 650:5789 | 매칭하기 (bio 없음) | 서버 강제: `POST /match-requests`에서 bio가 비면 403 `{code: "bio_required"}` |
| 14-B2 650:5857 | 게시글 상세 '참여 문의하기' | `POST /community/posts/{id}/applications`에서 bio가 비면 403 `{code: "bio_required"}` |
| 14-I 650:6477 | 게시글 상세 '지원 취소' → 시트 | `DELETE /community/applications/{id}` (또는 `POST …/{id}/withdraw`) → `{id, status: "WITHDRAWN"}` |
| 14-K 650:6694 | 내 글 상세 '내 모집글 관리' | `GET /community/posts/{id}` → `{title, category, current_members, max_members, application_count, is_closed}`. `PATCH /community/posts/{id}` (수정, `{is_closed}`). `GET /community/posts/{id}/applications` |
| 14-L 650:6742 | 남의 마감된 글을 누를 때 | 게시글 응답의 `is_closed`, `current_members`, `max_members`. 정원이 차면 서버가 자동 마감 |
| 15-K6 650:5890 | 공모전 상세 '프로젝트 참여하기' | 공모전 매칭 생성 시 bio가 없으면 403 `{code: "bio_required"}` |
| 15-T1 650:7399 | 캘린더 '+ 내 일정 추가' | `POST /calendar/events` `{title, date, is_todo, memo?, team_id?, visibility}` → event. 같은 날 같은 제목이면 409 |
| 15-T2 650:7442 | 할 일 카드 누름 | `PATCH /calendar/events/{id}` `{title?, date?, memo?, team_id?, is_done?}`, `DELETE /calendar/events/{id}` |
| 15-G 650:7489 | 추가한 공모전 일정 카드 누름 | `PATCH /calendar/events/{id}` (날짜/알림 `{date, reminder_at?}`), `DELETE /calendar/events/{id}` |
| 15-H 650:7646 | 이미 추가한 공모전을 다시 추가 | `POST /calendar/contests/{contest_id}`가 이미 있으면 409 `{code: "already_added", event_id}` |

현재 13-BS / 14-B2 / 15-K6 / 05-WD 확인은 프런트에서만 한다. 데모 데이터(DemoUiState) 기반이다. 14-I / 14-K / 14-L / 15-*도 로컬 상태로 돌아간다.

## 6. 문구 변경으로 깨지는 테스트 (`test/widget_test.dart`)

마지막 `flutter test` 결과는 16개 통과, 14개 실패다. 이 중 B 담당 파일(mypage, teams) 때문인 것도 있다.

| 테스트 | 행 | 예전 기대값 → 지금 |
|---|---|---|
| Start screen and two-step login… | 50–51 | 'ProZ' 홈 제목 삭제(로고 svg), '함께할 팀원 찾기' → 홈 링크 '나에게 맞는 팀원 추천받기' |
| Signup 10-step demo… | 146 | '학교 변경 →' 없음 (이전 세션의 학과 단계 변경) |
| Community and Calendar UI-only… | 256 | '모집 글' → '팀원 모집 게시판' (모든 탭) |
| One-tap matching… | 481 | '팀원 조건' → '어떤 팀원과 함께할까요?' / 버튼 '매칭하기' |
| Matching cancel restores… | 1438 | 위와 같음 |
| Matching keeps waiting… / shows no_candidates… | 1301 / 1351 | '추천할 팀원을 아직 찾지 못했어요' → '추천할 팀원을\n아직 찾지 못했어요' (Figma처럼 두 줄) |
| Signup submits multipart… | 836 | 07 학년 옵션의 tap 대상 '3학년' 찾기 실패 (이전 세션의 signup 옵션 행 변경). 원인 확인 필요 |
| First-login signup onboarding… | 1037 | '0 / 10'이 2개가 아니라 1개 + 가로 RenderFlex 15px 넘침(폭 316). mypage 점수 화면일 가능성이 큼(B 담당). 확인 필요 |
| MyPage… (514, 1220), Confirmed team… (703, `Icons.menu`) | — | B 담당 파일 |

## 7. 새로 추가한 asset (`frontend/assets/icons/`)

이번 세션
- logo_rocket_matching.svg: 13-A 로켓
- matching_no_candidates.svg: 13-N. 기존 matching_empty_search.svg와 달리 흰 rect가 없는 버전이다.
- unread_dot_coral.svg, tile_doc_blue_13.svg, tile_sparkle_13.svg

이전 세션
- icon_users.svg, alert_circle_rejected.svg, search_clear_x.svg
- check_all_consent.svg, check_consent_row.svg, checkbox_checked_purple.svg

더 이상 쓰지 않음 (지우지 않았음)
- school_auth_rejected.svg, matching_empty_search.svg(이제 사용처 없음), paper_plane.svg(매칭 화면에서는 사용 안 함)

## 8. 알아 둘 점

- Figma MCP
  - 모든 호출에 `sessionId: fadd2df5-3335-4da6-b55d-69ef71388952`를 넣는다.
  - 프레임이 크면 get_design_context 응답이 매우 길다. 달력 프레임이 특히 그렇다.
    - 텍스트만 필요하면 `scratchpad\a\py\frametext.py <page1.xml> <id…>`를 쓴다(`python -I`).
    - 다만 여러 줄 텍스트는 XML name에 첫 줄만 들어 있다.
    - 오버레이(시트) 텍스트는 frametext로 안 잡힐 때가 있다. 이때는 get_screenshot(maxDimension 640)으로 확인한다.
  - asset URL은 7일 뒤 만료된다. 앱에서 그 URL을 쓰면 안 된다.
  - 받을 때는 `scratchpad\a\fetch.sh <url> <name.svg>`를 쓴다. 출력이 SAME / NEW / EXISTS-DIFF 중 하나다.
- Windows 콘솔은 cp949다. python 출력에 `sys.stdout.reconfigure(encoding='utf-8')`를 넣는다(`-I`이면 PYTHONIOENCODING이 무시된다).
- 섹션 15 프레임은 기존 프레임보다 우선한다. 예: 13-B 화면 → 13-BS 시트.
- 화면 진입 경로
  - 05-WD / 05-W: 서버 `school_verification_status=PENDING` 계정으로 매칭하기 또는 커뮤니티 글쓰기.
  - 13-X: 키워드 없이 매칭하기.
  - 13-BS: bio가 없는 계정으로 매칭하기.
  - 14-B2: bio 없이 남의 글 '참여 문의하기'.
  - 14-I: 지원한 글(PENDING) 상세 하단의 '지원 취소'.
  - 14-K: 내가 쓴 글 상세의 '내 모집글 관리'.
  - 14-L: 마감된 남의 글을 누름.
  - 15-T1: 캘린더 '+ 내 일정 추가'.
  - 15-T2: 내 할 일 카드를 누름.
  - 15-G: 공모전을 추가한 날 일정 카드를 누름.
  - 15-H: 추가된 공모전 상세에서 '캘린더에 추가'를 누르거나 '+ 공모전 일정 추가'.
  - 15-K6: 공모전 상세 '프로젝트 참여하기'.
  - 12-A 미승인: 보낸 지원서가 REJECTED일 때. 현재 데모 상태에는 sent→REJECTED로 바뀌는 경로가 없어 실제 데이터가 필요하다.
- `p1PrimaryButtonStyle`의 minimumSize 폭은 무한대다. Row 안에서는 Expanded로 감싸야 한다(tight 제약이면 괜찮다).
- `OverflowBox`를 Row 안에 넣을 때는 maxWidth를 반드시 지정한다. 이번에 `CommunityPostCard`에서 무한 크기 오류가 났었다.
- 테스트 캔버스는 800×600이다. Figma 좌표를 고정값으로 쓴 위젯은 넘칠 수 있다.
- teams_screen.dart(B 담당)는 수정 도중 `openSection`을 import 없이 쓰는 컴파일 오류가 잠깐 있었다. 마지막 analyze에서는 없어졌다.
