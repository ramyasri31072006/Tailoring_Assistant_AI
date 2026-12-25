"""Telugu Text-to-Speech (TTS) service using gTTS.

Generates MP3 audio (`audio/mpeg`) for full Telugu sentences so browsers
without a locally installed Telugu OS voice do not fall back to an English
voice that skips Telugu script and reads only digits.
"""

from __future__ import annotations

import io
import re

from gtts import gTTS

MAX_TTS_CHARS = 2000

_CLEAN_QUOTES_RE = re.compile(r"[“”\"'`]+")
_MULTISPACE_RE = re.compile(r"\s+")


def clean_text_for_speech(text: str) -> str:
    """Normalize punctuation and whitespace for smooth Telugu speech playback."""
    cleaned = _CLEAN_QUOTES_RE.sub(" ", text)
    cleaned = cleaned.replace("·", ". ")
    cleaned = _MULTISPACE_RE.sub(" ", cleaned).strip()
    return cleaned


def synthesize_telugu_speech(text: str, lang: str = "te") -> bytes:
    """Synthesize Telugu (or specified language) speech into MP3 bytes."""
    cleaned = clean_text_for_speech(text)
    if not cleaned:
        raise ValueError("Text to speak is required.")
    if len(cleaned) > MAX_TTS_CHARS:
        raise ValueError(f"Text exceeds maximum length of {MAX_TTS_CHARS} characters.")

    safe_lang = "te" if not lang or not lang.strip() else lang.strip().lower()[:10]
    buf = io.BytesIO()
    tts = gTTS(text=cleaned, lang=safe_lang, slow=False)
    tts.write_to_fp(buf)
    return buf.getvalue()
