"""Authentication routes verifying Supabase Auth JWT sessions."""

from __future__ import annotations

from fastapi import APIRouter, Depends

from app.database.supabase_client import get_current_user
from app.models.auth import AuthenticatedUser, UserProfileResponse

router = APIRouter(prefix="/api/auth", tags=["auth"])


@router.get("/me", response_model=UserProfileResponse)
def get_me(user: AuthenticatedUser = Depends(get_current_user)) -> UserProfileResponse:
    """Return the authenticated Supabase user profile."""
    return UserProfileResponse(id=user.id, email=user.email)
