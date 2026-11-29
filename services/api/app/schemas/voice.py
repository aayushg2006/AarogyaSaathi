from pydantic import BaseModel, Field

# Profile language codes used across the app.
# hi = Hindi (Devanagari), hi-Latn = Hinglish (romanized), en = English, mr = Marathi
SUPPORTED_LANGUAGES = {"hi", "hi-Latn", "en", "mr"}


class ChatTurn(BaseModel):
    role: str = Field(pattern="^(user|assistant)$")
    content: str


class VoiceContext(BaseModel):
    """What we tell the speech engine about this patient. Minimum necessary only:
    confirmed vocabulary and the last few turns — never doses, diagnoses or images."""

    language: str = "hi"
    first_name: str | None = None
    dictionary: list[str] = Field(default_factory=list, max_length=200)
    conversation_id: str | None = None
    recent_turns: list[ChatTurn] = Field(default_factory=list, max_length=4)


class Transcript(BaseModel):
    text: str
    language: str
    provider: str
    latency_ms: int
    is_fallback: bool = False


class VoiceSession(BaseModel):
    provider: str
    client_token: str | None = None
    expires_in: int | None = None
    context: VoiceContext
