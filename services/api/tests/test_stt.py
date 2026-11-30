import base64
import json

import httpx
import pytest

from app.adapters.stt.base import STTError
from app.adapters.stt.router import STTRouter
from app.adapters.stt.sarvam import SarvamProvider, build_sarvam_form
from app.adapters.stt.wispr import WisprFlowProvider, build_wispr_payload
from app.config import Settings
from app.schemas.voice import ChatTurn, Transcript, VoiceContext

CTX = VoiceContext(
    language="hi",
    first_name="Sunita",
    dictionary=["Thyronorm", "CBC"],
    conversation_id="conv_1",
    recent_turns=[ChatTurn(role="assistant", content="Aapka CBC pending hai.")],
)
AUDIO = b"RIFF\x00\x00\x00\x00WAVEfmt fake"


class Fake:
    def __init__(self, name, result=None, error=None):
        self.name, self.result, self.error, self.calls = name, result, error, 0

    async def transcribe(self, audio, context):
        self.calls += 1
        if self.error:
            raise self.error
        return Transcript(text=self.result, language=context.language, provider=self.name, latency_ms=1)


def test_wispr_payload_carries_context_and_explicit_language():
    p = build_wispr_payload(AUDIO, CTX)
    assert base64.b64decode(p["audio"]) == AUDIO
    assert p["language"] == ["hi"]
    assert p["context"]["dictionary_context"] == ["Thyronorm", "CBC"]
    assert p["context"]["user_first_name"] == "Sunita"
    assert p["context"]["conversation"]["messages"][0]["role"] == "assistant"


def test_marathi_is_sent_explicitly():
    p = build_wispr_payload(AUDIO, CTX.model_copy(update={"language": "mr"}))
    assert p["language"] == ["mr"]


@pytest.mark.asyncio
async def test_router_uses_primary_when_it_works():
    primary, fallback = Fake("wispr", "Thyronorm kab leni hai"), Fake("sarvam", "x")
    t = await STTRouter(primary, fallback).transcribe(AUDIO, CTX)
    assert t.provider == "wispr" and not t.is_fallback and fallback.calls == 0


@pytest.mark.asyncio
async def test_router_falls_back_on_retryable_error():
    primary = Fake("wispr", error=STTError("http 503"))
    fallback = Fake("sarvam", "CBC kahan hoga")
    t = await STTRouter(primary, fallback).transcribe(AUDIO, CTX)
    assert t.provider == "sarvam" and t.is_fallback


@pytest.mark.asyncio
async def test_router_does_not_fall_back_on_bad_input():
    primary = Fake("wispr", error=STTError("bad audio", retryable=False))
    fallback = Fake("sarvam", "x")
    with pytest.raises(STTError):
        await STTRouter(primary, fallback).transcribe(AUDIO, CTX)
    assert fallback.calls == 0


@pytest.mark.asyncio
async def test_router_rejects_empty_audio():
    with pytest.raises(STTError):
        await STTRouter(Fake("wispr", "x"), None).transcribe(b"", CTX)


def _settings():
    return Settings(
        wispr_flow_api_key="fl-test",
        wispr_flow_base_url="https://flow.example",
        sarvam_api_key="sv-test",
        sarvam_base_url="https://sarvam.example",
    )


@pytest.mark.asyncio
async def test_wispr_provider_sends_bearer_and_parses_text():
    seen = {}

    def handler(req: httpx.Request):
        seen["auth"] = req.headers["authorization"]
        seen["body"] = json.loads(req.content)
        return httpx.Response(200, json={"text": " Thyronorm kab leni hai "})

    async with httpx.AsyncClient(transport=httpx.MockTransport(handler)) as c:
        t = await WisprFlowProvider(_settings(), c).transcribe(AUDIO, CTX)
    assert t.text == "Thyronorm kab leni hai"
    assert seen["auth"] == "Bearer fl-test"
    assert "Thyronorm" in seen["body"]["context"]["dictionary_context"]


@pytest.mark.asyncio
async def test_wispr_quota_error_is_retryable():
    async with httpx.AsyncClient(transport=httpx.MockTransport(lambda r: httpx.Response(402))) as c:
        with pytest.raises(STTError) as e:
            await WisprFlowProvider(_settings(), c).transcribe(AUDIO, CTX)
    assert e.value.retryable


@pytest.mark.asyncio
async def test_wispr_not_configured_raises_retryable():
    with pytest.raises(STTError) as e:
        await WisprFlowProvider(Settings()).transcribe(AUDIO, CTX)
    assert e.value.retryable


@pytest.mark.asyncio
async def test_sarvam_provider_parses_transcript():
    def handler(req: httpx.Request):
        assert req.headers["api-subscription-key"] == "sv-test"
        return httpx.Response(200, json={"transcript": "CBC test kahan hoga"})

    async with httpx.AsyncClient(transport=httpx.MockTransport(handler)) as c:
        t = await SarvamProvider(_settings(), c).transcribe(AUDIO, CTX)
    assert t.provider == "sarvam" and t.text == "CBC test kahan hoga"


LONG_AUDIO = b"RIFF\x00\x00\x00\x00WAVE" + b"\x00" * (4 * 32_000)


def test_sarvam_form_auto_detects_long_audio_and_sends_keyterms():
    form = build_sarvam_form(LONG_AUDIO, CTX, "saaras:v4")
    assert form["language_code"] == "unknown"
    assert form["mode"] == "codemix"
    assert json.loads(form["keyterms"]) == ["Thyronorm", "CBC"]


def test_sarvam_form_short_audio_uses_profile_language():
    form = build_sarvam_form(AUDIO, CTX.model_copy(update={"language": "mr"}), "saaras:v4")
    assert form["language_code"] == "mr-IN" and form["mode"] == "transcribe"


def test_sarvam_form_hinglish_profile_still_auto_detects_long_audio():
    form = build_sarvam_form(LONG_AUDIO, CTX.model_copy(update={"language": "hi-Latn"}), "saaras:v4")
    assert form["language_code"] == "unknown" and form["mode"] == "codemix"


def test_sarvam_form_hinglish_short_clip_transliterates():
    form = build_sarvam_form(AUDIO, CTX.model_copy(update={"language": "hi-Latn"}), "saaras:v4")
    assert form["language_code"] == "hi-IN" and form["mode"] == "translit"


def test_sarvam_form_caps_keyterms_and_omits_them_on_v3():
    ctx = CTX.model_copy(update={"dictionary": [f"term{i}" for i in range(80)] + ["x" * 100]})
    terms = json.loads(build_sarvam_form(AUDIO, ctx, "saaras:v4")["keyterms"])
    assert len(terms) == 50 and all(len(t) <= 64 for t in terms)
    assert "keyterms" not in build_sarvam_form(AUDIO, CTX, "saaras:v3")


@pytest.mark.asyncio
async def test_sarvam_maps_detected_language():
    def handler(req: httpx.Request):
        return httpx.Response(200, json={"transcript": "माझी CBC test", "language_code": "mr-IN"})

    async with httpx.AsyncClient(transport=httpx.MockTransport(handler)) as c:
        t = await SarvamProvider(_settings(), c).transcribe(LONG_AUDIO, CTX)
    assert t.language == "mr"


@pytest.mark.asyncio
async def test_sarvam_bad_request_is_not_retryable():
    async with httpx.AsyncClient(transport=httpx.MockTransport(lambda r: httpx.Response(400))) as c:
        with pytest.raises(STTError) as e:
            await SarvamProvider(_settings(), c).transcribe(AUDIO, CTX)
    assert not e.value.retryable


@pytest.mark.asyncio
async def test_sarvam_without_key_reports_key_not_set():
    with pytest.raises(STTError, match="key_not_set"):
        await SarvamProvider(Settings()).transcribe(AUDIO, CTX)


def test_default_router_is_sarvam_only():
    from app.adapters.stt.router import build_stt_router

    r = build_stt_router(Settings())
    assert r.primary.name == "sarvam" and r.fallback is None


@pytest.mark.asyncio
@pytest.mark.parametrize(("detected", "want"), [("mr-IN", "mr"), ("en-IN", "en"), ("hi-IN", "hi-Latn")])
async def test_hinglish_profile_follows_spoken_language(detected, want):
    def handler(req: httpx.Request):
        return httpx.Response(200, json={"transcript": "x", "language_code": detected})

    ctx = CTX.model_copy(update={"language": "hi-Latn"})
    async with httpx.AsyncClient(transport=httpx.MockTransport(handler)) as c:
        t = await SarvamProvider(_settings(), c).transcribe(LONG_AUDIO, ctx)
    assert t.language == want


def test_keyterms_with_commas_are_split_into_separate_items():
    from app.adapters.stt.sarvam import split_keyterms

    assert split_keyterms(["Thyroid Profile (T3, T4, TSH)", "CBC; ESR", "  Tab.  Metformin "]) == [
        "Thyroid Profile",
        "T3",
        "T4",
        "TSH",
        "CBC",
        "ESR",
        "Tab. Metformin",
    ]
