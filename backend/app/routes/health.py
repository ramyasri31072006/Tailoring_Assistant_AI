"""Health check routes for both /health (Render/Railway) and /api/health (server.ts)."""

from __future__ import annotations

from fastapi import APIRouter

router = APIRouter(tags=["health"])


@router.get("/health")
async def root_health_check() -> dict[str, bool]:
    """Return service liveness for hosting provider health checks."""
    return {"ok": True}


@router.get("/api/health")
async def health_check() -> dict[str, bool]:
    """Return service liveness matching `{ ok: true }`."""
    return {"ok": True}
