"""POST /api/v1/chat — one conversational turn.

Order matters (medical-safety):
1. Emergency screen (pre-LLM) -> 112 message, stop.
2. Bare "haan"/"nahi" while a proposal is open -> confirm/reject it, no LLM.
3. Treatment/dose question (pre-LLM) -> fixed doctor/pharmacist redirect.
4. Gemini with allow-listed tools; writes only become pending_actions.
Transcripts and replies are stored in chat_messages (RLS) and never logged.
"""

import logging

import httpx
from fastapi import APIRouter, Depends, HTTPException

from ..auth import CurrentUser, get_current_user
from ..config import Settings, get_settings
from ..safety.affirmation import classify_reply
from ..safety.clinical import is_treatment_question, treatment_message
from ..safety.emergency import emergency_message, is_emergency
from ..schemas.chat import ChatRequest, ChatResponse, ProposedAction
from ..schemas.voice import ChatTurn
from ..services.actions import ActionError, execute_action, load_open_action, reject_action
from ..services.chat_tools import ChatToolbox
from ..services.language import matches_language
from ..services.llm import ChatLLM, GeminiChat, build_system_prompt, language_instruction
from ..services.supabase_rest import SupabaseREST

router = APIRouter(prefix="/api/v1", tags=["chat"])
log = logging.getLogger("chat")

HISTORY_TURNS = 8

DONE_MESSAGE = {
    "hi": "ठीक है, सेव कर दिया।",
    "hi-Latn": "Theek hai, save kar diya.",
    "en": "Done, it's saved.",
    "mr": "ठीक आहे, सेव्ह केले.",
}
CANCELLED_MESSAGE = {
    "hi": "ठीक है, कुछ भी सेव नहीं किया।",
    "hi-Latn": "Theek hai, kuch bhi save nahi kiya.",
    "en": "Okay, nothing was saved.",
    "mr": "ठीक आहे, काहीही सेव्ह केले नाही.",
}
FALLBACK_MESSAGE = {
    "hi": "माफ़ कीजिए, अभी जवाब नहीं दे पा रहे। थोड़ी देर बाद फिर पूछें।",
    "hi-Latn": "Maaf kijiye, abhi jawab nahi de pa rahe. Thodi der baad phir poochhein.",
    "en": "Sorry, I can't answer right now. Please ask again in a little while.",
    "mr": "माफ करा, आत्ता उत्तर देता येत नाही. थोड्या वेळाने पुन्हा विचारा.",
}


_llm_cache: dict[tuple[str, str], GeminiChat] = {}


def get_chat_llm(settings: Settings = Depends(get_settings)) -> ChatLLM:
    if not settings.gemini_api_key:
        raise HTTPException(503, detail="key_not_set")
    key = (settings.gemini_api_key, settings.llm_model)
    if key not in _llm_cache:  # reuse the client and its connection pool
        _llm_cache[key] = GeminiChat(settings)
    return _llm_cache[key]


async def _save_turns(db: SupabaseREST, req: ChatRequest, language: str, reply: str) -> None:
    try:
        await db.insert(
            "chat_messages",
            [
                {"conversation_id": req.conversation_id, "role": "user", "content": req.message, "language": language},
                {"conversation_id": req.conversation_id, "role": "assistant", "content": reply, "language": language},
            ],
        )
    except httpx.HTTPError:
        log.warning("chat history not saved")  # never log content


async def _open_proposals(db: SupabaseREST, conversation_id: str) -> list[dict]:
    """Everything proposed in this conversation and not yet answered (oldest first)."""
    return await db.select(
        "pending_actions",
        {
            "select": "id",
            "conversation_id": f"eq.{conversation_id}",
            "status": "eq.proposed",
            "order": "created_at.asc",
            "limit": "10",
        },
    )


@router.post("/chat", response_model=ChatResponse)
async def chat(
    req: ChatRequest,
    user: CurrentUser = Depends(get_current_user),
    settings: Settings = Depends(get_settings),
    llm: ChatLLM = Depends(get_chat_llm),
) -> ChatResponse:
    db = SupabaseREST(settings, user.token)
    profile_rows = await db.select("profiles", {"select": "display_name,preferred_language", "id": f"eq.{user.id}"})
    profile = profile_rows[0] if profile_rows else {}
    language = req.lang(profile.get("preferred_language") or "hi")

    # 1. Emergency first, always.
    if is_emergency(req.message):
        reply = emergency_message(language)
        await _save_turns(db, req, language, reply)
        return ChatResponse(reply=reply, language=language, kind="emergency")

    # 2. Spoken yes/no to an open proposal.
    answer = classify_reply(req.message)
    if answer:
        proposals = await _open_proposals(db, req.conversation_id)
        if proposals:
            done: list[dict] = []
            for p in proposals:  # one "haan" answers everything read back in the last turn
                try:
                    if answer == "yes":
                        done.append(await execute_action(db, user.id, await load_open_action(db, p["id"])))
                    else:
                        await reject_action(db, p["id"])
                except ActionError:
                    continue  # expired or already handled: skip, never half-apply silently
            if answer == "yes" and not done:
                raise HTTPException(409, detail="action_expired")
            reply = DONE_MESSAGE[language] if answer == "yes" else CANCELLED_MESSAGE[language]
            kind = "confirmed" if answer == "yes" else "rejected"
            result = {"confirmed": done} if answer == "yes" else None
            await _save_turns(db, req, language, reply)
            return ChatResponse(reply=reply, language=language, kind=kind, result=result)

    # 3. Never advise on starting/stopping/changing medicines or doses.
    if is_treatment_question(req.message):
        reply = treatment_message(language)
        await _save_turns(db, req, language, reply)
        return ChatResponse(reply=reply, language=language, kind="treatment_redirect")

    # 4. The model, with tools.
    history_rows = await db.select(
        "chat_messages",
        {
            "select": "role,content",
            "conversation_id": f"eq.{req.conversation_id}",
            "order": "created_at.desc",
            "limit": str(HISTORY_TURNS),
        },
    )
    history = [ChatTurn(**r) for r in reversed(history_rows)]
    first_name = (profile.get("display_name") or "").split(" ")[0] or None
    toolbox = ChatToolbox(db, user.id, req.conversation_id, req.lat, req.lng)
    try:
        # The language note goes only to the model; history keeps the patient's own words.
        to_model = f"{req.message}\n\n[{language_instruction(language)}]"
        reply = await llm.reply(build_system_prompt(language, first_name), history, to_model, toolbox)
    except Exception as exc:  # provider errors must not leak details or content
        log.warning("llm failed: %s", type(exc).__name__)
        reply = ""
    # The fast model sometimes answers in the profile / earlier-turn language. Rewrite it,
    # check again, and try once more if the first rewrite still slipped.
    for _ in range(2):
        if not reply or matches_language(reply, language):
            break
        try:
            reply = await llm.rewrite_in(reply, language) or reply
        except Exception as exc:
            log.warning("language rewrite failed: %s", type(exc).__name__)
            break
    if not reply:
        reply = FALLBACK_MESSAGE[language]
    await _save_turns(db, req, language, reply)
    return ChatResponse(
        reply=reply,
        language=language,
        actions=[ProposedAction(**p) for p in toolbox.proposals],
    )
