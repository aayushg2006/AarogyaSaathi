"""Thin PostgREST client that forwards the *user's* access token, so Supabase
row-level security applies to every read/write. Use the secret key only for
admin jobs (seeding), never for user-scoped queries."""

import httpx

from ..config import Settings


class SupabaseREST:
    def __init__(self, settings: Settings, user_token: str, client: httpx.AsyncClient | None = None):
        self._base = settings.supabase_url.rstrip("/") + "/rest/v1"
        self._headers = {
            "apikey": settings.supabase_publishable_key,
            "Authorization": f"Bearer {user_token}",
        }
        self._client = client

    async def select(self, table: str, params: dict[str, str]) -> list[dict]:
        client = self._client or httpx.AsyncClient(timeout=10)
        try:
            resp = await client.get(f"{self._base}/{table}", params=params, headers=self._headers)
        finally:
            if self._client is None:
                await client.aclose()
        resp.raise_for_status()
        return resp.json()
