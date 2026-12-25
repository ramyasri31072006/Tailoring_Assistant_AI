"""Gemini AI service porting all agent capabilities from server.ts."""

from __future__ import annotations

import json
from datetime import date
from typing import Any, Dict, List, Optional, Type, TypeVar

from google import genai
from google.genai import types
from pydantic import BaseModel

from app.config import Settings, get_settings
from app.models.agent import (
    ActiveOrderInput,
    MorningBriefingResponse,
    OrderCategory,
    ParseDeadlineResponse,
    ParseGarmentResponse,
    UrgentOrderInput,
    VoiceCommandResponse,
)
from app.utils.errors import AgentConfigurationError

T = TypeVar("T", bound=BaseModel)


def _build_thinking_config() -> Optional[types.ThinkingConfig]:
    """Build ThinkingConfig(LOW) when supported by the installed google-genai SDK."""
    thinking_level_cls = getattr(types, "ThinkingLevel", None)
    if thinking_level_cls is not None and hasattr(thinking_level_cls, "LOW"):
        return types.ThinkingConfig(thinking_level=thinking_level_cls.LOW)
    return None


class GeminiAgentService:
    """Wrapper around Google GenAI SDK mirroring server.ts agent endpoints."""

    def __init__(self, settings: Optional[Settings] = None) -> None:
        self._settings = settings or get_settings()

    def _get_client(self) -> genai.Client:
        api_key = self._settings.gemini_api_key
        if not api_key:
            raise AgentConfigurationError(
                "GEMINI_API_KEY is not configured in environment secrets."
            )
        return genai.Client(
            api_key=api_key,
            http_options=types.HttpOptions(
                timeout=self._settings.gemini_timeout_ms,
                retry_options=types.HttpRetryOptions(
                    attempts=self._settings.gemini_max_attempts,
                ),
                headers={"User-Agent": "aistudio-build"},
            ),
        )

    def _generate_structured(self, prompt: str, schema: Type[T]) -> Dict[str, Any]:
        client = self._get_client()
        config_kwargs: Dict[str, Any] = {
            "response_mime_type": "application/json",
            "response_schema": schema,
        }
        thinking_cfg = _build_thinking_config()
        if thinking_cfg is not None:
            config_kwargs["thinking_config"] = thinking_cfg

        response = client.models.generate_content(
            model=self._settings.gemini_model,
            contents=prompt,
            config=types.GenerateContentConfig(**config_kwargs),
        )
        raw_text = (getattr(response, "text", None) or "{}").strip()
        return json.loads(raw_text)

    def parse_deadline(
        self,
        spoken_text: str,
        reference_date_iso: Optional[str] = None,
    ) -> Dict[str, Any]:
        """Convert spoken Telugu/English deadline phrase into an exact YYYY-MM-DD date."""
        today_iso = reference_date_iso or date.today().isoformat()
        prompt = (
            f"Reference today's date (YYYY-MM-DD): {today_iso}\n"
            f'Spoken Telugu/English deadline input from tailor: "{spoken_text}"\n\n'
            'Convert the spoken phrase (e.g., "3 రోజుల్లో", "రేపు", "ఎల్లుండి", '
            '"వచ్చే ఆదివారం", "in 4 days", "today evening") into an exact '
            f"YYYY-MM-DD delivery date relative to {today_iso}. Also produce a brief "
            'natural Telugu confirmation (e.g., "డెలివరీ తేదీ డిసెంబర్ 4కు సెట్ చేయబడింది").'
        )
        return self._generate_structured(prompt, ParseDeadlineResponse)

    def parse_garment(
        self,
        spoken_text: str,
        default_category: Optional[OrderCategory] = "new_stitching",
    ) -> Dict[str, Any]:
        """Split single or multi-garment spoken Telugu/English tailoring command."""
        category = default_category or "new_stitching"
        prompt = (
            "You are an expert Telugu & English tailor shop assistant in Andhra Pradesh / Telangana.\n"
            f"Default order category if not clear: {category}.\n"
            f'Spoken command from tailor: "{spoken_text}"\n\n'
            "Split the input into one or more separate garment items if multiple garments are mentioned "
            '(for example "1 blouse boat neck 650, 2 dress anarkali 900" or '
            '"ఇంకో డ్రెస్ అనార్కలీ మోడల్ 850 రూపాయలు").\n'
            "Write all returned garment names and Telugu replies in Telugu script only, without English words.\n"
            'Detect if the customer gave a sample garment ("పాత బట్ట ఇచ్చారు" / "sample given" / "old dress").\n'
            "Extract any spoken measurements (chest, waist, length, sleeve in inches).\n"
            "Extract price in INR if mentioned (0 if not mentioned).\n"
            "Identify alteration type if it is an alteration (Zip Change, Tightening, Fall & Pico, Length Hemming, or custom)."
        )
        return self._generate_structured(prompt, ParseGarmentResponse)

    def generate_morning_briefing(
        self,
        urgent_orders: Optional[List[UrgentOrderInput]] = None,
        total_pending_count: int = 0,
    ) -> Dict[str, Any]:
        """Generate a warm morning briefing in spoken Telugu and English summary."""
        serialized = [o.model_dump() for o in (urgent_orders or [])]
        prompt = (
            "Create a warm, clear morning briefing in spoken Telugu (for text-to-speech playback) "
            "and an English summary for a local tailor in Andhra Pradesh / Telangana.\n"
            f"Total pending orders: {total_pending_count}\n"
            "Urgent / priority orders list:\n"
            f"{json.dumps(serialized, ensure_ascii=False, indent=2)}\n\n"
            "Keep the Telugu script concise (2-4 short sentences), easy to understand aloud, "
            "mentioning overdue or due-today customer names and pending alterations first."
        )
        return self._generate_structured(prompt, MorningBriefingResponse)

    def interpret_voice_command(
        self,
        spoken_text: str,
        active_orders: Optional[List[ActiveOrderInput]] = None,
    ) -> Dict[str, Any]:
        """Interpret a global Telugu/English voice command for the tailor app."""
        serialized = [o.model_dump() for o in (active_orders or [])]
        prompt = (
            "You are an agentic voice controller for a Telugu Tailor Shop app.\n"
            f'Spoken command: "{spoken_text}"\n'
            "Active pending orders (sorted by urgency, index 0 is highest priority):\n"
            f"{json.dumps(serialized, ensure_ascii=False, indent=2)}\n\n"
            "Determine the tailor's intent:\n"
            '- "complete_order": If the tailor says "పూర్తయింది", "finished", "complete", or mentions a customer/garment being done. '
            'Match the best orderId from activeOrders (if they just say "పూర్తయింది" without a name, pick the top urgent orderId index 0 if one exists).\n'
            '- "open_new_order": If they want to add a new order ("కొత్త ఆర్డర్", "new order", "add order").\n'
            '- "speak_income": If they ask about earnings/income ("ఆదాయం చెప్పు", "ఈరోజు ఎంత వచ్చింది", "income").\n'
            '- "speak_briefing": If they ask for today\'s urgent orders or morning briefing ("ఈరోజు పనులు", "ఉదయం వివరాలు", "briefing").\n'
            '- "search_customer": If they ask to find/edit a customer ("కస్టమర్", "లక్ష్మి వివరాలు", or a phone number).\n'
            '- "unknown": If unclear.'
        )
        return self._generate_structured(prompt, VoiceCommandResponse)
