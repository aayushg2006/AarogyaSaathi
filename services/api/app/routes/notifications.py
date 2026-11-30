"""In-app notifications panel: one feed built from what is already saved.

Nothing new is stored. Each item has a `kind` the app turns into text in the
patient's language, the title as saved, a time, and where a tap should go.
Family items only appear for patients who shared that part with the caller (RLS).
"""

import asyncio
from datetime import UTC, datetime, timedelta

from fastapi import APIRouter, Depends

from ..auth import CurrentUser, get_current_user
from ..config import Settings, get_settings
from ..services.supabase_rest import SupabaseREST
from .journeys import OPEN, _steps

router = APIRouter(prefix="/api/v1/notifications", tags=["notifications"])

SOON = timedelta(hours=48)


def _when(value: str | None) -> datetime | None:
    if not value:
        return None
    try:
        d = datetime.fromisoformat(value.replace("Z", "+00:00"))
    except ValueError:
        return None
    return d if d.tzinfo else d.replace(tzinfo=UTC)


def _step_items(steps: list[dict], now: datetime, patient: dict | None = None) -> list[dict]:
    out = []
    for s in steps:
        due = _when(s.get("due_at"))
        if s["status"] not in OPEN or not due:
            continue
        if due < now:
            kind = "step_overdue"
        elif due - now <= SOON:
            kind = "step_due_soon"
        else:
            continue
        item = {"id": f"step:{s['id']}", "kind": kind, "title": s["title"], "at": due.isoformat(), "route": "/journey"}
        if patient:
            item |= {
                "kind": f"family_{kind}",
                "patient_name": patient.get("patient_name"),
                "patient_id": patient["patient_id"],
                "route": "/family",
            }
        out.append(item)
    return out


@router.get("")
async def feed(user: CurrentUser = Depends(get_current_user), settings: Settings = Depends(get_settings)) -> dict:
    db = SupabaseREST(settings, user.token)
    now = datetime.now(UTC)
    since = (now - timedelta(days=1)).isoformat()
    week = (now - timedelta(days=7)).isoformat()

    steps, reminders, links, docs, proposals = await asyncio.gather(
        _steps(db, user.id),
        db.select(
            "reminders",
            {
                "select": "id,title,scheduled_at,status",
                "user_id": f"eq.{user.id}",
                "status": "eq.scheduled",
                "scheduled_at": f"gte.{since}",
                "order": "scheduled_at.asc",
                "limit": "20",
            },
        ),
        db.select(
            "caregiver_links",
            {
                "select": "id,patient_id,caregiver_id,status,permissions,patient_name,caregiver_name,accepted_at",
                "status": "eq.active",
            },
        ),
        db.select(
            "prescriptions",
            {
                "select": "id,doc_type,created_at",
                "user_id": f"eq.{user.id}",
                "created_at": f"gte.{week}",
                "order": "created_at.desc",
                "limit": "5",
            },
        ),
        db.select(
            "pending_actions",
            {
                "select": "id,created_at",
                "user_id": f"eq.{user.id}",
                "status": "eq.proposed",
                "created_at": f"gte.{since}",
            },
        ),
        return_exceptions=True,
    )

    def ok(x):
        return x if isinstance(x, list) else []

    items = _step_items(ok(steps), now)
    for r in ok(reminders):
        at = _when(r["scheduled_at"])
        if not at:
            continue
        if at < now:
            kind = "reminder_missed"
        elif at - now <= SOON:
            kind = "reminder_soon"
        else:
            continue
        items.append(
            {"id": f"rem:{r['id']}", "kind": kind, "title": r["title"], "at": at.isoformat(), "route": "/reminders"}
        )
    for d in ok(docs):
        items.append(
            {
                "id": f"doc:{d['id']}",
                "kind": "report_saved" if d.get("doc_type") == "report" else "prescription_saved",
                "title": "",
                "at": d["created_at"],
                "route": "/records",
            }
        )
    pending = ok(proposals)
    if pending:
        items.append(
            {
                "id": "pending",
                "kind": "awaiting_confirm",
                "title": str(len(pending)),
                "at": max(p["created_at"] for p in pending),
                "route": "/voice",
            }
        )

    helped = []
    for link in ok(links):
        if link["patient_id"] == user.id and (link.get("accepted_at") or "") >= week:
            items.append(
                {
                    "id": f"link:{link['id']}",
                    "kind": "helper_joined",
                    "title": link.get("caregiver_name") or "",
                    "at": link["accepted_at"],
                    "route": "/family",
                }
            )
        elif link.get("caregiver_id") == user.id and (link.get("permissions") or {}).get("journey"):
            helped.append(link)
    family = await asyncio.gather(*[_steps(db, h["patient_id"]) for h in helped], return_exceptions=True)
    for link, fsteps in zip(helped, family, strict=True):
        items += _step_items(ok(fsteps), now, link)

    # Overdue and missed first, then what is coming soonest, then recent news.
    rank = {"step_overdue": 0, "family_step_overdue": 0, "reminder_missed": 0, "awaiting_confirm": 0}
    items.sort(key=lambda i: (rank.get(i["kind"], 1), abs((_when(i["at"]) or now) - now)))
    return {"items": items[:50], "count": len(items)}
