# Figma Page 1 섹션 15 — 백엔드 API 현황 (MVP 반영 완료)

갱신: 2026-12-12. 사용자 확정에 따라 아래 **8개 MVP 항목**을 백엔드(`backend/app/`, Alembic `0006_section15_mvp`) + 프런트엔드(`api_models.dart`, `api_client.dart`, 화면)까지 연동 완료했습니다. 나머지 항목은 MVP 범위 외로 프런트엔드 UI 전용 상태로 유지합니다.

## 1. 구현 완료된 MVP 백엔드 API (8개 영역)

| 영역 | 관련 프레임 | Method & Path | 비고 / 확정 정책 |
|---|---|---|---|
| AI 분석 동의 저장·철회 | 16-S25A, 16-S25B | `PATCH /v1/me` (`consent: {policy_version: "ai-analysis-v1", accepted}`), `GET /v1/me`, `POST /v1/me/bio/analyze` | 철회 시 AI 키워드를 매칭 키워드에서 제외하고 `bio/analyze`는 `403 ai_consent_required`, 일반 매칭은 계속 허용 |
| 포트폴리오 링크 | 16-F5 | `GET /v1/me/portfolio-links`, `PUT /v1/me/portfolio-links`, `GET /v1/me` (`portfolio_links`) | `http://` / `https://` 검증, 최대 10개, 중복 제거 |
| 결과물 제출 | 16-F4 | `GET /v1/teams/{team_id}/deliverables`, `POST /v1/teams/{team_id}/deliverables` (multipart), `GET /v1/teams/{team_id}/deliverables/{id}/file` | 팀원 전용 조회/업로드/다운로드, 최대 5MB |
| 평가 기한·현황 | 16-K2 | `GET /v1/teams/{team_id}/evaluations/status`, `POST /v1/teams/{team_id}/ratings` | 팀 종료 시 마감 기한 **+7일** 자동 설정, 마감 후 `409 evaluation_deadline_passed` |
| 팀 합류 승인 | 19-J | `GET /v1/teams/{team_id}/join-requests`, `POST /v1/teams/{team_id}/join-requests`, `POST /v1/teams/{team_id}/join-requests/{id}/responses` | 기존 팀원 전원 수락 시 자동 합류, 1명 거절 시 반려 |
| 팀 초대 | 19-K | `GET /v1/me/team-invites`, `POST /v1/teams/{team_id}/invites`, `POST /v1/team-invites/{id}/responses` | 수락 시 합류 요청(`TeamJoinRequest`) 자동 생성(초대자 자동 수락 처리) |
| 빈자리 재모집 | 19-R | `POST /v1/teams/{team_id}/recruitment`, `GET /v1/teams/{team_id}` (`capacity`, `vacant_roles`, `rematch_status`) | `REMATCH` 시 `rematch_status = "SEARCHING"` 전환 |
| 팀 나가기·종료·해산 | 19-X | `POST /v1/teams/{team_id}/leave`, `POST /v1/teams/{team_id}/complete`, `POST /v1/teams/{team_id}/disband` | 정원 충족 팀 나가기 `409 TEAM_FULL`, 종료 시 7일 평가 기한 설정, 해산 시 `TEAM_DISBANDED` 알림 발송 |

## 2. MVP 범위 외 (프런트엔드 UI 전용 유지)
- 커뮤니티 모집글·지원서 (`14-K`, `14-L`, `14-I`, `16-F3`, `12-A 지원 미승인`)
- 캘린더 일정·공모전 추가 (`15-T1`, `15-T2`, `15-G`, `15-H`)
- 이용 제한 서버 강제 (`05-WD`, `13-X`, `13-BS`, `14-B2`, `15-K6`)
- 자격증 4상태 심사 및 관리자 신고 처리 (`16-G12`, `관리자 · 증빙 처리 선택`, `관리자 · 신고 처리`)
- 클라이언트 전용: `06-N 학교 미선택`, `16-A5 학교 변경 · 재인증 필요`
