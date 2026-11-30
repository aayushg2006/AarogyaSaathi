"""Prescriptions: upload -> read (Gemini vision) -> patient review -> journey proposals.

Never logs prescription contents. All DB/storage calls carry the user's JWT (RLS).
"""

import logging
import uuid
from datetime import UTC, datetime

import httpx
from fastapi import APIRouter, Depends, File, Form, HTTPException, Path, Query, UploadFile

from ..auth import CurrentUser, get_current_user
from ..config import Settings, get_settings
from ..schemas.prescription import ReviewRequest
from ..schemas.voice import SUPPORTED_LANGUAGES
from ..services import storage
from ..services.chat_tools import open_step_keys, same_step_key
from ..services.extraction import ExtractionError, PrescriptionReader, flatten
from ..services.supabase_rest import SupabaseREST

router = APIRouter(prefix="/api/v1/prescriptions", tags=["prescriptions"])
log = logging.getLogger("prescriptions")

RxId = Path(..., pattern=r"^[0-9a-fA-F-]{36}$")
ITEM_FIELDS = (
    "id,item_group,item_index,field_key,extracted_text,normalized_text,confidence,"
    "field_status,user_confirmed_text,reviewed_at"
)
RX_FIELDS = (
    "id,created_at,status,mime_type,explanation,explanation_language,reviewed_at,doc_type,doc_date,journey_step_id"
)

MAGIC = [
    (b"\xff\xd8\xff", "image/jpeg", "jpg"),
    (b"\x89PNG\r\n\x1a\n", "image/png", "png"),
    (b"%PDF-", "application/pdf", "pdf"),
]

_readers: dict[tuple[str, str], PrescriptionReader] = {}


def get_reader(settings: Settings = Depends(get_settings)) -> PrescriptionReader:
    if not settings.gemini_api_key:
        raise HTTPException(503, detail="key_not_set")
    key = (settings.gemini_api_key, settings.vision_model)
    if key not in _readers:
        _readers[key] = PrescriptionReader(settings)
    return _readers[key]


def sniff(data: bytes) -> tuple[str, str] | None:
    """(mime, extension) from magic bytes; the client's content-type is not trusted."""
    for magic, mime, ext in MAGIC:
        if data.startswith(magic):
            return mime, ext
    if data[:4] == b"RIFF" and data[8:12] == b"WEBP":
        return "image/webp", "webp"
    return None


async def _language(db: SupabaseREST, user_id: str, requested: str | None) -> str:
    if requested in SUPPORTED_LANGUAGES:
        return requested
    rows = await db.select("profiles", {"select": "preferred_language", "id": f"eq.{user_id}"})
    return (rows[0].get("preferred_language") if rows else None) or "hi"


async def _detail(db: SupabaseREST, rx_id: str) -> dict:
    rows = await db.select("prescriptions", {"select": RX_FIELDS, "id": f"eq.{rx_id}"})
    if not rows:
        raise HTTPException(404, detail="prescription_not_found")
    items = await db.select(
        "prescription_items",
        {"select": ITEM_FIELDS, "prescription_id": f"eq.{rx_id}", "order": "item_group.asc,item_index.asc"},
    )
    return {**rows[0], "items": items}


async def _analyze(
    db: SupabaseREST, reader: PrescriptionReader, rx_id: str, data: bytes, mime: str, language: str
) -> dict:
    await db.update("prescriptions", {"id": f"eq.{rx_id}"}, {"status": "analyzing"})
    try:
        read = await reader.read(data, mime, language)
    except ExtractionError as exc:
        await db.update("prescriptions", {"id": f"eq.{rx_id}"}, {"status": "failed"})
        raise HTTPException(502, detail="could_not_read") from exc
    except Exception as exc:  # provider errors: no content in logs
        log.warning("vision failed: %s", type(exc).__name__)
        await db.update("prescriptions", {"id": f"eq.{rx_id}"}, {"status": "failed"})
        raise HTTPException(503, detail="vision_unavailable") from exc
    if not read.is_prescription:
        await db.update("prescriptions", {"id": f"eq.{rx_id}"}, {"status": "failed"})
        raise HTTPException(422, detail="not_a_prescription")

    # Re-analysis replaces earlier rows for this prescription.
    await db.delete("prescription_items", {"prescription_id": f"eq.{rx_id}"})
    rows = flatten(read)
    if rows:
        await db.insert("prescription_items", [{"prescription_id": rx_id, **r} for r in rows])
    await db.update(
        "prescriptions",
        {"id": f"eq.{rx_id}"},
        {
            "status": "needs_review",
            "extracted_json": read.model_dump(),
            "model_name": getattr(reader, "last_model", None) or reader._model,
            "explanation": read.explanation,
            "explanation_language": language,
        },
    )
    return await _detail(db, rx_id)


@router.post("")
async def upload_prescription(
    file: UploadFile = File(..., description="Photo (JPEG/PNG/WebP) or PDF, <= 5 MB"),
    language: str | None = Form(None),
    user: CurrentUser = Depends(get_current_user),
    settings: Settings = Depends(get_settings),
    reader: PrescriptionReader = Depends(get_reader),
) -> dict:
    data = await file.read()
    if not data:
        raise HTTPException(400, detail="empty_file")
    if len(data) > settings.max_image_bytes:
        raise HTTPException(413, detail="file_too_large")
    kind = sniff(data)
    if kind is None:
        raise HTTPException(415, detail="unsupported_file_type")
    mime, ext = kind

    db = SupabaseREST(settings, user.token)
    rx_id = str(uuid.uuid4())
    path = f"{user.id}/{rx_id}.{ext}"
    try:
        await storage.upload(settings, user.token, path, data, mime)
    except storage.StorageError as exc:
        raise HTTPException(502, detail="upload_failed") from exc
    await db.insert("prescriptions", {"id": rx_id, "image_path": path, "mime_type": mime, "status": "uploaded"})
    return await _analyze(db, reader, rx_id, data, mime, await _language(db, user.id, language))


@router.post("/{rx_id}/analyze")
async def reanalyze(
    rx_id: str = RxId,
    language: str | None = Form(None),
    user: CurrentUser = Depends(get_current_user),
    settings: Settings = Depends(get_settings),
    reader: PrescriptionReader = Depends(get_reader),
) -> dict:
    db = SupabaseREST(settings, user.token)
    rows = await db.select("prescriptions", {"select": "id,image_path,mime_type", "id": f"eq.{rx_id}"})
    if not rows:
        raise HTTPException(404, detail="prescription_not_found")
    try:
        data = await storage.download(settings, user.token, rows[0]["image_path"])
    except storage.StorageError as exc:
        raise HTTPException(502, detail="download_failed") from exc
    mime = rows[0].get("mime_type") or (sniff(data) or ("image/jpeg", "jpg"))[0]
    return await _analyze(db, reader, rx_id, data, mime, await _language(db, user.id, language))


@router.get("")
async def list_prescriptions(
    doc_type: str | None = None,
    patient_id: str | None = Query(None, pattern=r"^[0-9a-fA-F-]{36}$"),
    user: CurrentUser = Depends(get_current_user),
    settings: Settings = Depends(get_settings),
) -> dict:
    db = SupabaseREST(settings, user.token)
    rows = await db.select(
        "prescriptions",
        {
            "select": f"{RX_FIELDS},prescription_items(item_group,item_index,field_status)",
            "order": "created_at.desc",
            "limit": "30",
            "user_id": f"eq.{patient_id or user.id}",  # a patient's only if they shared documents (RLS)
            **({"doc_type": f"eq.{doc_type}"} if doc_type in {"prescription", "report", "other"} else {}),
        },
    )
    for r in rows:
        items = r.pop("prescription_items", []) or []
        r["counts"] = {
            "medicines": len({i["item_index"] for i in items if i["item_group"] == "medicine"}),
            "unclear": sum(1 for i in items if i["field_status"] == "unclear"),
            "tests": sum(1 for i in items if i["item_group"] == "test"),
        }
    return {"prescriptions": rows}


@router.get("/{rx_id}")
async def get_prescription(
    rx_id: str = RxId, user: CurrentUser = Depends(get_current_user), settings: Settings = Depends(get_settings)
) -> dict:
    return await _detail(SupabaseREST(settings, user.token), rx_id)


@router.patch("/{rx_id}/review")
async def review_prescription(
    req: ReviewRequest,
    rx_id: str = RxId,
    user: CurrentUser = Depends(get_current_user),
    settings: Settings = Depends(get_settings),
) -> dict:
    """Patient confirms, edits or marks items unclear. finalize=true also proposes journey steps
    for confirmed tests and the follow-up (saved only after the patient confirms them)."""
    db = SupabaseREST(settings, user.token)
    detail = await _detail(db, rx_id)
    by_id = {i["id"]: i for i in detail["items"]}
    now = datetime.now(UTC).isoformat()
    for change in req.items:
        item = by_id.get(change.item_id)
        if item is None:
            raise HTTPException(404, detail="item_not_found")
        if change.action == "confirm":
            if item["field_status"] in {"unclear", "not_present"}:
                raise HTTPException(409, detail="cannot_confirm_unclear_item")  # edit it instead
            values = {"user_confirmed_text": item["extracted_text"], "reviewed_at": now}
        elif change.action == "edit":
            text = (change.text or "").strip()
            if not text:
                raise HTTPException(422, detail="edit_needs_text")
            values = {"user_confirmed_text": text, "field_status": "user_edited", "reviewed_at": now}
        else:
            values = {"user_confirmed_text": None, "field_status": "unclear", "reviewed_at": now}
        await db.update("prescription_items", {"id": f"eq.{item['id']}"}, values)

    proposals: list[dict] = []
    if req.finalize:
        detail = await _detail(db, rx_id)
        items = detail["items"]
        risky_open = [
            i
            for i in items
            if i["item_group"] in {"medicine", "test"}
            and i["field_status"] == "needs_confirmation"
            and not i.get("reviewed_at")
        ]
        if risky_open:
            raise HTTPException(409, detail="confirm_high_risk_items_first")
        # Saving after looking at the screen accepts the low-risk readable rows
        # (doctor, duration, follow-up, notes). High-risk rows were ticked one by one above.
        unticked = [i for i in items if i["field_status"] == "readable" and not i.get("reviewed_at")]
        for i in unticked:
            i["reviewed_at"], i["user_confirmed_text"] = now, i["extracted_text"]
            await db.update(
                "prescription_items",
                {"id": f"eq.{i['id']}"},
                {"reviewed_at": now, "user_confirmed_text": i["extracted_text"]},
            )
        any_unclear = any(i["field_status"] == "unclear" for i in items if i["item_group"] == "medicine")
        await db.update(
            "prescriptions",
            {"id": f"eq.{rx_id}"},
            {"status": "partially_confirmed" if any_unclear else "confirmed", "reviewed_at": now},
        )
        proposals = await _after_confirm(db, rx_id, items, user.id)
    return {**(await _detail(db, rx_id)), "proposals": proposals}


async def _after_confirm(db: SupabaseREST, rx_id: str, items: list[dict], user_id: str) -> list[dict]:
    """Confirmed names -> speech key terms; tests/follow-up -> proposed journey steps."""
    confirmed = [
        i
        for i in items
        if i.get("user_confirmed_text") and i["field_status"] in {"readable", "needs_confirmation", "user_edited"}
    ]
    terms = [
        {
            "term": i.get("user_confirmed_text")[:60],
            "term_type": "medicine" if i["item_group"] == "medicine" else "test",
            "source_type": "prescription_review",
            "source_id": rx_id,
        }
        for i in confirmed
        if i["field_key"] == "name"
        and i["item_group"] in {"medicine", "test"}
        and len(i.get("user_confirmed_text") or "") >= 2
    ]
    if terms:
        try:
            await db.upsert("voice_terms", terms, on_conflict="user_id,term")
        except httpx.HTTPError:
            log.warning("voice terms not saved")

    conversation_id = f"rx-{rx_id}"
    proposals = []
    already = await open_step_keys(db, user_id)  # don't propose a test that is already pending
    for i in confirmed:
        if i["item_group"] == "test" and i["field_key"] == "name":
            if same_step_key(i.get("user_confirmed_text") or "") in already:
                continue
            payload = {
                "title": i.get("user_confirmed_text"),
                "step_type": "test",
                "due_date": None,
                "description": None,
                "source_type": "prescription_review",
                "source_id": rx_id,
            }
        elif i["item_group"] == "follow_up":
            # The written instruction is kept as-is; no date is computed from "after 7 days".
            payload = {
                "title": "Follow-up",
                "step_type": "follow_up",
                "due_date": i.get("normalized_text"),
                "description": i.get("user_confirmed_text"),
                "source_type": "prescription_review",
                "source_id": rx_id,
            }
        else:
            continue
        rows = await db.insert(
            "pending_actions",
            {"action_type": "create_journey_step", "payload_json": payload, "conversation_id": conversation_id},
        )
        proposals.append({"id": rows[0]["id"], "action_type": "create_journey_step", "payload": payload})
    return proposals
