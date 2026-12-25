"""Error handling helpers matching existing server.ts HTTP contracts."""

from __future__ import annotations

import logging
import re

from fastapi.responses import JSONResponse

logger = logging.getLogger(__name__)

_RATE_LIMIT_RE = re.compile(r"RESOURCE_EXHAUSTED|\b429\b", re.IGNORECASE)
_UNAVAILABLE_RE = re.compile(r"UNAVAILABLE|\b503\b", re.IGNORECASE)
_MISSING_KEY_RE = re.compile(r"GEMINI_API_KEY is not configured", re.IGNORECASE)


class AgentConfigurationError(RuntimeError):
    """Raised when GEMINI_API_KEY or AI client is not configured."""


def error_response(status_code: int, message: str) -> JSONResponse:
    """Return `{ 'error': message }` JSON response matching server.ts."""
    return JSONResponse(status_code=status_code, content={"error": message})


def report_agent_error(
    error: Exception,
    context: str,
    fallback_message: str,
) -> JSONResponse:
    """Map Gemini/runtime errors to the exact status codes and messages in server.ts."""
    logger.exception("%s: %s", context, error)
    detail = str(error)

    if _RATE_LIMIT_RE.search(detail):
        return error_response(
            429,
            "The AI request limit has been reached. Please try again later.",
        )
    if _MISSING_KEY_RE.search(detail) or isinstance(error, AgentConfigurationError):
        return error_response(503, "The AI service is not configured.")
    if _UNAVAILABLE_RE.search(detail):
        return error_response(
            503,
            "The AI service is temporarily unavailable. Please try again later.",
        )
    return error_response(500, fallback_message)
