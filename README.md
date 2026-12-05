# PRO Z

대학생 팀 프로젝트 매칭 서비스 **PRO Z**의 백엔드(`FastAPI` + `PostgreSQL`/`Supabase`) 및 프론트엔드(`Flutter Web`) 통합 프로젝트입니다.

## 디렉토리 구조

```text
Pro_Z/
├── backend/    # FastAPI API 서버, 매칭 워커, DB 마이그레이션, 테스트
└── frontend/   # Flutter Web 클라이언트, 로컬 CSV 데이터셋, 테스트
```

## 로컬 실행 방법

### 1. 백엔드 (`backend/`)
Docker Desktop 실행 후 `backend/` 디렉토리에서 실행합니다. 자세한 내용은 [backend/README.md](backend/README.md)를 참고하세요.

```powershell
Set-Location backend
supabase start
powershell -ExecutionPolicy Bypass -File .\scripts\configure-local.ps1
docker compose build
docker compose run --rm api alembic upgrade head
docker compose run --rm api python -m app.seed
docker compose up -d api worker
Invoke-RestMethod http://127.0.0.1:8000/health
```

### 2. 프론트엔드 (`frontend/`)
백엔드가 `http://127.0.0.1:8000`에서 실행 중일 때 `frontend/` 디렉토리에서 실행합니다. 자세한 내용은 [frontend/README.md](frontend/README.md)를 참고하세요.

```powershell
Set-Location frontend
flutter pub get
flutter build web --no-tree-shake-icons
python scripts\dev_proxy.py --host 127.0.0.1 --port 3000 --api http://127.0.0.1:8000 --web-dir build\web
```

브라우저에서 `http://localhost:3000`으로 접속합니다.

## 테스트

- **백엔드**: `docker compose exec api python -m pytest -q` (또는 `python -m unittest discover -s tests -p test_matching.py`)
- **프론트엔드**: `frontend/`에서 `flutter analyze` 및 `flutter test`
