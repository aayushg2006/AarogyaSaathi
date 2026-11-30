import pytest
from fastapi.testclient import TestClient
from test_chat import USER, FakeDB

from app.auth import get_current_user
from app.config import Settings, get_settings
from app.main import app
from app.routes import caregivers as cg
from app.services.chat_tools import ChatToolbox


@pytest.fixture
def db(monkeypatch):
    db = FakeDB()
    db.tables["caregiver_links"] = []
    monkeypatch.setattr(cg, "SupabaseREST", lambda settings, token: db)
    app.dependency_overrides[get_current_user] = lambda: USER
    app.dependency_overrides[get_settings] = lambda: Settings(supabase_url="https://x.supabase.co")
    yield db
    app.dependency_overrides.clear()


def test_invite_creates_six_digit_code_with_permissions(db):
    body = TestClient(app).post("/api/v1/caregivers/invite", json={"permissions": {"documents": True}}).json()
    assert len(body["code"]) == 6 and body["code"].isdigit()
    link = db.tables["caregiver_links"][0]
    assert link["permissions"] == {"journey": True, "reminders": True, "documents": True}
    assert link["patient_name"] == "Sunita Devi"


def test_accept_rejects_malformed_code(db):
    r = TestClient(app).post("/api/v1/caregivers/accept", json={"code": "12ab"})
    assert r.status_code == 422 and r.json()["error"]["code"] == "invalid_code"


def test_revoke_requires_own_link(db):
    r = TestClient(app).patch("/api/v1/caregivers/00000000-0000-0000-0000-00000000ffff", json={"status": "revoked"})
    assert r.status_code == 404


async def test_family_tool_skips_links_without_journey_permission():
    db = FakeDB()
    db.tables["caregiver_links"] = [
        {
            "id": "l1",
            "patient_id": "p1",
            "patient_name": "Maa",
            "caregiver_id": "user-1",
            "status": "active",
            "permissions": {"journey": False},
        },
    ]
    out = await ChatToolbox(db, "user-1", "conv1").call("get_family_journeys", {})
    assert out["family"] == []
