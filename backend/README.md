# 백엔드 MVP

FastAPI가 사용자 요청과 대표 응답을 처리하고 Python 워커가 PostgreSQL 대기열에서 매칭 대상을 가져옵니다. 로그인은 로컬 Supabase Auth에서 처리합니다.

## 로컬 실행

Docker Desktop을 켠 뒤 프로젝트 루트의 PowerShell에서 실행합니다. `docker version`, `docker compose version`, `supabase --version`으로 CLI 접근을 확인할 수 있습니다. npm으로 설치한 경우에는 `npx.cmd supabase --version`을 사용하고 아래의 `supabase start`를 `npx.cmd supabase start`로 바꿉니다. 설정 스크립트도 npm 설치를 감지합니다. Supabase 설정은 `supabase/config.toml`에 있습니다.

```powershell
supabase start
powershell -ExecutionPolicy Bypass -File .\scripts\configure-local.ps1
docker compose build
docker compose run --rm api alembic upgrade head
docker compose run --rm api python -m app.seed
docker compose up -d api worker
Invoke-RestMethod http://127.0.0.1:8000/health
docker compose exec api python -m app.demo
docker compose exec api python -m pytest -q
```

설정 스크립트는 Supabase CLI가 출력하는 로컬 연결 정보로 `.env`의 빈 값을 채웁니다. Compose에서 DB와 Auth로 접속할 때는 `host.docker.internal`을 사용합니다. 토큰의 발급자 주소가 로컬 CLI가 보고한 API 주소와 다르면 `.env`의 `SUPABASE_JWT_ISSUER`에 실제 발급자 주소를 지정합니다. API와 워커를 다시 시작하면 설정이 반영됩니다.

## 브라우저 테스트 페이지

[팀 매칭 시연 페이지](http://127.0.0.1:8000/demo)는 브라우저에서 FastAPI에 직접 로그인하고 REST 요청을 보냅니다. 새 환경에서는 기존 로컬 실행 절차 후 아래 명령으로 8인 시연 계정을 한 번 준비합니다.

```powershell
docker compose exec api python -c "from app.demo_eight import STUDENTS; from app.seed import seed; seed(STUDENTS)"
```

1. 공통 로컬 비밀번호 `Dalrigi-local!2026`을 입력하고 **8명 로그인**을 누릅니다.
2. `portfolio_demo/01.txt`부터 `08.txt`까지 선택하고 **정제 및 저장**을 누릅니다. 화면은 각 계정의 포트폴리오 목록을 다시 조회해 DB의 역할·직접 기여·결과·키워드를 표시합니다. 웹 시연 항목은 다음 방문에서도 **DB 저장본 조회**로 볼 수 있습니다. 같은 번호에 새 글을 등록하면 해당 항목을 수정합니다.
3. 프로젝트 키워드를 입력하고 **8명 매칭 신청**을 누릅니다. 제안이 도착하면 구성원과 매칭 근거가 표시됩니다. Decisions로 새로 만든 제안에는 역할 적합도·신뢰도·관련 경험의 모델 확률(0~1)과 서버의 가중 합산 점수(100점)가 포함됩니다.
4. 대표별로 수락하거나 **미응답 대표 모두 수락**을 누릅니다. 최종 팀의 이름과 ID를 확인합니다. 새로고침 후 같은 탭에서 다시 로그인하면 신청 상태를 복구합니다.

**다시 매칭**을 누르면 앞선 웹 시연의 대기 신청을 취소하고, 미확정 제안을 거절한 뒤 새로 신청합니다. 확정된 팀은 **이전 시연 결과**에서 조회합니다.

**계정별 API 실습**에서는 학생·검수자 계정으로 프로필, 학교 인증, 친구, 초대, 신청, 제안, 팀, 알림 API를 직접 조작할 수 있습니다. 응답에 나온 ID를 다음 요청의 입력란에 붙여 넣습니다. 수락·거절 요청의 JSON 본문은 직접 수정할 수 있습니다.

## 4인 팀 시연

1. [API 문서](http://127.0.0.1:8000/docs)의 `POST /v1/auth/token`에서 `student1@dalrigi.example`부터 `student4@dalrigi.example`까지 로그인할 수 있습니다. 공통 로컬 비밀번호는 `Dalrigi-local!2026`입니다. 검수 계정은 `reviewer@dalrigi.example`입니다.
2. Swagger UI의 **Authorize**에 응답의 `access_token`을 입력하면 해당 계정으로 요청할 수 있습니다. 시연 스크립트는 학생 네 명으로 로그인해 친구 관계 수락, 파티 초대 수락, 신청 세 건 제출을 실행합니다.
3. 워커가 2인 파티 하나와 솔로 두 명을 제안하면 세 대표가 차례대로 수락합니다. 시연 스크립트는 해당 제안의 팀 수가 **0 → 0 → 1**인지, 마지막 팀에 신청한 학생 네 명이 있는지, 각 학생의 팀 목록과 알림에 같은 팀 ID가 표시되는지 확인합니다.
4. 명령을 다시 실행하면 같은 시드 계정으로 새 신청을 제출합니다. 결과 JSON은 현재 시연의 제안 ID, 팀 ID, 신청·수락·팀·팀원 수를 보여 줍니다.

종료할 때는 `docker compose down`을 실행한 뒤 `supabase stop`을 실행합니다. npm으로 설치했다면 `npx.cmd supabase stop`을 사용합니다.

## 내 포트폴리오로 4인 매칭 테스트

프로젝트 루트의 `portfolio_test.txt`를 열어 프로젝트에서 맡은 일, 직접 기여한 내용, 사용 기술과 결과를 줄글로 작성합니다. UTF-8로 저장하며 최대 8,000자까지 입력할 수 있습니다. 파일이 없다면 같은 이름의 텍스트 파일을 만듭니다.

API와 워커가 실행 중일 때 프로젝트 루트의 PowerShell에서 아래 명령을 실행합니다. 처음 설치했다면 위의 로컬 실행 절차로 이미지를 빌드하고 시드를 준비합니다.

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\test-portfolio.ps1
```

첫 번째 시연 계정에 파일을 임시 경험으로 등록합니다. 정제한 경험이 4인 매칭 제안에 포함되는지 확인하고, 정제 키워드 수와 매칭 결과, 확정 팀 ID를 출력합니다. 임시 경험은 테스트를 마치면 삭제하고, 시연의 확정 팀은 기록으로 남습니다. 기본 입력 파일은 Git과 Docker 이미지에서 제외합니다. 실제 모델 모드에서는 연락처·URL·파일 경로를 정리한 경험 내용이 설정된 모델 API에 전달됩니다.

## 포트폴리오 8개로 두 팀 시연

`portfolio_demo/`에 `01.txt`부터 `08.txt`까지 만듭니다. 각 파일에 **서로 다른 한 사람의 경험**을 UTF-8 줄글로 1~8,000자 입력합니다. 파일 번호는 전용 시연 계정 번호에 대응합니다. 이 폴더는 Git과 Docker 이미지에서 제외합니다.

API와 워커가 실행 중인 상태에서 다음 명령을 실행합니다.

```powershell
powershell -ExecutionPolicy Bypass -File .\scripts\test-eight-portfolios.ps1
```

명령은 여덟 계정을 준비하고, 각 파일을 해당 계정의 임시 포트폴리오로 등록합니다. 여덟 명은 공통 프로젝트 키워드로 솔로 신청을 제출합니다. 워커가 만든 4인 제안 두 건에 여덟 명이 각각 수락합니다. 결과에 팀별 파일 번호, 팀 ID, 매칭 근거가 나오고, 임시 포트폴리오는 정리됩니다. 계정과 확정 팀은 다음 시연에서도 조회할 수 있습니다.

성공한 시연마다 `portfolio_demo/matching_results.md` 맨 아래에 팀 조합을 추가합니다. 두 번째 실행부터 직전 기록과 비교해 바뀐 입력 파일 번호와 팀 조합 변경 여부를 표시합니다. 기록에는 포트폴리오 원문 대신 비교용 해시를 저장합니다.

## 일반 LLM과 System One 연결

기본값 `MODEL_MODE=stub`에서는 API와 워커가 로컬 함수를 사용합니다. 실제 모델은 서버의 `.env`에 설정합니다. Flutter는 기존 포트폴리오·매칭 API를 그대로 호출합니다. [복사할 설정 항목](.env.example)

| 역할 | API 모드 기본값 | 모델에 보내는 데이터 | 기대하는 결과 |
| --- | --- | --- | --- |
| `PORTFOLIO_MODEL` | `general_llm` | 연락처·URL·파일 경로를 정리한 경험 텍스트 | 문자열 `role`, `contribution`, `result`와 문자열 배열 `keywords` |
| `MATCHING_MODEL` | `system_one` | 임시 ID를 쓴 후보, 공개 경험, 요청 키워드, 평가 기준과 허용 조합 | 제시한 조합 하나의 `party_ids`와 1~300자의 `reason` |

1. `MODEL_MODE=api`로 설정합니다. 두 역할에 각각 `general_llm`, `system_one`, `stub` 중 하나를 지정합니다. 모델 하나만 먼저 연결하거나 두 역할에 같은 제공사를 지정해도 됩니다.
2. 선택한 제공사의 접두사 `GENERAL_LLM_` 또는 `SYSTEM_ONE_`에 맞춰 `URL`에 **전체 추론 POST 주소**, `PROTOCOL`에 아래 형식, `MODEL`에 제공사가 발급한 모델 ID를 입력합니다. Bearer 인증을 사용하면 `API_KEY`도 입력합니다. Docker Desktop에서 PC에 띄운 모델 서버는 `http://host.docker.internal:<포트>/<경로>`로 지정합니다.
3. `docker compose up -d --build api worker`로 반영합니다. 포트폴리오 등록·수정이 정제 모델을 호출하고, 워커는 완성 가능한 조합이 있을 때 매칭 모델을 호출합니다. 시드는 고정된 경험을 로컬에서 준비하므로 정제 API 연결을 확인하려면 경험을 직접 등록하거나 수정합니다.

**OpenAI Decisions로 팀 매칭**

`MODEL_MODE=api`, `PORTFOLIO_MODEL=general_llm`, `MATCHING_MODEL=system_one`을 사용합니다. 정제는 기존 `GENERAL_LLM_*` 설정으로 실행합니다. 매칭 설정은 다음과 같습니다. [OpenAI Decisions API](https://developers.openai.com/api/docs/guides/decisions)

```dotenv
SYSTEM_ONE_URL=https://api.openai.com/v1/decisions
SYSTEM_ONE_PROTOCOL=decisions_predicate
SYSTEM_ONE_MODEL=gpt-6-luna
SYSTEM_ONE_API_KEY=
```

`GENERAL_LLM_URL=https://api.openai.com/v1/chat/completions`과 위의 Decisions 주소를 쓰면 `SYSTEM_ONE_API_KEY`를 비워 두고 `GENERAL_LLM_API_KEY`를 함께 사용할 수 있습니다. 매칭용 키를 따로 지정하려면 `SYSTEM_ONE_API_KEY`에 입력합니다. 사용하는 키에는 Decisions 호출 권한도 필요합니다.

워커는 학교·학년·정원 등 필터를 통과한 조합만 평가합니다. 한 호출에 각 조합의 구성원 근거와 세 가지 Predicate 질문을 보냅니다. 구성원 정보는 임시 ID, 전공, 정제된 경험, 키워드, 팀원 평가 평균으로 구성합니다. 평가 이력이 없으면 `peer_rating`을 `null`로 전달합니다. 백엔드는 응답 확률에 역할 적합도 45%, 협업 신뢰도 25%, 관련 경험 30%를 적용해 가장 높은 조합을 선택합니다. 동점이면 후보 생성 순서를 따릅니다. 누락·거부·잘못된 확률은 매칭 응답 오류로 처리합니다.

**지원하는 HTTP 형식**

- `decisions_predicate`는 매칭 전용입니다. `model`, `input`, `questions`를 전송하고 `answers[].probability`를 질문 이름으로 연결해 합산합니다.
- `chat_completions`는 `model`과 `messages`를 전송하고 `choices[0].message.content`의 JSON 텍스트를 읽습니다. OpenAI를 사용하면 전체 주소는 `https://api.openai.com/v1/chat/completions`입니다. System One이 같은 형식을 제공한다면 해당 서버 주소와 모델 ID를 사용합니다. [Chat Completions API](https://developers.openai.com/api/reference/resources/chat)
- `task_json`은 자체 모델 서버나 변환 어댑터를 위한 이 프로젝트의 계약입니다. 정제 요청은 `{"task":"normalize_portfolio","input":{"text":"지도 검색 기능 개발"}}`이며, 응답 예시는 `{"role":"개발","contribution":"지도 검색 기능 개발","result":"","keywords":["지도"]}`입니다. 매칭 요청은 `{"task":"choose_parties","input":{...}}`이고 `input`에는 `request_keywords`, `criteria`, `candidates`, `combinations`가 들어갑니다. 응답 예시는 `{"party_ids":["p01","p02","p03"],"reason":"요청 조건 충족"}`입니다. 두 작업 모두 모델 ID를 설정하면 요청 최상위에 `model`도 포함합니다.

모델별 `TIMEOUT_SECONDS` 기본값은 30초입니다. 정제 호출이 실패하면 저장된 원문은 편집할 수 있고 `normalized_text`는 `null`입니다. 같은 원문을 PATCH해 다시 정제할 수 있습니다. 매칭 호출 장애와 잘못된 응답은 워커가 구분해 제한적으로 재시도합니다. 제안 저장 직전에 서버가 선택한 파티·인원·선점 유효성을 다시 검사합니다. 시연 모드로 복귀하려면 `MODEL_MODE=stub`으로 바꾼 뒤 API와 워커를 다시 생성합니다.

로컬 HTTP 연동 테스트는 두 주소에 서로 다른 자격 증명을 보내고, 정제 결과가 매칭 입력을 거쳐 4인 팀으로 확정되는지 검사합니다. 실행 명령은 `docker compose exec api python -m pytest -q tests/test_api.py -k remote`입니다. 실제 서비스의 키·모델 ID·응답 품질은 해당 제공사에 연결한 환경에서 확인해야 합니다.

## 모델 프롬프트 수정

[config/model_prompts.toml](config/model_prompts.toml)을 UTF-8로 열어 문구를 수정합니다.

| 수정할 작업 | TOML 항목 |
| --- | --- |
| OpenAI 포트폴리오 정제 | `[chat_completions]`의 `normalize_portfolio` |
| OpenAI Decisions 팀 매칭 | `[decisions_predicate]`의 `context`, `role_fit`, `reliability`, `related_experience` |
| Chat Completions 방식 팀 매칭 | `[chat_completions]`의 `choose_parties` |

팀원의 역량이 서로 보완되는지 보는 기준은 `[decisions_predicate]`의 `role_fit` 문구에서 수정합니다. 이 질문은 팀 매칭 점수의 45%를 차지합니다.

여러 줄의 문구는 작은따옴표 세 개 사이에 적습니다. Decisions의 `context`에는 평가할 조합을 지정하는 `{party_ids}`를 유지합니다. Chat Completions 프롬프트를 고칠 때는 기존 응답 필드 이름과 타입을 유지합니다. `task_json` 방식의 자체 서버는 해당 서버에서 프롬프트를 관리합니다.

Compose에서 `config/`를 읽기 전용으로 연결합니다. 이 변경이 포함된 버전으로 처음 올릴 때 `docker compose up -d --build api worker`를 실행합니다. 이후에는 TOML 파일을 저장하면 다음 모델 호출에 반영됩니다. 형식이 잘못되거나 필수 문구가 빠지면 해당 호출을 실패 처리하고 컨테이너 로그에 확인할 파일과 항목을 남깁니다. 프롬프트는 Git과 이미지에 포함하며 API 키는 `.env`에 둡니다.

## 발표에서 따라갈 코드

| 단계 | 코드 |
| --- | --- |
| 대표 제출과 멤버 예약 | `app/requests.py`의 `submit` |
| 선점, 모델 호출, 제안 저장 | `app/worker.py`의 `claim_request`, `run_once`, `save_proposal` |
| 대표 응답과 팀 확정 | `app/proposals.py`의 `respond_to_proposal`, `finish_proposal` |
| 원문 버전과 키워드 갱신 | `app/portfolio.py`의 `update_item`, `save_normalized` |

PostgreSQL 통합 테스트는 테스트마다 새 스키마에서 실행됩니다. 개발 환경에서 매칭·정제 단위 테스트만 실행하려면 `python -m unittest discover -s tests -p test_matching.py`를 사용합니다.

## 시연에 적용한 값과 팀 결정 사항

가상의 학교 `hanbit`과 `saebom`은 서울, `badagil`은 부산으로 매핑합니다. 요청 키워드의 전체 교집합이 하나 이상 있어야 하며 시연 키워드는 `campus-map`입니다. 각 파티 대표의 학교·지역과 희망 학년을 다른 파티의 모든 멤버에 적용하고, 각 파티의 전체 팀 정원 범위를 만족해야 합니다. 시드의 개인 점수는 50이고 팀원 평가 평균은 `null`입니다.

학교·학년을 입력한 계정은 대기열에 제출할 수 있고, 시연 계정은 학교 검수 승인 상태로 시작합니다. 정책 회의에서 실제 학교·지역 매핑, 키워드 일치 방식, 제출 시 학교 인증 요건, 신규 사용자의 평가 보정, 자동 재대기 여부를 확정합니다. 현재는 거절·만료 후 새 신청을 수동으로 제출합니다.
