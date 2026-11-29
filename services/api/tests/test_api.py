import time

import jwt
from fastapi.testclient import TestClient

from app.auth import decode_token
from app.config import Settings, get_settings
from app.main import app

client = TestClient(app)
CONFIGURED = Settings(supabase_url="https://example.supabase.co", supabase_publishable_key="sb_publishable_x")


def test_health_ok_without_supabase():
    r = client.get("/health")
    assert r.status_code == 200
    body = r.json()
    assert body["status"] == "ok"
    assert body["supabase"] in {"not_configured", "ok", "unreachable"} or body["supabase"].startswith("http_")


def test_protected_route_rejects_missing_token_with_stable_error_shape():
    r = client.get("/api/v1/facilities", params={"lat": 19.2, "lng": 72.85})
    assert r.status_code == 401
    err = r.json()["error"]
    assert err["code"] == "missing_token"
    assert err["request_id"]


def test_protected_route_rejects_garbage_token():
    app.dependency_overrides[get_settings] = lambda: CONFIGURED
    try:
        r = client.get(
            "/api/v1/facilities",
            params={"lat": 19.2, "lng": 72.85},
            headers={"Authorization": "Bearer not-a-jwt"},
        )
    finally:
        app.dependency_overrides.clear()
    assert r.status_code == 401
    assert r.json()["error"]["code"] == "invalid_token"


def test_keyless_start_reports_key_not_set():
    r = client.get(
        "/api/v1/facilities",
        params={"lat": 19.2, "lng": 72.85},
        headers={"Authorization": "Bearer anything"},
    )
    assert r.status_code == 503
    assert r.json()["error"]["code"] == "key_not_set"


def test_health_lists_key_status_without_values():
    body = client.get("/health").json()
    assert body["keys"] == {"supabase": "not_set", "sarvam": "not_set", "gemini": "not_set"}
    assert body["demo_mode"] is True


def _hs256(secret: str, **claims) -> str:
    base = {"sub": "user-123", "aud": "authenticated", "exp": int(time.time()) + 60}
    return jwt.encode({**base, **claims}, secret, algorithm="HS256")


def test_decode_legacy_hs256_token():
    s = Settings(supabase_jwt_secret="test-secret-test-secret-test-secret!!")
    claims = decode_token(_hs256(s.supabase_jwt_secret), s)
    assert claims["sub"] == "user-123"


def test_decode_rejects_wrong_audience():
    s = Settings(supabase_jwt_secret="test-secret-test-secret-test-secret!!")
    try:
        decode_token(_hs256(s.supabase_jwt_secret, aud="anon"), s)
    except jwt.InvalidAudienceError:
        return
    raise AssertionError("expected InvalidAudienceError")


def test_transcribe_requires_auth():
    r = client.post("/api/v1/voice/transcribe", files={"audio": ("a.wav", b"RIFF0000WAVE", "audio/wav")})
    assert r.status_code == 401
