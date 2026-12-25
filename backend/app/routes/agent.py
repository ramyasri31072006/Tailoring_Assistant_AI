"""AI Agent routes matching exact contracts of server.ts."""

from __future__ import annotations

from fastapi import APIRouter, Depends
from fastapi.responses import Response

from app.config import Settings, get_settings
from app.models.agent import (
    MorningBriefingRequest,
    MorningBriefingResponse,
    ParseDeadlineRequest,
    ParseDeadlineResponse,
    ParseGarmentRequest,
    ParseGarmentResponse,
    TtsRequest,
    VoiceCommandRequest,
    VoiceCommandResponse,
)
from app.services.gemini_service import GeminiAgentService
from app.services.tts_service import MAX_TTS_CHARS, synthesize_telugu_speech
from app.utils.errors import error_response, report_agent_error

router = APIRouter(prefix="/api/agent", tags=["agent"])


def get_gemini_service(
    settings: Settings = Depends(get_settings),
) -> GeminiAgentService:
    return GeminiAgentService(settings=settings)


@router.post("/parse-deadline", response_model=ParseDeadlineResponse)
def parse_deadline(
    payload: ParseDeadlineRequest,
    service: GeminiAgentService = Depends(get_gemini_service),
):
    """Parse natural spoken Telugu/English deadline phrase into ISO date."""
    if not payload.spokenText or not payload.spokenText.strip():
        return error_response(400, "Spoken deadline text is required.")

    try:
        return service.parse_deadline(
            spoken_text=payload.spokenText,
            reference_date_iso=payload.referenceDateIso,
        )
    except Exception as exc:
        return report_agent_error(
            exc,
            "parse-deadline error",
            "Failed to parse deadline.",
        )


@router.post("/parse-garment", response_model=ParseGarmentResponse)
def parse_garment(
    payload: ParseGarmentRequest,
    service: GeminiAgentService = Depends(get_gemini_service),
):
    """Parse single or multi-garment spoken Telugu/English tailoring command."""
    if not payload.spokenText or not payload.spokenText.strip():
        return error_response(400, "Spoken garment input is required.")

    try:
        return service.parse_garment(
            spoken_text=payload.spokenText,
            default_category=payload.defaultCategory,
        )
    except Exception as exc:
        return report_agent_error(
            exc,
            "parse-garment error",
            "Failed to parse garment voice input.",
        )


@router.post("/morning-briefing", response_model=MorningBriefingResponse)
def morning_briefing(
    payload: MorningBriefingRequest,
    service: GeminiAgentService = Depends(get_gemini_service),
):
    """Generate morning agentic Telugu voice briefing."""
    try:
        return service.generate_morning_briefing(
            urgent_orders=payload.urgentOrders or [],
            total_pending_count=payload.totalPendingCount or 0,
        )
    except Exception as exc:
        return report_agent_error(
            exc,
            "morning-briefing error",
            "Failed to generate morning briefing.",
        )


@router.post("/voice-command", response_model=VoiceCommandResponse)
def voice_command(
    payload: VoiceCommandRequest,
    service: GeminiAgentService = Depends(get_gemini_service),
):
    """Interpret global Telugu/English voice command."""
    if not payload.spokenText or not payload.spokenText.strip():
        return error_response(400, "Spoken command text is required.")

    try:
        return service.interpret_voice_command(
            spoken_text=payload.spokenText,
            active_orders=payload.activeOrders or [],
        )
    except Exception as exc:
        return report_agent_error(
            exc,
            "voice-command error",
            "Failed to interpret voice command.",
        )


def get_tts_synthesizer():
    return synthesize_telugu_speech


@router.post("/tts")
def text_to_speech(
    payload: TtsRequest,
    synthesizer=Depends(get_tts_synthesizer),
):
    """Convert Telugu text into MP3 audio so full sentences play on all browsers."""
    raw_text = (payload.text or "").strip()
    if not raw_text:
        return error_response(400, "Text is required for speech synthesis.")
    if len(raw_text) > MAX_TTS_CHARS:
        return error_response(
            400, f"Text exceeds maximum length of {MAX_TTS_CHARS} characters."
        )

    try:
        audio_bytes = synthesizer(raw_text, payload.lang or "te")
        return Response(
            content=audio_bytes,
            media_type="audio/mpeg",
            headers={"Cache-Control": "no-store"},
        )
    except ValueError as exc:
        return error_response(400, str(exc))
    except Exception as exc:
        return report_agent_error(
            exc,
            "tts error",
            "Failed to synthesize Telugu speech.",
        )
