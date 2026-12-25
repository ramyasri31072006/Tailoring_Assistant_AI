"""Notification helper routes (WhatsApp Telugu completion messages)."""

from __future__ import annotations

from fastapi import APIRouter

from app.models.tailor import OrderModel, WhatsAppNotificationResponse
from app.utils.notifications import build_whatsapp_message, build_whatsapp_url

router = APIRouter(prefix="/api/notifications", tags=["notifications"])


@router.post("/whatsapp-url", response_model=WhatsAppNotificationResponse)
def whatsapp_completion_url(order: OrderModel) -> WhatsAppNotificationResponse:
    """Return the Telugu WhatsApp message and wa.me deep link for an order."""
    return WhatsAppNotificationResponse(
        message=build_whatsapp_message(order),
        whatsappUrl=build_whatsapp_url(order),
    )
