"""Thin PostgREST client that forwards the *user's* access token, so Supabase
row-level security applies to every read/write. Use the secret key only for
admin jobs (seeding), never for user-scoped queries."""

import httpx

from ..config import Settings

# One pooled client for the whole process: a fresh TLS handshake per call added
# ~1 s to every query.
_shared: httpx.AsyncClient | None = None


def shared_client() -> httpx.AsyncClient:
    global _shared
    if _shared is None or _shared.is_closed:
        _shared = httpx.AsyncClient(timeout=10, limits=httpx.Limits(max_keepalive_connections=20))
    return _shared


async def close_shared_client() -> None:
    if _shared is not None and not _shared.is_closed:
        await _shared.aclose()


class SupabaseREST:
    def __init__(self, settings: Settings, user_token: str, client: httpx.AsyncClient | None = None):
        self._base = settings.supabase_url.rstrip("/") + "/rest/v1"
        self._headers = {
            "apikey": settings.supabase_publishable_key,
            "Authorization": f"Bearer {user_token}",
        }
        self._client = client

    async def _request(self, method: str, table: str, *, params: dict[str, str], json=None, prefer: str | None = None):
        headers = dict(self._headers)
        if prefer:
            headers["Prefer"] = prefer
        client = self._client or shared_client()
        resp = await client.request(method, f"{self._base}/{table}", params=params, json=json, headers=headers)
        resp.raise_for_status()
        return resp.json() if resp.content else []

    async def select(self, table: str, params: dict[str, str]) -> list[dict]:
        return await self._request("GET", table, params=params)

    async def insert(self, table: str, rows: dict | list[dict]) -> list[dict]:
        return await self._request("POST", table, params={}, json=rows, prefer="return=representation")

    async def upsert(self, table: str, rows: list[dict], on_conflict: str) -> list[dict]:
        """Insert, ignoring rows that hit the unique constraint `on_conflict`."""
        return await self._request(
            "POST", table, params={"on_conflict": on_conflict}, json=rows, prefer="resolution=ignore-duplicates"
        )

    async def rpc(self, function: str, args: dict) -> dict:
        """Call a Postgres function exposed via PostgREST (runs with the user's JWT)."""
        return await self._request("POST", f"rpc/{function}", params={}, json=args)

    async def delete(self, table: str, params: dict[str, str]) -> list[dict]:
        if not params:
            raise ValueError("refusing an unfiltered delete")
        return await self._request("DELETE", table, params=params)

    async def update(self, table: str, params: dict[str, str], values: dict) -> list[dict]:
        """PATCH rows matching PostgREST filters in `params` (e.g. {"id": "eq.<uuid>"})."""
        if not params:
            raise ValueError("refusing an unfiltered update")
        return await self._request("PATCH", table, params=params, json=values, prefer="return=representation")
