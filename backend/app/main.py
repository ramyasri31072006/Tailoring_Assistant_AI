"""FastAPI entry point replacing server.ts with production hardening."""

from __future__ import annotations

import logging
from pathlib import Path

from fastapi import FastAPI, HTTPException, Request
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import FileResponse, JSONResponse
from fastapi.staticfiles import StaticFiles

from app.config import get_settings
from app.routes import agent, auth, data, health, notifications, storage
from app.utils.rate_limit import SlidingWindowRateLimiter, get_client_ip

logger = logging.getLogger(__name__)


def _configure_logging(level_name: str) -> None:
    level = getattr(logging, level_name.upper(), logging.INFO)
    logging.basicConfig(
        level=level,
        format="%(asctime)s %(levelname)s %(name)s: %(message)s",
    )


def create_app() -> FastAPI:
    """Build and configure the FastAPI application."""
    settings = get_settings()
    _configure_logging(settings.log_level)

    app = FastAPI(
        title="Telugu Tailor AI Assistant API",
        description=(
            "Python FastAPI backend migrating server.ts AI agent endpoints and "
            "Supabase RLS data/auth/storage operations."
        ),
        version="1.0.0",
    )

    rate_limiter = SlidingWindowRateLimiter(
        max_requests=settings.rate_limit_per_minute,
        window_seconds=60,
    )

    @app.middleware("http")
    async def security_and_rate_limit_middleware(request: Request, call_next):
        if (
            request.method != "OPTIONS"
            and request.url.path.startswith("/api/agent/")
        ):
            ip = get_client_ip(request)
            allowed, retry_after = rate_limiter.allow(ip)
            if not allowed:
                return JSONResponse(
                    status_code=429,
                    content={
                        "error": "Too many AI requests. Please wait a moment and try again."
                    },
                    headers={"Retry-After": str(retry_after)},
                )

        response = await call_next(request)
        response.headers["X-Content-Type-Options"] = "nosniff"
        response.headers["X-Frame-Options"] = "DENY"
        response.headers["Referrer-Policy"] = "strict-origin-when-cross-origin"
        return response

    @app.exception_handler(Exception)
    async def unhandled_exception_handler(request: Request, exc: Exception):
        logger.exception("Unhandled error on %s %s: %s", request.method, request.url.path, exc)
        return JSONResponse(
            status_code=500,
            content={"error": "An unexpected server error occurred."},
        )

    app.add_middleware(
        CORSMiddleware,
        allow_origins=settings.cors_origins,
        allow_credentials=True,
        allow_methods=["GET", "POST", "PUT", "DELETE", "OPTIONS"],
        allow_headers=["Authorization", "Content-Type", "Accept"],
    )

    # API routers
    app.include_router(health.router)
    app.include_router(agent.router)
    app.include_router(auth.router)
    app.include_router(data.router)
    app.include_router(storage.router)
    app.include_router(notifications.router)

    # Serve built Vite SPA in production when dist/ exists (mirrors server.ts)
    dist_dir: Path = settings.frontend_dist_dir
    if settings.is_production and dist_dir.is_dir():
        assets_dir = dist_dir / "assets"
        if assets_dir.is_dir():
            app.mount("/assets", StaticFiles(directory=str(assets_dir)), name="assets")

        src_assets_dir = dist_dir / "src" / "assets"
        if src_assets_dir.is_dir():
            app.mount(
                "/src/assets",
                StaticFiles(directory=str(src_assets_dir)),
                name="src-assets",
            )

        @app.get("/{full_path:path}", include_in_schema=False)
        async def serve_spa(full_path: str):
            if full_path.startswith("api/"):
                raise HTTPException(status_code=404, detail="API endpoint not found.")
            candidate = (dist_dir / full_path).resolve()
            if (
                candidate.is_file()
                and dist_dir.resolve() in candidate.parents
            ):
                return FileResponse(str(candidate))
            index_file = dist_dir / "index.html"
            if index_file.is_file():
                return FileResponse(str(index_file))
            raise HTTPException(status_code=404, detail="Frontend build not found.")
    else:

        @app.get("/", include_in_schema=False)
        async def root_status():
            return {
                "service": "Telugu Tailor AI Assistant API",
                "status": "running",
                "health": "/health",
                "docs": "/docs",
            }

    return app


app = create_app()
