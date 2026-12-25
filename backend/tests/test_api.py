"""Unit and API tests for Telugu Tailor AI Assistant FastAPI backend."""

from __future__ import annotations

from datetime import date
from typing import Any, Dict, List

import pytest
from fastapi.testclient import TestClient

from app.config import Settings, get_settings
from app.main import app
from app.models.agent import (
    MorningBriefingResponse,
    ParseDeadlineResponse,
    ParseGarmentResponse,
    ParsedGarmentItem,
    VoiceCommandResponse,
)
from app.models.tailor import CustomerModel, GarmentItem, OrderModel
from app.routes.agent import get_gemini_service, get_tts_synthesizer
from app.services.supabase_service import (
    _customer_to_row,
    _order_to_row,
    _row_to_customer,
    _row_to_order,
)
from app.utils.deadline_parser import parse_relative_deadline
from app.utils.errors import AgentConfigurationError
from app.utils.notifications import build_whatsapp_message, build_whatsapp_url


class FakeGeminiService:
    def __init__(self, error: Exception | None = None) -> None:
        self._error = error

    def _maybe_raise(self) -> None:
        if self._error is not None:
            raise self._error

    def parse_deadline(
        self, spoken_text: str, reference_date_iso: str | None = None
    ) -> Dict[str, Any]:
        self._maybe_raise()
        return ParseDeadlineResponse(
            deadlineIso="2026-12-27",
            daysFromToday=3,
            teluguConfirmation="డెలివరీ తేదీ డిసెంబర్ 27కు సెట్ చేయబడింది.",
            englishConfirmation="Delivery date set to 2026-12-27.",
        ).model_dump()

    def parse_garment(
        self, spoken_text: str, default_category: str | None = "new_stitching"
    ) -> Dict[str, Any]:
        self._maybe_raise()
        return ParseGarmentResponse(
            garments=[
                ParsedGarmentItem(
                    garmentTypeAndModel="బోట్ నెక్ బ్లౌజ్",
                    category=default_category or "new_stitching",
                    alterationType="",
                    useSampleGarment=False,
                    chest="34",
                    waist="28",
                    length="14",
                    sleeve="10",
                    price=650,
                )
            ],
            teluguReply="బోట్ నెక్ బ్లౌజ్ జతచేయబడింది.",
        ).model_dump()

    def generate_morning_briefing(
        self, urgent_orders: List[Any] | None = None, total_pending_count: int = 0
    ) -> Dict[str, Any]:
        self._maybe_raise()
        return MorningBriefingResponse(
            teluguSpeech="శుభోదయం! ఈరోజు రెండు అత్యవసర ఆర్డర్లు ఉన్నాయి.",
            englishSummary="Good morning! There are two urgent orders today.",
        ).model_dump()

    def interpret_voice_command(
        self, spoken_text: str, active_orders: List[Any] | None = None
    ) -> Dict[str, Any]:
        self._maybe_raise()
        return VoiceCommandResponse(
            intent="complete_order",
            orderId="ord_1",
            searchQuery="",
            teluguConfirmation="ఆర్డర్ పూర్తయింది.",
        ).model_dump()


@pytest.fixture()
def client() -> TestClient:
    app.dependency_overrides[get_gemini_service] = lambda: FakeGeminiService()
    with TestClient(app) as tc:
        yield tc
    app.dependency_overrides.clear()


def test_health(client: TestClient) -> None:
    res = client.get("/api/health")
    assert res.status_code == 200
    assert res.json() == {"ok": True}
    assert res.headers.get("x-content-type-options") == "nosniff"
    assert res.headers.get("x-frame-options") == "DENY"

    root_health = client.get("/health")
    assert root_health.status_code == 200
    assert root_health.json() == {"ok": True}


def test_parse_deadline_validation(client: TestClient) -> None:
    res = client.post("/api/agent/parse-deadline", json={"spokenText": "   "})
    assert res.status_code == 400
    assert res.json() == {"error": "Spoken deadline text is required."}


def test_parse_deadline_success(client: TestClient) -> None:
    res = client.post(
        "/api/agent/parse-deadline",
        json={"spokenText": "3 రోజుల్లో", "referenceDateIso": "2026-12-24"},
    )
    assert res.status_code == 200
    data = res.json()
    assert data["deadlineIso"] == "2026-12-27"
    assert data["daysFromToday"] == 3
    assert "teluguConfirmation" in data
    assert "englishConfirmation" in data


def test_parse_garment_validation_and_success(client: TestClient) -> None:
    bad = client.post("/api/agent/parse-garment", json={})
    assert bad.status_code == 400
    assert bad.json() == {"error": "Spoken garment input is required."}

    ok = client.post(
        "/api/agent/parse-garment",
        json={"spokenText": "1 blouse boat neck 650", "defaultCategory": "new_stitching"},
    )
    assert ok.status_code == 200
    body = ok.json()
    assert len(body["garments"]) == 1
    assert body["garments"][0]["price"] == 650
    assert body["garments"][0]["category"] == "new_stitching"
    assert "teluguReply" in body


def test_morning_briefing_success(client: TestClient) -> None:
    res = client.post(
        "/api/agent/morning-briefing",
        json={
            "totalPendingCount": 2,
            "urgentOrders": [
                {
                    "customerName": "లక్ష్మి",
                    "familyMemberName": "లక్ష్మి",
                    "garmentsSummary": "బ్లౌజ్",
                    "daysRemaining": 0,
                    "category": "new_stitching",
                    "totalPrice": 650,
                }
            ],
        },
    )
    assert res.status_code == 200
    body = res.json()
    assert "teluguSpeech" in body
    assert "englishSummary" in body


def test_voice_command_validation_and_success(client: TestClient) -> None:
    bad = client.post("/api/agent/voice-command", json={"spokenText": ""})
    assert bad.status_code == 400
    assert bad.json() == {"error": "Spoken command text is required."}

    ok = client.post(
        "/api/agent/voice-command",
        json={
            "spokenText": "పూర్తయింది",
            "activeOrders": [
                {
                    "id": "ord_1",
                    "customerName": "లక్ష్మి",
                    "familyMemberName": "లక్ష్మి",
                    "garmentsSummary": "బ్లౌజ్",
                    "phone": "9876543210",
                    "daysRemaining": 0,
                }
            ],
        },
    )
    assert ok.status_code == 200
    assert ok.json()["intent"] == "complete_order"
    assert ok.json()["orderId"] == "ord_1"


def test_agent_error_mappings() -> None:
    # 429 rate limit
    app.dependency_overrides[get_gemini_service] = lambda: FakeGeminiService(
        RuntimeError("429 RESOURCE_EXHAUSTED")
    )
    with TestClient(app) as tc:
        res = tc.post("/api/agent/morning-briefing", json={})
        assert res.status_code == 429
        assert (
            res.json()["error"]
            == "The AI request limit has been reached. Please try again later."
        )

    # 503 missing key
    app.dependency_overrides[get_gemini_service] = lambda: FakeGeminiService(
        AgentConfigurationError("GEMINI_API_KEY is not configured in environment secrets.")
    )
    with TestClient(app) as tc:
        res = tc.post("/api/agent/morning-briefing", json={})
        assert res.status_code == 503
        assert res.json()["error"] == "The AI service is not configured."

    # 503 upstream unavailable
    app.dependency_overrides[get_gemini_service] = lambda: FakeGeminiService(
        RuntimeError("503 UNAVAILABLE. High demand.")
    )
    with TestClient(app) as tc:
        res = tc.post("/api/agent/morning-briefing", json={})
        assert res.status_code == 503
        assert (
            res.json()["error"]
            == "The AI service is temporarily unavailable. Please try again later."
        )

    # 500 generic fallback
    app.dependency_overrides[get_gemini_service] = lambda: FakeGeminiService(
        RuntimeError("unexpected upstream failure")
    )
    with TestClient(app) as tc:
        res = tc.post("/api/agent/morning-briefing", json={})
        assert res.status_code == 500
        assert res.json()["error"] == "Failed to generate morning briefing."

    app.dependency_overrides.clear()


def test_auth_required_on_supabase_routes(client: TestClient) -> None:
    app.dependency_overrides[get_settings] = lambda: Settings(
        supabase_url="https://example.supabase.co",
        supabase_anon_key="anon-key",
    )
    try:
        for method, path in [
            ("GET", "/api/auth/me"),
            ("GET", "/api/data"),
            ("GET", "/api/customers"),
            ("GET", "/api/orders"),
        ]:
            res = client.request(method, path)
            assert res.status_code == 401
    finally:
        app.dependency_overrides.clear()


def test_deadline_parser_telugu_and_english() -> None:
    ref = date(2026, 12, 24)
    assert parse_relative_deadline("ఈరోజు", ref).deadline_iso == "2026-12-24"
    assert parse_relative_deadline("రేపు", ref).deadline_iso == "2026-12-25"
    assert parse_relative_deadline("ఎల్లుండి", ref).deadline_iso == "2026-12-26"
    assert parse_relative_deadline("వచ్చే వారం", ref).deadline_iso == "2026-12-31"
    assert parse_relative_deadline("౩ రోజుల్లో", ref).deadline_iso == "2026-12-27"
    assert parse_relative_deadline("ఐదు రోజులు", ref).deadline_iso == "2026-12-29"
    assert parse_relative_deadline("in 2 weeks", ref).deadline_iso == "2027-01-07"
    assert parse_relative_deadline("random words", ref) is None


def test_garment_flutter_and_web_photo_normalization() -> None:
    g = GarmentItem.model_validate(
        {
            "id": "g1",
            "garmentTypeAndModel": "బ్లౌజ్",
            "samplePhotoPathOrUrl": "https://cdn.example.com/a.jpg",
            "price": 500,
        }
    )
    assert g.samplePhotoUrl == "https://cdn.example.com/a.jpg"


def test_supabase_row_roundtrip() -> None:
    order = OrderModel(
        id="ord_100",
        phone="9876543210",
        familyMemberId="mem_1",
        customerName="లక్ష్మి",
        category="alteration",
        garments=[
            GarmentItem(
                id="g1",
                garmentTypeAndModel="బ్లౌజ్",
                useSampleGarment=True,
                samplePhotoUrl="https://example.com/photo.jpg",
                price=250,
            )
        ],
        createdAt="2026-12-20",
        deadlineDate="2026-12-24",
        status="pending",
        paidAmount=100,
    )
    row = _order_to_row(order, "owner-uuid")
    assert row["owner_id"] == "owner-uuid"
    assert "picked_up_at" not in row
    restored = _row_to_order(row)
    assert restored.id == order.id
    assert restored.garments[0].samplePhotoUrl == "https://example.com/photo.jpg"

    customer = CustomerModel(
        phone="9876543210",
        primaryContactName="లక్ష్మి",
        familyMembers=[],
        updatedAt="2026-12-24T10:00:00Z",
    )
    c_row = _customer_to_row(customer, "owner-uuid")
    assert c_row["owner_id"] == "owner-uuid"
    assert _row_to_customer(c_row).phone == "9876543210"


def test_whatsapp_notification_endpoint(client: TestClient) -> None:
    order_payload = {
        "id": "ord_1",
        "phone": "9876543210",
        "familyMemberId": "m1",
        "customerName": "లక్ష్మి",
        "category": "new_stitching",
        "garments": [
            {
                "id": "g1",
                "garmentTypeAndModel": "బ్లౌజ్",
                "price": 650,
            }
        ],
        "createdAt": "2026-12-20",
        "deadlineDate": "2026-12-24",
        "status": "completed",
        "paidAmount": 200,
    }
    res = client.post("/api/notifications/whatsapp-url", json=order_payload)
    assert res.status_code == 200
    body = res.json()
    assert body["whatsappUrl"].startswith("https://wa.me/919876543210?text=")
    assert "450" in body["message"]


def test_tts_validation_and_success(client: TestClient) -> None:
    bad_empty = client.post("/api/agent/tts", json={"text": "   "})
    assert bad_empty.status_code == 400
    assert bad_empty.json() == {"error": "Text is required for speech synthesis."}

    bad_long = client.post("/api/agent/tts", json={"text": "అ" * 2001})
    assert bad_long.status_code == 400

    app.dependency_overrides[get_tts_synthesizer] = lambda: (
        lambda text, lang: b"ID3-fake-mp3-bytes"
    )
    try:
        ok = client.post(
            "/api/agent/tts",
            json={"text": "శుభోదయం! ఈరోజు 1 ఆర్డర్ పెండింగ్‌లో ఉంది.", "lang": "te"},
        )
        assert ok.status_code == 200
        assert ok.headers["content-type"].startswith("audio/mpeg")
        assert ok.content == b"ID3-fake-mp3-bytes"
    finally:
        app.dependency_overrides.pop(get_tts_synthesizer, None)
