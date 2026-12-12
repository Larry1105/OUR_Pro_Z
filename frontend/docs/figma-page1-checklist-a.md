# Figma Page 1 체크리스트 — 에이전트 A

비교 방법: `build/web_a`를 402×874로 띄워 캡처한 화면과 Figma `get_screenshot`을 `compare.py`로 비교함.
Figma 프레임에는 1px `#ECECF1` 외곽선이 있어서 앱 화면이 전체적으로 약 1px 위에 그려짐. 하단에 붙는 요소는 앱 캔버스(874)와 Figma 내부 높이(872) 차이 때문에 약 1px 아래에 있음.
상태: 통과(시각 검증) / 수정 완료·미검증 / 일부 수정(남은 것 기재) / 미착수. 사용자 지침 변경 후 빌드·스크린샷 비교 없이 수정한 프레임은 "수정 완료·미검증".

| frame name | Page 1 node id | Flutter widget (file:class) | 결과 | note |
| 00 시작 | 45:2 | start_screen.dart:StartScreen | 통과 | changed 4.4%, 안티앨리어싱·외곽선 1px만 다름 |
| 00-A Apple 인증 | 45:1203 | start_screen.dart:SocialAuthDemoScreen | 수정 완료·미검증 | 00-K와 같은 레이아웃 |
| 00-G Google 인증 | 45:1191 | start_screen.dart:SocialAuthDemoScreen | 수정 완료·미검증 |  |
| 00-K 카카오 인증 | 45:1179 | start_screen.dart:SocialAuthDemoScreen | 수정 완료·미검증 |  |
| 01 로그인 · 이메일 | 45:29 | login_screen.dart:LoginScreen | 통과 | 2.8% |
| 01-A 이메일 찾기 | 45:1215 | login_screen.dart:_RecoveryScreen | 수정 완료·미검증 | 02-A와 같은 레이아웃 |
| 01-E 이메일 입력 오류 | 45:1227 | login_screen.dart:LoginScreen | 수정 완료·미검증 |  |
| 02 로그인 · 비밀번호 | 45:52 | login_screen.dart:LoginScreen | 통과 | 3.3%; 비밀번호 보기 눈 아이콘은 앱에만 있음(유지) |
| 02-A 비밀번호 재설정 | 45:1239 | login_screen.dart:_RecoveryScreen | 통과 | 2.4% |
| 02-B 재설정 안내 | 45:1251 | login_screen.dart:_RecoveryScreen | 수정 완료·미검증 |  |
| 02-E 비밀번호 오류 | 45:1263 | login_screen.dart:LoginScreen | 통과 | 검증 당시 '✕'가 두부(□)로 보였음 → 이후 lead가 전역 글꼴 대체로 해결 |
| 03 회원가입 · 이메일 | 45:80 | signup_demo_screen.dart:SignupDemoScreen | 통과 | 2.3% |
| 04 회원가입 · 비밀번호 | 45:112 | signup_demo_screen.dart:SignupDemoScreen | 통과 | 3.8%, ✓/○는 입력에 따라 바뀜 |
| 05 학교 인증 | 45:146 | signup_demo_screen.dart:SignupDemoScreen | 통과 | 눈으로 확인 |
| 05-B 사진 촬영 첨부 완료 | 45:1287 | signup_demo_screen.dart:_attachedFields | 통과 | 2.0% |
| 05-C 파일 선택 첨부 완료 | 45:3317 | signup_demo_screen.dart:_attachedFields | 수정 완료·미검증 |  |
| 05-D 사진 선택 방법 | 239:253 | signup_demo_screen.dart:_pickEvidence | 통과 | 눈으로 확인, 시트 위치 차이 ≤2px |
| 05-E 사진 보관함 첨부 완료 | 254:540 | signup_demo_screen.dart:_attachedFields | 수정 완료·미검증 |  |
| 05-R 학교 인증 반려 | 350:971 | signup_demo_screen.dart:_rejectionFields | 수정 완료·미검증 | 앱에서 `_rejection`을 true로 만드는 곳이 없어 진입 불가(기존과 같음) |
| 06 소속 학교 · 선택됨 · 한양대학교 | 288:541 | signup_demo_screen.dart:_searchResultCard | 통과 | 4.4% |
| 06 소속 학교 · 선택됨 · 한양대학교(ERICA) | 288:582 | signup_demo_screen.dart:_searchResultCard | 수정 완료·미검증 | 같은 코드 |
| 06 소속 학교 | 45:180 | signup_demo_screen.dart:_schoolFields | 통과 | 3.5% |
| 06-A 학과 검색 · 선택됨 · 컴퓨터소프트웨어학부 | 288:631 | signup_demo_screen.dart:_departmentFields | 수정 완료·미검증 |  |
| 06-A 학과 검색 | 45:1311 | signup_demo_screen.dart:_departmentFields | 일부 수정 | Figma는 '서울 캠퍼스', 앱 데이터는 campus가 비어 있어 '서울특별시 성동구'로 표시. 본문이 약 1px 위 |
| 06-A2 학과 검색 · ERICA · 선택됨 · 컴퓨터학부 | 288:663 | signup_demo_screen.dart:_departmentFields | 수정 완료·미검증 |  |
| 06-A2 학과 검색 · ERICA | 45:3339 | signup_demo_screen.dart:_departmentFields | 수정 완료·미검증 | '제공 목록 기준 · 과거 명칭…' 안내는 campus가 있을 때만 표시 |
| 06-E 학교 검색 결과 없음 | 45:1299 | signup_demo_screen.dart:_schoolEmptyFields | 수정 완료·미검증 |  |
| 06-S 학교 선택 · ERICA | 45:3156 | signup_demo_screen.dart:_schoolFields | 수정 완료·미검증 | 같은 코드 |
| 06-AE 학과 검색 결과 없음 | 45:1323 | signup_demo_screen.dart:_departmentEmptyFields | 수정 완료·미검증 |  |
| 07 학년 | 45:220 | signup_demo_screen.dart:_options | 수정 완료·미검증 | 행 높이가 47→49로 수정됨(stroke 포함). 수정 후에는 다시 빌드하지 않아 미검증 |
| 08 학적 상태 | 45:266 | signup_demo_screen.dart:_options | 일부 수정 | 앱에만 있는 '졸업' 옵션 유지(규칙 7) |
| 09 전문 분야 | 45:309 | signup_demo_screen.dart:_roleFields | 통과 | 아래 역할 카테고리 목록은 앱에만 있음 |
| 10 닉네임 | 45:355 | signup_demo_screen.dart:_nicknameFields | 통과 | 3.2% |
| 10-E 사용할 수 없는 닉네임 | 45:1335 | signup_demo_screen.dart:_nicknameTakenFields | 수정 완료·미검증 | 서버 `nickname_unavailable` 응답일 때만 표시 |
| 11 동의 및 시작 | 45:389 | signup_demo_screen.dart:_consentFields | 통과 | 4.3% |
| 11-A 서비스 이용약관 | 45:1347 | signup_demo_screen.dart:_openTerms | 통과 | 5.7%, 1px 밀림만 있음 |
| 11-B 개인정보 수집·이용 | 239:219 | signup_demo_screen.dart:_openTerms | 일부 수정 | '…가입할 수 없어요.'가 앱에서 '요.'로 한 줄 더 넘어감(글꼴 폭 차이) |
| 11-C 매칭·프로젝트 알림 | 45:1371 | signup_demo_screen.dart:_openTerms | 통과 |  |
| T-01 홈 · 위치 안내 | 96:255 | onboarding_screen.dart:_OnboardingScreenState | 수정 완료·미검증 | 강조 영역 좌표는 Figma 프레임 값(−62+상단 inset)을 씀; 스크림 아래 미리보기 배경은 근사치 |
| T-02 매칭 조건 · 위치 안내 | 96:327 | onboarding_screen.dart:_target | 수정 완료·미검증 |  |
| T-03 매칭 대기 · 위치 안내 | 96:734 | onboarding_screen.dart:_target | 수정 완료·미검증 |  |
| T-04 매칭 확정 · 위치 안내 | 96:799 | onboarding_screen.dart:_target | 수정 완료·미검증 |  |
| T-05 모집글 지원 · 위치 안내 | 96:450 | onboarding_screen.dart:_target | 수정 완료·미검증 |  |
| T-06 공모전 안내 · 위치 안내 | 96:516 | onboarding_screen.dart:_target | 수정 완료·미검증 |  |
| T-08 자격증 등록 · 위치 안내 | 130:337 | onboarding_screen.dart:_target | 수정 완료·미검증 |  |
| T-09 자기소개서 · 위치 안내 | 96:659 | onboarding_screen.dart:_target | 수정 완료·미검증 |  |
| T-S 자기소개 작성 안내 | 45:1455 | onboarding_screen.dart:_invitation | 수정 완료·미검증 | 앱에만 있는 점수 pill·'프로젝트 경험 먼저 등록하기' 유지 |
| 12 홈 | 45:432 | home_screen.dart:HomeScreen | 수정 완료·미검증 | '새 메시지 N개'는 데이터가 없어 생략 |
| 12-A 매칭 알림 | 161:476 | notifications_screen.dart:_Filter | 수정 완료·미검증 |  |
| 12-A 알림 | 138:337 | notifications_screen.dart:NotificationsScreen | 통과 | 7.2%, 카드·아이콘·배지·미읽음 점·플로팅 탭바 일치 |
| 12-A 커뮤니티 알림 | 161:546 | notifications_screen.dart:_Filter | 수정 완료·미검증 |  |
| 12-B 프로젝트 아이디어 추천 | 289:541 | home_screen.dart:ProjectIdeasScreen | 수정 완료·미검증 |  |
| 12-C 추천 프로젝트 상세 | 289:597 | home_screen.dart:ProjectIdeaDetailScreen | 수정 완료·미검증 |  |
| 12-S 홈 · 자기소개 미작성 | 45:3196 | home_screen.dart:HomeScreen | 통과 | 7.1%, 앱 전용 자기소개 작성 배너 제외 레이아웃 일치 |
| 13 매칭 | 45:497 | matching_screen.dart:_MatchingScreenState | 통과 | 7.9%, 앱 전용 개인 점수·필요한 역할 추가 유지; 버튼 하단 고정 |
| 13-A 매칭 요청 완료 | 45:1467 | matching_screen.dart:_buildStatusScaffold | 수정 완료·미검증 | 로켓 110×102, 헤더 뒤로가기만 |
| 13-B 자기소개가 필요해요 | 45:1479 | matching_screen.dart:showBioRequiredSheet | 수정 완료·미검증 | 섹션 15의 13-BS 시트로 대체됨 |
| 13-N 매칭 후보 없음 | 350:894 | matching_screen.dart:_buildStatusScaffold | 통과 | 14.7%, 앱 전용 개발용·대기 취소·탭바 및 후보 숫자 문구(API 미제공) 제외 레이아웃 일치 |
| 13-P 추천 프로젝트로 매칭 | 289:646 | matching_screen.dart:_MatchingScreenState | 수정 완료·미검증 | `get_design_context` 대조 완료(13과 동일 폼 + 헤더 서브타이틀) |
| 13-S 매칭 · 자기소개 미작성 | 45:3255 | matching_screen.dart:_MatchingScreenState | 수정 완료·미검증 | 13과 동일 폼 + 섹션 15 13-BS 시트 적용 |
| 다른 대학 검색 | 161:1629 | matching_screen.dart:_ConditionPicker | 통과 | 7.9%, 하단 `선택 완료` 고정 수정 후 재검증 |
| 다른 전공 검색 | 161:1651 | matching_screen.dart:_ConditionPicker | 수정 완료·미검증 | 161:1629와 동일 템플릿 |
| 대한민국 지역 선택 | 161:1060 | matching_screen.dart:_RegionGridPicker | 통과 | 5.0%, 하단 `적용하기` 고정·Figma 지역 순서 수정 후 재검증 |
| 역할 선택 · 개발 및 기술 | 167:284 | matching_screen.dart:_RolePicker | 통과 | 14.0%, 하단 `선택 완료` 고정 수정 후 재검증(초기 탭 `총괄 및 운영`) |
| 역할 선택 · 경영 및 경제 | 241:366 | matching_screen.dart:_RolePicker | 수정 완료·미검증 | 167:284와 동일 템플릿 |
| 역할 선택 · 공학 및 제작 | 241:255 | matching_screen.dart:_RolePicker | 수정 완료·미검증 | 167:284와 동일 템플릿 |
| 역할 선택 · 기획 및 분석 | 167:282 | matching_screen.dart:_RolePicker | 수정 완료·미검증 | 167:284와 동일 템플릿 |
| 역할 선택 · 디자인 및 시각 | 167:283 | matching_screen.dart:_RolePicker | 수정 완료·미검증 | 167:284와 동일 템플릿 |
| 역할 선택 · 연구 및 학술 | 241:218 | matching_screen.dart:_RolePicker | 수정 완료·미검증 | 167:284와 동일 템플릿 |
| 역할 선택 · 영상 및 미디어 | 167:285 | matching_screen.dart:_RolePicker | 수정 완료·미검증 | 167:284와 동일 템플릿 |
| 역할 선택 · 예술 및 공연 | 241:292 | matching_screen.dart:_RolePicker | 수정 완료·미검증 | 167:284와 동일 템플릿 |
| 역할 선택 · 인문 및 사회 | 241:329 | matching_screen.dart:_RolePicker | 수정 완료·미검증 | 167:284와 동일 템플릿 |
| 역할 선택 · 자연 및 보건 | 241:403 | matching_screen.dart:_RolePicker | 수정 완료·미검증 | 167:284와 동일 템플릿 |
| 역할 선택 · 총괄 및 운영 | 167:281 | matching_screen.dart:_RolePicker | 수정 완료·미검증 | 167:284와 동일 템플릿 |
| 인원 범위 선택하기 | 161:1662 | matching_screen.dart:_ConditionPicker | 수정 완료·미검증 | 161:1662 대조 완료 |
| 필요한 역할 선택 · 11개 분류 | 339:677 | matching_screen.dart:_RolePicker | 수정 완료·미검증 | 선택 카드 #F4F0FF + 1.5px #6C4DC4, r6, 하단 #6C4DC4 r14 |
| 필요한 역할 선택 · 전체 20개 | 161:1618 | matching_screen.dart:_RolePicker | 수정 완료·미검증 | 339:677과 동일 코드 |
| 학년 선택 | 161:1640 | matching_screen.dart:_ConditionPicker | 수정 완료·미검증 | 161:1629와 동일 템플릿 |
| 14 지역 커뮤니티 | 161:1242 | community_screen.dart:CommunityScreen | 수정 완료·미검증 |  |
| 14 캠퍼스 커뮤니티 | 161:1307 | community_screen.dart:CommunityScreen | 수정 완료·미검증 | `get_design_context` 대조 완료 |
| 14 커뮤니티 | 45:573 | community_screen.dart:CommunityScreen | 통과 | 16.0%, 동적 게시글 수·상단 헤더 미세 오프셋 외 레이아웃 일치 |
| 14-A 팀원 모집 글쓰기 | 45:1491 | community_screen.dart:_PostEditor | 일부 수정 | 공용 FigmaSubPageHeader 제목은 27pt, Figma는 24pt(공용 위젯이라 수정 안 함) |
| 14-B 게시글 상세 | 45:1503 | community_screen.dart:ProjectDetailDemoScreen | 수정 완료·미검증 | 스크랩 버튼·댓글은 앱에만 있음(유지) |
| 14-C 공모전 모집글 상세 | 45:4017 | community_screen.dart:ProjectDetailDemoScreen | 수정 완료·미검증 | 14-B/14-D와 동일 코드 |
| 14-D 사이드 프로젝트 글 상세 | 45:4125 | community_screen.dart:ProjectDetailDemoScreen | 수정 완료·미검증 | 같은 코드 |
| 14-E 모집글 게시 완료 · 선택 조건 반영 | 161:2075 | community_screen.dart | 수정 완료·미검증 | `get_design_context` 대조 완료 |
| 14-F 참여 지원서 작성 · 공모전 디자이너 | 388:808 | community_screen.dart:ApplyPostScreen | 수정 완료·미검증 | 첨부 아이콘은 Figma attach_file.svg(앱에만 있는 버튼) |
| 14-F 참여 지원서 작성 · 사이드 프로젝트 | 388:850 | community_screen.dart:ApplyPostScreen | 수정 완료·미검증 | 첨부 아이콘은 Figma attach_file.svg(앱에만 있는 버튼) |
| 14-F 참여 지원서 작성 · 앱 서비스 기획자 | 388:766 | community_screen.dart:ApplyPostScreen | 수정 완료·미검증 | 첨부 아이콘은 Figma attach_file.svg(앱에만 있는 버튼) |
| 14-G 받은 지원서 | 405:2803 | community_screen.dart:ReceivedApplicationsScreen | 통과 | 8.1%, 카드 r8·적합도 배지(#E3F7F2/#12876F, #F1F1F5/#5F6372) 일치 |
| 14-H 받은 지원서 상세 · 캠퍼스러너 | 405:2770 | community_screen.dart:ApplicationDetailScreen | 수정 완료·미검증 | 거절 버튼: 흰 배경, #6C4DC4 테두리, #5A3EAE 글자 |
| 게시판 정렬 | 161:1190 | community_screen.dart:_FigmaOptionPickerScreen | 수정 완료·미검증 |  |
| 관련 분야 설정 | 161:1207 | community_screen.dart:_FigmaOptionPickerScreen | 수정 완료·미검증 |  |
| 캠퍼스 전공 분야 선택 | 161:1143 | community_screen.dart:_FigmaOptionPickerScreen | 수정 완료·미검증 |  |
| 15 캘린더 | 45:638 | calendar_screen.dart:CalendarScreen | 통과 | 3.2%, 하단 앱 전용 링크 외 픽셀 수준 일치 |
| 15 필터 · 사진 첨부 선택 | 187:742 | calendar_screen.dart:_ContestFilterEditor | 일부 수정 | Figma에 선택된 칩이 없어 p1 선택 칩 색을 씀; ✓ Material 아이콘 제거 |
| 15 필터 드롭다운 · 공모분야 | 124:337 | calendar_screen.dart:_ContestFilterEditor | 일부 수정 | Figma에 선택된 칩이 없어 p1 선택 칩 색을 씀; ✓ Material 아이콘 제거 |
| 15 필터 드롭다운 · 수상혜택 | 187:260 | calendar_screen.dart:_ContestFilterEditor | 일부 수정 | Figma에 선택된 칩이 없어 p1 선택 칩 색을 씀; ✓ Material 아이콘 제거 |
| 15 필터 드롭다운 · 시상규모 | 45:1515 | calendar_screen.dart:_ContestFilterEditor | 일부 수정 | Figma에 선택된 칩이 없어 p1 선택 칩 색을 씀; ✓ Material 아이콘 제거 |
| 15 필터 드롭다운 · 응모대상 | 187:261 | calendar_screen.dart:_ContestFilterEditor | 일부 수정 | Figma에 선택된 칩이 없어 p1 선택 칩 색을 씀; ✓ Material 아이콘 제거 |
| 15 필터 드롭다운 · 주최기관 | 187:262 | calendar_screen.dart:_ContestFilterEditor | 일부 수정 | Figma에 선택된 칩이 없어 p1 선택 칩 색을 씀; ✓ Material 아이콘 제거 |
| 15-B 날짜 선택 · 11월 26일 | 187:1814 | calendar_screen.dart:CalendarScreen | 수정 완료·미검증 | 15-B 대표(45:1527) 대조 반영: 카드 r8, 좌측 바 4×26 |
| 15-B 날짜 선택 · 11월 29일 | 187:1972 | calendar_screen.dart:CalendarScreen | 수정 완료·미검증 | 45:1527과 동일 코드 |
| 15-B 날짜 선택 · 공모전 3개 | 45:1527 | calendar_screen.dart:CalendarScreen | 통과 | 6.7%, 동적 공모전 33개 외 카드·좌측 바·그리드 일치 |
| 15-C 공모전 독립 추가 | 187:728 | calendar_screen.dart:_addContest | 통과 | 시트·그래버·문구·버튼 일치(배경 딤 뒤 화면 차이만 존재) |
| 15-C 공모전 추가 완료 | 203:216 | calendar_screen.dart:_addContest | 수정 완료·미검증 | 딤 #00000047, r32+그래버, #6C4DC4 r14 h50 |
| 15-F 공모전 일정 필터 적용 | 45:3761 | calendar_screen.dart:CalendarScreen | 수정 완료·미검증 |  |
| 15-K1 공모전 상세 · 대학생 서비스 아이디어 공모전 | 325:579 | calendar_screen.dart:ContestDetailScreen | 통과 | 5.5%, 상세 표 수평 구분선·좌측 정렬 수정 후 재검증 |
| 15-K2 공모전 상세 · 캠퍼스 디자인 공모전 | 325:643 | calendar_screen.dart:ContestDetailScreen | 수정 완료·미검증 | 15-K1과 동일 템플릿(공모전 고유색 태그) |
| 15-K3 공모전 상세 · 청년 영상 공모전 | 325:707 | calendar_screen.dart:ContestDetailScreen | 수정 완료·미검증 | 15-K1과 동일 템플릿 |
| 15-K4 공모전 상세 · 한양 창업 아이디어 경진대회 | 325:771 | calendar_screen.dart:ContestDetailScreen | 수정 완료·미검증 | 15-K1과 동일 템플릿 |
| 15-K5 공모전 상세 · 지역 문제 해결 리빙랩 공모전 | 325:835 | calendar_screen.dart:ContestDetailScreen | 수정 완료·미검증 | 15-K1과 동일 템플릿 |
| 15-L 공모전 필터 결과 | 325:899 | calendar_screen.dart:_FilterResults | 통과 | 7.0%, 카드·색상 일치(0개 필터 적용 캡처) |
| 13-X 매칭 조건 미작성 | 650:5726 | matching_screen.dart:_match | 수정 완료·미검증 | `get_design_context` 재대조 완료(r26.5 버튼, #5F6372 본문 일치) |
| 13-BS 매칭하기 · 자기소개 제한 | 650:5789 | matching_screen.dart:showBioRequiredSheet | 통과 | 7.9%, 시트·그래버·문구·버튼 픽셀 수준 일치 |
| 14-B2 구인글 지원 · 자기소개 제한 | 650:5857 | matching_screen.dart:ensureBioForAction | 수정 완료·미검증 | 참여 문의하기에서 |
| 15-K6 공모전 매칭 · 자기소개 제한 | 650:5890 | matching_screen.dart:ensureBioForAction | 수정 완료·미검증 | 공모전 상세 '프로젝트 참여하기'에서 |
| 05-W 학교 인증 심사 중 | 650:5953 | signup_demo_screen.dart:SchoolReviewPendingScreen | 수정 완료·미검증 | `get_design_context` 재대조 반영: 빨간 카드 #FDECEC, p14 |
| 05-WD 승인 전 이용 제한 | 650:5993 | matching_screen.dart:ensureSchoolApproved | 수정 완료·미검증 | `get_design_context` 재대조 반영: 본문 2줄 #191A23, 버튼 r14 |
| 06-N 학교 미선택 | 650:6120 | signup_demo_screen.dart:_next | 수정 완료·미검증 | `get_design_context` 재대조 반영: 본문 #191A23, 버튼 r14 |
| 14-I 지원 철회 | 650:6477 | community_screen.dart:ProjectDetailDemoScreen | 수정 완료·미검증 | `get_design_context` 재대조 반영: 부제 16pt bold, 본문 #191A23 |
| 12-A 알림 · 지원 미승인 | 650:6527 | notifications_screen.dart:NotificationsScreen | 수정 완료·미검증 | 보낸 지원서가 REJECTED일 때 카드 1개 |
| 14-K 모집글 수정·마감 | 650:6694 | community_screen.dart:ManagePostScreen | 통과 | 4.3%, 픽셀 수준 일치 |
| 14-L 모집 정원 마감 | 650:6742 | community_screen.dart:ClosedPostScreen | 수정 완료·미검증 | `get_design_context` 재대조 완료(칩·카드 수치 일치) |
| 15-T1 할 일 추가 | 650:7399 | calendar_screen.dart:_EventEditor | 통과 | 9.5%, 앱 전용 공개 범위·할 일 여부 pill 제외 레이아웃 일치 |
| 15-T2 할 일 수정·삭제 | 650:7442 | calendar_screen.dart:_EventEditor | 수정 완료·미검증 | 완료 상태 글자 '✓'는 Figma에 없음 |
| 15-G 일정 수정·삭제 | 650:7489 | calendar_screen.dart:_contestEventSheet | 수정 완료·미검증 | 추가한 공모전 일정 카드를 누르면 열림 |
| 15-H 이미 추가된 일정 | 650:7646 | calendar_screen.dart:_addContest | 수정 완료·미검증 | 이미 추가된 공모전을 다시 추가할 때 |
