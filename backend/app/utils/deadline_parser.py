"""Deterministic Telugu/English relative deadline parser.

Ported from src/services/deadlineParser.ts.
"""

from __future__ import annotations

import re
import unicodedata
from dataclasses import dataclass
from datetime import date, timedelta
from typing import Dict, Optional

TELUGU_NUMBERS: Dict[str, int] = {
    "ఒకటి": 1,
    "ఒక": 1,
    "రెండు": 2,
    "మూడు": 3,
    "నాలుగు": 4,
    "ఐదు": 5,
    "అయిదు": 5,
    "ఆరు": 6,
    "ఏడు": 7,
    "ఎనిమిది": 8,
    "తొమ్మిది": 9,
    "పది": 10,
    "పదకొండు": 11,
    "పన్నెండు": 12,
    "పదమూడు": 13,
    "పద్నాలుగు": 14,
    "పదిహేను": 15,
    "పదహారు": 16,
    "పదిహేడు": 17,
    "పద్దెనిమిది": 18,
    "పద్ధెనిమిది": 18,
    "పంతొమ్మిది": 19,
    "ఇరవై": 20,
    "ముప్పై": 30,
    "నలభై": 40,
    "యాభై": 50,
    "అరవై": 60,
    "డెబ్బై": 70,
    "ఎనభై": 80,
    "తొంభై": 90,
    "వంద": 100,
}

TELUGU_DIGITS = str.maketrans("౦౧౨౩౪౫౬౭౮౯", "0123456789")

_DAY_AFTER_TOMORROW_RE = re.compile(r"(ఎల్లుండి|మరునాడు|day after tomorrow)")
_TOMORROW_RE = re.compile(r"(రేపు|రేపటికి|tomorrow)")
_TODAY_RE = re.compile(r"(ఈ రోజు|ఈరోజు|today)")
_NEXT_WEEK_RE = re.compile(r"(వచ్చే వారం|తర్వాతి వారం|next week)")
_UNIT_RE = re.compile(
    r"(రోజు(?:లు|ల్లో|లకు)?|రోజుల|వారం(?:లు|ల్లో|లకు|లో|కి)?|వారాల|\bdays?\b|\bweeks?\b)"
)
_WEEK_UNIT_RE = re.compile(r"(వారం|వారాల|weeks?)")


@dataclass(frozen=True)
class ParsedRelativeDeadline:
    deadline_iso: str
    days_from_today: int
    telugu_confirmation: str
    english_confirmation: str


def _normalize_text(text: str) -> str:
    normalized = unicodedata.normalize("NFC", text).lower()
    normalized = normalized.translate(TELUGU_DIGITS)
    normalized = re.sub(r"[.,!?]", " ", normalized)
    normalized = re.sub(r"\s+", " ", normalized).strip()
    return normalized


def _parse_number(text: str) -> Optional[int]:
    digit_match = re.search(r"\d+", text)
    if digit_match:
        return int(digit_match.group(0))

    total = 0
    found = False
    for token in text.split():
        value = TELUGU_NUMBERS.get(token)
        if value is not None:
            total += value
            found = True
    return total if found else None


def parse_relative_deadline(
    spoken_text: str,
    reference_date: Optional[date] = None,
) -> Optional[ParsedRelativeDeadline]:
    """Parse common Telugu/English relative deadline phrases into an exact date."""
    text = _normalize_text(spoken_text)
    if not text:
        return None

    ref = reference_date or date.today()
    days: Optional[int] = None

    if _DAY_AFTER_TOMORROW_RE.search(text):
        days = 2
    elif _TOMORROW_RE.search(text):
        days = 1
    elif _TODAY_RE.search(text):
        days = 0
    elif _NEXT_WEEK_RE.search(text):
        days = 7
    else:
        unit_match = _UNIT_RE.search(text)
        if unit_match is not None:
            count = _parse_number(text[: unit_match.start()])
            if count is not None:
                multiplier = 7 if _WEEK_UNIT_RE.search(unit_match.group(0)) else 1
                days = count * multiplier

    if days is None or days < 0 or days > 3650:
        return None

    due_date = ref + timedelta(days=days)
    iso = due_date.isoformat()
    formatted = due_date.strftime("%d/%m/%Y")
    return ParsedRelativeDeadline(
        deadline_iso=iso,
        days_from_today=days,
        telugu_confirmation=f"గడువు తేదీ {formatted}గా సెట్ చేయబడింది.",
        english_confirmation=f"Delivery date set to {iso}.",
    )
