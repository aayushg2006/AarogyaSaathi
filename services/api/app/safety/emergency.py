"""Pre-LLM emergency screen. Deliberately simple and over-inclusive: a false
positive shows a short emergency notice; a false negative could delay care.
Extend the phrase lists with clinician-reviewed wording before any real use."""

import re

EMERGENCY_PATTERNS = [
    # English
    r"chest pain",
    r"can'?t breathe",
    r"difficulty breathing",
    r"unconscious",
    r"heavy bleeding",
    r"\bstroke\b",
    r"\bseizure\b",
    r"heart attack",
    r"suicid",
    r"overdose",
    r"poison",
    # Hinglish (romanized Hindi)
    r"seene (me|mein) (bahut |tez )?dard",
    r"saans (nahi|nahin) (aa|le)",
    r"behosh",
    r"khoon (bahut )?beh",
    r"daura pad",
    # Hindi (Devanagari)
    r"सीने में .*दर्द",
    r"सांस नहीं",
    r"साँस नहीं",
    r"बेहोश",
    r"दौरा",
    # Marathi (Devanagari)
    r"छातीत .*दुख",
    r"श्वास घेता येत नाही",
    r"बेशुद्ध",
]
_RX = re.compile("|".join(EMERGENCY_PATTERNS), re.IGNORECASE)

EMERGENCY_MESSAGE = {
    "en": "This may be an emergency. Call 112 now or go to the nearest emergency department.",
    "hi": "यह आपात स्थिति हो सकती है। अभी 112 पर कॉल करें या नज़दीकी इमरजेंसी में जाएँ।",
    "hi-Latn": "Yeh emergency ho sakti hai. Abhi 112 par call karein ya nazdeeki emergency mein jaayein.",
    "mr": "ही आपत्कालीन स्थिती असू शकते. आत्ताच 112 वर कॉल करा किंवा जवळच्या आपत्कालीन विभागात जा.",
}


def is_emergency(text: str) -> bool:
    return bool(_RX.search(text or ""))


def emergency_message(language: str) -> str:
    return EMERGENCY_MESSAGE.get(language, EMERGENCY_MESSAGE["en"])
