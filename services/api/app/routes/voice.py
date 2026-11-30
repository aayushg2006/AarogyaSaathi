from fastapi import APIRouter, Depends, File, Form, HTTPException, Response, UploadFile

from ..adapters.stt import STTError, build_stt_router
from ..adapters.stt.wispr import WisprFlowProvider
from ..adapters.tts import TTSError, synthesize
from ..auth import CurrentUser, get_current_user
from ..config import Settings, get_settings
from ..schemas.chat import SpeakRequest
from ..schemas.voice import SUPPORTED_LANGUAGES, Transcript, VoiceSession
from ..services.supabase_rest import SupabaseREST
from ..services.voice_context import build_voice_context

router = APIRouter(prefix="/api/v1/voice", tags=["voice"])

WAV_MAGIC = (b"RIFF", b"WAVE")


@router.get("/session", response_model=VoiceSession)
async def voice_session(
    conversation_id: str | None = None,
    user: CurrentUser = Depends(get_current_user),
    settings: Settings = Depends(get_settings),
) -> VoiceSession:
    """Start a voice turn: patient context + (if Flow is primary) a short-lived client token."""
    context = await build_voice_context(SupabaseREST(settings, user.token), user.id, conversation_id)
    token, ttl = None, None
    if settings.stt_primary == "wispr":
        try:
            token, ttl = await WisprFlowProvider(settings).mint_client_token(user.id)
        except STTError:
            token = None  # app falls back to Mode A (server REST) automatically
    return VoiceSession(provider=settings.stt_primary, client_token=token, expires_in=ttl, context=context)


@router.post("/transcribe", response_model=Transcript)
async def transcribe(
    audio: UploadFile = File(..., description="16 kHz mono WAV, <= 30 s"),
    language: str | None = Form(None),
    conversation_id: str | None = Form(None),
    user: CurrentUser = Depends(get_current_user),
    settings: Settings = Depends(get_settings),
) -> Transcript:
    data = await audio.read()
    if not data:
        raise HTTPException(400, detail="empty_audio")
    if len(data) > settings.max_audio_bytes:
        raise HTTPException(413, detail="audio_too_large")
    if data[:4] != WAV_MAGIC[0] or data[8:12] != WAV_MAGIC[1]:
        raise HTTPException(415, detail="audio_must_be_wav")
    if language and language not in SUPPORTED_LANGUAGES:
        raise HTTPException(422, detail="unsupported_language")

    context = await build_voice_context(SupabaseREST(settings, user.token), user.id, conversation_id)
    if language:
        context.language = language
    try:
        return await build_stt_router(settings).transcribe(data, context)
    except STTError as exc:
        detail = "key_not_set" if "key_not_set" in str(exc) else "stt_unavailable"
        raise HTTPException(503, detail=detail) from exc


@router.post("/speak", response_class=Response, responses={200: {"content": {"audio/wav": {}}}})
async def speak(
    req: SpeakRequest,
    user: CurrentUser = Depends(get_current_user),
    settings: Settings = Depends(get_settings),
) -> Response:
    """Spoken reply (Sarvam Bulbul). The app falls back to on-device TTS if this fails."""
    if req.language not in SUPPORTED_LANGUAGES:
        raise HTTPException(422, detail="unsupported_language")
    try:
        audio = await synthesize(settings, req.text, req.language, speaker=req.speaker, pace=req.pace)
    except TTSError as exc:
        detail = "key_not_set" if str(exc) == "key_not_set" else "tts_unavailable"
        raise HTTPException(503, detail=detail) from exc
    return Response(content=audio, media_type="audio/wav", headers={"Cache-Control": "no-store"})
