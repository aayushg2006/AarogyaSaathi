"""Lab reports and document memory (Modules 6, 7).

A report is organised, never interpreted: we keep what kind of report it is, the lab,
date and test names. If a test matches an open journey step, we *propose* marking it
done with this report attached; the patient confirms.
"""

import logging
import uuid
from datetime import date

from fastapi import APIRouter, Depends, File, Form, HTTPException, Path, UploadFile

from ..auth import CurrentUser, get_current_user
from ..config import Settings, get_settings
from ..services import storage
from ..services.chat_tools import open_step_keys, same_step_key
from ..services.extraction import ExtractionError, PrescriptionReader
from ..services.supabase_rest import SupabaseREST
from .prescriptions import _language, get_reader, sniff

router = APIRouter(prefix="/api/v1/documents", tags=["documents"])
log = logging.getLogger("documents")


def _matches(test_key: str, step_key: str) -> bool:
    return bool(test_key and step_key) and (test_key == step_key or test_key in step_key or step_key in test_key)


@router.post("")
async def upload_report(
    file: UploadFile = File(..., description="Photo or PDF of a lab/imaging report, <= 5 MB"),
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
    doc_id = str(uuid.uuid4())
    path = f"{user.id}/{doc_id}.{ext}"
    try:
        await storage.upload(settings, user.token, path, data, mime)
    except storage.StorageError as exc:
        raise HTTPException(502, detail="upload_failed") from exc
    await db.insert(
        "prescriptions",
        {"id": doc_id, "image_path": path, "mime_type": mime, "status": "analyzing", "doc_type": "report"},
    )
    lang = await _language(db, user.id, language)
    try:
        read = await reader.read_report(data, mime, lang)
    except ExtractionError as exc:
        await db.update("prescriptions", {"id": f"eq.{doc_id}"}, {"status": "failed"})
        raise HTTPException(502, detail="could_not_read") from exc
    except Exception as exc:
        log.warning("report vision failed: %s", type(exc).__name__)
        await db.update("prescriptions", {"id": f"eq.{doc_id}"}, {"status": "failed"})
        raise HTTPException(503, detail="vision_unavailable") from exc
    if not read.is_medical_report:
        await db.update("prescriptions", {"id": f"eq.{doc_id}"}, {"status": "failed"})
        raise HTTPException(422, detail="not_a_report")

    tests = [t.text.strip() for t in read.test_names if t.status == "readable" and (t.text or "").strip()]
    rows = [
        {
            "prescription_id": doc_id,
            "item_group": "test",
            "item_index": i,
            "field_key": "name",
            "extracted_text": name[:200],
            "user_confirmed_text": name[:200],
            "field_status": "readable",
        }
        for i, name in enumerate(tests)
    ]
    if read.lab_name.status == "readable" and read.lab_name.text:
        rows.append(
            {
                "prescription_id": doc_id,
                "item_group": "doctor",
                "item_index": 0,
                "field_key": "clinic_name",
                "extracted_text": read.lab_name.text[:200],
                "user_confirmed_text": read.lab_name.text[:200],  # PostgREST bulk insert needs equal keys
                "field_status": "readable",
            }
        )
    if rows:
        await db.insert("prescription_items", rows)
    doc_date = None
    try:
        doc_date = date.fromisoformat(read.report_date_iso).isoformat() if read.report_date_iso else None
    except ValueError:
        doc_date = None
    await db.update(
        "prescriptions",
        {"id": f"eq.{doc_id}"},
        {
            "status": "confirmed",
            "explanation": read.explanation,
            "explanation_language": lang,
            "doc_date": doc_date,
            "model_name": getattr(reader, "last_model", None),
        },
    )

    # Propose "mark <step> done with this report" for open steps the report covers.
    proposals = []
    open_steps = await open_step_keys(db, user.id)
    seen: set[str] = set()
    for name in tests:
        key = same_step_key(name)
        for step_key, step in open_steps.items():
            if step["id"] in seen or not _matches(key, step_key):
                continue
            seen.add(step["id"])
            payload = {
                "step_id": step["id"],
                "step_title": step["title"],
                "status": "completed",
                "new_due_date": None,
                "document_id": doc_id,
            }
            created = await db.insert(
                "pending_actions",
                {"action_type": "update_step_status", "payload_json": payload, "conversation_id": f"doc-{doc_id}"},
            )
            proposals.append({"id": created[0]["id"], "action_type": "update_step_status", "payload": payload})
    return {
        "id": doc_id,
        "doc_type": "report",
        "explanation": read.explanation,
        "tests": tests,
        "doc_date": doc_date,
        "proposals": proposals,
    }


@router.get("/{doc_id}/url")
async def view_url(
    doc_id: str = Path(..., pattern=r"^[0-9a-fA-F-]{36}$"),
    user: CurrentUser = Depends(get_current_user),
    settings: Settings = Depends(get_settings),
) -> dict:
    """Short-lived signed link to the patient's own file (storage RLS applies)."""
    rows = await SupabaseREST(settings, user.token).select(
        "prescriptions", {"select": "image_path,mime_type", "id": f"eq.{doc_id}"}
    )
    if not rows:
        raise HTTPException(404, detail="document_not_found")
    try:
        url = await storage.signed_url(settings, user.token, rows[0]["image_path"], expires_in=600)
    except storage.StorageError as exc:
        raise HTTPException(502, detail="link_failed") from exc
    return {"url": url, "mime_type": rows[0].get("mime_type"), "expires_in": 600}
