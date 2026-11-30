"""Reminders the patient set (tap + confirm sheet) or confirmed by voice (pending action).

The phone schedules the actual notification; the server keeps the list so it survives
reinstalls and shows on every device. Status changes are patient actions.
"""

from datetime import UTC, datetime, timedelta
from typing import Literal
from zoneinfo import ZoneInfo

from fastapi import APIRouter, Depends, HTTPException, Path, Query
from pydantic import BaseModel, Field

from ..auth import CurrentUser, get_current_user
from ..config import Settings, get_settings
from ..services.supabase_rest import SupabaseREST

router = APIRouter(prefix="/api/v1/reminders", tags=["reminders"])
IST = ZoneInfo("Asia/Kolkata")
FIELDS = "id,title,scheduled_at,timezone,status,journey_step_id,created_at"


class ReminderCreate(BaseModel):
    title: str = Field(min_length=1, max_length=120)
    scheduled_at: datetime  # local time if no offset (Asia/Kolkata)
    journey_step_id: str | None = Field(None, pattern=r"^[0-9a-fA-F-]{36}$")


class ReminderUpdate(BaseModel):
    status: Literal["scheduled", "completed", "cancelled", "permission_unavailable"]


@router.get("")
async def list_reminders(
    patient_id: str | None = Query(None, pattern=r"^[0-9a-fA-F-]{36}$"),
    user: CurrentUser = Depends(get_current_user),
    settings: Settings = Depends(get_settings),
) -> dict:
    """Own reminders, or (read-only) those of a patient who shared reminders with me (RLS)."""
    since = (datetime.now(UTC) - timedelta(days=1)).isoformat()
    rows = await SupabaseREST(settings, user.token).select(
        "reminders",
        {
            "select": FIELDS,
            "scheduled_at": f"gte.{since}",
            "order": "scheduled_at.asc",
            "limit": "50",
            "user_id": f"eq.{patient_id or user.id}",
        },
    )
    return {"reminders": rows}


@router.post("")
async def create_reminder(
    body: ReminderCreate, user: CurrentUser = Depends(get_current_user), settings: Settings = Depends(get_settings)
) -> dict:
    when = body.scheduled_at if body.scheduled_at.tzinfo else body.scheduled_at.replace(tzinfo=IST)
    if when < datetime.now(UTC) - timedelta(minutes=1):
        raise HTTPException(422, detail="reminder_in_the_past")
    rows = await SupabaseREST(settings, user.token).insert(
        "reminders",
        {
            "title": body.title.strip(),
            "scheduled_at": when.isoformat(),
            "timezone": "Asia/Kolkata",
            "journey_step_id": body.journey_step_id,
        },
    )
    return rows[0]


@router.patch("/{reminder_id}")
async def update_reminder(
    body: ReminderUpdate,
    reminder_id: str = Path(..., pattern=r"^[0-9a-fA-F-]{36}$"),
    user: CurrentUser = Depends(get_current_user),
    settings: Settings = Depends(get_settings),
) -> dict:
    rows = await SupabaseREST(settings, user.token).update(
        "reminders", {"id": f"eq.{reminder_id}"}, {"status": body.status}
    )
    if not rows:
        raise HTTPException(404, detail="reminder_not_found")
    return rows[0]
