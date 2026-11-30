"""The patient's confirmed journey: steps, the next step, and patient-driven status changes.

Status changes here come from an explicit tap + confirm sheet in the app (the patient is
the actor). LLM-proposed changes still go through pending_actions.
"""

from datetime import UTC, date, datetime, time
from typing import Literal
from zoneinfo import ZoneInfo

from fastapi import APIRouter, Depends, HTTPException, Path, Query
from pydantic import BaseModel

from ..auth import CurrentUser, get_current_user
from ..config import Settings, get_settings
from ..services.supabase_rest import SupabaseREST

router = APIRouter(prefix="/api/v1/journeys", tags=["journeys"])

IST = ZoneInfo("Asia/Kolkata")
OPEN = {"planned", "upcoming", "postponed", "needs_confirmation"}
STEP_FIELDS = "id,title,description,step_type,due_at,status,source_type,source_id,completed_at,created_at"


class StepUpdate(BaseModel):
    status: Literal["completed", "postponed", "not_applicable", "planned"]
    due_date: date | None = None  # required when postponing


def _order(steps: list[dict]) -> list[dict]:
    """Open steps first (earliest due, undated last, then oldest), then finished ones."""

    def key(s: dict):
        open_ = s["status"] in OPEN
        due = s.get("due_at") or "9999"
        return (0 if open_ else 1, due if open_ else "", s.get("created_at") or "")

    return sorted(steps, key=key)


async def _steps(db: SupabaseREST, owner_id: str) -> list[dict]:
    """Steps of one person's active journey (own, or a patient I care for — RLS decides)."""
    rows = await db.select(
        "journey_steps",
        {
            "select": f"{STEP_FIELDS},care_journeys!inner(status,user_id)",
            "care_journeys.status": "eq.active",
            "care_journeys.user_id": f"eq.{owner_id}",
            "limit": "100",
        },
    )
    for r in rows:
        r.pop("care_journeys", None)
    return _order(rows)


@router.get("/current")
async def current(
    patient_id: str | None = Query(None, pattern=r"^[0-9a-fA-F-]{36}$"),
    user: CurrentUser = Depends(get_current_user),
    settings: Settings = Depends(get_settings),
) -> dict:
    """Own journey, or (read-only) a patient who made the caller their caregiver."""
    steps = await _steps(SupabaseREST(settings, user.token), patient_id or user.id)
    return {
        "steps": steps,
        "counts": {
            "open": sum(1 for s in steps if s["status"] in OPEN),
            "done": sum(1 for s in steps if s["status"] == "completed"),
        },
    }


@router.get("/next")
async def next_step(user: CurrentUser = Depends(get_current_user), settings: Settings = Depends(get_settings)) -> dict:
    steps = await _steps(SupabaseREST(settings, user.token), user.id)
    open_steps = [s for s in steps if s["status"] in OPEN]
    return {
        "next": open_steps[0] if open_steps else None,
        "pending_count": len(open_steps),
        "done_count": sum(1 for s in steps if s["status"] == "completed"),
    }


@router.patch("/steps/{step_id}")
async def update_step(
    body: StepUpdate,
    step_id: str = Path(..., pattern=r"^[0-9a-fA-F-]{36}$"),
    user: CurrentUser = Depends(get_current_user),
    settings: Settings = Depends(get_settings),
) -> dict:
    if body.status == "postponed" and body.due_date is None:
        raise HTTPException(422, detail="postpone_needs_date")
    values: dict = {"status": body.status, "completed_at": None}
    if body.status == "completed":
        values["completed_at"] = datetime.now(UTC).isoformat()
    if body.due_date is not None:
        values["due_at"] = datetime.combine(body.due_date, time(9, 0), IST).isoformat()
    rows = await SupabaseREST(settings, user.token).update("journey_steps", {"id": f"eq.{step_id}"}, values)
    if not rows:  # not found or not the caller's (RLS)
        raise HTTPException(404, detail="step_not_found")
    return rows[0]
