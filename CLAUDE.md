# CLAUDE.md

Behavioral guidelines to reduce common LLM coding mistakes, followed by PRO Z project-specific notes.
Guidelines adapted from https://github.com/multica-ai/andrej-karpathy-skills.

**Tradeoff:** These guidelines bias toward caution over speed. For trivial tasks, use judgment.

## 1. Think Before Coding

**Don't assume. Don't hide confusion. Surface tradeoffs.**

Before implementing:
- State your assumptions explicitly. If uncertain, ask.
- If multiple interpretations exist, present them - don't pick silently.
- If a simpler approach exists, say so. Push back when warranted.
- If something is unclear, stop. Name what's confusing. Ask.

## 2. Simplicity First

**Minimum code that solves the problem. Nothing speculative.**

- No features beyond what was asked.
- No abstractions for single-use code.
- No "flexibility" or "configurability" that wasn't requested.
- No error handling for impossible scenarios.
- If you write 200 lines and it could be 50, rewrite it.

Ask yourself: "Would a senior engineer say this is overcomplicated?" If yes, simplify.

## 3. Surgical Changes

**Touch only what you must. Clean up only your own mess.**

When editing existing code:
- Don't "improve" adjacent code, comments, or formatting.
- Don't refactor things that aren't broken.
- Match existing style, even if you'd do it differently.
- If you notice unrelated dead code, mention it - don't delete it.

When your changes create orphans:
- Remove imports/variables/functions that YOUR changes made unused.
- Don't remove pre-existing dead code unless asked.

The test: Every changed line should trace directly to the user's request.

## 4. Goal-Driven Execution

**Define success criteria. Loop until verified.**

Transform tasks into verifiable goals:
- "Add validation" → "Write tests for invalid inputs, then make them pass"
- "Fix the bug" → "Write a test that reproduces it, then make it pass"
- "Refactor X" → "Ensure tests pass before and after"

For multi-step tasks, state a brief plan:
```
1. [Step] → verify: [check]
2. [Step] → verify: [check]
3. [Step] → verify: [check]
```

Strong success criteria let you loop independently. Weak criteria ("make it work") require constant clarification.

---

## Project: PRO Z

대학생 프로젝트 팀 매칭 서비스. 사용자와 대화할 때는 한국어로 답한다.

### Structure
- `backend/` — FastAPI API 서버 + 매칭 워커, PostgreSQL(Supabase local), Alembic 마이그레이션(`migrations/`), pytest 테스트(`tests/`). Docker Compose(`compose.yaml`)로 `api`, `worker` 실행.
- `frontend/` — Flutter Web 클라이언트. `lib/screens/`(화면), `lib/widgets/`(공용 위젯), `lib/services/api_client.dart`(백엔드 호출), `lib/state/`(앱 상태), `lib/theme/app_theme.dart`(테마), `assets/data/*.csv`(로컬 데이터셋).

### Run (Windows / PowerShell)
Backend (`backend/`, Docker Desktop 필요):
```powershell
supabase start
docker compose up -d api worker
Invoke-RestMethod http://127.0.0.1:8000/health
```
스키마 변경 시: `docker compose run --rm api alembic upgrade head`

Frontend (`frontend/`, 백엔드가 :8000에서 실행 중일 때):
```powershell
flutter build web --no-tree-shake-icons
python scripts\dev_proxy.py --host 127.0.0.1 --port 3000 --api http://127.0.0.1:8000 --web-dir build\web
```
dev proxy는 `build\web`을 서빙하므로, 프론트 코드를 바꾸면 다시 빌드해야 화면에 반영된다.

### Verify
- Backend: `docker compose exec api python -m pytest -q` — 버그 수정·기능 추가 시 `backend/tests/`에 재현/검증 테스트를 먼저 추가한다.
- Frontend: `flutter analyze` 와 `flutter test` (in `frontend/`). UI 변경은 빌드 후 `http://localhost:3000`에서 직접 확인한다.

### Conventions
- Commit messages: Conventional Commits with scope, English, e.g. `fix(matching): ...`, `feat(bio): ...`.
- API 응답 형태를 바꾸면 `frontend/lib/models/api_models.dart`와 `api_client.dart`도 함께 맞춘다.
