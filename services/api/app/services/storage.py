"""Supabase Storage with the *user's* JWT, so storage RLS (owner folder) applies."""

from ..config import Settings
from .supabase_rest import shared_client

BUCKET = "prescription-images"


class StorageError(Exception):
    pass


def _headers(settings: Settings, token: str, content_type: str | None = None) -> dict[str, str]:
    h = {"apikey": settings.supabase_publishable_key, "Authorization": f"Bearer {token}"}
    if content_type:
        h["Content-Type"] = content_type
    return h


async def upload(settings: Settings, token: str, path: str, data: bytes, content_type: str) -> None:
    url = f"{settings.supabase_url.rstrip('/')}/storage/v1/object/{BUCKET}/{path}"
    resp = await shared_client().post(url, content=data, headers=_headers(settings, token, content_type))
    if resp.status_code >= 400:
        raise StorageError(f"upload http {resp.status_code}")


async def download(settings: Settings, token: str, path: str) -> bytes:
    url = f"{settings.supabase_url.rstrip('/')}/storage/v1/object/authenticated/{BUCKET}/{path}"
    resp = await shared_client().get(url, headers=_headers(settings, token))
    if resp.status_code >= 400:
        raise StorageError(f"download http {resp.status_code}")
    return resp.content
