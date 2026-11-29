"""Read a prescription image/PDF with Gemini vision -> reviewable items.

The model only transcribes. The server decides each item's status:
- unclear, missing text or confidence < UNCLEAR_BELOW -> 'unclear' (fixed message in the app)
- readable high-risk fields (medicine name/strength/dose/frequency, test names) -> 'needs_confirmation'
- other readable fields -> 'readable'
Nothing is inferred or normalised; null is a valid answer.
"""

from google import genai
from google.genai import errors, types
from pydantic import ValidationError

from ..config import Settings
from ..schemas.prescription import PrescriptionRead, ReadField
from .llm import LANGUAGE_NAMES, SAFETY_RULES

UNCLEAR_BELOW = 0.75
HIGH_RISK = {"medicine.name", "medicine.strength", "medicine.dosage", "medicine.frequency", "test.name"}
MAX_ATTEMPTS = 2


class ExtractionError(Exception):
    pass


_HEAVY_KEYS = {"maxItems", "minItems", "minimum", "maximum", "default", "description", "title"}


def lean_schema(node):
    """Gemini rejects schemas with too many constraint states. Send it a stripped copy;
    the full Pydantic model (limits, ranges) still validates the answer."""
    if isinstance(node, dict):
        return {k: lean_schema(v) for k, v in node.items() if k not in _HEAVY_KEYS}
    if isinstance(node, list):
        return [lean_schema(v) for v in node]
    return node


MODEL_SCHEMA = lean_schema(PrescriptionRead.model_json_schema())


def build_vision_prompt(language: str) -> str:
    return f"""You transcribe a doctor's prescription for the patient, exactly as written.
Rules (non-negotiable):
{SAFETY_RULES}
- Copy text exactly as written (spelling, abbreviations like 1-0-1, BD, OD, SOS). Do not expand or correct.
- If a value is hard to read, set status "unclear" and text null (or only the part you can read for sure).
- If a value is not written at all, status "not_present" and text null.
- confidence is your honest estimate 0-1 that the text is exactly right. Handwriting is often below 0.8.
- Never add medicines, tests, doses, frequencies or dates that are not on the page.
- follow_up.date only if a complete calendar date is written; "after 7 days" stays in follow_up.when.
- If this is not a prescription, set is_prescription false and leave lists empty.
- explanation: 2-4 short sentences in {LANGUAGE_NAMES.get(language, LANGUAGE_NAMES["hi"])} describing what is listed
  (how many medicines, which tests, any follow-up) and saying which parts could not be read.
  It is an explanation, not advice: no diagnosis, no dose advice, no "normal"/"serious" judgements."""


class PrescriptionReader:
    def __init__(self, settings: Settings, client: genai.Client | None = None):
        self._model = settings.vision_model
        self._fallback = settings.vision_fallback_model
        self._client = client or genai.Client(api_key=settings.gemini_api_key)

    async def read(self, data: bytes, mime_type: str, language: str) -> PrescriptionRead:
        try:
            return await self._read_with(self._model, data, mime_type, language)
        except errors.APIError as exc:
            # Overloaded / rate limited: try the fallback model once.
            if getattr(exc, "code", None) in (429, 500, 503) and self._fallback and self._fallback != self._model:
                return await self._read_with(self._fallback, data, mime_type, language)
            raise

    async def _read_with(self, model: str, data: bytes, mime_type: str, language: str) -> PrescriptionRead:
        config = types.GenerateContentConfig(
            system_instruction=build_vision_prompt(language),
            response_mime_type="application/json",
            response_json_schema=MODEL_SCHEMA,
            thinking_config=types.ThinkingConfig(thinking_level="minimal" if "flash-lite" in model else "low"),
            temperature=0.0,
            max_output_tokens=4096,
        )
        contents = [
            types.Part.from_bytes(data=data, mime_type=mime_type),
            "Transcribe this prescription into the JSON schema.",
        ]
        last: Exception | None = None
        for _ in range(MAX_ATTEMPTS):
            try:
                resp = await self._client.aio.models.generate_content(model=model, contents=contents, config=config)
                self.last_model = model
                return PrescriptionRead.model_validate_json(resp.text or "")
            except (ValidationError, ValueError) as exc:  # malformed JSON: retry once
                last = exc
        raise ExtractionError(f"unreadable model output: {type(last).__name__}")


def _status(key: str, f: ReadField) -> str:
    if f.status == "not_present":
        return "not_present"
    if f.status == "unclear" or not (f.text or "").strip() or f.confidence < UNCLEAR_BELOW:
        return "unclear"
    return "needs_confirmation" if key in HIGH_RISK else "readable"


def flatten(read: PrescriptionRead) -> list[dict]:
    """Rows for prescription_items (without prescription_id)."""
    rows: list[dict] = []

    def add(group: str, index: int, key: str, f: ReadField, normalized: str | None = None, keep_absent=False):
        status = _status(f"{group}.{key}", f)
        if status == "not_present" and not keep_absent:
            return
        rows.append(
            {
                "item_group": group,
                "item_index": index,
                "field_key": key,
                "extracted_text": (f.text or "").strip()[:200] or None,
                "normalized_text": normalized,
                "confidence": round(f.confidence, 2),
                "field_status": status,
            }
        )

    add("doctor", 0, "doctor_name", read.doctor_name)
    add("doctor", 0, "clinic_name", read.clinic_name)
    add("doctor", 0, "prescription_date", read.prescription_date)
    for i, m in enumerate(read.medicines):
        for key in ("name", "strength", "dosage", "frequency", "duration", "instructions"):
            # Show "not written" for medicine fields so the patient sees what is missing.
            add("medicine", i, key, getattr(m, key), keep_absent=key != "instructions")
    for i, t in enumerate(read.tests):
        add("test", i, "name", t.name)
    if read.follow_up:
        add("follow_up", 0, "when", read.follow_up.when, normalized=read.follow_up.date)
    for i, n in enumerate(read.other_notes):
        add("note", i, "text", n)
    return rows
