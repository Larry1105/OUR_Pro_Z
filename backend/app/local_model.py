import re

from app.policy import DEMO_KEYWORD

CONTACT_OR_PATH = re.compile(
    r"(?i)\b(?:[a-z][a-z0-9+.-]*://|www\.|file:)\S+"
    r"|\b[\w.+-]+@[\w.-]+\.[a-z]{2,}\b"
    r"|(?<!\w)@[\w.-]+"
    r"|\b[0-9a-f]{8}(?:-[0-9a-f]{4}){3}-[0-9a-f]{12}\b"
    r"|(?<!\w)(?:\+?\d[\s().-]*){8,16}(?!\w)"
    r"|(?:[a-z]:[\\/]|\\\\|(?:~|\.{1,2})?[\\/])[^ \t\r\n,;<>]+"
    r"|\b[\w.-]+(?:[\\/][\w.-]+)+"
    r"|\b[\w.-]+\.(?:pdf|docx?|pptx?|xlsx?|csv|zip|png|jpe?g|txt|kr|com|org|net|io|edu)\b"
)
PROJECT_FIELDS = ("role", "contribution", "result")
BIO_ANALYSIS_FIELDS = ("strength_roles", "interest_projects", "collaboration_styles", "keywords")

_BIO_ROLE_TERMS = (
    ("서비스 기획", ("기획", "프로덕트", "pm", "사업 계획", "비즈니스")),
    ("사용자 조사", ("사용자 조사", "인터뷰", "리서치", "ux 리서치", "설문")),
    ("UI·UX 디자인", ("ui/ux", "ux/ui", "ui·ux", "피그마", "figma", "와이어프레임", "디자인", "프로토타입")),
    ("프론트엔드 개발", ("프론트엔드", "frontend", "react", "vue", "flutter", "플러터", "next.js", "웹 화면")),
    ("백엔드 개발", ("백엔드", "backend", "fastapi", "spring", "django", "node", "api", "서버", "데이터베이스", "sql")),
    ("모바일 앱 개발", ("모바일 앱", "안드로이드", "android", "ios", "swift", "kotlin", "앱 개발")),
    ("AI·데이터 분석", ("ai", "인공지능", "머신러닝", "딥러닝", "llm", "데이터 분석", "파이썬", "python", "rag")),
    ("영상·콘텐츠 제작", ("영상", "편집", "촬영", "콘텐츠", "유튜브")),
    ("마케팅·운영", ("마케팅", "홍보", "sns", "운영", "브랜딩")),
)

_BIO_INTEREST_TERMS = (
    ("모바일 앱", ("모바일 앱", "앱 개발", "앱 서비스", "flutter", "ios", "안드로이드")),
    ("웹 서비스", ("웹 서비스", "웹 앱", "웹사이트", "react", "next.js", "웹 개발")),
    ("AI·데이터", ("ai", "인공지능", "llm", "머신러닝", "데이터 분석", "추천 시스템")),
    ("UX·UI", ("ui/ux", "ux/ui", "ui·ux", "ux·ui", "디자인", "사용성", "인터페이스")),
    ("사회 문제 해결", ("사회 문제", "지역사회", "리빙랩", "공공", "환경", "접근성")),
    ("대학생활·캠퍼스", ("캠퍼스", "대학생", "학교 생활", "강의실", "학식", "동아리")),
    ("공모전·창업", ("공모전", "해커톤", "경진대회", "창업", "스타트업")),
    ("콘텐츠·미디어", ("영상", "미디어", "콘텐츠", "전시")),
)

_BIO_STYLE_TERMS = (
    ("일정 관리", ("일정", "마감", "계획", "체계", "타임라인", "데드라인")),
    ("문서 정리", ("문서", "정리", "노션", "notion", "회의록", "기록")),
    ("원활한 소통", ("소통", "커뮤니케이션", "경청", "피드백", "조율", "협업")),
    ("적극적 문제 해결", ("문제 해결", "주도", "도전", "실행력", "끈기", "트러블슈팅")),
    ("코드·품질 관리", ("코드 리뷰", "테스트", "품질", "git", "협업 툴")),
)


_SLASH_KEYWORD_PLACEHOLDER = "\x00"
_PLAIN_SLASH_TERM = re.compile(
    r"(?i)(?<![\w/\\.-])([a-z가-힣0-9]+)/([a-z가-힣0-9]+)(?![a-z가-힣0-9/\\-]|\.[a-z0-9])"
)


def sanitize(value: str, limit: int = 400) -> str:
    return " ".join(CONTACT_OR_PATH.sub(" ", value).split())[:limit].strip()


def sanitize_keyword(value: str, limit: int = 60) -> str:
    collapsed = " ".join(value.split())
    if _SLASH_KEYWORD_PLACEHOLDER in collapsed:
        return sanitize(collapsed, limit)
    protected = _PLAIN_SLASH_TERM.sub(rf"\1{_SLASH_KEYWORD_PLACEHOLDER}\2", collapsed)
    return sanitize(protected, limit).replace(_SLASH_KEYWORD_PLACEHOLDER, "/")


def safe_keywords(values: list[str]) -> list[str]:
    return sorted({cleaned for value in values if (cleaned := sanitize_keyword(value, 60).casefold())})[:30]


_PRESERVED_SLASH_TERMS = re.compile(
    r"(?i)(?<![\w/\\.-])(ui|ux|ai|ml|pm|qa|it|pr|hr|ar|vr|ci|cd)/([a-z가-힣0-9]+)(?![a-z가-힣0-9/\\]|\.[a-z0-9])"
)


def _preserve_slash_terms(value: str) -> str:
    return _PRESERVED_SLASH_TERMS.sub(r"\1·\2", value)


def sanitize_bio_text(text: str, limit: int = 3000) -> str:
    return "\n".join(sanitize(_preserve_slash_terms(line), limit) for line in text.splitlines())


def safe_tags(values: list[str], limit: int = 12, max_len: int = 40) -> list[str]:
    seen: set[str] = set()
    cleaned_list: list[str] = []
    for value in values:
        cleaned = sanitize(_preserve_slash_terms(value), max_len)
        key = cleaned.casefold()
        if cleaned and key not in seen:
            seen.add(key)
            cleaned_list.append(cleaned)
            if len(cleaned_list) >= limit:
                break
    return cleaned_list


def validate_bio_analysis(output: dict) -> dict:
    if not isinstance(output, dict) or set(output.keys()) != set(BIO_ANALYSIS_FIELDS):
        raise ValueError("Invalid bio analysis model response")
    for field in BIO_ANALYSIS_FIELDS:
        val = output[field]
        if not isinstance(val, list) or any(not isinstance(item, str) for item in val):
            raise ValueError(f"Invalid bio analysis field: {field}")
    return {
        "strength_roles": safe_tags(output["strength_roles"], limit=12, max_len=40),
        "interest_projects": safe_tags(output["interest_projects"], limit=12, max_len=40),
        "collaboration_styles": safe_tags(output["collaboration_styles"], limit=12, max_len=40),
        "keywords": safe_keywords([_preserve_slash_terms(v) for v in output["keywords"]])[:20],
    }


def _match_terms(lowered: str, rules: tuple[tuple[str, tuple[str, ...]], ...], limit: int = 6) -> list[str]:
    found: list[str] = []
    for label, terms in rules:
        if any(term in lowered for term in terms):
            found.append(label)
            if len(found) >= limit:
                break
    return found


def analyze_bio(text: str) -> dict:
    """Offline/fallback extractor for strength roles, interest projects, collaboration styles, and keywords."""
    cleaned = sanitize_bio_text(text, 3000)
    lowered = cleaned.casefold()
    explicit_keywords: list[str] = []
    for line in cleaned.splitlines():
        field, sep, value = line.partition(":")
        if sep and field.strip().lower() in {"keywords", "키워드"}:
            explicit_keywords.extend(value.split(","))

    strength_roles = _match_terms(lowered, _BIO_ROLE_TERMS)
    interest_projects = _match_terms(lowered, _BIO_INTEREST_TERMS)
    collaboration_styles = _match_terms(lowered, _BIO_STYLE_TERMS)
    keywords = safe_keywords([*explicit_keywords, *strength_roles, *interest_projects])[:10]
    if DEMO_KEYWORD in lowered and DEMO_KEYWORD not in keywords:
        keywords = safe_keywords([*keywords, DEMO_KEYWORD])[:10]

    return {
        "strength_roles": strength_roles,
        "interest_projects": interest_projects,
        "collaboration_styles": collaboration_styles,
        "keywords": keywords,
    }


def normalize(text: str) -> dict:
    """Map the seeded role, contribution, result and keyword lines to JSON."""
    result = {field: "" for field in PROJECT_FIELDS}
    keywords = []
    remainder = []
    for line in text.splitlines():
        field, separator, value = line.partition(":")
        field = field.strip().lower()
        if not separator or field not in (*PROJECT_FIELDS, "keywords"):
            remainder.append(line)
        elif field == "keywords":
            keywords.extend(value.split(","))
        else:
            result[field] = sanitize(value)
    if not result["contribution"]:
        result["contribution"] = sanitize(" ".join(remainder))
    if DEMO_KEYWORD in text.casefold():
        keywords.append(DEMO_KEYWORD)
    return {**result, "keywords": safe_keywords(keywords)}


def public_project(value: dict) -> dict:
    """Build matching and proposal evidence from the normalized allowlist."""
    return {field: sanitize(value.get(field, "")) for field in PROJECT_FIELDS}


def choose_parties(payload: dict) -> dict:
    return {"party_ids": list(payload["combinations"][0]), "reason": "요청 조건 충족"}
