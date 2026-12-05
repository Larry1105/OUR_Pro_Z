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


def sanitize(value: str, limit: int = 400) -> str:
    return " ".join(CONTACT_OR_PATH.sub(" ", value).split())[:limit].strip()


def safe_keywords(values: list[str]) -> list[str]:
    return sorted({cleaned for value in values if (cleaned := sanitize(value, 60).casefold())})[:30]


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
