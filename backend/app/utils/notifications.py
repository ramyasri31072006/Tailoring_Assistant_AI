"""WhatsApp completion notification message & URL builder.

Ported from src/services/notificationService.ts and
flutter_app/lib/services/notification_service.dart.
"""

from __future__ import annotations

import re
from urllib.parse import quote

from app.models.tailor import OrderModel


def build_whatsapp_message(order: OrderModel) -> str:
    """Build the Telugu WhatsApp order-completion notification message."""
    garment_names = ", ".join(g.garmentTypeAndModel for g in order.garments)
    total = sum(float(g.price or 0) for g in order.garments)
    paid = float(order.paidAmount or 0)
    balance = max(0.0, total - paid)

    total_display = int(total) if total.is_integer() else round(total, 2)
    balance_display = int(balance) if balance.is_integer() else round(balance, 2)
    balance_note = (
        f"బాకీ మొత్తం: ₹{balance_display}" if balance > 0 else "పూర్తిగా చెల్లించబడింది"
    )

    return (
        f"నమస్కారం {order.customerName} గారు! మీ {garment_names} కుట్టు పని పూర్తయింది. "
        f"మొత్తం బిల్లు: ₹{total_display} ({balance_note}). "
        f"దయచేసి షాప్ నుండి తీసుకెళ్లగలరు. ధన్యవాదాలు!"
    )


def build_whatsapp_url(order: OrderModel) -> str:
    """Build a wa.me deep link for the customer's 10-digit Indian phone number."""
    digits = re.sub(r"\D", "", order.phone)[-10:]
    msg = build_whatsapp_message(order)
    return f"https://wa.me/91{digits}?text={quote(msg, safe='')}"
