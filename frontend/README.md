# PRO Z — Flutter Web 프론트엔드

`../backend`의 FastAPI 백엔드(`http://127.0.0.1:8000`)와 로컬 CSV 데이터셋을 연동하는 **PRO Z** Flutter Web 프론트엔드입니다.

## 빠른 실행 (Windows + Chrome)

### 1. 백엔드 실행 (`backend/` 폴더)
```powershell
Set-Location ..\backend
npx.cmd supabase start
docker compose up -d api worker
Invoke-RestMethod http://127.0.0.1:8000/health
```
`status: ok`가 나오면 준비 완료입니다. 시드 계정이 아직 없다면:
```powershell
docker compose exec api python -m app.seed
```

### 2. 프론트엔드 빌드 및 동일 출처 실행 (권장 — CORS 수정 불필요)
`frontend/` 폴더에서 실행합니다. `scripts/dev_proxy.py`가 `build/web` 정적 파일과 `/v1/*` API를 같은 출처(`http://localhost:3000`)에서 제공합니다.
```powershell
flutter pub get
flutter build web --no-tree-shake-icons
python scripts\dev_proxy.py --host 127.0.0.1 --port 3000 --api http://127.0.0.1:8000 --web-dir build\web
```
> 참고: Windows Smart App Control이 Flutter SDK의 `font-subset.exe` 실행을 차단할 경우 `--no-tree-shake-icons` 옵션을 사용합니다.

Chrome에서 `http://localhost:3000`을 엽니다.

### 3. 개발 모드 (`flutter run -d chrome`)로 실행할 때
백엔드에 별도 CORS 미들웨어를 추가하지 않고 로컬 CORS 프록시(`127.0.0.1:8010`)를 통해 실행할 수 있습니다.
```powershell
# 터미널 1 (frontend 폴더)
python scripts\dev_proxy.py --host 127.0.0.1 --port 8010 --api http://127.0.0.1:8000 --cors-origin http://localhost:3000

# 터미널 2 (frontend 폴더)
flutter run -d chrome --web-hostname=localhost --web-port=3000 --dart-define=API_BASE_URL=http://127.0.0.1:8010
```

## 테스트 및 정적 분석
```powershell
flutter analyze
flutter test
flutter build web
```

## 주요 기능 구성
- **FastAPI API 연동**: 이메일 로그인(`POST /v1/auth/token`), 내 프로필·동의(`GET/PATCH /v1/me`), 학교 인증·증빙 다운로드·검수자 승인/반려, 포트폴리오 경험 CRUD, 자격증·별점·신고, 친구 코드 검색·요청·수락/거절, 매칭 신청·초대·제출·취소·폴링, 매칭 제안 상세·대표 수락/거절, 확정 전/확정 팀 메시지, 확정 팀 목록/상세, 알림함.
- **UI 시연 화면 (로컬 CSV 기반)**: 커뮤니티·팀원 모집 게시판, 공모전·월간 캘린더(`assets/data/contestsCSV.csv`), 회원가입(`assets/data/univs.csv`), 자격증 카탈로그(`assets/data/nationalCerti.csv`).
