"""Journey listing order, next step, and patient-driven status changes."""

import pytest
from fastapi.testclient import TestClient
from test_chat import USER, FakeDB

from app.auth import get_current_user
from app.config import Settings, get_settings
from app.main import app
from app.routes import journeys as j_route


@pytest.fixture
def db(monkeypatch):
    db = FakeDB()

    async def steps(_db, _owner):
        return j_route._order([dict(s) for s in db.tables["journey_steps"]])

    monkeypatch.setattr(j_route, "SupabaseREST", lambda settings, token: db)
    monkeypatch.setattr(j_route, "_steps", steps)
    app.dependency_overrides[get_current_user] = lambda: USER
    app.dependency_overrides[get_settings] = lambda: Settings(supabase_url="https://x.supabase.co")
    rows = [
        ("00000000-0000-0000-0000-0000000000a1", "CBC", "completed", "2026-11-28T09:00:00+05:30"),
        ("00000000-0000-0000-0000-0000000000a2", "Follow-up", "planned", None),
        ("00000000-0000-0000-0000-0000000000a3", "Thyroid Profile", "planned", "2026-11-30T09:00:00+05:30"),
    ]
    for i, (sid, title, status, due) in enumerate(rows):
        db.tables["journey_steps"].append(
            {"id": sid, "title": title, "status": status, "due_at": due, "created_at": f"2026-11-29T0{i}:00:00"}
        )
    yield db
    app.dependency_overrides.clear()


def test_current_orders_open_by_due_then_done(db):
    body = TestClient(app).get("/api/v1/journeys/current").json()
    assert [s["title"] for s in body["steps"]] == ["Thyroid Profile", "Follow-up", "CBC"]
    assert body["counts"] == {"open": 2, "done": 1}


def test_next_is_earliest_open_step(db):
    body = TestClient(app).get("/api/v1/journeys/next").json()
    assert body["next"]["title"] == "Thyroid Profile" and body["pending_count"] == 2


def test_postpone_needs_a_date(db):
    r = TestClient(app).patch(
        "/api/v1/journeys/steps/00000000-0000-0000-0000-0000000000a3", json={"status": "postponed"}
    )
    assert r.status_code == 422 and r.json()["error"]["code"] == "postpone_needs_date"


def test_mark_done_sets_completed_at(db):
    r = TestClient(app).patch(
        "/api/v1/journeys/steps/00000000-0000-0000-0000-0000000000a3", json={"status": "completed"}
    )
    assert r.status_code == 200 and r.json()["completed_at"]


def test_unknown_step_is_404(db):
    r = TestClient(app).patch(
        "/api/v1/journeys/steps/00000000-0000-0000-0000-00000000ffff", json={"status": "completed"}
    )
    assert r.status_code == 404
