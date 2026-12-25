"""Authentication schemas."""

from __future__ import annotations

from typing import Optional

from pydantic import BaseModel


class AuthenticatedUser(BaseModel):
    id: str
    email: Optional[str] = None
    access_token: str


class UserProfileResponse(BaseModel):
    id: str
    email: Optional[str] = None
