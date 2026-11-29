"""Primary -> optional fallback selection. Sarvam by default (STT_PRIMARY); Wispr Flow only if a key exists."""

import logging

from ...config import Settings
from ...schemas.voice import Transcript, VoiceContext
from .base import STTError, STTProvider
from .sarvam import SarvamProvider
from .wispr import WisprFlowProvider

log = logging.getLogger("stt")


class STTRouter:
    def __init__(self, primary: STTProvider, fallback: STTProvider | None):
        self.primary = primary
        self.fallback = fallback

    async def transcribe(self, audio_wav: bytes, context: VoiceContext) -> Transcript:
        if not audio_wav:
            raise STTError("empty audio", retryable=False)
        try:
            return await self.primary.transcribe(audio_wav, context)
        except STTError as exc:
            # Log the category only — never transcripts or audio.
            log.warning("stt primary=%s failed: %s", self.primary.name, exc)
            if not exc.retryable or self.fallback is None:
                raise
        result = await self.fallback.transcribe(audio_wav, context)
        return result.model_copy(update={"is_fallback": True})


def build_stt_router(settings: Settings) -> STTRouter:
    providers = {"wispr": WisprFlowProvider(settings), "sarvam": SarvamProvider(settings)}
    primary = providers[settings.stt_primary]
    fallback = None
    if settings.stt_fallback != "none" and settings.stt_fallback != settings.stt_primary:
        fallback = providers[settings.stt_fallback]
    return STTRouter(primary, fallback)
