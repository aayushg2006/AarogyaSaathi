"""Pick the reply language from what the patient actually wrote.

Spoken turns already carry Sarvam's detected language; this handles typed text
(and is the fallback when no language is sent). Cheap heuristics only:
script first, then a few very common function words.
"""

import re

_DEVANAGARI = re.compile(r"[ऀ-ॿ]")
_LATIN = re.compile(r"[A-Za-z]")
_WORD = re.compile(r"[\wऀ-ॿ]+")

# Frequent Marathi words that are rare in Hindi.
MARATHI_WORDS = {
    "आहे",
    "आहेत",
    "नाही",
    "मला",
    "माझा",
    "माझी",
    "माझे",
    "तुम्ही",
    "काय",
    "कधी",
    "कुठे",
    "झाले",
    "झाला",
    "करायचे",
    "करा",
    "आणि",
    "पण",
    "होते",
    "हवे",
    "सांगा",
    "मध्ये",
}
# Frequent Hindi words in Roman script (Hinglish).
HINGLISH_WORDS = {
    "hai",
    "hain",
    "kya",
    "mujhe",
    "mera",
    "meri",
    "mere",
    "karna",
    "karni",
    "kab",
    "kahan",
    "kaha",
    "nahi",
    "nahin",
    "haan",
    "aur",
    "ko",
    "se",
    "ka",
    "ki",
    "ke",
    "kar",
    "karo",
    "doon",
    "gaya",
    "gayi",
    "bhi",
    "abhi",
    "kaise",
    "kaun",
    "kitna",
    "wala",
    "wali",
    "batao",
    "bataiye",
    "chahiye",
    "hoga",
    "karwana",
    "karwa",
    "jod",
    "laga",
    "dawai",
    "aaj",
    "kal",
    "parso",
    "din",
    "baad",
    "pehle",
    "aap",
    "aapka",
    "aapki",
    "aapke",
    "baaki",
    "raha",
    "rahe",
    "rahi",
    "sakte",
    "sakti",
    "sakta",
    "karein",
    "kijiye",
    "ji",
    "hoon",
    "tha",
    "thi",
    "yeh",
    "woh",
    "lekin",
    "agar",
    "toh",
    "liye",
    "wahan",
    "yahan",
    "kuch",
    "sirf",
    "mein",
    "bahut",
    "dard",
    "seene",
    "sar",
    "pet",
    "ho",
    "gaye",
    "kyun",
    "hamara",
    "unka",
    "unki",
    "acha",
    "accha",
    "theek",
    "jaldi",
    "saans",
    "bukhar",
    "khansi",
    "dawa",
}


def matches_language(reply: str, language: str) -> bool:
    """Is a finished reply in the language the patient used? (heuristic)"""
    found = detect_language(reply, language)
    if language == "hi-Latn":
        return found in {"hi-Latn", "en"}  # Hinglish speakers read Roman script fine
    return found == language


def detect_language(text: str, fallback: str = "hi") -> str:
    devanagari = len(_DEVANAGARI.findall(text or ""))
    latin = len(_LATIN.findall(text or ""))
    words = {w.lower() for w in _WORD.findall(text or "")}
    if devanagari == 0 and latin == 0:
        return fallback
    if devanagari >= latin:
        return "mr" if words & MARATHI_WORDS else "hi"
    hits = len(words & HINGLISH_WORDS)
    if hits >= 2 or hits / max(len(words), 1) >= 0.2:
        return "hi-Latn"
    return "en"
