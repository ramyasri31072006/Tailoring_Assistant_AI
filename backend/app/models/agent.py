"""Pydantic schemas for AI agent endpoints matching server.ts and agentApi.ts."""

from __future__ import annotations

from typing import List, Literal, Optional

from pydantic import BaseModel, Field

OrderCategory = Literal["new_stitching", "alteration"]
VoiceCommandIntent = Literal[
    "complete_order",
    "open_new_order",
    "speak_income",
    "speak_briefing",
    "search_customer",
    "unknown",
]


class ParseDeadlineRequest(BaseModel):
    spokenText: Optional[str] = None
    referenceDateIso: Optional[str] = None


class ParseDeadlineResponse(BaseModel):
    deadlineIso: str = Field(description="Calculated delivery date in YYYY-MM-DD format.")
    daysFromToday: int = Field(description="Number of days from the reference date.")
    teluguConfirmation: str = Field(description="Short confirmation sentence in Telugu script.")
    englishConfirmation: str = Field(description="Short confirmation sentence in English.")


class ParseGarmentRequest(BaseModel):
    spokenText: Optional[str] = None
    defaultCategory: Optional[OrderCategory] = "new_stitching"


class ParsedGarmentItem(BaseModel):
    garmentTypeAndModel: str = Field(
        description="Garment and design name written only in Telugu script."
    )
    category: str = Field(description='Either "new_stitching" or "alteration".')
    alterationType: str = Field(
        description=(
            'Empty string if new_stitching, otherwise e.g. "Zip Change", '
            '"Tightening", "Fall & Pico", "Length Hemming".'
        )
    )
    useSampleGarment: bool = Field(
        description="True if customer provided an old sample garment."
    )
    chest: str
    waist: str
    length: str
    sleeve: str
    price: float = Field(description="Price in Indian Rupees (0 if unspecified).")


class ParseGarmentResponse(BaseModel):
    garments: List[ParsedGarmentItem]
    teluguReply: str = Field(
        description="Natural spoken Telugu confirmation summarizing the added garment(s)."
    )


class UrgentOrderInput(BaseModel):
    customerName: str
    familyMemberName: str = ""
    garmentsSummary: str = ""
    daysRemaining: int = 0
    category: str = "new_stitching"
    totalPrice: float = 0


class MorningBriefingRequest(BaseModel):
    urgentOrders: Optional[List[UrgentOrderInput]] = Field(default_factory=list)
    totalPendingCount: Optional[int] = 0


class MorningBriefingResponse(BaseModel):
    teluguSpeech: str = Field(description="Clear spoken Telugu morning summary.")
    englishSummary: str = Field(description="Concise English translation of the briefing.")


class ActiveOrderInput(BaseModel):
    id: str
    customerName: str
    familyMemberName: str = ""
    garmentsSummary: str = ""
    phone: str = ""
    daysRemaining: int = 0


class VoiceCommandRequest(BaseModel):
    spokenText: Optional[str] = None
    activeOrders: Optional[List[ActiveOrderInput]] = Field(default_factory=list)


class VoiceCommandResponse(BaseModel):
    intent: VoiceCommandIntent = Field(
        description=(
            "One of: complete_order, open_new_order, speak_income, "
            "speak_briefing, search_customer, unknown"
        )
    )
    orderId: str = Field(
        description="Matched order ID if intent is complete_order, else empty string."
    )
    searchQuery: str = Field(
        description="Customer name or phone if intent is search_customer, else empty string."
    )
    teluguConfirmation: str = Field(
        description="Short spoken Telugu confirmation of the action taken."
    )


class TtsRequest(BaseModel):
    text: Optional[str] = None
    lang: Optional[str] = "te"
