from typing import Any, Literal

from pydantic import BaseModel, Field

from .voice import SUPPORTED_LANGUAGES

ReplyKind = Literal["answer", "emergency", "treatment_redirect", "confirmed", "rejected"]


class ChatRequest(BaseModel):
    message: str = Field(min_length=1, max_length=1000)
    conversation_id: str = Field(min_length=4, max_length=64, pattern=r"^[A-Za-z0-9_-]+$")
    language: str | None = None
    lat: float | None = Field(None, ge=-90, le=90)
    lng: float | None = Field(None, ge=-180, le=180)

    def lang(self, fallback: str) -> str:
        return self.language if self.language in SUPPORTED_LANGUAGES else fallback


class ProposedAction(BaseModel):
    id: str
    action_type: str
    payload: dict[str, Any]


class ChatResponse(BaseModel):
    reply: str
    language: str
    kind: ReplyKind = "answer"
    actions: list[ProposedAction] = []
    result: dict[str, Any] | None = None


class SpeakRequest(BaseModel):
    text: str = Field(min_length=1, max_length=2500)
    language: str = "hi"
