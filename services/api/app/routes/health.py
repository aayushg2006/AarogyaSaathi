import httpx
from fastapi import APIRouter, Depends

from .. import __version__
from ..config import Settings, get_settings

router = APIRouter(tags=["health"])


@router.get("/health")
async def health(settings: Settings = Depends(get_settings)) -> dict:
    """Liveness + whether Supabase answers (free projects pause after a week idle)."""
    supabase = "not_configured"
    if settings.supabase_url:
        try:
            async with httpx.AsyncClient(timeout=3) as c:
                r = await c.get(
                    settings.supabase_url.rstrip("/") + "/auth/v1/health",
                    headers={"apikey": settings.supabase_publishable_key},
                )
            supabase = "ok" if r.status_code < 500 else f"http_{r.status_code}"
        except httpx.HTTPError:
            supabase = "unreachable"
    return {
        "status": "ok",
        "version": __version__,
        "env": settings.app_env,
        "supabase": supabase,
        "stt_primary": settings.stt_primary,
        "keys": settings.key_status(),
        "demo_mode": not settings.supabase_url,
    }
