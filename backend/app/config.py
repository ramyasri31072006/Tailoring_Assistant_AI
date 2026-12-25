"""Application configuration loaded from environment variables."""

from __future__ import annotations

import os
from functools import lru_cache
from pathlib import Path
from typing import List

from dotenv import load_dotenv
from pydantic import BaseModel, Field

BACKEND_DIR = Path(__file__).resolve().parent.parent
PROJECT_ROOT = BACKEND_DIR.parent

# Load backend/.env first, then fall back to existing root .env.local and .env
# without overriding variables already set in the process environment.
for env_file in (
    BACKEND_DIR / ".env",
    PROJECT_ROOT / ".env.local",
    PROJECT_ROOT / ".env",
):
    if env_file.is_file():
        load_dotenv(env_file, override=False)


def _parse_cors_origins(raw: str | None, app_url: str | None) -> List[str]:
    origins: List[str] = []
    if raw:
        for item in raw.split(","):
            cleaned = item.strip().rstrip("/")
            if cleaned and cleaned not in origins:
                origins.append(cleaned)
    else:
        defaults = [
            "http://localhost:3000",
            "http://127.0.0.1:3000",
            "http://localhost:5173",
            "http://127.0.0.1:5173",
        ]
        if app_url:
            cleaned_app = app_url.strip().rstrip("/")
            if cleaned_app and cleaned_app not in defaults:
                defaults.append(cleaned_app)
        origins = defaults
    return origins


class Settings(BaseModel):
    """Typed runtime settings."""

    gemini_api_key: str = ""
    gemini_model: str = "gemini-4-hydrogen"
    gemini_timeout_ms: int = 25000
    gemini_max_attempts: int = 2
    supabase_url: str = ""
    supabase_anon_key: str = ""
    supabase_storage_bucket: str = "sample-photos"
    app_url: str = ""
    host: str = "0.0.0.0"
    port: int = 3000
    environment: str = "development"
    log_level: str = "INFO"
    rate_limit_per_minute: int = 30
    cors_origins: List[str] = Field(default_factory=list)
    max_upload_bytes: int = 8 * 1024 * 1024  # Matches server.ts 8mb body limit
    frontend_dist_dir: Path = PROJECT_ROOT / "dist"

    @property
    def is_production(self) -> bool:
        return self.environment.lower() == "production"

    @property
    def supabase_configured(self) -> bool:
        return bool(self.supabase_url and self.supabase_anon_key)

    @property
    def gemini_configured(self) -> bool:
        return bool(self.gemini_api_key)


@lru_cache(maxsize=1)
def get_settings() -> Settings:
    """Return cached settings loaded from environment variables."""
    app_url = os.getenv("APP_URL", "").strip()
    env = (os.getenv("ENVIRONMENT") or os.getenv("NODE_ENV") or "development").strip()
    port_raw = os.getenv("PORT", "3000").strip()
    try:
        port = int(port_raw)
    except ValueError:
        port = 3000

    timeout_raw = os.getenv("GEMINI_TIMEOUT_MS", "25000").strip()
    try:
        gemini_timeout_ms = max(1000, int(timeout_raw))
    except ValueError:
        gemini_timeout_ms = 25000

    attempts_raw = os.getenv("GEMINI_MAX_ATTEMPTS", "2").strip()
    try:
        gemini_max_attempts = max(1, min(5, int(attempts_raw)))
    except ValueError:
        gemini_max_attempts = 2

    rate_raw = os.getenv("RATE_LIMIT_PER_MINUTE", "30").strip()
    try:
        rate_limit_per_minute = max(1, int(rate_raw))
    except ValueError:
        rate_limit_per_minute = 30

    return Settings(
        gemini_api_key=os.getenv("GEMINI_API_KEY", "").strip(),
        gemini_model=os.getenv("GEMINI_MODEL", "gemini-4-hydrogen").strip()
        or "gemini-4-hydrogen",
        gemini_timeout_ms=gemini_timeout_ms,
        gemini_max_attempts=gemini_max_attempts,
        supabase_url=(
            os.getenv("SUPABASE_URL") or os.getenv("VITE_SUPABASE_URL") or ""
        ).strip(),
        supabase_anon_key=(
            os.getenv("SUPABASE_ANON_KEY")
            or os.getenv("VITE_SUPABASE_ANON_KEY")
            or ""
        ).strip(),
        supabase_storage_bucket=(
            os.getenv("SUPABASE_STORAGE_BUCKET", "sample-photos").strip()
            or "sample-photos"
        ),
        app_url=app_url,
        host=os.getenv("HOST", "0.0.0.0").strip() or "0.0.0.0",
        port=port,
        environment=env,
        log_level=(os.getenv("LOG_LEVEL", "INFO").strip() or "INFO").upper(),
        rate_limit_per_minute=rate_limit_per_minute,
        cors_origins=_parse_cors_origins(os.getenv("CORS_ORIGINS"), app_url),
    )
