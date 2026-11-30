"""Allow-listed tools the conversation model may call.

Read tools return only the signed-in user's rows (RLS via the user's JWT).
Write tools never write: they create a `pending_actions` row that the patient must
confirm with a tap or a spoken "haan" (see services/actions.py).
"""

import re
from datetime import date, datetime
from typing import Any

from ..services import places
from ..services.geo import rank_by_distance
from ..services.supabase_rest import SupabaseREST

OPEN_STEP_STATUSES = "(planned,upcoming,postponed,needs_confirmation)"
STEP_TYPES = ["test", "follow_up", "referral", "other"]
STEP_STATUSES = ["completed", "postponed", "not_applicable", "planned"]
PROFILE_FIELDS = ["display_name", "age", "city", "preferred_language"]
LANGS = ["hi", "hi-Latn", "en", "mr"]

TOOL_DECLARATIONS: list[dict[str, Any]] = [
    {
        "name": "get_profile",
        "description": "The patient's saved profile: name, age, city, preferred language.",
        "parameters": {"type": "object", "properties": {}},
    },
    {
        "name": "get_next_steps",
        "description": "Pending steps in the patient's confirmed healthcare journey, earliest due first. "
        "Use for 'what should I do next', 'which tests are pending'.",
        "parameters": {"type": "object", "properties": {}},
    },
    {
        "name": "get_journey",
        "description": "All recent journey steps including completed ones, with status, due date and source.",
        "parameters": {"type": "object", "properties": {}},
    },
    {
        "name": "get_prescription_items",
        "description": "Fields read from the patient's recent prescriptions with their status "
        "(readable / unclear / confirmed). Text is exactly as written; never fill gaps.",
        "parameters": {"type": "object", "properties": {}},
    },
    {
        "name": "search_facilities",
        "description": "Search the curated facility directory. Returns an empty list when nothing matches; "
        "never invent facilities, timings, prices or appointment slots.",
        "parameters": {
            "type": "object",
            "properties": {
                "service": {
                    "type": "string",
                    "description": "Uppercase service code, e.g. CBC, THYROID_PROFILE, HBA1C, ULTRASOUND, XRAY, ECG.",
                },
                "facility_type": {"type": "string", "enum": ["hospital", "clinic", "diagnostic_lab", "pharmacy"]},
            },
        },
    },
    {
        "name": "get_family_journeys",
        "description": "For a caregiver: open steps of family members who shared their journey with this user "
        "(e.g. 'meri maa ke kaun se tests baaki hain?'). Read-only. Empty if nobody shared.",
        "parameters": {"type": "object", "properties": {}},
    },
    {
        "name": "find_document",
        "description": "Find the patient's saved prescriptions and lab reports, newest first, optionally by a test "
        "name or kind (e.g. 'thyroid report', 'last prescription'). Returns what each document is, its date and "
        "the tests it covers. Never interpret report values.",
        "parameters": {
            "type": "object",
            "properties": {
                "query": {"type": "string", "description": "Test or topic words, e.g. 'thyroid', 'CBC'."},
                "doc_type": {"type": "string", "enum": ["prescription", "report"]},
            },
        },
    },
    {
        "name": "propose_journey_step",
        "description": "Propose adding a step the patient described (e.g. a test or follow-up their doctor "
        "asked for). Saved only after the patient confirms.",
        "parameters": {
            "type": "object",
            "properties": {
                "title": {"type": "string", "description": "Short title, medical term in English, e.g. 'CBC test'."},
                "step_type": {"type": "string", "enum": STEP_TYPES},
                "due_date": {"type": "string", "description": "YYYY-MM-DD only if the patient said a date."},
                "description": {"type": "string"},
            },
            "required": ["title", "step_type"],
        },
    },
    {
        "name": "propose_step_status",
        "description": "Propose changing a journey step's status after the patient says it is done, "
        "postponed (with a new date) or not applicable. Saved only after confirmation.",
        "parameters": {
            "type": "object",
            "properties": {
                "step_id": {"type": "string", "description": "id from get_next_steps / get_journey."},
                "status": {"type": "string", "enum": STEP_STATUSES},
                "new_due_date": {"type": "string", "description": "YYYY-MM-DD, only when postponing."},
            },
            "required": ["step_id", "status"],
        },
    },
    {
        "name": "propose_reminder",
        "description": "Propose a reminder at a date and time the patient agreed to. Saved only after confirmation.",
        "parameters": {
            "type": "object",
            "properties": {
                "title": {"type": "string"},
                "scheduled_at": {"type": "string", "description": "ISO 8601 local time, e.g. 2026-12-01T09:00:00"},
                "journey_step_id": {"type": "string"},
            },
            "required": ["title", "scheduled_at"],
        },
    },
    {
        "name": "propose_profile_update",
        "description": "Propose correcting one profile field the patient stated, e.g. 'my age is 65, not 62'.",
        "parameters": {
            "type": "object",
            "properties": {
                "field": {"type": "string", "enum": PROFILE_FIELDS},
                "value": {"type": "string"},
            },
            "required": ["field", "value"],
        },
    },
]


def same_step_key(title: str) -> str:
    """'CBC test' == 'CBC'; 'Thyroid Profile (T3, T4, TSH)' == 'thyroid profile test'."""
    t = re.sub(r"\([^)]*\)", " ", title.lower())
    t = re.sub(r"\b(tests?|investigations?|jaanch|janch)\b", " ", t)
    return re.sub(r"[^a-z0-9ऀ-ॿ]+", " ", t).strip()


async def open_step_keys(db: SupabaseREST, user_id: str) -> dict[str, dict]:
    rows = await db.select(
        "journey_steps",
        {
            "select": "id,title,status,care_journeys!inner(status,user_id)",
            "care_journeys.status": "eq.active",
            "care_journeys.user_id": f"eq.{user_id}",
            "status": f"in.{OPEN_STEP_STATUSES}",
        },
    )
    return {same_step_key(r["title"]): r for r in rows}


class ToolError(Exception):
    """Bad arguments from the model; reported back to it, never executed."""


def _iso_date(value: str | None) -> str | None:
    if not value:
        return None
    try:
        return date.fromisoformat(value[:10]).isoformat()
    except ValueError as exc:
        raise ToolError(f"invalid date {value!r}, use YYYY-MM-DD") from exc


class ChatToolbox:
    def __init__(
        self,
        db: SupabaseREST,
        user_id: str,
        conversation_id: str,
        lat: float | None = None,
        lng: float | None = None,
    ):
        self.db, self.user_id, self.conversation_id = db, user_id, conversation_id
        self.lat, self.lng = lat, lng
        self.proposals: list[dict] = []

    async def call(self, name: str, args: dict[str, Any]) -> dict[str, Any]:
        handler = getattr(self, f"_t_{name}", None)
        if handler is None:
            return {"error": f"unknown tool {name}"}
        try:
            return await handler(**(args or {}))
        except ToolError as exc:
            return {"error": str(exc)}
        except TypeError as exc:
            return {"error": f"bad arguments: {exc}"}

    # ---------- read ----------
    async def _t_get_profile(self) -> dict:
        rows = await self.db.select(
            "profiles", {"select": "display_name,age,city,preferred_language", "id": f"eq.{self.user_id}"}
        )
        return {"profile": rows[0] if rows else None}

    async def _steps(self, params: dict[str, str]) -> list[dict]:
        base = {
            "select": "id,title,step_type,due_at,status,source_type,completed_at,care_journeys!inner(status,user_id)",
            "care_journeys.status": "eq.active",
            "care_journeys.user_id": f"eq.{self.user_id}",
        }
        rows = await self.db.select("journey_steps", {**base, **params})
        for r in rows:
            r.pop("care_journeys", None)
        return rows

    async def _t_get_next_steps(self) -> dict:
        steps = await self._steps(
            {"status": f"in.{OPEN_STEP_STATUSES}", "order": "due_at.asc.nullslast", "limit": "10"}
        )
        return {"pending_steps": steps, "count": len(steps)}

    async def _t_get_journey(self) -> dict:
        steps = await self._steps({"order": "created_at.desc", "limit": "30"})
        return {"steps": steps, "count": len(steps)}

    async def _t_get_prescription_items(self) -> dict:
        rows = await self.db.select(
            "prescriptions",
            {
                "select": "id,created_at,status,"
                "explanation,prescription_items(item_group,item_index,field_key,extracted_text,user_confirmed_text,field_status)",
                "order": "created_at.desc",
                "limit": "3",
                "user_id": f"eq.{self.user_id}",
            },
        )
        return {
            "prescriptions": rows,
            "note": "Text is as written on the prescription. Items with field_status 'unclear' must be "
            "described as unreadable: ask the patient to confirm with their pharmacist/doctor.",
        }

    async def _t_search_facilities(self, service: str | None = None, facility_type: str | None = None) -> dict:
        params = {
            "select": "id,name,facility_type,address,latitude,longitude,phone,services,last_verified_at,is_demo",
            "is_active": "eq.true",
        }
        if service:
            params["services"] = f"cs.{{{service.strip().upper().replace(' ', '_')}}}"
        if facility_type:
            params["facility_type"] = f"eq.{facility_type}"
        rows = await self.db.select("facilities", params)
        nearby: list[dict] = []
        if self.lat is not None and self.lng is not None:
            rows = rank_by_distance(rows, self.lat, self.lng, radius_km=15, limit=3)
            location_note = "distance_km is approximate straight-line distance"
            kind = {"diagnostic_lab": "lab", "hospital": "hospital", "clinic": "clinic", "pharmacy": "pharmacy"}.get(
                facility_type or "diagnostic_lab", "lab"
            )
            try:  # real places near the patient (OpenStreetMap)
                nearby = await places.search(self.lat, self.lng, kind, radius_km=5, limit=5)
            except places.PlacesError:
                nearby = []
        else:
            rows = rows[:5]
            location_note = "patient location unknown; no distances. Suggest opening the Find (Khojein) tab."
        return {
            "nearby_openstreetmap": [
                {k: p[k] for k in ("name", "kind", "distance_km", "address", "phone")} for p in nearby
            ],
            "facilities": rows,
            "count": len(rows) + len(nearby),
            "notes": [
                location_note,
                "nearby_openstreetmap entries are real places listed on OpenStreetMap; which tests they offer "
                "is NOT known — never say a place offers a specific test unless its listed services say so.",
                "Listed services are from our directory; availability, timings and prices are NOT verified. "
                "Tell the patient to call the centre to confirm.",
                "Records with is_demo=true are fictional demo data and must be called DEMO.",
            ],
        }

    async def _t_get_family_journeys(self) -> dict:
        links = await self.db.select(
            "caregiver_links",
            {
                "select": "patient_id,patient_name,permissions",
                "caregiver_id": f"eq.{self.user_id}",
                "status": "eq.active",
            },
        )
        family = []
        for link in links:
            if not (link.get("permissions") or {}).get("journey"):
                continue
            steps = await self.db.select(
                "journey_steps",
                {
                    "select": "title,step_type,due_at,status,care_journeys!inner(status,user_id)",
                    "care_journeys.status": "eq.active",
                    "care_journeys.user_id": f"eq.{link['patient_id']}",
                    "status": f"in.{OPEN_STEP_STATUSES}",
                    "order": "due_at.asc.nullslast",
                },
            )
            for s in steps:
                s.pop("care_journeys", None)
            family.append({"name": link.get("patient_name") or "family member", "pending_steps": steps})
        return {
            "family": family,
            "note": "Read-only view shared by the patient. Do not propose changes to their journey.",
        }

    async def _t_find_document(self, query: str | None = None, doc_type: str | None = None) -> dict:
        params = {
            "select": "id,created_at,doc_type,doc_date,status,explanation,"
            "prescription_items(item_group,field_key,user_confirmed_text,extracted_text)",
            "order": "created_at.desc",
            "limit": "15",
            "status": "neq.failed",
            "user_id": f"eq.{self.user_id}",
        }
        if doc_type in {"prescription", "report"}:
            params["doc_type"] = f"eq.{doc_type}"
        rows = await self.db.select("prescriptions", params)
        key = same_step_key(query or "")
        docs = []
        for r in rows:
            tests = [
                i.get("user_confirmed_text") or i.get("extracted_text")
                for i in r.pop("prescription_items", []) or []
                if i["item_group"] == "test" and (i.get("user_confirmed_text") or i.get("extracted_text"))
            ]
            haystack = same_step_key(" ".join(tests) + " " + (r.get("explanation") or ""))
            if key and key not in haystack:
                continue
            docs.append({**r, "tests": tests})
        return {
            "documents": docs[:5],
            "count": len(docs),
            "note": "Tell the patient they can open it in the Parche tab. Do not interpret any values.",
        }

    # ---------- propose (never write the target table) ----------
    async def _propose(self, action_type: str, payload: dict) -> dict:
        rows = await self.db.insert(
            "pending_actions",
            {"action_type": action_type, "payload_json": payload, "conversation_id": self.conversation_id},
        )
        action = {"id": rows[0]["id"], "action_type": action_type, "payload": payload}
        self.proposals.append(action)
        return {
            "status": "proposed_not_saved",
            "action_id": action["id"],
            "instruction": "Read this back to the patient and ask them to confirm (haan / nahi). It is NOT saved yet.",
        }

    async def _t_propose_journey_step(
        self, title: str, step_type: str, due_date: str | None = None, description: str | None = None
    ) -> dict:
        if step_type not in STEP_TYPES:
            raise ToolError(f"step_type must be one of {STEP_TYPES}")
        title = title.strip()[:120]
        if not title:
            raise ToolError("title is required")
        existing = (await open_step_keys(self.db, self.user_id)).get(same_step_key(title))
        if existing:
            return {
                "status": "already_in_journey",
                "step": {"id": existing["id"], "title": existing["title"]},
                "instruction": "Tell the patient this is already in their journey; do not add it again.",
            }
        payload = {
            "title": title,
            "step_type": step_type,
            "due_date": _iso_date(due_date),
            "description": (description or "").strip()[:300] or None,
        }
        return await self._propose("create_journey_step", payload)

    async def _t_propose_step_status(self, step_id: str, status: str, new_due_date: str | None = None) -> dict:
        if status not in STEP_STATUSES:
            raise ToolError(f"status must be one of {STEP_STATUSES}")
        steps = await self.db.select("journey_steps", {"select": "id,title", "id": f"eq.{step_id}"})
        if not steps:
            raise ToolError("no such step for this patient; call get_next_steps first")
        if status == "postponed" and not new_due_date:
            raise ToolError("postponing needs new_due_date; ask the patient for the new date")
        payload = {
            "step_id": step_id,
            "step_title": steps[0]["title"],
            "status": status,
            "new_due_date": _iso_date(new_due_date),
        }
        return await self._propose("update_step_status", payload)

    async def _t_propose_reminder(self, title: str, scheduled_at: str, journey_step_id: str | None = None) -> dict:
        try:
            when = datetime.fromisoformat(scheduled_at)
        except ValueError as exc:
            raise ToolError("scheduled_at must be ISO 8601, e.g. 2026-12-01T09:00:00") from exc
        payload = {
            "title": title.strip()[:120],
            "scheduled_at": when.replace(tzinfo=None).isoformat(timespec="minutes"),
            "timezone": "Asia/Kolkata",
            "journey_step_id": journey_step_id,
        }
        return await self._propose("create_reminder", payload)

    async def _t_propose_profile_update(self, field: str, value: str) -> dict:
        if field not in PROFILE_FIELDS:
            raise ToolError(f"field must be one of {PROFILE_FIELDS}")
        value = str(value).strip()
        if field == "age":
            if not value.isdigit() or not 1 <= int(value) <= 120:
                raise ToolError("age must be a whole number between 1 and 120")
        elif field == "preferred_language" and value not in LANGS:
            raise ToolError(f"preferred_language must be one of {LANGS}")
        elif not value or len(value) > 80:
            raise ToolError("value must be 1-80 characters")
        return await self._propose("update_profile", {"field": field, "value": value})
