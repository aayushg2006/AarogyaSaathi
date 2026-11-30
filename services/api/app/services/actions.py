"""Execute a pending action after the patient explicitly confirmed it.

Only allow-listed fields from the stored payload are written, always with the
user's JWT (RLS). Expired or already-handled actions are refused.
"""

from datetime import UTC, datetime, time
from zoneinfo import ZoneInfo

from .supabase_rest import SupabaseREST

IST = ZoneInfo("Asia/Kolkata")
DEFAULT_JOURNEY_TITLE = "Mera safar"


class ActionError(Exception):
    def __init__(self, code: str):
        super().__init__(code)
        self.code = code


def _due_at(day: str | None) -> str | None:
    """A documented date becomes 09:00 IST that day (display only; no clinical meaning)."""
    if not day:
        return None
    return datetime.combine(datetime.fromisoformat(day).date(), time(9, 0), IST).isoformat()


async def _active_journey_id(db: SupabaseREST, user_id: str) -> str:
    rows = await db.select(
        "care_journeys",
        {"select": "id", "status": "eq.active", "user_id": f"eq.{user_id}", "order": "created_at.desc", "limit": "1"},
    )
    if rows:
        return rows[0]["id"]
    created = await db.insert("care_journeys", {"title": DEFAULT_JOURNEY_TITLE})
    return created[0]["id"]


async def load_open_action(db: SupabaseREST, action_id: str) -> dict:
    rows = await db.select(
        "pending_actions",
        {"select": "id,action_type,payload_json,status,expires_at,conversation_id", "id": f"eq.{action_id}"},
    )
    if not rows:
        raise ActionError("action_not_found")
    action = rows[0]
    if action["status"] != "proposed":
        raise ActionError("action_already_handled")
    if datetime.fromisoformat(action["expires_at"]) < datetime.now(UTC):
        await db.update("pending_actions", {"id": f"eq.{action_id}"}, {"status": "expired"})
        raise ActionError("action_expired")
    return action


async def execute_action(db: SupabaseREST, user_id: str, action: dict) -> dict:
    kind, p = action["action_type"], action["payload_json"]
    if kind == "create_journey_step":
        journey_id = await _active_journey_id(db, user_id)
        rows = await db.insert(
            "journey_steps",
            {
                "journey_id": journey_id,
                "title": p["title"],
                "step_type": p["step_type"],
                "description": p.get("description"),
                "due_at": _due_at(p.get("due_date")),
                "status": "planned",
                # Steps proposed from a reviewed prescription keep it as their source.
                "source_type": "prescription_review" if p.get("source_type") == "prescription_review" else "voice",
                "source_id": p.get("source_id") if p.get("source_type") == "prescription_review" else action["id"],
            },
        )
        result = {"journey_step_id": rows[0]["id"]}
    elif kind == "update_step_status":
        values: dict = {"status": p["status"]}
        if p["status"] == "completed":
            values["completed_at"] = datetime.now(UTC).isoformat()
        if p["status"] == "postponed" and p.get("new_due_date"):
            values["due_at"] = _due_at(p["new_due_date"])
        rows = await db.update("journey_steps", {"id": f"eq.{p['step_id']}"}, values)
        if not rows:
            raise ActionError("step_not_found")
        result = {"journey_step_id": rows[0]["id"], "status": rows[0]["status"]}
        if p.get("document_id"):  # a report completed this step: link them
            await db.update("prescriptions", {"id": f"eq.{p['document_id']}"}, {"journey_step_id": p["step_id"]})
            result["document_id"] = p["document_id"]
    elif kind == "create_reminder":
        when = datetime.fromisoformat(p["scheduled_at"]).replace(tzinfo=IST)
        rows = await db.insert(
            "reminders",
            {
                "title": p["title"],
                "scheduled_at": when.isoformat(),
                "timezone": "Asia/Kolkata",
                "journey_step_id": p.get("journey_step_id"),
            },
        )
        result = {"reminder_id": rows[0]["id"], "scheduled_at": rows[0]["scheduled_at"]}
    elif kind == "update_profile":
        value = int(p["value"]) if p["field"] == "age" else p["value"]
        await db.update("profiles", {"id": f"eq.{user_id}"}, {p["field"]: value})
        result = {"field": p["field"]}
    else:
        raise ActionError("unknown_action_type")

    await db.update("pending_actions", {"id": f"eq.{action['id']}"}, {"status": "confirmed"})
    return {"action_id": action["id"], "action_type": kind, **result}


async def reject_action(db: SupabaseREST, action_id: str) -> None:
    await load_open_action(db, action_id)
    await db.update("pending_actions", {"id": f"eq.{action_id}"}, {"status": "rejected"})
