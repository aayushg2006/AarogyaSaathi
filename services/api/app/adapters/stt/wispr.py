"""Wispr Flow speech-to-text adapter (primary).

Request shape follows the Wispr Flow API "Request Schema" page:
  audio     base64 16 kHz WAV (max 25 MB / 6 min)
  language  list of ISO 639-1 codes; one item forces that language
  context   app, dictionary_context, user_first_name, conversation{id, messages}

TODO(verify against https://api-docs.wisprflow.ai before demo):
  * production base URL and REST transcribe path (settings.wispr_flow_transcribe_path)
  * response field holding the text (parsed defensively below)
  * the language value that yields Hinglish (romanized Hindi)
"""

import base64
import time

import httpx

from ...config import Settings
from ...schemas.voice import Transcript, VoiceContext
from .base import STTError

# Profile language -> Wispr Flow language list.
# Hinglish: the API value for romanized Hindi is unconfirmed; "hi" is a placeholder.
WISPR_LANGUAGE = {"hi": ["hi"], "hi-Latn": ["hi"], "en": ["en"], "mr": ["mr"]}


def build_wispr_payload(audio_wav: bytes, context: VoiceContext) -> dict:
    ctx: dict = {
        "app": {"name": "Aarogya-Saathi", "type": "ai"},
        "dictionary_context": context.dictionary,
    }
    if context.first_name:
        ctx["user_first_name"] = context.first_name
    if context.recent_turns:
        ctx["conversation"] = {
            "id": context.conversation_id or "default",
            "messages": [t.model_dump() for t in context.recent_turns],
        }
    return {
        "audio": base64.b64encode(audio_wav).decode("ascii"),
        "language": WISPR_LANGUAGE.get(context.language, ["hi"]),
        "context": ctx,
    }


def _extract_text(data: dict) -> str:
    for key in ("text", "transcript"):
        if isinstance(data.get(key), str):
            return data[key]
    body = data.get("body")
    if isinstance(body, dict) and isinstance(body.get("text"), str):
        return body["text"]
    raise STTError("wispr: unexpected response shape")


class WisprFlowProvider:
    name = "wispr"

    def __init__(self, settings: Settings, client: httpx.AsyncClient | None = None):
        self._s = settings
        self._client = client

    def _http(self) -> httpx.AsyncClient:
        return self._client or httpx.AsyncClient(timeout=self._s.wispr_flow_timeout_seconds)

    async def transcribe(self, audio_wav: bytes, context: VoiceContext) -> Transcript:
        if not self._s.wispr_flow_api_key or not self._s.wispr_flow_base_url:
            raise STTError("wispr: not configured")
        url = self._s.wispr_flow_base_url.rstrip("/") + self._s.wispr_flow_transcribe_path
        start = time.perf_counter()
        client = self._http()
        try:
            resp = await client.post(
                url,
                json=build_wispr_payload(audio_wav, context),
                headers={"Authorization": f"Bearer {self._s.wispr_flow_api_key}"},
            )
        except httpx.HTTPError as exc:
            raise STTError(f"wispr: network error {type(exc).__name__}") from exc
        finally:
            if self._client is None:
                await client.aclose()
        if resp.status_code >= 500 or resp.status_code in (401, 402, 403, 429):
            raise STTError(f"wispr: http {resp.status_code}")
        if resp.status_code >= 400:
            raise STTError(f"wispr: http {resp.status_code}", retryable=False)
        return Transcript(
            text=_extract_text(resp.json()).strip(),
            language=context.language,
            provider=self.name,
            latency_ms=int((time.perf_counter() - start) * 1000),
        )

    async def mint_client_token(self, user_id: str) -> tuple[str, int]:
        """Short-lived client JWT so the app can stream directly to Flow (Mode B)."""
        if not self._s.wispr_flow_api_key or not self._s.wispr_flow_base_url:
            raise STTError("wispr: not configured")
        url = self._s.wispr_flow_base_url.rstrip("/") + self._s.wispr_flow_token_path
        client = self._http()
        try:
            resp = await client.post(
                url,
                json={"client_id": user_id, "duration_secs": self._s.wispr_flow_token_ttl_seconds},
                headers={"Authorization": f"Bearer {self._s.wispr_flow_api_key}"},
            )
        finally:
            if self._client is None:
                await client.aclose()
        if resp.status_code >= 400:
            raise STTError(f"wispr token: http {resp.status_code}")
        data = resp.json()
        token = data.get("access_token") or data.get("token")
        if not token:
            raise STTError("wispr token: unexpected response shape")
        return token, self._s.wispr_flow_token_ttl_seconds
