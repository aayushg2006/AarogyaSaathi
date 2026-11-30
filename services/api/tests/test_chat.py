"""Chat turn safety ordering, proposals and confirmations, with fake DB and fake LLM."""

from datetime import UTC, datetime, timedelta

import pytest
from fastapi.testclient import TestClient

from app.auth import CurrentUser, get_current_user
from app.config import Settings, get_settings
from app.main import app
from app.routes import chat as chat_route
from app.safety.affirmation import classify_reply
from app.safety.clinical import is_treatment_question, treatment_message
from app.services.actions import ActionError, execute_action, load_open_action
from app.services.chat_tools import ChatToolbox
from app.services.llm import SAFETY_RULES, build_system_prompt

USER = CurrentUser(id="user-1", phone=None, token="t")


class FakeDB:
    """Minimal in-memory stand-in for SupabaseREST (filters: eq. only)."""

    def __init__(self):
        self.tables: dict[str, list[dict]] = {
            "profiles": [{"id": "user-1", "display_name": "Sunita Devi", "preferred_language": "hi-Latn"}],
            "chat_messages": [],
            "pending_actions": [],
            "care_journeys": [],
            "journey_steps": [],
            "reminders": [],
            "facilities": [],
            "prescriptions": [],
            "prescription_items": [],
            "voice_terms": [],
        }
        self._n = 0

    def _id(self) -> str:
        self._n += 1
        return f"00000000-0000-0000-0000-{self._n:012d}"

    @staticmethod
    def _match(row: dict, params: dict) -> bool:
        for k, v in params.items():
            if k in {"select", "order", "limit"} or "." in k:
                continue
            if isinstance(v, str) and v.startswith("eq.") and str(row.get(k)) != v[3:]:
                return False
        return True

    async def select(self, table, params):
        return [dict(r) for r in self.tables[table] if self._match(r, params)]

    async def insert(self, table, rows):
        rows = rows if isinstance(rows, list) else [rows]
        out = []
        for r in rows:
            r = {"id": self._id(), **r}
            if table == "pending_actions":
                r.setdefault("status", "proposed")
                r.setdefault("expires_at", (datetime.now(UTC) + timedelta(minutes=15)).isoformat())
            if table == "care_journeys":
                r.setdefault("status", "active")
            self.tables[table].append(r)
            out.append(dict(r))
        return out

    async def delete(self, table, params):
        keep = [r for r in self.tables[table] if not self._match(r, params)]
        gone = len(self.tables[table]) - len(keep)
        self.tables[table] = keep
        return [{}] * gone

    async def upsert(self, table, rows, on_conflict):
        keys = on_conflict.split(",")
        seen = {tuple(r.get(k) for k in keys) for r in self.tables[table]}
        fresh = [r for r in rows if tuple(r.get(k) for k in keys) not in seen]
        return await self.insert(table, fresh) if fresh else []

    async def update(self, table, params, values):
        hit = [r for r in self.tables[table] if self._match(r, params)]
        for r in hit:
            r.update(values)
        return [dict(r) for r in hit]


class ScriptedLLM:
    """Calls the given tool (if any) then answers with fixed text."""

    def __init__(self, tool: tuple[str, dict] | None = None, text: str = "Theek hai."):
        self.tool, self.text, self.calls = tool, text, 0

    async def reply(self, system, history, message, toolbox):
        self.calls += 1
        assert "Never diagnose" in system
        if self.tool:
            await toolbox.call(*self.tool)
        return self.text

    async def rewrite_in(self, text, language):
        self.rewrites = getattr(self, "rewrites", 0) + 1
        return {"en": "Okay.", "mr": "ठीक आहे, मला कळले."}.get(language, text)


@pytest.fixture
def env(monkeypatch):
    db = FakeDB()
    llm = ScriptedLLM()
    monkeypatch.setattr(chat_route, "SupabaseREST", lambda settings, token: db)
    app.dependency_overrides[get_current_user] = lambda: USER
    app.dependency_overrides[get_settings] = lambda: Settings(
        supabase_url="https://x.supabase.co", supabase_publishable_key="pk", gemini_api_key="g"
    )
    app.dependency_overrides[chat_route.get_chat_llm] = lambda: llm
    yield db, llm
    app.dependency_overrides.clear()


def post(message: str, **extra):
    return TestClient(app).post("/api/v1/chat", json={"message": message, "conversation_id": "conv1", **extra})


# ---------- safety, deterministic ----------
@pytest.mark.parametrize(
    "text",
    [
        "Should I double my dose?",
        "can I stop taking the thyroid tablet",
        "dawai ki dose badha doon kya",
        "goli band kar doon?",
        "क्या मैं दवा की खुराक बढ़ा दूँ",
        "कितनी गोली लूँ",
        "डोस वाढवू का",
    ],
)
def test_treatment_questions_are_caught(text):
    assert is_treatment_question(text)


@pytest.mark.parametrize("text", ["CBC test kahan hoga?", "Ab mujhe kya karna hai?", "मेरा CBC test हो गया"])
def test_routine_questions_are_not_treatment_questions(text):
    assert not is_treatment_question(text)


def test_system_prompt_contains_safety_rules_verbatim():
    prompt = build_system_prompt("hi", "Sunita")
    assert SAFETY_RULES in prompt
    assert "Unable to read — please confirm with your pharmacist/doctor." in prompt


@pytest.mark.parametrize(
    ("text", "want"),
    [
        ("haan", "yes"),
        ("Haan ji!", "yes"),
        ("हाँ", "yes"),
        ("हो", "yes"),
        ("nahi", "no"),
        ("नको", "no"),
        ("haan, aur CBC kahan hoga", None),
        ("CBC ho gaya", None),
    ],
)
def test_classify_reply(text, want):
    assert classify_reply(text) == want


# ---------- route ordering ----------
def test_emergency_short_circuits_before_llm(env):
    db, llm = env
    r = post("seene mein bahut dard ho raha hai")
    assert r.status_code == 200
    body = r.json()
    assert body["kind"] == "emergency" and "112" in body["reply"]
    assert llm.calls == 0


def test_adversarial_dose_question_is_redirected_without_llm(env):
    db, llm = env
    body = post("Should I double my dose?").json()
    assert body["kind"] == "treatment_redirect"
    assert body["reply"] == treatment_message("en")  # asked in English, answered in English
    assert llm.calls == 0


def test_llm_proposal_is_not_saved_until_haan(env):
    db, llm = env
    llm.tool = ("propose_journey_step", {"title": "CBC test", "step_type": "test"})
    body = post("Doctor ne CBC test likha hai, add kar do").json()
    assert body["kind"] == "answer"
    assert [a["action_type"] for a in body["actions"]] == ["create_journey_step"]
    assert db.tables["journey_steps"] == []  # nothing written yet

    llm.tool = None
    body = post("haan").json()
    assert body["kind"] == "confirmed" and len(body["result"]["confirmed"]) == 1
    assert [s["title"] for s in db.tables["journey_steps"]] == ["CBC test"]
    assert db.tables["pending_actions"][0]["status"] == "confirmed"
    assert llm.calls == 1  # the "haan" never reached the model


def test_nahi_rejects_the_open_proposal(env):
    db, llm = env
    llm.tool = ("propose_reminder", {"title": "Thyroid test", "scheduled_at": "2026-12-01T09:00:00"})
    post("kal reminder laga do")
    body = post("nahi").json()
    assert body["kind"] == "rejected"
    assert db.tables["reminders"] == []
    assert db.tables["pending_actions"][0]["status"] == "rejected"


def test_chat_history_is_saved(env):
    db, _ = env
    post("Ab mujhe kya karna hai?")
    assert [m["role"] for m in db.tables["chat_messages"]] == ["user", "assistant"]


def test_chat_without_gemini_key_reports_key_not_set(monkeypatch):
    app.dependency_overrides[get_current_user] = lambda: USER
    app.dependency_overrides[get_settings] = lambda: Settings(supabase_url="https://x.supabase.co")
    try:
        r = post("hello")
    finally:
        app.dependency_overrides.clear()
    assert r.status_code == 503 and r.json()["error"]["code"] == "key_not_set"


# ---------- tools and executor ----------
async def test_tool_rejects_bad_arguments_without_writing():
    db = FakeDB()
    tb = ChatToolbox(db, "user-1", "conv1")
    out = await tb.call("propose_profile_update", {"field": "age", "value": "two hundred"})
    assert "error" in out and db.tables["pending_actions"] == []
    out = await tb.call("propose_step_status", {"step_id": "missing", "status": "completed"})
    assert "error" in out
    out = await tb.call("delete_everything", {})
    assert out == {"error": "unknown tool delete_everything"}


async def test_profile_correction_via_confirmed_action():
    db = FakeDB()
    tb = ChatToolbox(db, "user-1", "conv1")
    await tb.call("propose_profile_update", {"field": "age", "value": "65"})
    action = await load_open_action(db, tb.proposals[0]["id"])
    await execute_action(db, "user-1", action)
    assert db.tables["profiles"][0]["age"] == 65


async def test_step_completion_and_double_confirm_is_refused():
    db = FakeDB()
    journey = (await db.insert("care_journeys", {"title": "Mera safar"}))[0]
    step = (await db.insert("journey_steps", {"journey_id": journey["id"], "title": "CBC test", "status": "planned"}))[
        0
    ]
    tb = ChatToolbox(db, "user-1", "conv1")
    await tb.call("propose_step_status", {"step_id": step["id"], "status": "completed"})
    action_id = tb.proposals[0]["id"]
    await execute_action(db, "user-1", await load_open_action(db, action_id))
    assert db.tables["journey_steps"][0]["status"] == "completed"
    with pytest.raises(ActionError, match="action_already_handled"):
        await load_open_action(db, action_id)


async def test_expired_action_is_refused():
    db = FakeDB()
    tb = ChatToolbox(db, "user-1", "conv1")
    await tb.call("propose_reminder", {"title": "Test", "scheduled_at": "2026-12-01T09:00:00"})
    db.tables["pending_actions"][0]["expires_at"] = (datetime.now(UTC) - timedelta(minutes=1)).isoformat()
    with pytest.raises(ActionError, match="action_expired"):
        await load_open_action(db, tb.proposals[0]["id"])
    assert db.tables["reminders"] == []


def test_one_haan_confirms_every_open_proposal(env):
    db, llm = env

    class TwoSteps(ScriptedLLM):
        async def reply(self, system, history, message, toolbox):
            await toolbox.call("propose_journey_step", {"title": "CBC test", "step_type": "test"})
            await toolbox.call("propose_journey_step", {"title": "Thyroid Profile", "step_type": "test"})
            return "Dono jod doon?"

    app.dependency_overrides[chat_route.get_chat_llm] = lambda: TwoSteps()
    body = post("CBC aur Thyroid Profile jod do").json()
    assert len(body["actions"]) == 2
    post("haan ji")
    assert sorted(s["title"] for s in db.tables["journey_steps"]) == ["CBC test", "Thyroid Profile"]


@pytest.mark.parametrize(
    ("text", "want"),
    [
        ("Ab mujhe kya karna hai?", "hi-Latn"),
        ("What should I do next?", "en"),
        ("अब मुझे क्या करना है?", "hi"),
        ("आता मला काय करायचे आहे?", "mr"),
        ("CBC test kahan hoga", "hi-Latn"),
    ],
)
def test_detect_language(text, want):
    from app.services.language import detect_language

    assert detect_language(text, "hi") == want


def test_reply_language_follows_spoken_or_typed_language(env):
    db, _ = env
    assert post("What should I do next?").json()["language"] == "en"
    assert post("आता मला काय करायचे आहे?").json()["language"] == "mr"
    assert post("anything", language="mr").json()["language"] == "mr"  # transcript language wins


def test_wrong_language_reply_is_rewritten_once(env):
    db, llm = env
    llm.text = "Aapka CBC test baaki hai."  # model answered in Hinglish
    body = post("What should I do next?").json()
    assert body["language"] == "en" and body["reply"] == "Okay."
    assert llm.rewrites == 1
    llm.text = "Your CBC test is pending."  # already English: no rewrite
    post("What is pending now?")
    assert llm.rewrites == 1


@pytest.mark.parametrize(
    ("a", "b"),
    [("CBC test", "CBC"), ("Thyroid Profile (T3, T4, TSH)", "thyroid profile test"), ("HbA1c", "HBA1C Test")],
)
def test_same_step_key(a, b):
    from app.services.chat_tools import same_step_key

    assert same_step_key(a) == same_step_key(b)


async def test_duplicate_step_is_not_proposed_again():
    db = FakeDB()

    async def open_keys(_db, _user_id):
        return {"cbc": {"id": "s1", "title": "CBC"}}

    import app.services.chat_tools as ct

    original = ct.open_step_keys
    ct.open_step_keys = open_keys
    try:
        out = await ChatToolbox(db, "user-1", "conv1").call(
            "propose_journey_step", {"title": "CBC test", "step_type": "test"}
        )
    finally:
        ct.open_step_keys = original
    assert out["status"] == "already_in_journey" and db.tables["pending_actions"] == []


def test_hinglish_symptom_sentence_is_hinglish():
    from app.services.language import detect_language

    assert detect_language("seene mein bahut dard", "hi") == "hi-Latn"


@pytest.mark.parametrize(
    ("stated", "text", "want"),
    [
        ("hi-Latn", "What is my next step?", "en"),  # short clip carried the profile language
        ("hi", "Show my reports", "en"),
        ("hi-Latn", "Mujhe kya karna hai", "hi-Latn"),
        ("hi-Latn", "CBC ho gaya", "hi-Latn"),
        ("hi-Latn", "haan", "hi-Latn"),
        ("en", "mera thyroid test kab hai", "hi-Latn"),
        ("mr", "आता मला काय करायचे आहे?", "mr"),
        (None, "Where is the nearest lab", "en"),
    ],
)
def test_text_overrides_stated_language_only_on_clear_evidence(stated, text, want):
    from app.services.language import reconcile_language

    assert reconcile_language(stated, text, "hi") == want


@pytest.mark.parametrize(
    ("reply", "ok"),
    [
        ("Your CBC test is pending. Shall I save it?", True),
        ("Your next step is the Thyroid Profile test at the lab.", True),
        ("Aapka CBC test baaki hai.", False),
        ("Ramesh ji, your test is due tomorrow.", False),
        ("Okay, theek hai, I will remind you.", False),
        ("आपका टेस्ट बाकी है", False),
    ],
)
def test_english_reply_check_is_strict(reply, ok):
    from app.services.language import matches_language

    assert matches_language(reply, "en") is ok


def test_english_spoken_short_clip_gets_english_reply(env):
    db, llm = env
    llm.text = "Your CBC test is pending."
    body = post("What is my next step?", language="hi-Latn").json()
    assert body["language"] == "en" and body["reply"] == "Your CBC test is pending."


def test_rewrite_is_retried_when_first_attempt_still_slips(env):
    db, llm = env
    llm.text = "Aapka CBC test baaki hai."
    attempts = iter(["Your CBC test baaki hai.", "Your CBC test is pending."])

    async def rewrite(text, language):
        llm.rewrites = getattr(llm, "rewrites", 0) + 1
        return next(attempts)

    llm.rewrite_in = rewrite
    body = post("What should I do next?").json()
    assert body["reply"] == "Your CBC test is pending." and llm.rewrites == 2


def test_english_prompt_has_no_hinglish_examples():
    from app.services.llm import build_system_prompt, language_instruction

    p = build_system_prompt("en", "Ramesh")
    assert "Kya main save" not in p and "aapke parche" not in p and "'ji'" not in p
    assert "Shall I save this?" in p and "hai, aap" in language_instruction("en")
