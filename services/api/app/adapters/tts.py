"""Sarvam Bulbul text-to-speech.

Checked against https://docs.sarvam.ai (text-to-speech REST, Nov 2026):
POST {base}/text-to-speech, JSON {text (<= 2500 chars), language_code, model, speaker,
pace, output_audio_codec}, header api-subscription-key. Response {audios: [base64]}.
Never logs the text.
"""

import base64

import httpx

from ..config import Settings

TTS_LANGUAGE = {"hi": "hi-IN", "hi-Latn": "hi-IN", "en": "en-IN", "mr": "mr-IN"}
MAX_CHARS = 2500


class TTSError(Exception):
    pass


SPEAKERS = {"male": "rahul"}  # bulbul:v3 voice names; "female" uses SARVAM_TTS_SPEAKER


async def synthesize(
    settings: Settings,
    text: str,
    language: str,
    client: httpx.AsyncClient | None = None,
    speaker: str = "female",
    pace: float = 0.95,
) -> bytes:
    """Returns WAV bytes."""
    if not settings.sarvam_api_key:
        raise TTSError("key_not_set")
    body = {
        "text": text[:MAX_CHARS],
        "language_code": TTS_LANGUAGE.get(language, "hi-IN"),
        "model": settings.sarvam_tts_model,
        "speaker": SPEAKERS.get(speaker, settings.sarvam_tts_speaker),
        "pace": pace,  # default 0.95: a little slower for older listeners
        "output_audio_codec": "wav",
    }
    own = client is None
    client = client or httpx.AsyncClient(timeout=settings.sarvam_timeout_seconds)
    try:
        resp = await client.post(
            settings.sarvam_base_url.rstrip("/") + "/text-to-speech",
            json=body,
            headers={"api-subscription-key": settings.sarvam_api_key},
        )
    except httpx.HTTPError as exc:
        raise TTSError(f"network error {type(exc).__name__}") from exc
    finally:
        if own:
            await client.aclose()
    if resp.status_code >= 400:
        raise TTSError(f"http {resp.status_code}")
    audios = resp.json().get("audios") or []
    if not audios or not isinstance(audios[0], str):
        raise TTSError("unexpected response shape")
    return base64.b64decode(audios[0])
