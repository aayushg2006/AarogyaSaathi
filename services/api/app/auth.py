"""Verify Supabase access tokens on every protected request.

Supabase projects sign tokens either with asymmetric JWT signing keys
(verified through the project's JWKS endpoint) or, on older projects, with a
shared HS256 secret. Both are supported; identity always comes from the
verified token, never from client-supplied fields.
"""

from dataclasses import dataclass
from functools import lru_cache

import jwt
from fastapi import Depends, HTTPException, status
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer

from .config import Settings, get_settings

bearer = HTTPBearer(auto_error=False)


@dataclass(frozen=True)
class CurrentUser:
    id: str
    phone: str | None
    token: str


@lru_cache
def _jwks_client(url: str) -> jwt.PyJWKClient:
    return jwt.PyJWKClient(url, cache_keys=True)


def decode_token(token: str, settings: Settings) -> dict:
    header = jwt.get_unverified_header(token)
    alg = header.get("alg", "")
    if alg == "HS256":
        if not settings.supabase_jwt_secret:
            raise jwt.InvalidTokenError("HS256 token but no legacy secret configured")
        key = settings.supabase_jwt_secret
    else:
        key = _jwks_client(settings.jwks_url).get_signing_key_from_jwt(token).key
    return jwt.decode(
        token,
        key,
        algorithms=["HS256", "RS256", "ES256"],
        audience=settings.supabase_jwt_audience,
        # Small clock differences between Supabase, this server and phones made fresh
        # tokens look "not yet valid" (iat). 60 s leeway; expiry is still enforced.
        leeway=60,
    )


def get_current_user(
    creds: HTTPAuthorizationCredentials | None = Depends(bearer),
    settings: Settings = Depends(get_settings),
) -> CurrentUser:
    if creds is None or creds.scheme.lower() != "bearer":
        raise HTTPException(status.HTTP_401_UNAUTHORIZED, detail="missing_token")
    if not settings.supabase_url:
        # Keyless start (docker compose up without .env): the app runs in demo mode.
        raise HTTPException(status.HTTP_503_SERVICE_UNAVAILABLE, detail="key_not_set")
    try:
        claims = decode_token(creds.credentials, settings)
    except jwt.PyJWTError as exc:
        raise HTTPException(status.HTTP_401_UNAUTHORIZED, detail="invalid_token") from exc
    sub = claims.get("sub")
    if not sub:
        raise HTTPException(status.HTTP_401_UNAUTHORIZED, detail="invalid_token")
    return CurrentUser(id=sub, phone=claims.get("phone"), token=creds.credentials)
