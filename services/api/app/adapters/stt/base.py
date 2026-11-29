from typing import Protocol

from ...schemas.voice import Transcript, VoiceContext


class STTError(Exception):
    """Raised by a provider when transcription fails in a way a fallback may fix
    (timeout, 5xx, quota, auth). `retryable=False` for bad input (e.g. empty audio)."""

    def __init__(self, message: str, *, retryable: bool = True):
        super().__init__(message)
        self.retryable = retryable


class STTProvider(Protocol):
    name: str

    async def transcribe(self, audio_wav: bytes, context: VoiceContext) -> Transcript: ...
