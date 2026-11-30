"""Reports are organised (never interpreted) and only *propose* completing a step."""

import pytest
from fastapi.testclient import TestClient
from test_chat import USER, FakeDB

import app.routes.documents as doc_route
from app.auth import get_current_user
from app.config import Settings, get_settings
from app.main import app
from app.routes import prescriptions as rx_route
from app.schemas.prescription import ReportRead
from app.services import storage
from app.services.actions import execute_action, load_open_action
from app.services.extraction import build_report_prompt


def F(text, status="readable"):
    return {"text": text, "status": status, "confidence": 0.95}


REPORT = {
    "is_medical_report": True,
    "lab_name": F("DEMO Path Lab"),
    "report_date": F("01/12/2026"),
    "report_date_iso": "2026-12-01",
    "test_names": [F("Thyroid Profile (T3, T4, TSH)"), F(None, "unclear")],
    "explanation": "Yeh Thyroid Profile ki report hai. Values apne doctor ko dikhayein.",
}


class FakeReader:
    _model = "fake"

    async def read_report(self, data, mime, language):
        return ReportRead(**REPORT)


@pytest.fixture
def db(monkeypatch):
    db = FakeDB()

    async def fake_upload(*a, **k):
        return None

    async def open_keys(_db, _user_id):
        return {"thyroid profile": {"id": "step-1", "title": "Thyroid Profile"}}

    monkeypatch.setattr(doc_route, "SupabaseREST", lambda settings, token: db)
    monkeypatch.setattr(rx_route, "SupabaseREST", lambda settings, token: db)
    monkeypatch.setattr(storage, "upload", fake_upload)
    monkeypatch.setattr(doc_route, "open_step_keys", open_keys)
    app.dependency_overrides[get_current_user] = lambda: USER
    app.dependency_overrides[get_settings] = lambda: Settings(supabase_url="https://x.supabase.co", gemini_api_key="g")
    app.dependency_overrides[rx_route.get_reader] = lambda: FakeReader()
    yield db
    app.dependency_overrides.clear()


def test_report_prompt_forbids_interpretation():
    p = build_report_prompt("hi")
    assert "Never read out, compare or judge result values" in p and "normal" in p


def test_report_upload_proposes_completing_matching_step(db):
    r = TestClient(app).post("/api/v1/documents", files={"file": ("r.jpg", b"\xff\xd8\xff\xe0x", "image/jpeg")})
    body = r.json()
    assert r.status_code == 200 and body["tests"] == ["Thyroid Profile (T3, T4, TSH)"]
    assert body["doc_date"] == "2026-12-01"
    assert [p["payload"]["step_id"] for p in body["proposals"]] == ["step-1"]
    assert db.tables["journey_steps"] == []  # proposal only


async def test_confirming_links_the_report_to_the_step(db):
    db.tables["journey_steps"].append({"id": "step-1", "title": "Thyroid Profile", "status": "planned"})
    body = (
        TestClient(app).post("/api/v1/documents", files={"file": ("r.jpg", b"\xff\xd8\xff\xe0x", "image/jpeg")}).json()
    )
    action = await load_open_action(db, body["proposals"][0]["id"])
    await execute_action(db, "user-1", action)
    assert db.tables["journey_steps"][0]["status"] == "completed"
    doc = next(d for d in db.tables["prescriptions"] if d["id"] == body["id"])
    assert doc["journey_step_id"] == "step-1"
