"""Notification feed rules (pure parts, no network)."""

from datetime import UTC, datetime, timedelta

from app.routes.notifications import _step_items

NOW = datetime(2026, 11, 30, 12, tzinfo=UTC)


def step(i, status, due):
    return {"id": str(i), "title": f"Step {i}", "status": status, "due_at": due and due.isoformat()}


def test_only_open_dated_steps_that_are_overdue_or_due_soon():
    steps = [
        step(1, "planned", NOW - timedelta(days=1)),  # overdue
        step(2, "planned", NOW + timedelta(hours=20)),  # due soon
        step(3, "planned", NOW + timedelta(days=10)),  # later: skipped
        step(4, "completed", NOW - timedelta(days=1)),  # done: skipped
        step(5, "planned", None),  # no date: skipped
    ]
    kinds = {i["id"]: i["kind"] for i in _step_items(steps, NOW)}
    assert kinds == {"step:1": "step_overdue", "step:2": "step_due_soon"}


def test_family_items_name_the_patient_and_open_the_family_section():
    link = {"patient_id": "p1", "patient_name": "Gyaneshwar"}
    [item] = _step_items([step(1, "postponed", NOW - timedelta(hours=1))], NOW, link)
    assert item["kind"] == "family_step_overdue" and item["patient_name"] == "Gyaneshwar"
    assert item["route"] == "/family"
