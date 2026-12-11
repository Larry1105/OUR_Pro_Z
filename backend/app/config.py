import os
import math
from dataclasses import dataclass, field
from urllib.parse import urlsplit

from dotenv import load_dotenv

load_dotenv()

OPENAI_CHAT_URL = "https://api.openai.com/v1/chat/completions"
OPENAI_DECISIONS_URL = "https://api.openai.com/v1/decisions"


@dataclass(frozen=True)
class ModelEndpoint:
    url: str
    protocol: str
    model: str
    api_key: str = field(repr=False)
    timeout: float


def model_endpoint(role: str, default_provider: str) -> ModelEndpoint | None:
    mode = os.getenv("MODEL_MODE", "stub")
    if mode == "stub":
        return None
    if mode != "api":
        raise ValueError("MODEL_MODE must be stub or api")
    provider = os.getenv(role, default_provider)
    if provider == "stub":
        return None
    if provider not in {"general_llm", "system_one"}:
        raise ValueError(f"{role} must be general_llm, system_one or stub")
    prefix = provider.upper()
    url = os.getenv(f"{prefix}_URL", "").strip()
    address = urlsplit(url)
    if address.scheme not in {"http", "https"} or not address.hostname or address.username or address.password:
        raise ValueError(f"Set {prefix}_URL to the full HTTP(S) inference endpoint")
    protocol = os.getenv(f"{prefix}_PROTOCOL", "chat_completions")
    if protocol not in {"chat_completions", "task_json", "decisions_predicate"}:
        raise ValueError(f"{prefix}_PROTOCOL must be chat_completions, task_json or decisions_predicate")
    if protocol == "decisions_predicate" and role != "MATCHING_MODEL":
        raise ValueError("decisions_predicate is supported for MATCHING_MODEL only")
    model = os.getenv(f"{prefix}_MODEL", "").strip()
    if protocol != "task_json" and not model:
        raise ValueError(f"Set {prefix}_MODEL to the provider's model ID")
    timeout = float(os.getenv(f"{prefix}_TIMEOUT_SECONDS", "30"))
    if not math.isfinite(timeout) or not 0 < timeout <= 300:
        raise ValueError(f"{prefix}_TIMEOUT_SECONDS must be greater than 0 and at most 300")
    api_key = os.getenv(f"{prefix}_API_KEY", "").strip()
    if protocol == "decisions_predicate" and url == OPENAI_DECISIONS_URL and not api_key:
        if os.getenv("GENERAL_LLM_URL", "").strip() == OPENAI_CHAT_URL:
            api_key = os.getenv("GENERAL_LLM_API_KEY", "").strip()
        if not api_key:
            raise ValueError(f"Set {prefix}_API_KEY for OpenAI Decisions or configure the general OpenAI key")
    return ModelEndpoint(url, protocol, model, api_key, timeout)


@dataclass(frozen=True)
class Settings:
    database_url: str = os.getenv(
        "DATABASE_URL", "postgresql+psycopg://postgres:postgres@127.0.0.1:54322/postgres"
    )
    supabase_url: str = os.getenv("SUPABASE_URL", "http://127.0.0.1:54321").rstrip("/")
    public_key: str = os.getenv("SUPABASE_PUBLIC_KEY", "")
    admin_key: str = os.getenv("SUPABASE_ADMIN_KEY", "")
    issuer: str = os.getenv("SUPABASE_JWT_ISSUER", "http://127.0.0.1:54321/auth/v1")
    audience: str = os.getenv("SUPABASE_JWT_AUDIENCE", "authenticated")
    jwt_secret: str = os.getenv("SUPABASE_JWT_SECRET", "")
    jwks_url: str = os.getenv("SUPABASE_JWKS_URL", "")
    portfolio_model: ModelEndpoint | None = field(default_factory=lambda: model_endpoint("PORTFOLIO_MODEL", "general_llm"))
    matching_model: ModelEndpoint | None = field(default_factory=lambda: model_endpoint("MATCHING_MODEL", "system_one"))
    poll_seconds: float = float(os.getenv("WORKER_POLL_SECONDS", "1"))
    match_fill_wait_seconds: float = float(os.getenv("MATCH_FILL_WAIT_SECONDS", "120"))
    demo_url: str = os.getenv("DEMO_API_URL", "http://127.0.0.1:8000")
    signup_email_redirect_url: str = os.getenv("SIGNUP_EMAIL_REDIRECT_URL", "").strip()
    signup_pending_ttl_minutes: int = int(os.getenv("SIGNUP_PENDING_TTL_MINUTES", "60"))
    signup_rate_limit_per_minute: int = int(os.getenv("SIGNUP_RATE_LIMIT_PER_MINUTE", "30"))


settings = Settings()
if settings.poll_seconds <= 0:
    raise ValueError("Use a positive WORKER_POLL_SECONDS")
if settings.match_fill_wait_seconds < 0:
    raise ValueError("Use a non-negative MATCH_FILL_WAIT_SECONDS")
