"""Caregiver mode: the patient invites a family member with a 6-digit code, chooses what
they may see (read-only), and can revoke at any time. RLS enforces every read."""

import secrets
from typing import Literal

import httpx
from fastapi import APIRouter, Depends, HTTPException, Path
from pydantic import BaseModel

from ..auth import CurrentUser, get_current_user
from ..config import Settings, get_settings
from ..services.supabase_rest import SupabaseREST

router = APIRouter(prefix="/api/v1/caregivers", tags=["caregivers"])
LINK_FIELDS = (
    "id,patient_id,caregiver_id,status,permissions,code_expires_at,patient_name,caregiver_name,created_at,accepted_at"
)


class Permissions(BaseModel):
    journey: bool = True
    reminders: bool = True
    documents: bool = False


class InviteRequest(BaseModel):
    permissions: Permissions = Permissions()


class AcceptRequest(BaseModel):
    code: str


class LinkUpdate(BaseModel):
    status: Literal["revoked"] | None = None
    permissions: Permissions | None = None


@router.post("/invite")
async def invite(
    body: InviteRequest, user: CurrentUser = Depends(get_current_user), settings: Settings = Depends(get_settings)
) -> dict:
    db = SupabaseREST(settings, user.token)
    profile = await db.select("profiles", {"select": "display_name", "id": f"eq.{user.id}"})
    name = (profile[0].get("display_name") if profile else None) or None
    for _ in range(5):  # retry on the (rare) code collision
        code = f"{secrets.randbelow(1_000_000):06d}"
        try:
            rows = await db.insert(
                "caregiver_links",
                {"invite_code": code, "permissions": body.permissions.model_dump(), "patient_name": name},
            )
            return {"id": rows[0]["id"], "code": code, "expires_at": rows[0].get("code_expires_at")}
        except httpx.HTTPStatusError as exc:
            if exc.response.status_code != 409:
                raise
    raise HTTPException(503, detail="try_again")


@router.get("")
async def list_links(user: CurrentUser = Depends(get_current_user), settings: Settings = Depends(get_settings)) -> dict:
    rows = await SupabaseREST(settings, user.token).select(
        "caregiver_links", {"select": LINK_FIELDS, "status": "neq.revoked", "order": "created_at.desc"}
    )
    return {
        # People who help me (I am the patient).
        "my_helpers": [r for r in rows if r["patient_id"] == user.id],
        # People I help (I am the caregiver); only active links are visible to me.
        "i_help": [r for r in rows if r.get("caregiver_id") == user.id and r["status"] == "active"],
    }


@router.post("/accept")
async def accept(
    body: AcceptRequest, user: CurrentUser = Depends(get_current_user), settings: Settings = Depends(get_settings)
) -> dict:
    code = body.code.strip()
    if not code.isdigit() or len(code) != 6:
        raise HTTPException(422, detail="invalid_code")
    try:
        link = await SupabaseREST(settings, user.token).rpc("accept_caregiver_invite", {"code": code})
    except httpx.HTTPStatusError as exc:
        raise HTTPException(404, detail="invalid_or_expired_code") from exc
    return {"id": link["id"], "patient_id": link["patient_id"], "patient_name": link.get("patient_name")}


@router.patch("/{link_id}")
async def update_link(
    body: LinkUpdate,
    link_id: str = Path(..., pattern=r"^[0-9a-fA-F-]{36}$"),
    user: CurrentUser = Depends(get_current_user),
    settings: Settings = Depends(get_settings),
) -> dict:
    """Patient revokes or changes permissions (RLS: only the patient can write)."""
    values: dict = {}
    if body.status:
        values["status"] = body.status
    if body.permissions:
        values["permissions"] = body.permissions.model_dump()
    if not values:
        raise HTTPException(422, detail="nothing_to_change")
    rows = await SupabaseREST(settings, user.token).update(
        "caregiver_links", {"id": f"eq.{link_id}", "patient_id": f"eq.{user.id}"}, values
    )
    if not rows:
        raise HTTPException(404, detail="link_not_found")
    return rows[0]
