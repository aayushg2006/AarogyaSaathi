"""Prescription reading: server-decided statuses, file checks, review and proposals."""

import pytest
from fastapi.testclient import TestClient
from test_chat import USER, FakeDB

from app.auth import get_current_user
from app.config import Settings, get_settings
from app.main import app
from app.routes import prescriptions as rx_route
from app.schemas.prescription import PrescriptionRead
from app.services import storage
from app.services.extraction import build_vision_prompt, flatten
from app.services.llm import SAFETY_RULES


def F(text, status="readable", confidence=0.95):
    return {"text": text, "status": status, "confidence": confidence}


ABSENT = F(None, "not_present", 0)

SAMPLE = {
    "is_prescription": True,
    "doctor_name": F("Dr. A. Sharma (DEMO)"),
    "clinic_name": ABSENT,
    "prescription_date": F("29/11/2026"),
    "medicines": [
        {
            "name": F("Thyronorm"),
            "strength": F("50 mcg"),
            "dosage": F(None, "unclear", 0.2),
            "frequency": F("1-0-0", confidence=0.6),  # readable but low confidence
            "duration": ABSENT,
            "instructions": ABSENT,
        }
    ],
    "tests": [{"name": F("CBC")}, {"name": F("Thyroid Profile")}],
    "follow_up": {"when": F("after 7 days"), "date": None},
    "other_notes": [],
    "explanation": "Parche mein 1 dawai aur 2 test likhe hain.",
}


def test_vision_prompt_has_safety_rules():
    assert SAFETY_RULES in build_vision_prompt("hi")


def test_flatten_decides_status_on_the_server():
    rows = {(r["item_group"], r["item_index"], r["field_key"]): r for r in flatten(PrescriptionRead(**SAMPLE))}
    assert rows[("medicine", 0, "name")]["field_status"] == "needs_confirmation"  # high-risk, readable
    assert rows[("medicine", 0, "dosage")]["field_status"] == "unclear"
    assert rows[("medicine", 0, "dosage")]["extracted_text"] is None  # never guessed
    assert rows[("medicine", 0, "frequency")]["field_status"] == "unclear"  # low confidence
    assert rows[("medicine", 0, "duration")]["field_status"] == "not_present"  # shown as "not written"
    assert ("medicine", 0, "instructions") not in rows
    assert ("doctor", 0, "clinic_name") not in rows
    assert rows[("doctor", 0, "doctor_name")]["field_status"] == "readable"
    assert rows[("test", 1, "name")]["field_status"] == "needs_confirmation"
    assert rows[("follow_up", 0, "when")]["normalized_text"] is None  # no date computed


@pytest.mark.parametrize(
    ("data", "want"),
    [
        (b"\xff\xd8\xff\xe0rest", "image/jpeg"),
        (b"\x89PNG\r\n\x1a\nrest", "image/png"),
        (b"%PDF-1.7 rest", "application/pdf"),
        (b"RIFF\x00\x00\x00\x00WEBPVP8 ", "image/webp"),
        (b"<html>", None),
    ],
)
def test_sniff(data, want):
    got = rx_route.sniff(data)
    assert (got[0] if got else None) == want


class FakeReader:
    _model = "fake-vision"

    async def read(self, data, mime, language):
        return PrescriptionRead(**SAMPLE)


@pytest.fixture
def env(monkeypatch):
    db = FakeDB()

    async def fake_upload(settings, token, path, data, content_type):
        db.uploaded = path

    monkeypatch.setattr(rx_route, "SupabaseREST", lambda settings, token: db)
    monkeypatch.setattr(storage, "upload", fake_upload)
    app.dependency_overrides[get_current_user] = lambda: USER
    app.dependency_overrides[get_settings] = lambda: Settings(
        supabase_url="https://x.supabase.co", supabase_publishable_key="pk", gemini_api_key="g"
    )
    app.dependency_overrides[rx_route.get_reader] = lambda: FakeReader()
    yield db
    app.dependency_overrides.clear()


def upload(content=b"\xff\xd8\xff\xe0fake-jpeg"):
    return TestClient(app).post("/api/v1/prescriptions", files={"file": ("rx.jpg", content, "image/jpeg")})


def test_upload_rejects_non_images(env):
    r = upload(b"<html>not an image</html>")
    assert r.status_code == 415 and r.json()["error"]["code"] == "unsupported_file_type"


def test_upload_reads_into_owner_folder_and_needs_review(env):
    db = env
    body = upload().json()
    assert db.uploaded.startswith("user-1/") and db.uploaded.endswith(".jpg")
    assert body["status"] == "needs_review"
    assert body["explanation"].startswith("Parche")
    assert any(i["field_status"] == "unclear" for i in body["items"])


def test_review_blocks_unclear_confirm_and_requires_high_risk_confirmation(env):
    db = env
    body = upload().json()
    items = {(i["item_group"], i["item_index"], i["field_key"]): i for i in body["items"]}
    rx = body["id"]
    client = TestClient(app)

    dosage = items[("medicine", 0, "dosage")]["id"]
    r = client.patch(f"/api/v1/prescriptions/{rx}/review", json={"items": [{"item_id": dosage, "action": "confirm"}]})
    assert r.status_code == 409 and r.json()["error"]["code"] == "cannot_confirm_unclear_item"

    r = client.patch(f"/api/v1/prescriptions/{rx}/review", json={"finalize": True})
    assert r.status_code == 409 and r.json()["error"]["code"] == "confirm_high_risk_items_first"

    confirm = [
        {"item_id": i["id"], "action": "confirm"} for i in body["items"] if i["field_status"] == "needs_confirmation"
    ]
    r = client.patch(f"/api/v1/prescriptions/{rx}/review", json={"items": confirm, "finalize": True})
    assert r.status_code == 200
    out = r.json()
    assert out["status"] == "partially_confirmed"  # a medicine field stayed unclear
    titles = sorted(p["payload"]["title"] for p in out["proposals"])
    assert titles == ["CBC", "Follow-up", "Thyroid Profile"]  # follow-up accepted on save
    assert db.tables["journey_steps"] == []  # proposals only; nothing saved yet
    assert sorted(t["term"] for t in db.tables["voice_terms"]) == ["CBC", "Thyroid Profile", "Thyronorm"]
