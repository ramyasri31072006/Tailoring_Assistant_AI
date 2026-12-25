"""Authenticated Supabase Storage routes for garment sample photos."""

from __future__ import annotations

from fastapi import APIRouter, Depends, File, Form, HTTPException, UploadFile

from app.models.tailor import StorageUploadResponse
from app.routes.data import get_repository
from app.services.supabase_service import SupabaseRepository

router = APIRouter(prefix="/api/storage", tags=["storage"])


@router.post("/sample-photo", response_model=StorageUploadResponse)
async def upload_sample_photo(
    orderId: str = Form(...),
    file: UploadFile = File(...),
    repo: SupabaseRepository = Depends(get_repository),
) -> StorageUploadResponse:
    """Upload a sample garment image to Supabase Storage under the owner's prefix."""
    try:
        content = await file.read()
        return repo.upload_sample_photo(
            order_id=orderId,
            content=content,
            content_type=file.content_type or "",
        )
    except ValueError as exc:
        raise HTTPException(status_code=400, detail=str(exc)) from exc
    except Exception as exc:
        raise HTTPException(
            status_code=502,
            detail=f"Failed to upload photo to Supabase Storage: {exc}",
        ) from exc
