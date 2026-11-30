"""Sarvam Saaras speech-to-text adapter (primary provider).

Request shape checked against https://docs.sarvam.ai (speech-to-text REST, Nov 2026):
POST {base}/speech-to-text, multipart, header `api-subscription-key`.
Fields: file, model, mode, language_code ("unknown" = auto-detect), keyterms (JSON array,
saaras:v4 only, <= 50 terms of <= 64 chars). Response: transcript, language_code.
REST accepts at most 30 s of audio.
"""

import json
import logging
import re
import time

import httpx

from ...config import Settings
from ...schemas.voice import Transcript, VoiceContext
from .base import STTError

log = logging.getLogger("stt")

# Our profile language -> Sarvam BCP-47 code.
SARVAM_LANGUAGE = {"hi": "hi-IN", "hi-Latn": "hi-IN", "en": "en-IN", "mr": "mr-IN"}
# Hindi speakers mix English medical words ("CBC test"); codemix keeps them in Latin script.
# Hinglish users read romanized text, so transliterate.
SARVAM_MODE = {"hi": "codemix", "hi-Latn": "translit"}
# Sarvam detected language -> our profile language.
FROM_SARVAM = {"hi-IN": "hi", "en-IN": "en", "mr-IN": "mr"}

MAX_KEYTERMS = 50
MAX_KEYTERM_CHARS = 64
# Auto-detection needs a few seconds of speech; shorter clips use the profile language.
# 16 kHz * 16-bit mono = 32 000 bytes/s, plus a 44-byte header.
AUTO_DETECT_MIN_BYTES = 3 * 32_000 + 44


def build_sarvam_form(audio_wav: bytes, context: VoiceContext, model: str) -> dict[str, str]:
    """Multipart text fields for one transcription request (no audio)."""
    # Long enough clips are always auto-detected, whatever the profile says: a Hinglish
    # profile must still be able to speak Marathi or English and be answered in it.
    auto = len(audio_wav) >= AUTO_DETECT_MIN_BYTES
    form = {
        "model": model,
        # codemix keeps English medical words in Latin script for any detected language.
        "mode": "codemix" if auto else SARVAM_MODE.get(context.language, "transcribe"),
        "language_code": "unknown" if auto else SARVAM_LANGUAGE.get(context.language, "unknown"),
    }
    if model.startswith("saaras:v4"):
        terms = list(dict.fromkeys(split_keyterms(context.dictionary)))[:MAX_KEYTERMS]
        if terms:
            form["keyterms"] = json.dumps(terms, ensure_ascii=False)
    return form


def split_keyterms(raw: list[str]) -> list[str]:
    """One hint per array item. Sarvam rejects any term containing a comma or semicolon, so
    "Thyroid Profile (T3, T4, TSH)" becomes "Thyroid Profile", "T3", "T4", "TSH"."""
    out = []
    for t in raw:
        for part in re.split(r"[,;()\[\]]", t or ""):
            part = " ".join(part.split())[:MAX_KEYTERM_CHARS]
            if part:
                out.append(part)
    return out


class SarvamProvider:
    name = "sarvam"

    def __init__(self, settings: Settings, client: httpx.AsyncClient | None = None):
        self._s = settings
        self._client = client

    async def _post(self, client: httpx.AsyncClient, audio_wav: bytes, form: dict[str, str]) -> httpx.Response:
        return await client.post(
            self._s.sarvam_base_url.rstrip("/") + "/speech-to-text",
            data=form,
            files={"file": ("audio.wav", audio_wav, "audio/wav")},
            headers={"api-subscription-key": self._s.sarvam_api_key},
        )

    async def transcribe(self, audio_wav: bytes, context: VoiceContext) -> Transcript:
        if not self._s.sarvam_api_key:
            raise STTError("sarvam: key_not_set")
        start = time.perf_counter()
        client = self._client or httpx.AsyncClient(timeout=self._s.sarvam_timeout_seconds)
        form = build_sarvam_form(audio_wav, context, self._s.sarvam_stt_model)
        try:
            resp = await self._post(client, audio_wav, form)
            if resp.status_code == 400 and "keyterms" in form:
                # A hint Sarvam does not accept must never cost the patient their voice input.
                log.warning("sarvam rejected keyterms; retrying without them")
                form.pop("keyterms")
                resp = await self._post(client, audio_wav, form)
        except httpx.HTTPError as exc:
            raise STTError(f"sarvam: network error {type(exc).__name__}") from exc
        finally:
            if self._client is None:
                await client.aclose()
        if resp.status_code in (400, 413, 415, 422):
            raise STTError(f"sarvam: http {resp.status_code}", retryable=False)
        if resp.status_code >= 400:
            raise STTError(f"sarvam: http {resp.status_code}")
        body = resp.json()
        text = body.get("transcript")
        if not isinstance(text, str):
            raise STTError("sarvam: unexpected response shape")
        detected = FROM_SARVAM.get(body.get("language_code") or "")
        # Hindi speech from a Hinglish-profile user is answered in Hinglish; any other detected
        # language (Marathi, English) wins over the profile.
        if not detected or (detected == "hi" and context.language == "hi-Latn"):
            language = context.language
        else:
            language = detected
        return Transcript(
            text=text.strip(),
            language=language,
            provider=self.name,
            latency_ms=int((time.perf_counter() - start) * 1000),
        )
