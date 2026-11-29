"""Builds the per-patient context sent to Wispr Flow (the differentiator).

Sources: user-confirmed vocabulary (voice_terms) + profile + last 4 turns.
Never include unconfirmed extractions, doses or diagnoses."""

from ..schemas.voice import ChatTurn, VoiceContext
from .supabase_rest import SupabaseREST

MAX_TERMS = 150


async def build_voice_context(db: SupabaseREST, user_id: str, conversation_id: str | None) -> VoiceContext:
    profile = await db.select("profiles", {"select": "display_name,preferred_language", "id": f"eq.{user_id}"})
    terms = await db.select("voice_terms", {"select": "term", "order": "created_at.desc", "limit": str(MAX_TERMS)})
    turns: list[ChatTurn] = []
    if conversation_id:
        rows = await db.select(
            "chat_messages",
            {
                "select": "role,content",
                "conversation_id": f"eq.{conversation_id}",
                "order": "created_at.desc",
                "limit": "4",
            },
        )
        turns = [ChatTurn(**r) for r in reversed(rows)]
    p = profile[0] if profile else {}
    name = (p.get("display_name") or "").split(" ")[0] or None
    return VoiceContext(
        language=p.get("preferred_language") or "hi",
        first_name=name,
        dictionary=sorted({t["term"] for t in terms}),
        conversation_id=conversation_id,
        recent_turns=turns,
    )
