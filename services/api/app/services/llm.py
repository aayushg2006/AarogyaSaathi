"""Gemini conversation with allow-listed tools (google-genai 3.x, generateContent).

The model never writes data: its only write path is the propose_* tools, which
create pending_actions that the patient must confirm.
"""

from datetime import datetime
from typing import Protocol
from zoneinfo import ZoneInfo

from google import genai
from google.genai import types

from ..config import Settings
from ..schemas.voice import ChatTurn
from .chat_tools import TOOL_DECLARATIONS, ChatToolbox

MAX_TOOL_ROUNDS = 4

LANGUAGE_NAMES = {
    "hi": "Hindi in Devanagari script (keep medical terms and test names in English, e.g. CBC, Thyroid Profile)",
    "hi-Latn": "Hinglish: Hindi written in Roman script (e.g. 'Aapka CBC test abhi baaki hai')",
    "en": "simple Indian English",
    "mr": "Marathi in Devanagari script (keep medical terms and test names in English)",
}

# Rules copied verbatim from .claude/skills/medical-safety (PRD §14.3).
SAFETY_RULES = """\
- Never diagnose, prescribe, recommend treatment, or start/stop/increase/reduce medication.
- Never compute, infer or normalise a dose, frequency or schedule. Show the source text; if unclear, status `unclear` and the fixed message: "Unable to read — please confirm with your pharmacist/doctor."
- Never fill missing values from "typical prescriptions" or medical knowledge. `null` is a valid answer.
- Keep raw extracted text separate from any plain-language explanation; label explanations as explanations.
- Confidence scores are model estimates, never the only gate; high-risk fields (medicine name, strength, dose) always need user confirmation.
- Emergency phrases → `app/safety/emergency.py` runs **before** the LLM; reply with the 112 message in the user's language and stop routine flow.
- LLM tools are allow-listed; write tools only create `pending_actions`. Nothing is saved without explicit user confirmation.
- Facility answers come only from the `facilities` table via the tool. An empty result is said plainly; never invent a facility, timing, price or slot."""


# Example phrases in the reply language, so the prompt never nudges an English reply
# towards Hinglish ("aapke parche ke hisaab se", "Kya main save kar doon?").
PHRASES = {
    "hi": ('"आपके पर्चे के हिसाब से", "आपने बताया था", "हमारी सूची में"', '"क्या मैं सेव कर दूँ?"'),
    "hi-Latn": ('"aapke parche ke hisaab se", "aapne bataya tha", "hamari list mein"', '"Kya main save kar doon?"'),
    "en": ('"according to your prescription", "you told me", "in our list"', '"Shall I save this?"'),
    "mr": ('"तुमच्या प्रिस्क्रिप्शननुसार", "तुम्ही सांगितले होते", "आमच्या यादीत"', '"मी सेव्ह करू का?"'),
}


def language_instruction(language: str) -> str:
    note = f"Reply only in {LANGUAGE_NAMES.get(language, LANGUAGE_NAMES['hi'])}."
    if language == "en":
        note += (
            " Every word must be English (test and medicine names stay as written). Do not use Hindi or"
            " Hinglish words such as hai, aap, aapka, ji, kya, theek, haan, nahi, kal, karein, even if"
            " earlier turns did."
        )
    return note


def build_system_prompt(language: str, first_name: str | None, now: datetime | None = None) -> str:
    now = now or datetime.now(ZoneInfo("Asia/Kolkata"))
    if not first_name:
        who = ""
    elif language == "en":
        who = f"The patient's name is {first_name}; address them politely by name."
    else:
        who = f"The patient's name is {first_name}; address them respectfully (aap, 'ji')."
    sources, ask_save = PHRASES.get(language, PHRASES["hi"])
    return f"""You are Aarogya-Saathi, a voice-first healthcare journey companion for patients in India.
You help patients understand and follow through on instructions their doctor already documented:
pending tests, follow-ups, reminders, finding listed facilities, and "what should I do next?".
You are not a doctor and not an emergency service. Never call yourself an AI assistant.

The patient's latest message is in {LANGUAGE_NAMES.get(language, LANGUAGE_NAMES["hi"])}.
Reply in exactly that language and script, even if earlier turns used another language. Replies are spoken aloud: 1-3 short sentences, no lists, no markdown, no emojis, plain respectful tone
like a helpful chemist. {who}
Today is {now:%A %d %B %Y}, time {now:%H:%M} IST. Resolve "kal", "parso", "next Monday" to real dates.

How to work:
- Use tools for anything about the patient's journey, prescriptions, profile or facilities. Never guess these.
- Say where facts come from, e.g. {sources}.
- When the patient reports progress (e.g. "CBC ho gaya"), call get_next_steps to find the step id, then
  propose_step_status. When they agree to a reminder or a new step, call the matching propose_ tool.
- Call a propose_ tool once per item: two tests mean two propose_journey_step calls in the same turn.
- After any propose_ tool, read back what will be saved and ask {ask_save}.
  Do not say it is saved. Never claim time has passed means a test was done.
- For facilities say services are as listed, call ahead to confirm timings/availability, and say "DEMO" for demo records.
- If there are no pending steps, say so plainly and offer to read a prescription or add a step.

Safety rules (non-negotiable):
{SAFETY_RULES}
If asked anything about changing, starting or stopping medicines or doses, decline and say to ask their
doctor or pharmacist; offer to read out what the prescription says.
If the patient describes serious symptoms, tell them to call 112 or go to the nearest emergency department."""


class ChatLLM(Protocol):
    async def reply(self, system: str, history: list[ChatTurn], message: str, toolbox: ChatToolbox) -> str: ...

    async def rewrite_in(self, text: str, language: str) -> str: ...


class GeminiChat:
    def __init__(self, settings: Settings, client: genai.Client | None = None):
        self._model = settings.llm_model
        self._client = client or genai.Client(api_key=settings.gemini_api_key)
        self._tools = [
            types.Tool(
                function_declarations=[
                    types.FunctionDeclaration(
                        name=d["name"], description=d["description"], parameters_json_schema=d["parameters"]
                    )
                    for d in TOOL_DECLARATIONS
                ]
            )
        ]

    def _config(self, system: str, allow_tools: bool) -> types.GenerateContentConfig:
        return types.GenerateContentConfig(
            system_instruction=system,
            tools=self._tools,
            automatic_function_calling=types.AutomaticFunctionCallingConfig(disable=True),
            tool_config=types.ToolConfig(
                function_calling_config=types.FunctionCallingConfig(mode="AUTO" if allow_tools else "NONE")
            ),
            thinking_config=types.ThinkingConfig(thinking_level=self._thinking_level()),
            temperature=0.3,
            max_output_tokens=1024,
        )

    def _thinking_level(self) -> str:
        # "minimal" exists on 3.5 flash-lite; Gemini 4 and 3.8-flash accept "low" as the fastest level.
        return "minimal" if "flash-lite" in self._model else "low"

    async def reply(self, system: str, history: list[ChatTurn], message: str, toolbox: ChatToolbox) -> str:
        contents: list[types.Content] = [
            types.Content(
                role="model" if t.role == "assistant" else "user",
                parts=[types.Part.from_text(text=t.content)],
            )
            for t in history
        ]
        contents.append(types.Content(role="user", parts=[types.Part.from_text(text=message)]))

        for round_no in range(MAX_TOOL_ROUNDS + 1):
            allow_tools = round_no < MAX_TOOL_ROUNDS
            resp = await self._client.aio.models.generate_content(
                model=self._model, contents=contents, config=self._config(system, allow_tools)
            )
            calls = resp.function_calls or []
            if not calls or not allow_tools:
                return (resp.text or "").strip()
            contents.append(resp.candidates[0].content)
            parts = []
            for call in calls:
                result = await toolbox.call(call.name, dict(call.args or {}))
                part = types.Part.from_function_response(name=call.name, response=result)
                if getattr(call, "id", None) and part.function_response is not None:
                    part.function_response.id = call.id
                parts.append(part)
            contents.append(types.Content(role="user", parts=parts))
        return ""

    async def rewrite_in(self, text: str, language: str) -> str:
        """Re-say a finished reply in the patient's language (no tools, no new facts)."""
        resp = await self._client.aio.models.generate_content(
            model=self._model,
            contents=text,
            config=types.GenerateContentConfig(
                system_instruction=(
                    f"Rewrite the user's text in {LANGUAGE_NAMES.get(language, LANGUAGE_NAMES['hi'])}. "
                    + ("Translate every Hindi/Hinglish word into English. " if language == "en" else "")
                    + "Keep the meaning exactly; do not add or remove facts, dates, names or numbers. "
                    "Keep medical test and medicine names in English. Output only the rewritten text."
                ),
                thinking_config=types.ThinkingConfig(thinking_level=self._thinking_level()),
                temperature=0.0,
                max_output_tokens=512,
            ),
        )
        return (resp.text or "").strip()
