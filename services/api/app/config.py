"""Typed settings loaded from environment variables (.env on the VPS)."""

from functools import lru_cache

from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    # env_ignore_empty: "LLM_MODEL=" in .env keeps the default instead of becoming "".
    model_config = SettingsConfigDict(env_file=".env", extra="ignore", env_ignore_empty=True)

    app_env: str = "development"
    public_base_url: str = "http://localhost:8000"
    cors_origins: list[str] = []

    # Supabase
    supabase_url: str = ""
    supabase_publishable_key: str = ""  # public key; paired with the user's JWT so RLS applies
    supabase_secret_key: str = ""  # service-role / secret key — backend only (seeding/admin)
    supabase_jwks_url: str = ""  # defaults to {supabase_url}/auth/v1/.well-known/jwks.json
    supabase_jwt_secret: str = ""  # only for legacy HS256 projects
    supabase_jwt_audience: str = "authenticated"

    # Wispr Flow (optional STT). The Flow API is invite-only; we have no key, so it is
    # off by default. Paths must be confirmed against https://api-docs.wisprflow.ai if enabled.
    wispr_flow_api_key: str = ""
    wispr_flow_base_url: str = ""
    wispr_flow_transcribe_path: str = "/api"  # TODO(verify): REST transcribe path
    wispr_flow_token_path: str = "/generate_access_token"  # TODO(verify)
    wispr_flow_token_ttl_seconds: int = 600
    wispr_flow_timeout_seconds: float = 8.0

    # Sarvam (STT + TTS)
    sarvam_api_key: str = ""
    sarvam_base_url: str = "https://api.sarvam.ai"
    sarvam_stt_model: str = "saaras:v4"
    sarvam_tts_model: str = "bulbul:v3"
    sarvam_tts_speaker: str = "ritu"
    sarvam_timeout_seconds: float = 15.0

    stt_primary: str = "sarvam"  # sarvam | wispr
    stt_fallback: str = "none"  # none | sarvam | wispr

    # LLM / vision
    gemini_api_key: str = ""
    llm_model: str = "gemini-3.5-flash-lite"  # chat + tool calling (checked against Gemini docs, Nov 2026)
    # Prescription images / PDFs. flash-lite read our samples accurately in ~3.5 s; hydrogen is the
    # fallback when the primary is overloaded (503/429).
    vision_model: str = "gemini-3.5-flash-lite"
    vision_fallback_model: str = "gemini-4-hydrogen"

    # Limits
    max_audio_seconds: int = 30  # Sarvam REST limit
    max_audio_bytes: int = 30 * 32_000 + 4096  # 30 s of 16 kHz mono 16-bit WAV
    max_image_bytes: int = 5 * 1024 * 1024

    def key_status(self) -> dict[str, str]:
        """Which integrations are configured. Never includes the values."""

        def state(*values: str) -> str:
            return "set" if all(values) else "not_set"

        return {
            "supabase": state(self.supabase_url, self.supabase_publishable_key),
            "sarvam": state(self.sarvam_api_key),
            "gemini": state(self.gemini_api_key),
        }

    @property
    def jwks_url(self) -> str:
        if self.supabase_jwks_url:
            return self.supabase_jwks_url
        return f"{self.supabase_url.rstrip('/')}/auth/v1/.well-known/jwks.json"


@lru_cache
def get_settings() -> Settings:
    return Settings()
