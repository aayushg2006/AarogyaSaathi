"""Tap-to-confirm for proposals the conversation created (the confirm sheet in the app)."""

from fastapi import APIRouter, Depends, HTTPException, Path

from ..auth import CurrentUser, get_current_user
from ..config import Settings, get_settings
from ..services.actions import ActionError, execute_action, load_open_action, reject_action
from ..services.supabase_rest import SupabaseREST

router = APIRouter(prefix="/api/v1/actions", tags=["actions"])

ActionId = Path(..., pattern=r"^[0-9a-fA-F-]{36}$")


@router.post("/{action_id}/confirm")
async def confirm(
    action_id: str = ActionId,
    user: CurrentUser = Depends(get_current_user),
    settings: Settings = Depends(get_settings),
) -> dict:
    db = SupabaseREST(settings, user.token)
    try:
        return await execute_action(db, user.id, await load_open_action(db, action_id))
    except ActionError as exc:
        raise HTTPException(409 if exc.code != "action_not_found" else 404, detail=exc.code) from exc


@router.post("/{action_id}/reject")
async def reject(
    action_id: str = ActionId,
    user: CurrentUser = Depends(get_current_user),
    settings: Settings = Depends(get_settings),
) -> dict:
    db = SupabaseREST(settings, user.token)
    try:
        await reject_action(db, action_id)
    except ActionError as exc:
        raise HTTPException(409 if exc.code != "action_not_found" else 404, detail=exc.code) from exc
    return {"action_id": action_id, "status": "rejected"}
