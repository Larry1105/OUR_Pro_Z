# Figma Page 1 체크리스트 — 에이전트 B

상태: 통과 (화면 비교로 확인) / 수정 완료·미검증 / 헤더만 수정 / 일부 수정 / 미착수

| frame name | node id | Flutter widget (file:class) | 상태 | note |
|---|---|---|---|---|
| 17 프로젝트 상세 | 45:853 | lib/screens/teams_screen.dart:ProjectMatchingDetailScreen | 수정 완료·미검증 | 매칭 탭바 오버레이(Figma 기준) |
| 17-A 공모전 프로젝트 상세 | 45:3900 | lib/screens/teams_screen.dart:ProjectMatchingDetailScreen (공모전 변형) | 수정 완료·미검증 | '활동 기간' 줄은 데이터 없음으로 생략 |
| 18 프로젝트 매칭 확정 전 연락 | 45:908 | lib/screens/proposal_screen.dart:ProposalScreen (chat) | 수정 완료·미검증 |  |
| 18-A 팀 연락·채팅 목록 | 45:1635 | lib/screens/teams_screen.dart:TeamsScreen | 수정 완료·미검증 | 시드 데이터 차이(팀 11개, 별표 없음); 하단 버튼 +1px 수정 후 재확인 안 함 |
| 18-A2 팀 연락 · 수락 대기 중 · 대학생 서비스 아이 | 325:1012 | lib/screens/teams_screen.dart:TeamsScreen (WAITING 로컬 방 강조 카드) | 수정 완료·미검증 |  |
| 18-A2 팀 연락 · 수락 대기 중 · 앱 서비스 기획자  | 325:982 | lib/screens/teams_screen.dart:TeamsScreen (WAITING 로컬 방 강조 카드) | 수정 완료·미검증 |  |
| 18-A2 팀 연락 · 수락 대기 중 · 이번 학기 사이드  | 325:1042 | lib/screens/teams_screen.dart:TeamsScreen (WAITING 로컬 방 강조 카드) | 수정 완료·미검증 |  |
| 18-B 함께하기 수락 대기 | 45:1647 | lib/screens/proposal_screen.dart:ProposalScreen._infoScreen | 수정 완료·미검증 | 앱 전용 'x / y 파티 수락' 안내 유지 |
| 18-C 참여 거절 완료 | 45:1659 | lib/screens/proposal_screen.dart:ProposalScreen._infoScreen | 수정 완료·미검증 |  |
| 18-D 공모전 확정 전 연락 | 45:3954 | lib/screens/teams_screen.dart:LocalContactScreen (chat) | 수정 완료·미검증 | ⏱ 컬러 이모지 폴백; 하단 여백 수정 후 재확인 안 함 |
| 18-E 공모전 참여 수락 대기 | 45:4041 | lib/screens/teams_screen.dart:LocalContactScreen (waiting) | 통과 | 이전 빌드에서 비교. 하단 '수락 현황 보기'는 기능 없음 → 비활성 |
| 18-T 수락 기한 만료 | 350:934 | lib/screens/proposal_screen.dart:ProposalScreen._expiredScreen | 수정 완료·미검증 | clock_expired.svg |
| 18-V 결원 발생 · 진행 방식 선택 | 350:717 | lib/screens/proposal_screen.dart:VacancyDecisionScreen (step 0) | 수정 완료·미검증 |  |
| 18-V1 결원 · 3명으로 시작 | 350:778 | lib/screens/proposal_screen.dart:VacancyDecisionScreen (step 1) | 수정 완료·미검증 | vacancy_start_team.svg |
| 18-V2 결원 · 추가 인원 받기 | 350:811 | lib/screens/proposal_screen.dart:VacancyDecisionScreen (step 2) | 수정 완료·미검증 | 앱 전용 하단 '팀 채팅 열기' 유지 |
| 18-V3 결원 · 빈 자리 매칭 중 | 350:857 | lib/screens/proposal_screen.dart:VacancyDecisionScreen (step 3) | 수정 완료·미검증 | vacancy_searching.svg |
| 19 매칭 확정 후 연락 | 45:1671 | lib/screens/teams_screen.dart:TeamDetailScreen + lib/widgets/conversation.dart:Conversation | 통과 | 이전 빌드(데이터 차이만) |
| 19-A 팀원 프로필 상세 | 45:1743 | lib/screens/teams_screen.dart:MemberProfileScreen | 수정 완료·미검증 | 데이터에 있는 섹션만 표시 |
| 19-B 신고하기 | 45:1755 | lib/screens/teams_screen.dart:ReportMemberScreen | 수정 완료·미검증 | 앱 전용 '접수 내역' 카드 유지 |
| 19-C 신고 접수 완료 | 45:1767 | lib/screens/teams_screen.dart:ReportCompleteScreen | 수정 완료·미검증 |  |
| 19-D 공모전 팀 채팅 | 45:4061 | lib/screens/teams_screen.dart:TeamDetailScreen | 수정 완료·미검증 |  |
| 19-F 이미지·파일 첨부 | 45:1707 | lib/widgets/conversation.dart:_AttachmentPickerPage | 수정 완료·미검증 |  |
| 19-I 팀 초대 코드 | 45:1719 | lib/screens/teams_screen.dart:TeamChatMenuScreen (invite) | 수정 완료·미검증 | 앱 전용 복사 칩 유지 |
| 19-L 팀원 목록 | 45:1731 | lib/screens/teams_screen.dart:TeamChatMenuScreen (members) | 수정 완료·미검증 | 이전 빌드에서 구조 일치(데이터 차이) |
| 19-M 팀 채팅 메뉴 | 45:1695 | lib/screens/teams_screen.dart:TeamChatMenuScreen | 통과 | 이전 빌드. 이후 QR 점선·섹션15 진입 버튼 3개(앱 전용) 추가, 재확인 안 함 |
| 19-M2 팀 채팅 메뉴 · QR 생성됨 | 272:869 | lib/screens/teams_screen.dart:TeamChatMenuScreen (_QrPainter) | 수정 완료·미검증 | 실제 QR(흰 배경 r8) vs Figma QR 이미지 — 리드가 사용자에게 확인 예정 |
| 19-P 첨부 선택 칸 | 270:686 | lib/widgets/conversation.dart:Conversation (attachment panel) | 수정 완료·미검증 | attach_album/camera/file.svg |
| 19-S 메시지 전송 완료 | 45:1683 | lib/widgets/conversation.dart:Conversation / ChatBubble | 수정 완료·미검증 |  |
| 19-DP 공모전 팀 첨부 선택 칸 | 270:761 | lib/widgets/conversation.dart:Conversation (attachment panel) | 수정 완료·미검증 |  |
| 19-FA 파일 첨부 전송 완료 | 45:3362 | lib/widgets/conversation.dart:ChatBubble (file) | 수정 완료·미검증 |  |
| 19-IA 이미지 첨부 전송 완료 | 45:3472 | lib/widgets/conversation.dart:ChatBubble (image) | 수정 완료·미검증 |  |
| 18-B2 확정 전 연락 · 함께하기 수락 후 | 655:6212 | lib/screens/proposal_screen.dart:ProposalScreen | 수정 완료·미검증 |  |
| 18-E2 공모전 확정 전 연락 · 함께하기 수락 후 | 655:6301 | lib/screens/teams_screen.dart:LocalContactScreen | 수정 완료·미검증 |  |
| 16 마이페이지 | 45:778 | lib/screens/mypage_screen.dart:MyPageScreen | 통과 | 4.8%, 경험치 '/ 100' 유지(사용자 확정); 앱 전용 행 유지 |
| 16-A 프로필·학적 정보 수정 | 45:1551 | lib/screens/mypage_screen.dart:ProfileEditScreen | 통과 | 4.7%, 픽셀 수준 일치 |
| 16-A2 학교·학과 변경 인증 | 324:579 | lib/screens/mypage_screen.dart:SchoolVerificationScreen | 수정 완료·미검증 |  |
| 16-A3 학교·학과 인증 · 첨부 방법 | 324:615 | lib/screens/mypage_screen.dart:SchoolVerificationScreen (첨부 방법) | 수정 완료·미검증 | 중간 picker 단계 제거 |
| 16-A4 학교·학과 인증 · 첨부 완료 | 324:651 | lib/screens/mypage_screen.dart:SchoolVerificationScreen (첨부 완료) | 수정 완료·미검증 |  |
| 16-B 계정 정보 | 45:1563 | lib/screens/mypage_screen.dart:_ProfileAccount | 수정 완료·미검증 |  |
| 16-C 자기소개서・활동 이력 | 45:1575 | lib/screens/mypage_screen.dart:PortfolioScreen | 통과 | 6.4%, 하단 `포트폴리오 링크 ›` 진입 카드 외 픽셀 수준 일치 |
| 16-D 전문 분야 편집 | 45:1587 | lib/screens/mypage_screen.dart:_PrimaryRoleEditor | 수정 완료·미검증 | 역할 목록은 앱 데이터 |
| 16-E 알림·공개 범위 설정 | 45:1599 | lib/screens/mypage_screen.dart:_NotifyPrivacyPage | 수정 완료·미검증 |  |
| 16-F 프로젝트 진행 기록 | 45:1611 | lib/screens/mypage_screen.dart:ProjectProgressScreen | 수정 완료·미검증 | 앱 전용 서버 팀 카드 유지 |
| 16-F2 프로젝트 진행 기록 · 평가 완료 | 280:558 | lib/screens/mypage_screen.dart:ProjectProgressScreen (_progressCard rated) | 수정 완료·미검증 |  |
| 16-H 활동 이력 | 279:539 | lib/screens/mypage_screen.dart:_ActivitiesScreen | 수정 완료·미검증 |  |
| 16-H1 활동 상세 · 캠퍼스 생활 서비스 만들기 | 322:586 | lib/screens/mypage_screen.dart:_ServerActivityDetail / activity detail | 수정 완료·미검증 | 기여 내용·포트폴리오 링크는 데이터 있을 때만 |
| 16-H2 활동 상세 · 대학생 서비스 아이디어 공모전 | 322:632 | lib/screens/mypage_screen.dart:_ServerActivityDetail / activity detail | 수정 완료·미검증 | 기여 내용·포트폴리오 링크는 데이터 있을 때만 |
| 16-H3 활동 상세 · 한양 창업 아이디어 경진대회 서포터즈 | 322:678 | lib/screens/mypage_screen.dart:_ServerActivityDetail / activity detail | 수정 완료·미검증 | 기여 내용·포트폴리오 링크는 데이터 있을 때만 |
| 16-I 활동 이력 추가 | 279:573 | lib/screens/mypage_screen.dart:_ActivityEditor | 수정 완료·미검증 | 앱 전용 입력 필드 유지 |
| 16-J 활동 이력 · 등록 완료 | 279:619 | lib/screens/mypage_screen.dart:_ActivitiesScreen (등록 완료) | 수정 완료·미검증 |  |
| 16-K 팀원 평가 | 280:539 | lib/screens/mypage_screen.dart:TeamEvaluationScreen | 수정 완료·미검증 | ★/☆ 텍스트 별; 앱 전용 '제출 완료' 태그 |
| 16-N 나의 경험치 | 281:594 | lib/screens/mypage_screen.dart:ExperienceScoreScreen | 통과 | 6.4%, 0–100 점수 체계 유지(사용자 확정); 카드·아이콘·범례 일치 |
| 16-P 프로필 공개 범위 | 324:683 | lib/screens/mypage_screen.dart:ProfilePrivacyScreen | 수정 완료·미검증 | Figma 전용 나이/성별/전하고 싶은 말/이메일 → 비활성; 학과·학년·학적 상태는 토글 유지 |
| 16-AI 자기소개서 분석 · 결과 수정 | 405:2697 | lib/screens/mypage_screen.dart:ProfileAnalysisScreen | 통과 | 8.8%, 앱 전용 추출 키워드 블록 외 픽셀 수준 일치 |
| 학교·학과 설정 · 검색 전 | 167:632 | lib/screens/mypage_screen.dart:_SchoolPicker (검색 전) | 수정 완료·미검증 | 바텀시트 → 전체 화면; 앱 전용 검색 결과 목록 |
| 학교·학과 설정 · 선택 완료 | 167:633 | lib/screens/mypage_screen.dart:_SchoolPicker (선택 완료) | 수정 완료·미검증 | 학과 없으면 '—' |
| 16-G 자격증 | 45:1623 | lib/screens/certifications_screen.dart:CertificationsScreen | 수정 완료·미검증 |  |
| 16-G1 자격증 설정 · 검색·선택 | 232:545 | lib/screens/certifications_screen.dart:_CatalogScreen | 수정 완료·미검증 | 앱 전용 '+ 직접 입력'·선택 칩; 체크 상태 모양은 근사치 |
| 16-G2 자격증 검색어 선택 | 232:561 | lib/screens/certifications_screen.dart:_CatalogScreen (G2 시트) | 수정 완료·미검증 |  |
| 16-G3 자격증 직무 분야 선택 | 232:562 | lib/screens/certifications_screen.dart:_CatalogScreen (G3 시트) | 수정 완료·미검증 |  |
| 16-G4 자격증별 취득·증빙 확인 | 252:888 | lib/screens/certifications_screen.dart:_EvidenceEditor (G4) | 수정 완료·미검증 |  |
| 16-G5 개별 자격증 취득·증빙 | 252:902 | lib/screens/certifications_screen.dart:_EvidenceEditor (G5) | 수정 완료·미검증 |  |
| 16-G6 취득연도 선택 · 2010–2026 | 252:916 | lib/screens/certifications_screen.dart:_EvidenceEditor (G6 시트) | 수정 완료·미검증 | 올해 굵게, 선택은 ● |
| 16-G7 증빙 첨부 방법 | 252:917 | lib/screens/certifications_screen.dart:_EvidenceEditor (G7 시트) | 수정 완료·미검증 |  |
| 16-G8 사진 보관함 · 예시 | 252:918 | lib/screens/certifications_screen.dart:_EvidenceEditor (G8 시트) | 수정 완료·미검증 | 카드 라벨 '내 사진 선택' (예시 파일명 대신) |
| 16-G9 촬영하기 · 예시 | 252:919 | lib/screens/certifications_screen.dart:_EvidenceEditor (G9 시트) | 수정 완료·미검증 |  |
| 16-G10 파일 선택 · 예시 | 252:920 | lib/screens/certifications_screen.dart:_EvidenceEditor (G10 시트) | 수정 완료·미검증 | 카드 라벨 '내 파일 선택' |
| 16-G11 자격증 등록 결과 · 승인 상태 | 252:921 | lib/screens/certifications_screen.dart:CertificationsScreen (G11) | 수정 완료·미검증 |  |
| 16-S 설정 | 285:541 | lib/screens/settings_screen.dart:SettingsScreen | 통과 | 2.9%, 픽셀 수준 일치 |
| 16-S1 아이디 | 285:662 | lib/screens/settings_screen.dart:SettingsDetailScreen ('아이디') | 수정 완료·미검증 |  |
| 16-S2 이메일 인증 | 285:691 | lib/screens/settings_screen.dart:SettingsDetailScreen ('이메일 인증') | 수정 완료·미검증 |  |
| 16-S3 비밀번호 변경 | 285:726 | lib/screens/settings_screen.dart:SettingsDetailScreen ('비밀번호 변경') | 수정 완료·미검증 |  |
| 16-S4 이메일 변경 | 285:762 | lib/screens/settings_screen.dart:SettingsDetailScreen ('이메일 변경') | 수정 완료·미검증 | 앱 전용 검증 로직 유지 |
| 16-S5 기기 관리 | 285:800 | lib/screens/settings_screen.dart:SettingsDetailScreen ('기기 관리') | 수정 완료·미검증 |  |
| 16-S6 로그인 기록 | 285:837 | lib/screens/settings_screen.dart:SettingsDetailScreen ('로그인 기록') | 수정 완료·미검증 |  |
| 16-S7 내가 쓴 글 | 285:874 | lib/screens/settings_screen.dart:SettingsDetailScreen ('내가 쓴 글') | 수정 완료·미검증 | 목록은 앱 데이터 |
| 16-S8 내가 쓴 댓글 | 285:907 | lib/screens/settings_screen.dart:SettingsDetailScreen ('내가 쓴 댓글') | 수정 완료·미검증 | 목록은 앱 데이터 |
| 16-S9 스크랩 | 285:940 | lib/screens/settings_screen.dart:SettingsDetailScreen ('스크랩') | 수정 완료·미검증 | 목록은 앱 데이터 |
| 16-S9b 스크랩 · 공모전 | 330:614 | lib/screens/settings_screen.dart:SettingsDetailScreen ('스크랩 (공모전 탭)') | 수정 완료·미검증 |  |
| 16-S10 이용 제한 내역 | 285:973 | lib/screens/settings_screen.dart:SettingsDetailScreen ('이용 제한 내역') | 수정 완료·미검증 |  |
| 16-S11 관심 키워드 설정 | 285:1001 | lib/screens/settings_screen.dart:SettingsDetailScreen ('관심 키워드 설정') | 수정 완료·미검증 | 앱 전용 '추가' pill (Icons.add 대체) |
| 16-S12 커뮤니티 이용규칙 | 285:1039 | lib/screens/settings_screen.dart:SettingsDetailScreen ('커뮤니티 이용규칙') | 수정 완료·미검증 |  |
| 16-S13 기본 게시판 | 285:1076 | lib/screens/settings_screen.dart:SettingsDetailScreen ('기본 게시판') | 수정 완료·미검증 | Figma '공고'는 앱에 없는 게시판 → 비활성; 나머지는 앱 값(지역/캠퍼스/팀원 모집) |
| 16-S14 화면 모드 | 285:1118 | lib/screens/settings_screen.dart:SettingsDetailScreen ('화면 모드') | 수정 완료·미검증 |  |
| 16-S15 알림 설정 | 285:1156 | lib/screens/settings_screen.dart:SettingsDetailScreen ('알림 설정') | 수정 완료·미검증 |  |
| 16-S16 화면 잠금 | 285:1213 | lib/screens/settings_screen.dart:SettingsDetailScreen ('화면 잠금') | 수정 완료·미검증 | Face ID 비활성(이 환경 미지원) |
| 16-S17 캐시 데이터 삭제 | 285:1252 | lib/screens/settings_screen.dart:SettingsDetailScreen ('캐시 데이터 삭제') | 수정 완료·미검증 |  |
| 16-S18 앱 버전 | 285:1284 | lib/screens/settings_screen.dart:SettingsDetailScreen ('앱 버전') | 수정 완료·미검증 |  |
| 16-S19 자주 묻는 질문 | 285:1316 | lib/screens/settings_screen.dart:SettingsDetailScreen ('자주 묻는 질문') | 수정 완료·미검증 | ExpansionTile → 정적 Q. 카드 |
| 16-S20 공지사항 | 285:1350 | lib/screens/settings_screen.dart:SettingsDetailScreen ('공지사항') | 수정 완료·미검증 | Figma 공지 2개 + 앱 공지 1개, 팀플링 → PRO Z |
| 16-S21 서비스 이용약관 | 285:1387 | lib/screens/settings_screen.dart:SettingsDetailScreen ('서비스 이용약관') | 수정 완료·미검증 | 팀플링 → PRO Z |
| 16-S22 개인정보 처리방침 | 285:1422 | lib/screens/settings_screen.dart:SettingsDetailScreen ('개인정보 처리방침') | 수정 완료·미검증 |  |
| 16-S23 청소년 보호정책 | 285:1457 | lib/screens/settings_screen.dart:SettingsDetailScreen ('청소년 보호정책') | 수정 완료·미검증 |  |
| 16-S24 오픈소스 라이선스 | 285:1489 | lib/screens/settings_screen.dart:SettingsDetailScreen ('오픈소스 라이선스') | 수정 완료·미검증 | Figma 목록(React Native 등) 대신 실제 사용 라이브러리 유지 |
| 16-S25 동의 설정 | 285:1530 | lib/screens/settings_screen.dart:SettingsDetailScreen ('동의 설정') | 수정 완료·미검증 |  |
| 16-S26 회원 탈퇴 | 285:1577 | lib/screens/settings_screen.dart:SettingsDetailScreen ('회원 탈퇴') | 수정 완료·미검증 | CheckboxListTile → ☑/☐ 텍스트 행 |
| 16-S27 로그아웃 | 285:1624 | lib/screens/settings_screen.dart:SettingsDetailScreen ('로그아웃') | 수정 완료·미검증 | 모달 대화상자 모양을 페이지 안에 그림 |
| 관리자 · 개별 증빙 심사 | 252:949 | lib/screens/certifications_screen.dart:AdminCertDetailScreen | 통과 | 6.5%, 앱 전용 `반려` 버튼·신청자 행 외 레이아웃 일치 |
| 관리자 · 자격증 심사 목록 | 252:935 | lib/screens/certifications_screen.dart:AdminCertReviewScreen | 통과 | 4.5%, 뒤로가기 유지(사용자 확정)·시드 2건 데이터 차이 |
| (앱 전용) 친구 관리 | — | lib/screens/friends_screen.dart:FriendsScreen | 수정 완료·미검증 | 재스타일만 |
| (앱 전용) 받은 파티 초대 | — | lib/screens/invites_screen.dart:InvitesScreen | 수정 완료·미검증 | 재스타일 + 섹션15 19-K 진입 카드(앱 전용) |
| 19-T 팀 확정 완료 | 650:6780 | lib/screens/teams_screen.dart:TeamConfirmedScreen | 수정 완료·미검증 | 진입: 제안 화면 '확정된 팀 채팅 열기' |
| 19-J 새 멤버 합류 승인 | 650:6836 | lib/screens/teams_screen.dart:_TeamJoinRequestScreen | 통과 | 3.5%, 픽셀 수준 일치(팀원 4명 시드 데이터) |
| 19-K 팀 초대 수락 | 650:6890 | lib/screens/invites_screen.dart:_TeamInviteScreen | 수정 완료·미검증 | 진입: 받은 파티 초대 화면의 시연 팀 초대 카드 |
| 19-R 빈자리 재모집 | 650:6928 | lib/screens/teams_screen.dart:_TeamRecruitScreen | 통과 | 8.8%, 선택 전 `다음` 비활성 상태 외 레이아웃 일치 |
| 19-X 팀 나가기·해산·종료 | 650:6977 | lib/screens/teams_screen.dart:_TeamManageScreen | 통과 | 3.1%, 픽셀 수준 일치 |
| 16-A5 학교 변경 · 재인증 필요 | 650:6169 | lib/screens/mypage_screen.dart:ProfileEditScreen (_showSchoolReverifySheet) | 통과 | 7.8%, 학교 필드 탭 시 16-A 위 즉시 표시되도록 수정 후 재검증 |
| 관리자 · 학교 인증 심사 | 650:6208 | lib/screens/mypage_screen.dart:_AdminSchoolVerificationDetailScreen | 수정 완료·미검증 | 진입: AdminVerificationScreen 카드 탭(DB 대기 신청 0건으로 상세 캡처 보류; Figma 스크린샷 코드 대조 완료) |
| 16-F3 프로젝트 현황 · 미승인 | 650:6653 | lib/screens/mypage_screen.dart:ProjectProgressScreen (_applicationStatusCard) | 수정 완료·미검증 | '지원한 프로젝트' 섹션('진행 중' 위) |
| 16-F4 결과물 제출 | 650:7020 | lib/screens/mypage_screen.dart:_DeliverableSubmitScreen | 통과 | 4.4%, 픽셀 수준 일치 |
| 16-F5 포트폴리오 링크 입력 | 650:7066 | lib/screens/mypage_screen.dart:_PortfolioLinksScreen | 통과 | 3.2%, 픽셀 수준 일치 |
| 16-K2 평가 기한 · 미제출 | 650:7109 | lib/screens/mypage_screen.dart:_EvaluationDeadlineScreen | 수정 완료·미검증 | Figma 스크린샷 대조 후 제목 `팀원 평가`·`D-3` 세로 배치·카드 순서 수정 완료 |
| 16-G12 자격증 심사 결과 · 반려·보완·철회 | 650:7164 | lib/screens/certifications_screen.dart:_CertReviewResultScreen | 수정 완료·미검증 | 진입: 자격증 상세 '심사 결과 보기'; 보완/철회는 로컬 Expando 저장 |
| 관리자 · 개별 증빙 심사 · 처리 선택 | 650:7219 | lib/screens/certifications_screen.dart:_AdminCertDecisionScreen | 통과 | 3.7%, 픽셀 수준 일치 |
| 16-S25A AI 분석 동의 상세 | 650:7266 | lib/screens/settings_screen.dart:_AiConsentScreen | 통과 | 4.0%, `동의함` 태그 세로 배치 수정 후 재검증 |
| 16-S25B AI 동의 철회·재동의 | 650:7312 | lib/screens/settings_screen.dart:_AiConsentScreen | 통과 | 3.2%, `철회함` 태그 세로 배치 수정 후 재검증 |
| 관리자 · 신고 처리 | 650:7351 | lib/screens/mypage_screen.dart:_AdminReportResolutionScreen | 통과 | 4.2%, `처리 대기` 태그 세로 배치 수정 후 재검증 |
