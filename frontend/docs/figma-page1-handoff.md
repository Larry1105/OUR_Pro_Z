# Figma Page 1 디자인 이식: 인계 문서

작성: 2026-12-12. 이 문서는 새 에이전트가 이 작업을 바로 이어받기 위한 단일 진입점이다. 먼저 이 문서를 끝까지 읽고, 상세 내용은 아래 링크 문서에서 찾는다.

| 문서 | 내용 |
|---|---|
| [figma-page1-checklist-a.md](figma-page1-checklist-a.md) | 섹션 01–07 + 섹션 15 중 15개, 프레임 128개의 상태 (프레임당 1행) |
| [figma-page1-checklist-b.md](figma-page1-checklist-b.md) | 섹션 08–12 + 앱 전용 2개 + 섹션 15 중 16개, 프레임 117개의 상태 |
| [figma-page1-progress-a.md](figma-page1-progress-a.md) | A 범위: 파일별 구현 내용, 추가 위젯(file:line), 한쪽에만 있는 요소, 재현 못 한 값, 섹션 15 API, 깨지는 테스트, 화면 진입 경로 |
| [figma-page1-progress-b.md](figma-page1-progress-b.md) | B 범위: 위와 같은 항목. §5에 미착수 섹션 15 프레임 11개의 Figma 값과 진입 계획이 있다 |
| [figma-page1-section15-apis.md](figma-page1-section15-apis.md) | 섹션 15(31개 프레임) 필요한 백엔드 API 통합 목록 (사용자 확인용) |
| [figma-page1/page1-outline.txt](figma-page1/page1-outline.txt) | Page 1의 모든 프레임 id와 이름 (`frame <id> '<name>'`) |
| [figma-page1/glass-outline.txt](figma-page1/glass-outline.txt) | 예전 디자인(iOS 글라스 페이지)의 프레임 id와 이름. 같은 이름 = 같은 화면 |
| [figma-page1/compare.py](figma-page1/compare.py) | 앱 스크린샷과 Figma 스크린샷을 [앱 \| 피그마 \| 빨간 차이] 이미지로 만드는 도구 |

---

## 1. 새 에이전트에게 붙여 넣을 시작 지시문

> `frontend/docs/figma-page1-handoff.md`를 끝까지 읽고 그대로 따라 줘. 이 작업은 Figma Page 1 디자인을 Flutter 앱에 **있는 그대로** 옮기는 일이고, 이전 에이전트 두 명이 하던 작업을 이어받는 거야. §5의 남은 작업을 순서대로 진행해. 지금 단계는 **수정만** 하고 빌드·화면 비교는 하지 마(§6). 끝나면 체크리스트 두 개를 갱신하고, `flutter analyze`가 깨끗한지 확인한 뒤 보고해. 사용자와는 한국어로 대화해.

작업을 두 에이전트로 나눌 경우, 파일 소유권(§4)을 그대로 지켜서 A 범위와 B 범위로 나눈다.

---

## 2. 무엇을 하는가

- Flutter Web 앱(`frontend/`)은 지금까지 Figma 파일 `WsebWkB7wGTU5C0MmyzS1y`의 **'iOS 글라스 · 인터랙티브 프로토타입'** 페이지(452:2665)대로 만들어져 있었다.
- 디자인팀이 같은 파일의 **Page 1**(0:1)에 새 디자인을 올렸다. 모든 화면을 Page 1과 똑같이 바꾼다.
- 섹션 01–12는 두 페이지의 프레임 이름이 같다. 글라스 프레임을 그리는 Flutter 위젯을 찾아, 같은 이름의 Page 1 프레임대로 바꾼다.
- 대상이 아닌 것:
  - 'iOS 글라스' 페이지, '관리자 · 웹 콘솔' 페이지(659:3487)
  - Page 1 섹션 14 '이전 와이어프레임 (보존)'
- 섹션 13 '프로토타입 컴포넌트'는 참고만 한다(선택기와 조건 컴포넌트 원본).

### 사용자 결정 (2026-12-12)
1. 현재 앱 = 글라스 디자인. 같은 이름의 Page 1 화면으로 1:1 교체한다.
2. 섹션 15 '정책 확정 추가 화면 (12/10)'은 Page 1에만 있는 31개 화면이다.
   - 화면은 전부 만들고, 지금은 로컬 상태·데모 데이터로 동작하게 한다.
   - 필요한 백엔드 API는 목록으로 정리한다. 사용자가 확인한 뒤에 구현한다.
   - 백엔드와 공유 상태 파일은 건드리지 않는다.
3. 앱에만 있는 화면(FriendsScreen, InvitesScreen, 홈 '개발용' 메뉴)은 기능과 배치를 유지하고, Page 1 색·폰트·공통 위젯만 입힌다.
4. 지침 변경: 화면마다 빌드→검증하면 시간과 토큰이 너무 들어서, **지금은 수정만 하고 검증은 나중에** 한꺼번에 한다.
5. 커밋하지 않는다. 사용자가 나중에 한꺼번에 커밋한다. 루트의 `CLAUDE.md` 커밋 여부도 다시 묻지 않는다.

---

## 3. 최우선 조건 (사용자 지시, 모든 판단보다 우선)

1. **있는 그대로 옮긴다. 참고해서 새로 만드는 것이 아니다.**
   - Page 1 프레임에 있는 것을 그대로 옮긴다. 더하지도, 빼지도, 다듬지도 않는다.
   - "이게 더 나아 보인다", "다른 화면과 통일하자"는 이유로 바꾸지 않는다. 예: 관리자 하단 바 윗여백 37px를 "표준값" 12px로 바꾼 것은 잘못이었고 되돌렸다.
2. **수치는 `get_design_context`에서 읽는다. 눈대중으로 정하지 않는다.**
   - 대상: 크기, 패딩, 간격, 색, 폰트 크기·굵기·줄 높이, 모서리, 테두리, 그림자, 투명도, 블러.
   - 스크린샷만 보고 만든 화면은 다시 대조 대상이다(§5).
3. **고정 문구는 글자 그대로 옮긴다.** 띄어쓰기와 기호(›, →, ·, ✕, ▾, ●, ○)까지 같아야 한다.
   - 사용자 데이터(이름, 개수, 날짜, 목록 항목)는 지금처럼 실제 데이터로 채운다.
4. **아이콘·이미지는 Figma 에셋을 쓴다.**
   - `curl -sfL -o <파일> <url>`로 `frontend/assets/icons/` 또는 `frontend/assets/images/`에 받는다. 에셋 URL은 7일 뒤 만료되므로 코드에 URL을 쓰지 않는다.
   - 같은 파일이 이미 있으면 그것을 쓴다.
   - Material 아이콘으로 바꾸지 않는다.
5. **동작은 바꾸지 않는다.** API 호출, 내비게이션, 상태, 검증 로직은 그대로 둔다(섹션 15 제외).
6. Flutter로 정확히 옮길 수 없는 값은 가장 가까운 형태로 구현하되, 조용히 넘어가지 말고 목록에 적어 보고한다.
7. **한쪽에만 있는 요소**는 임의로 판단하지 않고 아래 규칙으로 처리한 뒤 모두 목록에 적는다.
   - Figma에만 있는 요소: Figma대로 그린다. 기능이 없으면 비활성(no-op)으로 둔다.
   - 앱에만 있는 요소: 남기고 Page 1 토큰과 공통 위젯으로 스타일을 입힌다.
8. 상태바(9:41, 다이내믹 아일랜드)와 홈 인디케이터는 `MobileViewportFrame`이 전역으로 그린다. 화면마다 그리지 않는다.

---

## 4. 현재 코드 상태

### 공통 기반 (완료, 리드가 작업)
| 파일 | 내용 |
|---|---|
| `lib/theme/app_theme.dart` | `AppColors.p1*` 토큰 추가(p1Purple #6C4DC4, p1HeroBg #F2EEFF, p1Text #191A23, p1TextSub #5F6372, p1TextBody #3F4250, p1CardBorder #ECECF1, p1Fill #F7F7FA, 회색 계열 등). 기존 이름을 다시 지정함: primary=#6C4DC4, background=흰색, border=#ECECF1, textPrimary=#191A23, textSecondary=#5F6372. 카드 그림자 없음, 모서리 card 20 / button 14 / control 12. `visualDensity: VisualDensity.standard`(웹 기본값 compact 때문에 버튼이 8px 작아지던 문제). 대체 폰트 목록에 'Noto Sans Symbols 2' 추가 |
| `lib/widgets/common_widgets.dart` | `IosGlassTabBar` → Page 1의 밝은 플로팅 탭바. `IosStatusBarOverlay` → Page 1 값과 아이콘. `FigmaTabHeader`, `FigmaSubPageHeader`(+`backLabel` 캡션), 새 `IosBackButton`, `FigmaCard`, `FigmaTagPill`, `FigmaIconTile`, `FigmaDropdownField`, `FigmaStepProgressBar`. `showFigmaBottomSheet`는 전체 화면 `FigmaPickerPage`를 띄운다(호출 방식은 같음) |
| `pubspec.yaml`, `assets/fonts/` | `Noto Sans KR`(`NotoSansKR-VF.ttf`, 가변 폰트, PC의 `C:\Windows\Fonts`에서 복사)와 `Noto Sans Symbols 2`(`NotoSansSymbols2-Regular.ttf`, Google Fonts 공식 저장소, '✕' U+2715용)을 넣었다. 둘 다 OFL 라이선스 |
| `assets/icons/` | 탭 아이콘 10개 교체, Page 1 에셋 30여 개 추가(목록은 progress-a §7, progress-b §7) |

### 파일 소유권 (두 에이전트로 나눌 때 그대로 지킨다)
- **A 범위:** `start_screen`, `login_screen`, `signup_demo_screen`, `onboarding_screen`, `home_screen`, `notifications_screen`, `matching_screen`, `community_screen`, `calendar_screen`
- **B 범위:** `teams_screen`, `proposal_screen`, `widgets/conversation.dart`, `mypage_screen`, `certifications_screen`, `settings_screen`, `friends_screen`, `invites_screen`
- **공유 파일(리드 또는 단일 작업자만 수정):** `app_theme.dart`, `common_widgets.dart`, `main_shell.dart`, `main.dart`, `lib/state/*`, `lib/services/*`, `lib/models/*`, `lib/core/*`, `test/*`, `pubspec.yaml`, `backend/`
- **주의할 결합:**
  - A가 `community_screen.dart`의 공용 `sectionBlock`을 바꿨다. B의 mypage 화면에도 반영된다.
  - B는 `conversation.dart`에 섹션 15용 공용 위젯 `P1FlowPage`, `P1Tag`/`P1TagTone`, `P1ListCard`, `P1Field`, `P1ChoiceRow`, `P1Label`, `P1Note`, `P1OutlineButton.danger`를 만들었다. 남은 B 범위 섹션 15 화면에 쓴다.

### 진행률 (2026-12-12 시각 검증 완료 기준, 체크리스트 집계)
| 범위 | 프레임 | 통과(눈으로 비교) | 수정 완료·미검증 | 일부 수정(제약 항목) | 미착수 |
|---|---|---|---|---|---|
| A | 128 | 34 | 84 | 10 | 0 |
| B | 117 | 21 | 96 | 0 | 0 |
| 합계 | 245 | 55 | 180 | 10 | 0 |

### 확인 결과
- `flutter analyze`: No issues found.
- `flutter test`: **30개 전부 통과 (30 passed, 0 failed).**
- `flutter build web --no-tree-shake-icons`: 성공 (`build/web`).
- Playwright 실제 앱(402×874) × Figma `get_screenshot` 육안 대조: **35개 핵심/신규 화면 추가 통과(누적 55개), 콘솔·페이지 에러 0건.**
  - 시각 검증 중 발견·수정 후 재검증 완료된 UI 불일치 6건:
    1. `15-K1` 공모전 상세 표 행: 좌우 테두리·좌측 패딩 제거해 수평선·좌측 정렬 일치 (`calendar_screen.dart`)
    2. `16-S25A`/`16-S25B` AI 분석 동의: `동의함`/`철회함` 태그를 날짜 아래 세로 배치 (`settings_screen.dart`)
    3. `관리자 · 신고 처리`: `처리 대기` 태그를 신고자 아래 세로 배치 (`mypage_screen.dart`)
    4. `16-K2` 평가 기한: 제목 `팀원 평가`, `D-3` 태그 세로 배치, 팀원→나 카드 순서 (`mypage_screen.dart`)
    5. `13` 매칭 조건 피커(지역/대학/역할): `적용하기`/`선택 완료` 버튼을 화면 하단 고정 + 지역 목록 Figma 순서 반영 (`matching_screen.dart`)
    6. `16-A5` 학교 변경 재인증 시트: `16-A`에서 학교 필드 탭 시 즉시 바텀시트 표시 (`mypage_screen.dart`)
- §5-6 보류 항목 4건(경험치 `/ 100`, 관리자 `252:935` 뒤로가기, 실제 스캔 QR `19-M2`, `⏱` 글리프): 사용자 확인으로 전부 현재 상태 유지 결정.

---

## 5. 남은 작업 (이 순서로)

### 5-1. 미착수 프레임 구현 (37개)
- **A 범위 (26개):** 체크리스트 A에서 '미착수' 행
  - 섹션 05 매칭 조건 선택 화면 17개
  - 섹션 15: 15-C, 15-K1, 15-K2, 15-K3, 15-K4, 15-K5, 15-L
- **B 범위 (11개, 모두 섹션 15):** 16-A5, 관리자 · 학교 인증 심사, 16-F3, 16-F4, 16-F5, 16-K2, 16-G12, 관리자 · 개별 증빙 심사 · 처리 선택(650:7219), 16-S25A, 16-S25B, 관리자 · 신고 처리(650:7351)
  - Figma 값, 화면 구성, 진입 계획, API가 progress-b §5 '미착수 프레임'에 이미 정리되어 있다.
  - B가 다음에 하려던 것은 `certifications_screen.dart`의 16-G12와 관리자 처리 선택 화면이다(`P1ChoiceRow` 사용 예정).

### 5-2. 일부 수정 프레임 마무리 (A 범위 20개)
- 공용 스타일만 적용했고, 프레임 값과는 대조하지 않은 상태다.
- 예: 13-P, 13-S, 14 캠퍼스, 14-C/D/E/G, 15-B. 전체 목록은 체크리스트 A의 '일부 수정' 행에 있다.

### 5-3. 스크린샷만 보고 만든 섹션 15 화면 다시 대조 (A 범위 7개)
- 대상: 05-W, 05-WD, 06-N, 13-X, 14-I, 14-K, 14-L
- `get_design_context`로 수치를 다시 읽어 맞춘다.

### 5-4. 테스트 갱신 (`test/widget_test.dart`, 단일 작업자만 수정)
현재 실패하는 12개:
1. Start screen and two-step login preserve email when going back
2. Signup 10-step demo filters departments by selected university without HTTP
3. Signup submits multipart API, returns to nickname on 409, and shows email confirmation on 202
4. First-login signup onboarding walks 8 steps … displays v2 score breakdown
5. One-tap matching creates and submits request to queue immediately
6. Matching cancel restores submitted keywords and allows immediate re-submit with same conditions
7. Matching keeps waiting screen for 5 minutes even when no_candidates arrives early
8. Matching shows no_candidates immediately when active request waited 5+ minutes
9. Community and Calendar UI-only screens operate purely on local state
10. MyPage displays server bio_analysis tags, reanalyzes via API, and persists edits
11. MyPage shows 0~100 experience score, persists profile edits, and opens settings
12. Confirmed team polls chat, opens team menu, and submits report via member profile

규칙:
- 대부분은 Page 1에서 고정 문구가 바뀌어서 실패한다. 예: '팀원 조건' → '매칭하기', '모집 글' → '팀원 모집 게시판', no_candidates 제목이 두 줄, '나의 경험치 27 / 100' → '나의 경험치  27 / 100'(공백 두 칸), `find.byIcon(Icons.menu)` → '≡' 텍스트 버튼.
  - 이런 경우에만 기대값을 새 문구로 바꾼다. 화면을 테스트에 맞추지 않는다.
- 문구 변경으로 설명되지 않는 실패는 버그일 수 있으니 원인을 찾는다. 확인된 것:
  - Signup: 학년 단계에서 '3학년'을 찾지 못한다.
  - First-login: '0 / 10'이 1개만 나오고 가로로 15px 넘친다(mypage 쪽 가능성).
- 실패별 옛 문구 → 새 문구는 progress-a §6과 progress-b §6에 있다.

### 5-5. 섹션 15 백엔드 API 목록 정리 (사용자 확인용)
- progress-a §5와 progress-b §5의 프레임별 API(method, path, 요청·응답 필드)를 하나의 표로 합친다. 같은 리소스는 하나로 묶는다.
- 사용자에게 보여 주고 확인을 받는다. **확인 전에는 백엔드를 구현하지 않는다.**
- 구현할 때는 `backend/tests/`에 테스트를 먼저 추가하고, `api_models.dart`와 `api_client.dart`도 함께 맞춘다(루트 `CLAUDE.md`).

### 5-6. 사용자에게 결정받을 항목 (임의로 처리하지 않는다)
- 경험치: Figma는 '/ 4.5'인데 앱 데이터는 0–100이라 '/ 100'으로 두었다.
- 관리자 · 인증 심사 목록(252:935): Figma에는 뒤로가기가 없지만, 닫을 방법이 없어서 남겼다.
- 팀 초대 QR(19-M2): Figma 이미지 대신 실제로 스캔되는 QR을 그린다.
- ⏱ 기호가 단색이 아닌 컬러 이모지로 나온다.
- 그 밖에 한쪽에만 있는 요소 전체: progress-a §3, progress-b §3.

### 5-7. 전수 검증 (사용자가 지시할 때 진행)
- 모든 프레임을 §6의 방법으로 비교한다.
- 체크리스트를 '통과' 또는 '차이 있음: 내용'으로 바꾼다.
- 여러 화면에 걸친 요소(탭바, 헤더, 카드)는 모든 탭 화면에서 같은지 따로 확인한다.
- 기능 회귀 확인: 로그인·회원가입, 매칭 요청, 팀 채팅, 커뮤니티 글쓰기, 캘린더 일정, 자격증 등록, 설정.

---

## 6. 작업 방법

### Figma 읽기
1. `get_figma_skill` uri `skill://figma/figma-design-to-code/SKILL.md`를 먼저 불러와 따른다.
2. `get_design_context`를 호출한다.
   - fileKey: `WsebWkB7wGTU5C0MmyzS1y`
   - skillNames: `resource:figma-design-to-code`
   - clientFrameworks: `flutter`, clientLanguages: `dart`
   - 이전 세션 id는 `fadd2df5-3335-4da6-b55d-69ef71388952`였다. 거부되면 `create_session`으로 새로 만든다.
3. 프레임 id는 [page1-outline.txt](figma-page1/page1-outline.txt)에서 이름으로 찾는다.
   - 결과가 빈약하면 자식 노드를 하나씩 다시 요청한다.
   - 전체 노드 트리가 필요하면 `get_metadata`(0:1)를 쓴다. 매우 크므로 파일로 저장해서 grep한다.
4. 생성된 코드는 React+Tailwind다. 수치만 읽어 Flutter로 옮긴다.

### 지금 단계: 수정만
- 빌드, 브라우저, 스크린샷 비교를 하지 않는다.
- 끝날 때 `flutter analyze`를 한 번 돌려 문제가 없게 만든다(`frontend/`에서).
- 눈으로 비교하지 않은 프레임은 체크리스트에 '수정 완료·미검증'으로 적는다.

### 검증 단계에서 (나중에)
1. 백엔드: `backend/`에서 `docker compose up -d api worker`를 실행한다. 확인: `Invoke-RestMethod http://127.0.0.1:8000/health`.
2. 빌드와 서빙:
   - `flutter build web --no-tree-shake-icons`
   - 두 작업자면 출력 폴더를 나눈다: `-o <절대경로>\frontend\build\web_a`
   - `python scripts\dev_proxy.py --host 127.0.0.1 --port 3000 --api http://127.0.0.1:8000 --web-dir build\web`
3. 내장 브라우저에서 자기 탭을 만든다(`tabs_create`). 그 탭에 `resize_window` 402×874를 적용한다.
   - 로컬 시드 계정: `student1@dalrigi.example` ~ `student4@dalrigi.example`. 비밀번호는 `backend/app/seed.py`의 `DEMO_PASSWORD`.
   - Flutter는 캔버스로 그리므로 스크린샷의 좌표를 보고 클릭한다.
4. 앱 스크린샷과 Figma `get_screenshot`(`maxDimension: 874`)을 받아 비교 도구를 돌린다.
   - `python frontend\docs\figma-page1\compare.py <app.jpg> <figma.png> <out.png>`
   - `python -I`가 아니라 그냥 `python`으로 실행한다. Pillow가 사용자 site-packages에 있다.
5. 출력 이미지를 보고 하나씩 대조한다: 요소 개수와 순서, 문구, 위치·간격(±1px), 색, 폰트, 아이콘, 모서리·그림자, 상태.
   - Figma 프레임의 1px #ECECF1 외곽선은 앱에 그리지 않는다.
   - 동적 데이터 차이는 실패로 보지 않는다.
6. 끝나면 viewport를 `desktop`으로 되돌리고, 자기가 띄운 프록시를 끈다.

---

## 7. 알아 둘 점
- Figma 에셋 URL과 스크린샷 URL은 짧게 살아 있다. 받은 즉시 파일로 저장한다.
- 다운로드한 파일은 새 빈 폴더에 받은 뒤 프로젝트로 복사한다.
- 화면별 진입 경로(앱에서 각 화면까지 가는 방법)는 progress-a §8, progress-b §8에 있다.
- 섹션 15 화면의 진입점은 대부분 앱 전용 버튼이나 시연용 카드로 붙였다(예: 팀 채팅 메뉴의 버튼 3개 → 19-J / 19-R / 19-X). 진입점 목록은 각 progress §5에 있다.
- 인계 시점에 dev proxy(3000·3001·3002)는 모두 꺼져 있다. 백엔드 Docker 컨테이너(api, worker)는 켜져 있을 수 있다.
