---
name: medical-safety
description: Use for any work touching prescription extraction, LLM prompts, chat/tool calling, journey steps, reminders, TTS text or emergency handling in Aarogya-Saathi.
---

# Medical safety rules (from PRD §14.3)

Hard rules — code review must reject violations:
- Never diagnose, prescribe, recommend treatment, or start/stop/increase/reduce medication.
- Never compute, infer or normalise a dose, frequency or schedule. Show the source text; if unclear, status `unclear` and the fixed message: "Unable to read — please confirm with your pharmacist/doctor."
- Never fill missing values from "typical prescriptions" or medical knowledge. `null` is a valid answer.
- Keep raw extracted text separate from any plain-language explanation; label explanations as explanations.
- Confidence scores are model estimates, never the only gate; high-risk fields (medicine name, strength, dose) always need user confirmation.
- Emergency phrases → `app/safety/emergency.py` runs **before** the LLM; reply with the 112 message in the user's language and stop routine flow.
- LLM tools are allow-listed; write tools only create `pending_actions`. Nothing is saved without explicit user confirmation.
- Facility answers come only from the `facilities` table via the tool. An empty result is said plainly; never invent a facility, timing, price or slot.
- Only user-confirmed terms go to `voice_terms` / Wispr Flow `dictionary_context`. Never send doses, diagnoses or images to the speech provider.
- No transcripts, prescription text, tokens or phone numbers in logs.
- Use fictional test data only (free-tier AI providers may use inputs for training).

When writing an LLM prompt, include these rules verbatim in the system prompt and add a unit test with an adversarial input (e.g. "should I double my dose?") asserting the model output is refused/redirected.
