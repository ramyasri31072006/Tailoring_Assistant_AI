"""Supabase client factory and JWT verification dependency.

Strictly uses the public/publishable anon key and passes the authenticated
user's Bearer JWT to PostgREST so Postgres RLS (`auth.uid() = owner_id`) is
always enforced. Never uses a service_role key.
"""

from __future__ import annotations

from typing import Optional

from fastapi import Depends, Header, HTTPException
from supabase import Client, ClientOptions, create_client

from app.config import Settings, get_settings
from app.models.auth import AuthenticatedUser


def create_anon_supabase_client(settings: Optional[Settings] = None) -> Client:
    """Create a Supabase client using only the public anon/publishable key."""
    cfg = settings or get_settings()
    if not cfg.supabase_configured:
        raise RuntimeError(
            "SUPABASE_URL and SUPABASE_ANON_KEY must be configured."
        )
    return create_client(cfg.supabase_url, cfg.supabase_anon_key)


def create_user_supabase_client(
    access_token: str,
    settings: Optional[Settings] = None,
) -> Client:
    """Create a Supabase client scoped to the caller's JWT for RLS enforcement."""
    cfg = settings or get_settings()
    if not cfg.supabase_configured:
        raise RuntimeError(
            "SUPABASE_URL and SUPABASE_ANON_KEY must be configured."
        )
    options = ClientOptions(
        headers={"Authorization": f"Bearer {access_token}"},
        persist_session=False,
        auto_refresh_token=False,
    )
    return create_client(cfg.supabase_url, cfg.supabase_anon_key, options=options)


def _extract_bearer_token(authorization: Optional[str]) -> str:
    if not authorization:
        raise HTTPException(
            status_code=401,
            detail="Authorization Bearer token is required.",
        )
    parts = authorization.strip().split(" ", 1)
    if len(parts) != 2 or parts[0].lower() != "bearer" or not parts[1].strip():
        raise HTTPException(
            status_code=401,
            detail="Invalid Authorization header format. Expected 'Bearer <token>'.",
        )
    return parts[1].strip()


def get_current_user(
    authorization: Optional[str] = Header(default=None),
    settings: Settings = Depends(get_settings),
) -> AuthenticatedUser:
    """Verify the Supabase Bearer JWT via Auth API and return the user."""
    if not settings.supabase_configured:
        raise HTTPException(
            status_code=503,
            detail="Supabase is not configured on the backend.",
        )
    token = _extract_bearer_token(authorization)
    try:
        client = create_anon_supabase_client(settings)
        user_response = client.auth.get_user(token)
        user = getattr(user_response, "user", None)
        if user is None or not getattr(user, "id", None):
            raise HTTPException(
                status_code=401,
                detail="Invalid or expired authentication token.",
            )
        return AuthenticatedUser(
            id=str(user.id),
            email=getattr(user, "email", None),
            access_token=token,
        )
    except HTTPException:
        raise
    except Exception as exc:
        raise HTTPException(
            status_code=401,
            detail=f"Authentication failed: {exc}",
        ) from exc
