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


# Hinglish words that never appear in plain English replies. Used for the strict
# English check (HINGLISH_WORDS also has short ones like "pet", "din", "sar" that do).
STRONG_HINDI = HINGLISH_WORDS - {"ko", "se", "ka", "ki", "ke", "ho", "pet", "din", "sar", "laga", "jod", "kar"}
# Frequent English function words: a Latin-script message full of these is English,
# whatever language the profile or a short speech clip suggested.
ENGLISH_WORDS = {
    "the",
    "is",
    "are",
    "was",
    "my",
    "me",
    "i",
    "you",
    "your",
    "what",
    "when",
    "where",
    "which",
    "how",
    "do",
    "does",
    "did",
    "have",
    "has",
    "had",
    "to",
    "of",
    "for",
    "in",
    "on",
    "at",
    "a",
    "an",
    "and",
    "it",
    "this",
    "that",
    "can",
    "could",
    "should",
    "will",
    "please",
    "next",
    "step",
    "show",
    "tell",
    "find",
    "near",
    "test",
    "tests",
    "report",
    "doctor",
    "medicine",
    "done",
    "yes",
    "no",
    "remind",
    "tomorrow",
    "today",
    "pending",
    "left",
    "need",
    "get",
    "with",
    "about",
    "from",
    "there",
    "any",
}


def _words(text: str) -> list[str]:
    return [w.lower() for w in _WORD.findall(text or "")]


def matches_language(reply: str, language: str) -> bool:
    """Is a finished reply in the language the patient used? (heuristic, strict for English)"""
    if language == "en":
        words = set(_words(reply))
        return not _DEVANAGARI.search(reply or "") and not (words & STRONG_HINDI)
    found = detect_language(reply, language)
    if language == "hi-Latn":
        return found in {"hi-Latn", "en"}  # Hinglish speakers read Roman script fine
    return found == language


def detect_language(text: str, fallback: str = "hi") -> str:
    devanagari = len(_DEVANAGARI.findall(text or ""))
    latin = len(_LATIN.findall(text or ""))
    words = _words(text)
    unique = set(words)
    if devanagari == 0 and latin == 0:
        return fallback
    if devanagari >= latin:
        return "mr" if unique & MARATHI_WORDS else "hi"
    hindi = sum(1 for w in words if w in HINGLISH_WORDS)
    english = sum(1 for w in words if w in ENGLISH_WORDS)
    if hindi >= 2 and hindi >= english or hindi / max(len(words), 1) >= 0.3:
        return "hi-Latn"
    return "en"


def reconcile_language(stated: str | None, text: str, fallback: str) -> str:
    """Language to reply in: what the text itself shows beats the stated one.

    Short speech clips skip Sarvam's auto-detect and carry the profile language, so an
    English sentence from a Hinglish-profile user arrived as "hi-Latn". Only clear
    evidence overrides the stated language: Latin text that is plainly English, or a
    script that cannot be the stated language.
    """
    found = detect_language(text, stated or fallback)
    if not stated:
        return found
    words = _words(text)
    if found == "en" and stated != "en" and not _DEVANAGARI.search(text):
        english = sum(1 for w in words if w in ENGLISH_WORDS)
        if english >= 2 or (len(words) <= 3 and english >= 1):
            return "en"
    if stated == "en" and found != "en":
        return found  # Devanagari or clear Hinglish
    if stated in {"hi", "mr"} and found in {"hi", "mr"}:
        return stated  # Sarvam tells Hindi and Marathi apart better than word lists
    if stated in {"hi", "mr"} and found == "hi-Latn":
        return "hi-Latn"
    return stated
