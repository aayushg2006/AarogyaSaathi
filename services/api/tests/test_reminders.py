import pytest
from fastapi.testclient import TestClient
from test_chat import USER, FakeDB

from app.auth import get_current_user
from app.config import Settings, get_settings
from app.main import app
from app.routes import reminders as r_route


@pytest.fixture
def db(monkeypatch):
    db = FakeDB()
    monkeypatch.setattr(r_route, "SupabaseREST", lambda settings, token: db)
    app.dependency_overrides[get_current_user] = lambda: USER
    app.dependency_overrides[get_settings] = lambda: Settings(supabase_url="https://x.supabase.co")
    yield db
    app.dependency_overrides.clear()


def test_create_local_time_is_ist(db):
    r = TestClient(app).post("/api/v1/reminders", json={"title": "Thyroid test", "scheduled_at": "2099-12-01T09:00:00"})
    assert r.status_code == 200
    assert db.tables["reminders"][0]["scheduled_at"].endswith("+05:30")


def test_past_reminder_is_rejected(db):
    r = TestClient(app).post("/api/v1/reminders", json={"title": "x", "scheduled_at": "2020-01-01T09:00:00"})
    assert r.status_code == 422 and r.json()["error"]["code"] == "reminder_in_the_past"


def test_cancel_unknown_is_404(db):
    r = TestClient(app).patch("/api/v1/reminders/00000000-0000-0000-0000-00000000ffff", json={"status": "cancelled"})
    assert r.status_code == 404
